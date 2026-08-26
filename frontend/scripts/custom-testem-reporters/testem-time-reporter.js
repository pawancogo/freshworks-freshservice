/* eslint-env node */
/* eslint-disable no-prototype-builtins */

const chalk = require('chalk');
let write;

/**
 * TimeReporter is a custom Testem reporter add-on helpful in diagnosing long running tests.
 *
 * Reporter shows long running tests in colors based on thresholds.
 *
 * It also shows failures and error messages.
 *   - Fast passing tests are just dots
 *   - Slow passing tests show time to run, and test name, in color based on thresholds
 *   - Legend at end out output shows to avoid confusion
 *   - Longest running test printed at the end
 *   - Total test time printed at the end
 *
 * Command: BENCHMARK_TESTS=true ember test -f="module_name"
 */
function TimeReporter(opts) {
	opts = opts || {};
	this.out = opts.out || process.stdout;
	this.runDuration = 0;
	this.previousDot = true;
	this.opts = opts;

	write = this.out.write.bind(this.out);
	this.failures = [];
	this.longestTest = { runDuration: 0 };
	this.longTests = [];
}

TimeReporter.prototype = {
	writeFailure: function (data) {
		write(chalk.red(`\nTest Failure - ${data.name.trim()}\n`));
		if (data.error) {
			if (data.error.message) {
				write(`\t ${chalk.red(data.error.message)} \n`);
			}
			if (
				data.error.hasOwnProperty('actual') &&
				data.error.hasOwnProperty('expected')
			) {
				write(`\t Actual  : ${chalk.yellow(data.error.actual)}\n`);
				write(`\t Expected: ${chalk.yellow(data.error.expected)}\n`);
			}
			if (data.error.stack) {
				write(`\t${chalk.red(data.error.stack)} \n`);
			}
		} else {
			write(`\t ${chalk.red(JSON.stringify(data))} \n`);
		}
		this.failures.push(data);
	},
	report: function (prefix, data) {
		data.runDuration = data.runDuration || 0; // so that math doesn't break for null/undefined
		this.runDuration += data.runDuration;
		let dot = false;
		if (data.skipped) {
			write(chalk.blue(`\nTest Skipped - ${data.name.trim()}`));
		}
		if (data.failed) {
			this.writeFailure(data);
		}
		if (data.passed) {
			if (data.runDuration > this.longestTest.runDuration) {
				this.longestTest = data;
			}
			if (this.opts.sort && !this.done && data.runDuration > 500) {
				this.longTests.push(data);
				if (!this.previousDot) {
					write('\n');
				}
				write('🐢 ');
				this.previousDot = true;
				return;
			}
			const result = `\n${data.runDuration}ms - ${data.name.trim()}`;
			if (data.runDuration > 2000) {
				write(chalk.red(result));
			} else if (data.runDuration > 1000) {
				write(chalk.magenta(result));
			} else if (data.runDuration > 500) {
				write(chalk.yellow(result));
			} else {
				dot = true;
				if (!this.previousDot) {
					write('\n');
				}
				write(this.opts.sort ? '🐇 ' : '.');
			}
		}
		this.previousDot = dot;
	},
	finish: function () {
		this.done = true;
		if (this.opts.sort && this.longTests.length) {
			const sorted = this.longTests.sort((a, b) =>
				a.runDuration < b.runDuration ? -1 : 1
			);
			sorted.forEach((data) => this.report(null, data));
		} else if (this.longestTest.name) {
			write(
				`\n Longest test - ${
					this.longestTest.runDuration
				}ms - ${this.longestTest.name.trim()}\n`
			);
		}
		write(`\n Tests completed in ${this.runDuration / 1000} seconds \n`);

		if (this.failures.length) {
			write('\n Failing tests: \n');
			this.failures.forEach(this.writeFailure.bind(this));
		}
		write(
			`\nLEGEND: ${chalk.blue('Skipped')} | ${chalk.red('Tests > 3 seconds')} | ${chalk.magenta('Tests > 2 second')} | ${chalk.yellow('Tests > 1 seconds')}\n`
		);
	},
};

module.exports = TimeReporter;
