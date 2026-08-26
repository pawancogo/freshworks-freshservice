import config from 'freshservice/config/environment';

/**
 * Setup highcharts for your unit and integration tests.
 *
 * @param {Object} hooks
 */
 const setupHighCharts = function(hooks) {
	const addBeforeEachHook = hooks && !config.preloadDynamicImportsForTests;

	if (addBeforeEachHook) {
		hooks.beforeEach(async () => {
			let module = await import('highcharts');
			window.Highcharts = module.default;
		});

		hooks.afterEach(function() {
			window.Highcharts = null;
		});
	}
};

export { setupHighCharts };
