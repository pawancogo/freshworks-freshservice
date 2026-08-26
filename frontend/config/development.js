/*
	1. To run in the 4200 port as separate ember application config should be.
				rootElement: 'body',
				renderInEmber: true,

	2. To run in 3000 port with combined with rails application and the config should be.
				rootElement: '#ember-body-content',
				renderInEmber: false,
*/

const styleConfig = require('./style-config');

module.exports = function() {
  let ENV = {
    marketplaceFreshParentUrl: 'https://static-dev.freshcloud.io/fdk/2.0/assets/fresh_parent-v1.14.8.js',
    reactAssetUrl: 'http://localhost.freshservice-dev.com:5173',
    // the default d42 saas tenant url
    vueAssetUrl: 'https://tenant1.mylocalcmdb.com/spa_assets',
    APP: {

      // LOG_RESOLVER: true,
      // LOG_ACTIVE_GENERATION: true,
      // LOG_TRANSITIONS: true,
      // LOG_TRANSITIONS_INTERNAL: true,
      // LOG_VIEW_LOOKUPS: true,

      rootElement: '#ember-body-content',
      renderInEmber: false,
      hostURL: 'http://localhost.freshservice-dev.com:4000',
                        //Providing URL is not mandatory, If URL is not mentioned for a module ex:oncall, host will be hostURL.
			microservices: {
				oncall: {
					url: 'http://localhost.freshservice-dev.com:8080',
					headers: {
						'Authorization': 'Bearer <insert token>',
						'withCredentials': true
					}
				},
        journey: {
          url: 'http://localhost.freshservice-dev.com:8080',
          headers: {
            'Authorization': 'Bearer <insert token>',
            'withCredentials': true
          }
        }
			},
    },

    OPTIONS: {
			outputPaths: {
				app: {
					css: styleConfig.devEnvSpecificStylesBuildPath
				}
			},
      fingerprint: {
        enabled: false
      },

      intl: {
        silent: true
      },

      tests: false,
      hinting: false,

			sourcemaps: {
				enabled: true
      },

      minifyCSS: {
        enabled: false
      },

     'ember-service-worker': {
        enabled: false,
        registrationStrategy: 'inline'
      },

			addons: {
				// Rename blacklist with exclude when we upgrade ember-cli to >= v4.5.0
        blacklist: [
					'ember-cli-rtlcss' // Remove this line when RTL stylesheets generation is required
        ]
      }
    },

    'ember-cli-mirage': {
      enabled: false,
      excludeFilesFromBuild: true
    },

		'ember-cli-babel':{
			includePolyfill : false
		}
  };

  return ENV;
};
