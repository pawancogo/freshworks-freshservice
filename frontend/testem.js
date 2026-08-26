'use strict';

// Custom reporter to show long running tests in colors based on thresholds in terminal
const TimeReporter = require('./scripts/custom-testem-reporters/testem-time-reporter');

// Overriding tap reporter to include test duration in logs, which jenkins tap plugin can use to show test duration
require('./scripts/custom-testem-reporters/tapTimeReporterForJenkins');

const Reporter = process.env.BENCHMARK_TESTS ? new TimeReporter() : 'tap';

/* eslint-env node */
module.exports = {
	framework: 'qunit',
	test_page: 'tests/index.html?hidepassed&nolint&dockcontainer',
	reporter: Reporter,
	xunit_intermediate_output: true,
	disable_watching: true,
	tap_quiet_logs: true,
	parallel: 20,
	launch_in_ci: ['Chrome'],
	launch_in_dev: [], // Empty to avoid repeated browser windows during rebuilds
	browser_start_timeout: 500,
	browser_disconnect_timeout: 500,
	socket_heartbeat_timeout: 500,
	browser_args: {
		Chrome: {
			mode: 'ci',
			args: [
				'--headless',
				'--no-gpu',
				'--disable-web-security',
				'--disable-software-rasterizer',
				'--disable-gpu',
				'--remote-debugging-port=9222',
				'--no-sandbox',
				'--window-size=1440,900',
				'--proxy-server="direct://"',
				'--proxy-bypass-list=*',
				'--disable-dev-shm-usage'
			]
		}
	}
};
