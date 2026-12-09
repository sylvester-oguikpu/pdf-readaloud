// Tests the reader's text rules. Run: osascript -l JavaScript tests/text-rules.test.js
// The reader's source is evaluated together with these tests in one eval, so its functions are in scope;
// its run() is only defined, never called.
ObjC.import('Foundation');

function run(argv) {
  const testFile = $.NSString.stringWithString(argv[0] || '').js
    || $.NSFileManager.defaultManager.currentDirectoryPath.js + '/tests/text-rules.test.js';
  const repo = testFile.replace(/\/tests\/[^/]+$/, '');
  const readerSource = $.NSString.stringWithContentsOfFileEncodingError(
    `${repo}/reader/pdf-readaloud-reader.js`, $.NSUTF8StringEncoding, null).js;
  if (!readerSource) throw new Error(`reader source not found under ${repo}`);
  return eval(readerSource + '\n' + TESTS);
}

const TESTS = `
const results = [];
function check(name, actual, expected) {
  const pass = JSON.stringify(actual) === JSON.stringify(expected);
  results.push((pass ? 'ok   ' : 'FAIL ') + name + (pass ? '' : '\\n       expected ' + JSON.stringify(expected) + '\\n       got      ' + JSON.stringify(actual)));
  if (!pass) results.failed = true;
}
const T = text => ({ heading: false, text });
const H = text => ({ heading: true, text });

// isParagraphBreak
check('sentence end is a break', isParagraphBreak('It ended.', 'Next'), true);
check('wrapped line is not a break', isParagraphBreak('the committee reviewed the proposal in', 'detail and'), false);
check('short line before a capital is a break', isParagraphBreak('Data engineers', 'Security matters'), true);

// joinLines
check('wrapped lines join with a space', joinLines([T('The committee reviewed'), T('the proposal.')]), 'The committee reviewed the proposal.');
check('ASCII hyphen joins a split word', joinLines([T('infor-'), T('mation here.')]), 'information here.');
check('U+2010 hyphen joins a split word', joinLines([T('architec\\u2010'), T('ture matters.')]), 'architecture matters.');
check('soft hyphen joins a split word', joinLines([T('pipe\\u00AD'), T('line runs.')]), 'pipeline runs.');
check('hyphen not ending a word fragment is kept', joinLines([T('this is a long line that ends in a dash -'), T('and continues.')]), 'this is a long line that ends in a dash - and continues.');
check('heading becomes its own paragraph with a full stop', joinLines([H('Tight Versus Loose Coupling'), T('Body text.')]), 'Tight Versus Loose Coupling.\\nBody text.');
check('two-line heading joins into one', joinLines([H('Data Engineering'), H('Lifecycle'), T('Body.')]), 'Data Engineering Lifecycle.\\nBody.');
check('text before a heading ends its paragraph', joinLines([T('three worker nodes'), H('Next Section'), T('Body.')]), 'three worker nodes\\nNext Section.\\nBody.');

// splitAtLastSentenceEnd
check('splits off an unfinished sentence', splitAtLastSentenceEnd('Done here. And this carries'), ['Done here.', 'And this carries']);
check('nothing to carry when text ends a sentence', splitAtLastSentenceEnd('All done.'), ['All done.', '']);

// addPauses
check('pauses after comma and full stop', addPauses('Security matters, and it starts. Next'), 'Security matters, [[slnc 250]] and it starts. [[slnc 500]] Next');
check('numbers are left alone', addPauses('It cost 1,000 in 2019.18 terms'), 'It cost 1,000 in 2019.18 terms');

// removeCitations
check('single citation before a full stop', removeCitations('to become [11].'), 'to become.');
check('citation mid-sentence', removeCitations('as shown [3] in the study'), 'as shown in the study');
check('list of citations', removeCitations('several sources [3, 7, 12] agree'), 'several sources agree');
check('range of citations', removeCitations('see [4-6] and [8–9].'), 'see and.');
check('adjacent citations', removeCitations('widely used [1][2], so'), 'widely used, so');
check('citation after a comma keeps the comma', removeCitations('first [2], then'), 'first, then');
check('non-numeric brackets are kept', removeCitations('the [sic] word and [Figure 2]'), 'the [sic] word and [Figure 2]');
check('array index is kept', removeCitations('items[0] is first'), 'items[0] is first');

// replaceLinks
check('URL becomes link and keeps the full stop', replaceLinks('See https://oreil.ly/wJFVn. Then go.'), 'See link. Then go.');
check('www address in brackets', replaceLinks('(www.example.com)'), '(link)');
check('version numbers are not links', replaceLinks('Use 2.0 now.'), 'Use 2.0 now.');

// edgeKey and stripEdges
check('edgeKey ignores digits and case', edgeKey(' Chapter 4: Storage '), edgeKey('chapter 7: storage'));
const repeated = new Set([edgeKey('Fundamentals of Data Engineering')]);
check('strips page number and repeated header', stripEdges([T('112'), T('Fundamentals of Data Engineering'), T('Body.'), T('Page 3 of 40')], repeated), [T('Body.')]);
check('keeps body lines that only look like edges', stripEdges([T('Body 12.'), T('More.')], repeated), [T('Body 12.'), T('More.')]);

// readJson failure paths
const dir = $.NSTemporaryDirectory().js + 'pdf-readaloud-test-' + Date.now();
$.NSFileManager.defaultManager.createDirectoryAtPathWithIntermediateDirectoriesAttributesError(dir, true, $(), null);
writeText(dir + '/bad.json', '{ not json');
check('damaged JSON gives the fallback', readJson(dir + '/bad.json', { fallback: true }), { fallback: true });
check('missing file gives the fallback', readJson(dir + '/missing.json', {}), {});
writeText(dir + '/good.json', '{"wordsPerMinute": 170}');
check('valid JSON is read', readJson(dir + '/good.json', {}), { wordsPerMinute: 170 });
let writeError = '';
try { writeText('/nonexistent-dir/x.txt', 'x'); } catch (error) { writeError = error.message; }
check('failed write throws with the path', writeError, 'Could not write /nonexistent-dir/x.txt');

// validWordsPerMinute
check('valid speed is used', validWordsPerMinute(240), 240);
check('missing speed gives the default', validWordsPerMinute(undefined), DEFAULT_WORDS_PER_MINUTE);
check('text speed gives the default', validWordsPerMinute('fast'), DEFAULT_WORDS_PER_MINUTE);
check('shell text never reaches say', validWordsPerMinute('1; rm -rf ~'), DEFAULT_WORDS_PER_MINUTE);
check('fractional speed gives the default', validWordsPerMinute(190.5), DEFAULT_WORDS_PER_MINUTE);
check('out-of-range speed gives the default', validWordsPerMinute(5000), DEFAULT_WORDS_PER_MINUTE);
$.NSFileManager.defaultManager.removeItemAtPathError(dir, null);

if (results.failed) throw new Error('\\n' + results.join('\\n'));
results.join('\\n') + '\\n' + results.length + ' passed';
`;
