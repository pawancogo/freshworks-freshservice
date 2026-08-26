/* eslint-disable no-process-exit */
/* eslint-disable no-console */

const STAGED_SVG_FILES = process.argv.slice(2);
const STAGED_EMBER_SVG_FILES = STAGED_SVG_FILES.filter( path => path.includes('frontend/')); //remove this when FS is fully converted to Ember app

if (!STAGED_EMBER_SVG_FILES.length) {
  process.exit(0);
}

const inlineSVGSourceDirs = [
  'public/assets/inline-svg'
];

const FS = require('fs');
const SVGO = require('svgo');
const CONFIG = require('../config/svgo-config');
const { execSync } = require('child_process');

const svgo = new SVGO({
  plugins: CONFIG
});

let bytesToKB = (bytes) => (bytes / 1024).toFixed(3);

let diffInPerc = (a, b) => (100 - (a / b) * 100).toFixed(2);

console.log(`\x1b[33mWarning: Your SVG file(s) may have been optimised before committing! Visually validate in UI if everything still looks great before pushing.\nTo revert the last commit, run 'git reset HEAD~1'\x1b[0m\n`);
STAGED_EMBER_SVG_FILES.forEach((filepath) => {
  filepath = filepath.replace('frontend/','');
  FS.readFile(filepath, 'utf8', (err, data) => {
    if (err) {
      throw err;
    }

    let sizeThen = bytesToKB(FS.statSync(filepath).size);
    let isInlineSVG = inlineSVGSourceDirs.some((el) => filepath.includes(el));

    if (sizeThen > 2 && isInlineSVG) { // SVGs greater than 2 kb shouldn't be inline
      console.error(`\x1b[31mError: ${filepath} is too big for inline SVG. They should be 2 KiB or less.\nConsider uploading this to /assets/image/ dir. and using as an SVG image.\x1b[0m`);
      process.exit(1);
    }

    svgo.optimize(data, { path: filepath }).then((result) => {
      let relativePath = result.path.slice(result.path.lastIndexOf('/'));
      FS.writeFileSync(result.path, result.data);

      let sizeNow = bytesToKB(FS.statSync(filepath).size);
      console.log(`Optimised ${relativePath} successfully! 🎉\n`,
        `${sizeThen} KiB - \x1b[32m${diffInPerc(sizeNow, sizeThen)}%\x1b[0m = ${sizeNow} KiB\n`);
      execSync('git add '+filepath); //staging the optimised files
    });
  });
});
