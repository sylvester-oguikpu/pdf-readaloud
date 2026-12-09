// Reads the PDF open in Preview aloud, one paragraph at a time, saving its place before each paragraph.
// Turns Preview's page only while Preview is frontmost, so it never takes the keyboard.
ObjC.import('PDFKit');
ObjC.import('Foundation');

const VOICE = '';              // '' = the system voice (Siri voices can only be used this way), or e.g. 'Zoe (Premium)'
const DEFAULT_WORDS_PER_MINUTE = 190;  // until settings.json has a speed (speed.sh writes it); null follows the System Settings slider
const COMMA_PAUSE_MS = 250;
const SENTENCE_PAUSE_MS = 500;
const EDGE_LINES = 2;          // lines at the top and bottom of each page checked for headers/footers
const MIN_REPEATS = 3;         // an edge line repeated on this many pages is treated as a header/footer
const HOME = $.NSHomeDirectory().js;
// pdf-lines is installed next to this script, wherever that is (a source build or Homebrew's libexec).
const SCRIPT_PATH = ObjC.deepUnwrap($.NSProcessInfo.processInfo.arguments).find(a => a.endsWith('pdf-readaloud-reader.js')) || '';
const HELPER = $(SCRIPT_PATH).stringByResolvingSymlinksInPath.js.replace(/[^/]+$/, 'pdf-lines');
const SUPPORT_DIR = `${HOME}/Library/Application Support/pdf-readaloud`;
const BOOKMARKS_FILE = `${SUPPORT_DIR}/bookmarks.json`;
const SETTINGS_FILE = `${SUPPORT_DIR}/settings.json`;
const SPEECH_FILE = `${SUPPORT_DIR}/speaking.txt`;

const app = Application.currentApplication();
app.includeStandardAdditions = true;
const systemEvents = Application('System Events');

function shell(command) {
  return app.doShellScript(command, { alteringLineEndings: false });
}

function quote(text) {
  return `'${text.replace(/'/g, `'\\''`)}'`;
}

function previewTitle() {
  const titles = systemEvents.processes['Preview'].windows.name();
  return titles.find(t => /Page \d+ of \d+/.test(t)) || null;
}

function previewPageIndex() {
  const title = previewTitle();
  return title ? parseInt(title.match(/Page (\d+) of \d+/)[1], 10) - 1 : null;
}

function frontApp() {
  const front = systemEvents.processes.whose({ frontmost: true });
  return front.length ? front[0].name() : '';
}

// A missing or damaged file gives the fallback, so a bad edit never stops reading.
function readJson(path, fallback) {
  const text = $.NSString.stringWithContentsOfFileEncodingError(path, $.NSUTF8StringEncoding, null).js;
  if (!text) return fallback;
  try {
    return JSON.parse(text);
  } catch (error) {
    console.log(`ignoring unreadable ${path}: ${error.message}`);
    return fallback;
  }
}

function writeText(path, text) {
  const written = $.NSString.alloc.initWithUTF8String(text)
    .writeToFileAtomicallyEncodingError(path, true, $.NSUTF8StringEncoding, null);
  if (!written) throw new Error(`Could not write ${path}`);
}

function readBookmarks() {
  return readJson(BOOKMARKS_FILE, {});
}

function saveBookmark(docPath, bookmark) {
  const bookmarks = readBookmarks();
  if (bookmark) bookmarks[docPath] = bookmark; else delete bookmarks[docPath];
  writeText(BOOKMARKS_FILE, JSON.stringify(bookmarks, null, 2));
}

function edgeKey(line) {
  return line.trim().toLowerCase().replace(/\d+/g, '#');
}

function findRepeatedEdges(pdf) {
  const counts = new Map();
  for (let i = 0; i < pdf.pageCount; i++) {
    const text = pdf.pageAtIndex(i).string.js;
    if (!text) continue;
    const lines = text.split('\n').map(l => l.trim()).filter(l => l.length > 0);
    const edges = new Set([...lines.slice(0, EDGE_LINES), ...lines.slice(-EDGE_LINES)].map(edgeKey));
    edges.forEach(key => counts.set(key, (counts.get(key) || 0) + 1));
  }
  return new Set([...counts].filter(([, n]) => n >= MIN_REPEATS).map(([key]) => key));
}

// Lines of one page with footnotes removed, each tagged as a heading or not (by font size).
function pageLines(docPath, index, bodySize) {
  return shell(`${quote(HELPER)} page ${quote(docPath)} ${index} ${bodySize}`)
    .split('\n')
    .filter(l => l.length > 2)
    .map(l => ({ heading: l.startsWith('H\t'), text: l.slice(2) }));
}

function stripEdges(lines, repeatedEdges) {
  const isNoise = l => /^(page\s+)?\d+(\s+of\s+\d+)?$/i.test(l.text) || repeatedEdges.has(edgeKey(l.text));
  let start = 0;
  let end = lines.length;
  while (start < end && start < EDGE_LINES && isNoise(lines[start])) start++;
  while (end > start && lines.length - end < EDGE_LINES && isNoise(lines[end - 1])) end--;
  return lines.slice(start, end);
}

// Decides whether the line break after `line` is a real break (paragraph)
// or just where the PDF wrapped the text. Headings are handled separately by font size.
function isParagraphBreak(line, nextLine) {
  if (/[.!?:"”)]$/.test(line)) return true;
  if (line.length < 45 && /^[A-Z“"]/.test(nextLine)) return true;
  return false;
}

function joinLines(lines) {
  let text = '';
  lines.forEach((line, i) => {
    const next = lines[i + 1];
    if (line.heading) {
      const endsHeading = !next || !next.heading;
      const continuesHeading = i > 0 && lines[i - 1].heading;
      if (text && !text.endsWith('\n') && !continuesHeading) text += '\n';
      text += line.text + (endsHeading ? (/[.!?:]$/.test(line.text) ? '\n' : '.\n') : ' ');
      return;
    }
    if (!next) { text += line.text; return; }
    if (next.heading) { text += line.text + '\n'; return; }
    if (/\w[-‐­]$/.test(line.text) && /^[a-z]/.test(next.text)) { text += line.text.slice(0, -1); return; }
    text += line.text + (isParagraphBreak(line.text, next.text) ? '\n' : ' ');
  });
  return text;
}

function splitAtLastSentenceEnd(text) {
  const match = text.match(/^([\s\S]*[.!?:"”)])(\s[\s\S]*)?$/);
  if (!match || !match[2]) return [text, ''];
  return [match[1], match[2].trim()];
}

// Only punctuation followed by whitespace, so "1,000" and "2019.18" are left alone.
function addPauses(text) {
  return text
    .replace(/([.!?;:]["”)]?)(\s+)/g, `$1 [[slnc ${SENTENCE_PAUSE_MS}]]$2`)
    .replace(/,(\s+)/g, `, [[slnc ${COMMA_PAUSE_MS}]]$1`);
}

// Web addresses are said as "link"; trailing punctuation is kept so sentence pauses survive.
// Numbered citations such as [11], [3, 7] or [4-6]. A leading space is required so code like items[0] is kept.
function removeCitations(text) {
  return text.replace(/\s+(?:\[\d+(?:\s*[,\u2013-]\s*\d+)*\])+/g, '');
}

function replaceLinks(text) {
  return text.replace(/\b(?:https?:\/\/|www\.)\S+?(?=[.,;:!?)"”]*(?:\s|$))/g, 'link');
}

function notify(message) {
  app.displayNotification(message, { withTitle: 'PDF Read Aloud' });
}

// Read before every paragraph, so Faster/Slower apply without restarting.
// settings.json is hand-editable and the speed goes onto say's command line, so only a whole number in range is used.
function validWordsPerMinute(value) {
  return Number.isInteger(value) && value >= 100 && value <= 300 ? value : DEFAULT_WORDS_PER_MINUTE;
}

function currentWordsPerMinute() {
  return validWordsPerMinute(readJson(SETTINGS_FILE, {}).wordsPerMinute);
}

function speak(text) {
  writeText(SPEECH_FILE, addPauses(replaceLinks(removeCitations(text))));
  const voiceOption = VOICE ? `-v ${quote(VOICE)} ` : '';
  const wordsPerMinute = currentWordsPerMinute();
  const rateOption = wordsPerMinute ? `-r ${wordsPerMinute} ` : '';
  shell(`say ${voiceOption}${rateOption}-f ${quote(SPEECH_FILE)}`);
}

// Returns true if Preview was moved to the page.
function showPage(label, docName) {
  const front = frontApp();
  if (front !== 'Preview') { console.log(`page turn to ${label} skipped: front app is ${front}`); return false; }
  const title = previewTitle();
  if (!title || !title.startsWith(docName)) { console.log(`page turn to ${label} skipped: Preview title is ${title}`); return false; }
  systemEvents.processes['Preview'].menuBars[0].menuBarItems['Go'].menus[0].menuItems['Go to Page…'].click();
  delay(0.4);
  if (frontApp() !== 'Preview') { console.log(`page turn to ${label} skipped: focus left Preview`); return false; }
  systemEvents.keystroke(label);
  systemEvents.keyCode(36);
  console.log(`page turned to ${label}`);
  return true;
}

function run() {
  try {
    readAloud();
  } catch (error) {
    notify(`Couldn't read: ${error.message}`);
    throw error;
  }
}

function readAloud() {
  shell(`mkdir -p ${quote(SUPPORT_DIR)}`);
  if (!Application('Preview').running()) throw new Error('Open a PDF in Preview first.');
  const previewIndex = previewPageIndex();
  if (previewIndex === null) throw new Error('Open a PDF in Preview first.');
  // The page number comes from the front PDF window, so take the document that window shows.
  const title = previewTitle();
  const doc = Application('Preview').documents().find(d => title.startsWith(d.name() + ' '));
  if (!doc) throw new Error(`No open document matches the Preview window "${title}".`);
  const docName = doc.name();
  const docPath = doc.path();
  const pdf = $.PDFDocument.alloc.initWithURL($.NSURL.fileURLWithPath(docPath));
  const labelOf = i => pdf.pageAtIndex(i).label.js || String(i + 1);
  const bodySize = shell(`${quote(HELPER)} body ${quote(docPath)}`).trim();
  const repeatedEdges = findRepeatedEdges(pdf);
  const pageText = i => joinLines(stripEdges(pageLines(docPath, i, bodySize), repeatedEdges));

  // Resume only if Preview hasn't been moved to a different page since reading stopped.
  const saved = readBookmarks()[docPath];
  const resuming = saved && (previewIndex === saved.previewPage || previewIndex === saved.page);
  const startPage = resuming ? saved.page : previewIndex;
  let firstParagraph = resuming ? saved.paragraph : 0;
  let previewPage = previewIndex;
  if (resuming && previewIndex !== startPage && showPage(labelOf(startPage), docName)) previewPage = startPage;

  // Start with the end of the sentence that began on the previous page, so paragraph numbers stay stable.
  let carried = startPage > 0 ? splitAtLastSentenceEnd(pageText(startPage - 1).trim())[1] : '';
  for (let i = startPage; i < pdf.pageCount; i++) {
    const isLastPage = i === pdf.pageCount - 1;
    const body = pageText(i).trim();
    const combined = carried ? carried + (isParagraphBreak(carried, body) ? '\n' : ' ') + body : body;
    const [toSpeak, remainder] = isLastPage ? [combined, ''] : splitAtLastSentenceEnd(combined);
    carried = remainder;
    const paragraphs = toSpeak.split('\n').map(p => p.trim()).filter(p => p.length > 0)
      .map(p => /[.!?:;"”)]$/.test(p) ? p : p + '.');
    // A negative paragraph counts from the end of the page (-1 = last), used by "previous paragraph".
    const first = firstParagraph < 0 ? Math.max(0, paragraphs.length + firstParagraph) : firstParagraph;
    for (let k = first; k < paragraphs.length; k++) {
      // Catch Preview up if a page turn was skipped while another app was in front.
      if (previewPage !== i && frontApp() === 'Preview' && showPage(labelOf(i), docName)) previewPage = i;
      saveBookmark(docPath, { page: i, paragraph: k, previewPage, label: labelOf(i), name: docName, updated: Date.now() });
      speak(paragraphs[k]);
    }
    firstParagraph = 0;
    if (!isLastPage && showPage(labelOf(i + 1), docName)) previewPage = i + 1;
  }
  saveBookmark(docPath, null);
}
