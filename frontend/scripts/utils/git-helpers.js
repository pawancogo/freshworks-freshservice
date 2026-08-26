/* eslint-disable */
const { spawn } = require('child_process');
const util = require('util');
const { Buffer } = require('buffer');
const exec = util.promisify(require('child_process').exec);

/**
 *
 * @param {string} fileType: ('NEW' | 'MODIFIED' | 'ALL'). Used for filtering new, modified, or all type of files in git diff command.
 * @param {boolean} isWorkFlowRunning - Used to identify the running environment.
 */
const getGitDiff = async ({ fileType, isWorkFlowRunning }) => {
  if (!isWorkFlowRunning) {
    const { stdout, stderr } = await exec('git fetch origin prestaging');
    console.log(stdout, stderr);
  }
  return new Promise((resolve, reject) => {
    const fileTypeMap = {
      'ALL': '',
      'NEW': '--diff-filter=A',
      'MODIFIED': '--diff-filter=M'
    };
    const diffArgs = ['--no-pager', 'diff', '--unified=0', 'origin/prestaging...HEAD'];
    fileTypeMap[fileType] && diffArgs.push(fileTypeMap[fileType]);
    const cmd = spawn('git', diffArgs);
    let bufferArray = [];
    cmd.stdout.on('data', (data) => {
      bufferArray.push(data)
    });

    cmd.stderr.on('data', (data) => {
      console.error(`Error: ${data}`);
    });

    cmd.on('close', (code) => {
      if (code === 0) {
        resolve(Buffer.concat(bufferArray).toString());
      } else {
        reject(`Git diff process exited with code ${code}`);
      }
    });
  })
}

/**
 * @param {string} lineType: ('NEW' | 'MODIFIED'). Used for filtering new or modified lines from diff string.
 * @param {string} - diff
    diff = `diff --git a/frontend/app/components/form-fields/test/component.js b/frontend/app/components/form-fields/test/component.js
    new file mode 100644
    index 00000000000..01fd021d3d3
    --- /dev/null
    +++ b/frontend/app/components/form-fields/test/component.js
    @@ -0,0 +1,24 @@
    +import Component from '@glimmer/component';
    +
    +export default class AccountModeComponent extends Component {
    +       a = 20;
    +}
    \ No newline at end of file
    diff --git a/frontend/app/components/form-fields/test/template.hbs b/frontend/app/components/form-fields/test/template.hbs
    new file mode 100644
    index 00000000000..91aa5df7a37
    --- /dev/null
    +++ b/frontend/app/components/form-fields/test/template.hbs
    @@ -0,0 +1 @@
    +<div>{{this.a}}</div>
    \ No newline at end of file
    diff --git a/frontend/app/app.js b/frontend/app/app.js
    index d8e2088b6b0..8066cf74864 100644
    --- a/frontend/app/app.js
    +++ b/frontend/app/app.js
    @@ -2 +1,0 @@ import Application from '@ember/application';
    -import Resolver from 'ember-resolver';
    @@ -9 +7,0 @@ export default class App extends Application {
    -  Resolver = Resolver;
    @@ -11,0 +10,2 @@ export default class App extends Application {
    +console.log(config);`

 * @Output for new lines
    {
      "frontend/app/components/form-fields/test/component.js": [1,2,3,4,5],
      "frontend/app/app.js": [10]
    }
 * @Output for modified lines
    {
      "frontend/app/app.js": [2,9]
    }
 */
function parseGitDiffLinesMapping({ lineType, diff }) {
  const lines = diff.split('\n');
  const response = {};

  for (let i = 0; i < lines.length; i++) {
    if (isNewFileDiffFound(lines, i)) {
      const filename = lines[i].split("/").slice(1).join("/");
      let j, lineNumbers = [], currentLineNo = null;
      for (j = i + 1; j <= lines.length; j++) {
        const line = lines[j];
        if (!line) {
          currentLineNo++;
          continue;
        }
        if (line.startsWith('diff --git')) {
          break;
        }
        if (line.startsWith("@@ ")) {
          const hunk = line.split(" ")[lineType === 'NEW' ? 2 : 1].split(",");
          currentLineNo = Math.abs(parseInt(hunk[0]));
          continue;
        }

        if (line.startsWith('\\ No newline at end of file') || line.startsWith(lineType === 'NEW' ? '-' : '+')) continue;

        if (line.startsWith(lineType === 'NEW' ? '+' : '-')) {
          lineNumbers.push(currentLineNo);
        }
        currentLineNo++;
      }
      if (lineNumbers.length) {
        response[filename] = lineNumbers;
      }
      i = j;
    }
  }
  return response;
}

function isNewFileDiffFound(lines, currentIndex) {
  return (
    /^\+\+\+\s+b\/frontend\/app.*\.js$/.test(lines[currentIndex]) && //starts with +++, contains frontend/app/, ends with .js
    !lines[currentIndex - 3].startsWith('deleted file mode') &&
    lines[currentIndex + 1].startsWith('@@ ')
  )
}

async function getPRFilenames({ fileTypes }) {
  const fileTypeMap = { 'ALL': '', 'NEW': '--diff-filter=A', 'MODIFIED': '--diff-filter=M' };
	let diffFilters = fileTypes.split(",").reduce((acc, cur) => acc + ` ${fileTypeMap[cur]}`, "");
	const command = `git diff origin/prestaging...HEAD --name-only ${diffFilters}`;
  const { stdout, stderr } = await exec(command);
  if (stderr) {
    throw stderr;
  }
  const fileNames = stdout.trim().split('\n');
  return fileNames;
}

module.exports = {
  getGitDiff,
  parseGitDiffLinesMapping,
  getPRFilenames,
}
