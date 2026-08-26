/* eslint-env node */

/**
 * This file will override display API of Tap reporter to show test run duration
 */ 

let TapTimeReporter = require('testem/lib/reporters/tap_reporter');
let displayutils = require('testem/lib/utils/displayutils');
let strutils = require('testem/lib/utils/strutils');
const fs = require('fs');
const path = require('path');
const __root = path.resolve(__dirname, '../../');

function durationDisplay(result) {
  return strutils.indent(
    [
      '---',
      strutils.indent(`duration_ms: ${result.runDuration}`),
      '...'
    ].join('\n')
  );
}

TapTimeReporter.prototype.display = function(prefix, result) {
  if (!this.willDisplay(result)) {
    return;
  }

  // sending quietLogs as true, when passed. This is done intentionally to support duration.
  // To have both logs and duration, need to extend the API to contruct the message appropriately
  let displayString = displayutils.resultString(this.id++, prefix, result, result.passed, this.strictSpecCompliance, this.logProcessor);

  if (!result.error) {
    displayString += durationDisplay(result) + '\n';
  } else {
    this.failedTests = this.failedTests || [];
    if(result.name && typeof result.runDuration === 'number') {
      this.failedTests.push(result.name.trim());
    } else {
      this.failedTests.push("Error");
    }
  }
  this.out.write(displayString);
}

TapTimeReporter.prototype._finish = TapTimeReporter.prototype.finish;
TapTimeReporter.prototype.finish = function() {
  // In case of any unhandled tests, don't process them
  let unhandledTests = (this.failedTests || []).find(item => item === "Error" || item === "error")
  if (unhandledTests) {
    return this._finish();
  }

  let failedTests = (this.failedTests || []).map(item => {
          // Remove "Exam Partition X - " using regex
          return item.replace(/^Exam Partition \d+ - /, "");
        })
        .filter(Boolean)  // Remove null or empty values
        .join("\n");
  if (failedTests.length > 0) {
    fs.writeFileSync(path.resolve(__root, 'reRunFailedTests.txt'), failedTests);
  }
  return this._finish();
}

module.exports = TapTimeReporter;