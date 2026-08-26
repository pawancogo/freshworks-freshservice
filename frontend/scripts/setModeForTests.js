/**
 * This script is used to set the mode for the tests.
 * This script will read freshservice.js from dist folder and add below script at the end
 *  window.envConfig = { ACC_MODE: process.env.ACC_MODE }
 * 
 * mode is passed as process.env.ACC_MODE
 * dist folder is passed as process.env.DIST_FOLDER
 */

// sample command: 
// node scripts/setModeForTests.js --DIST_FOLDER=dist --ACC_MODE=itsm
// node scripts/setModeForTests.js --DIST_FOLDER=dist --ACC_MODE=msp

const fs = require('fs');
const path = require('path');

const distFolder = process.argv.find(arg => arg.includes('--DIST_FOLDER=')).split('=')[1];
const accMode = process.argv.find(arg => arg.includes('--ACC_MODE=')).split('=')[1];
const freshservicePath = path.join(distFolder, 'assets', 'freshservice.js');
const freshserviceBackupPath = path.join(distFolder, 'assets', 'freshservice.js.bak');
// backup the file, if it is not already backed up
if (!fs.existsSync(freshserviceBackupPath)) {
    fs.copyFileSync(freshservicePath, freshserviceBackupPath);
}

//Always use the backup file to update the mode
const freshserviceContent = fs.readFileSync(freshserviceBackupPath, 'utf8');
const envConfig = { bootstrapAccMode: accMode };
const newContent = freshserviceContent + `window.envConfig = ${JSON.stringify(envConfig)};\n`;

fs.writeFileSync(freshservicePath, newContent);
