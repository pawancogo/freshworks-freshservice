'use strict';
const path = require('path');
const DeepAssign = require('deepmerge');
// const NodeSass = require('node-sass');
const styleConfig = require('./style-config');
const Utils = require('../scripts/env-utils');
const stackEnvironment = process.env.STACK_ENV;

module.exports = function (environment) {
	let ENV = {
		marketplaceFreshParentUrl: 'https://static.freshcloud.io/fdk/2.0/assets/fresh_parent.js',
		freshReleasePlatform: {
			// Freshrelease platform addon requires this configuration for routing
			"routeName": "projects",
			"routePath": "project_management"
		},
		modulePrefix: 'freshservice',
		environment,
		rootURL: '/a/', // We have defined the rootURL in the script and stylesheet js inside the lib folder.
		locationType: 'auto',
		workspacePath: '/ws/',

		EmberENV: {
			FEATURES: {
				// Here you can enable experimental features on an ember canary build
				// e.g. EMBER_NATIVE_DECORATOR_SUPPORT: true
			},
			EXTEND_PROTOTYPES: false,
			LOG_STACKTRACE_ON_DEPRECATION: false
		},

		APP: {
			// Here you can pass flags/options to your application instance
			// when it is created
			rootElement: '#ember-body-content'
		},

		OPTIONS: {
			test: false,

			fingerprint: {
				enabled: true,
				extensions: ['js', 'css', 'png', 'jpg', 'gif', 'json', 'svg'],
				prepend: 'http://localhost.freshservice-dev.com:4200/fs/',
				exclude: ['assets/fs-chunk-**', 'assets/external-js/skype-web-sdk.js']
			},

			outputPaths: {
				app: {
					// module wise build path
					css: styleConfig.getBuildPath()
				}
			},

			sourcemaps: {
				enabled: false
			},

			minifyCSS: {
				enabled: true
			},

			// below two configurations are required for enabling dynamic auto import
			babel: {
				plugins: [require.resolve('ember-auto-import/babel-plugin')]
			},

			autoImport: {
				// fetch froala_editor.pkgd.min.js instead of default froala_editor.min.js
				alias: {
					'froala-editor': 'froala-editor/js/froala_editor.pkgd.min.js'
				},
				webpack: {
					output: {
						// customise the dynamically imported chunk file name
						chunkFilename: 'fs-chunk-[name]-[chunkhash].js'
					},
					module: {
						rules: [
							{
								test: /\.css$/i,
								include: [path.resolve('node_modules/@fullcalendar')],
								use: ['css-loader']
							}
						]
					}
				}
			},

			svgJar: {
				rootURL: '/a/',
				sourceDirs: [
					'public/assets/inline-svg'
				],

				optimizer: {
					plugins: [
						{ cleanupIDs: { minify: false } }
					]
				},
			},

			// // Add options here
			// sassOptions: {
			// 	implementation: NodeSass,
			// 	includePaths: ['node_modules/ember-power-calendar/app/styles']
			// },

			emberHighCharts: {
				includeHighCharts: false,
			},

			'ember-cli-babel': {
				includePolyfill: true
			},

			'ember-froala-editor': {
				/* plugins passed as true for the css import alone.
				js related to the plugins are combined with the parent froala file,
				which will be dynamically imported in the required modules alone */
				plugins: true,
				languages: true,
				dynamicImportFroala: true,
				themes: ['dark']
			},

			'ember-service-worker': {
				enabled: true,
				unregister: false,
				versionStrategy: 'every-build'
			},

			'ember-cli-terser': {
				exclude: ['assets/external-js/**/*.js']
			},

			'esw-cache-first': {
				api_name: 'FS-api-cache',
				apiPatterns: [
					'/api/_/bootstrap/agents_groups',
					'/api/_/ticket_form_fields',
					'/api/_/ws/\\d+/ticket_form_fields',
					'/api/_/problem_form_fields',
					'/api/_/ws/\\d+/problem_form_fields',
					'/api/_/change_form_fields',
					'/api/_/ws/\\d+/change_form_fields',
					'/api/_/release_form_fields',
					'/api/_/ws/\\d+/release_form_fields'
				]
			}
		},

		moment: {
			// Options:
			// 'all' - all years, all timezones
			// 'subset' - subset of the timezone data to cover 2010-2020 (or 2012-2022 as of 0.5.12). all timezones.
			// 'none' - no data, just timezone API
			// 'en' is included by default
			includeTimezone: 'all',
			includeLocales: ['ar', 'ca', 'cs', 'da', 'de', 'es-do', 'es', 'et', 'fi', 'fr', 'hu', 'id', 'it', 'ja', 'ko', 'nb', 'nl', 'pl', 'pt-br', 'pt', 'ru', 'sk', 'sl', 'sv', 'tr', 'vi', 'zh-cn', 'uk', 'he', 'th', 'cy', 'zh-tw', 'ro', 'lv', 'hr'],
			allowEmpty: true // default: false
		},

		'ember-cli-mirage': {
			enabled: false
		},

		'ember-froala-editor': {
			key: process.env.FROALA_EDITOR_KEY
		},

		// due to accessibility concerns the time is increased to 20sec
		// flashMessageDefaults: {
		// 	timeout: 20000
		// }
	};

	// overwriting the config based on environment
	// stackEnvironment - used to differentiate between staging and prod envs
	// environment - fetched from the build command
	// buildEnvironment - used to fetch the exact config file for all envs

	const buildEnvironment = stackEnvironment || environment || 'development';

	let _envConfig = require(`./${buildEnvironment}.js`)();

	// In local development, merge local config (contains API keys) with environment based config (dev/test/story)
	const localConfig = Utils.getLocalConfig(buildEnvironment);
	_envConfig = DeepAssign.all([_envConfig, localConfig]);

	// To differentiate between `EMBER_ENV` & `STACK_ENV`, injecting explicitly in the config
	// since both are not same in staging stacks
	ENV = DeepAssign.all([ENV, _envConfig, { buildEnvironment }]);

	Utils.postChecks(ENV, buildEnvironment);

	return ENV;
};
