// Reads the Newman JSON report and separates expected findings from real regressions.
const fs = require('fs');
const path = 'reports/newman-report.json';
if (!fs.existsSync(path)) {
  console.log('No report found at ' + path + '. Run npm test first.');
  process.exit(1);
}
const run = JSON.parse(fs.readFileSync(path, 'utf8')).run;
const stats = run.stats;
const failed = [];
for (const exec of run.executions) {
  for (const a of exec.assertions || []) {
    if (a.error) failed.push({ id: (a.assertion || '').split(' ')[0], name: a.assertion, message: a.error.message || '' });
  }
}
const known = failed.filter(f => /OBS-\d+/.test(f.message) || /OBS-\d+/.test(f.name));
const unknown = failed.filter(f => !known.includes(f));

console.log('');
console.log('Requests:   ' + stats.requests.total + '   assertions: ' + stats.assertions.total);
console.log('Passed:     ' + (stats.assertions.total - stats.assertions.failed));
console.log('Failed:     ' + stats.assertions.failed + '  (' + known.length + ' known findings, ' + unknown.length + ' unexpected)');
console.log('');

if (known.length) {
  console.log('Known findings (each one is written up in docs/defect-report.md):');
  for (const f of known) {
    const obs = (f.message.match(/OBS-\d+/) || f.name.match(/OBS-\d+/) || [''])[0];
    console.log('  ' + f.id + '  ' + obs + '  ' + f.name.replace(/^\S+\s/, ''));
  }
  console.log('');
}
if (unknown.length) {
  console.log('Unexpected failures - these need a look:');
  for (const f of unknown) console.log('  ' + f.id + '  ' + f.name + '\n      ' + f.message.split('\n')[0]);
  console.log('');
  process.exit(1);
}
console.log('Verdict: every failure is a documented observation, so the suite ran as designed.');
