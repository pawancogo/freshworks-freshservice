/**
 * This script is used to reset the mode for the tests.
 * This script will restore the freshservice.js file from freshservice.js.bak file.
 * 
 * dist folder is passed as process.env.DIST_FOLDER
 */

// sample command: 
// node scripts/restoreModeSetForTests.js --DIST_FOLDER=dist-test
// node scripts/restoreModeSetForTests.js --DIST_FOLDER=dist-test

const fs = require('fs');
const path = require('path');

const distFolder = process.argv.find(arg => arg.includes('--DIST_FOLDER=')).split('=')[1];
const freshservicePath = path.join(distFolder, 'assets', 'freshservice.js');
const freshserviceBackupPath = path.join(distFolder, 'assets', 'freshservice.js.bak');
if (fs.existsSync(freshserviceBackupPath)) {
    fs.copyFileSync(freshserviceBackupPath, freshservicePath);
    // delete the backup file
    fs.rmSync(freshserviceBackupPath);
} else {
    console.log('Mode is not changed yet.');
}
