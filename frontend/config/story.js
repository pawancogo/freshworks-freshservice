// Adding a separate config for story as this will reduce impacts while expanding storybook
const styleConfig = require('./style-config');

module.exports = function () {
	let ENV = {
		locationType: 'none',

		APP: {
			// keep test console output quieter
			LOG_ACTIVE_GENERATION: false,
			LOG_VIEW_LOOKUPS     : false,

			autoboot: false,

			rootElement  : '#storybook-root',
			renderInEmber: true
		},

		OPTIONS: {
			test: true,
			hinting: false,

			outputPaths: {
				app: {
					css: styleConfig.devEnvSpecificStylesBuildPath
				}
			},

			fingerprint: {
				enabled   : false,
			},

			'ember-service-worker': {
				enabled: false
			},
		},
		'ember-cli-mirage': {
			enabled: true
		}
	}

	return ENV;
};
