const styleConfig = require('./style-config');

module.exports = function () {
	let ENV = {
		bootstrapAccMode: 'itsm',
		// Testem prefers this...
		locationType: 'none',
		reactAssetUrl: 'http://localhost.freshservice-dev.com:5173',
		vueAssetUrl: 'https://tenant1.mylocalcmdb.com',
		APP: {
			// keep test console output quieter
			LOG_ACTIVE_GENERATION: false,
			LOG_VIEW_LOOKUPS     : false,

			autoboot: false,

			rootElement  : '#ember-testing',
			renderInEmber: true,

			hostURL: 'http://localhost.freshservice-dev.com:4000',
		},

		OPTIONS: {
			test: true, // TODO: Few configs has used 'test' few has used 'tests', Generalize the usages and remove one
			tests: true,
			hinting: false,

			'ember-cli-babel': {
				includePolyfill: false
			},
			autoprefixer: {
				sourcemap: false // Was never helpful
			},

			outputPaths: {
				app: {
					css: styleConfig.devEnvSpecificStylesBuildPath
				}
			},

			fingerprint: {
				enabled   : false,
				extensions: ['js'],
				prepend   : 'http://localhost.freshservice-dev.com:7357/',
			},

			addons: {
				// Rename blacklist with exclude when we upgrade ember-cli to >= v4.5.0
        blacklist: [
          'ember-cli-stylelint',
					'@storybook/ember-cli-storybook',
					'ember-cli-rtlcss'
        ]
      },

			stylelint: {
				generateTests   : false,
				testFailingFiles: false,
				testPassingFiles: false
			},

			'ember-service-worker': {
				enabled: false
			},

			autoImport: {
				webpack: {
					output: {
						chunkLoadTimeout: 300000
					}
				}
			}
		},

		'ember-cli-mirage': {
			enabled: true
		},

		preloadDynamicImportsForTests: false // This is experimental flag used to load all dynamic imports in CI before starting tests so that random failures related to dynamic imports will be fixed and also no need to add setup hooks in all test files where the tests dependents on dynamic imports

		// flashMessageDefaults: {
		// 	timeout: 1000
		// }
	}

	return ENV;
};
