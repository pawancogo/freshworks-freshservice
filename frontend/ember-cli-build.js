/* eslint-disable node/no-extraneous-require */
'use strict';

const EmberApp = require('ember-cli/lib/broccoli/ember-app');
const Funnel = require('broccoli-funnel');
const NodeSass = require('node-sass');
const MergeTrees = require('broccoli-merge-trees');
const Brotli = require('broccoli-brotli');

const COMPRESS_ON_BUILD_FILE_PATTERN = '**/freshservice*.js';
const FILES_TO_BE_EXCLUDED_FROM_BUILD = ['assets/external-js/skype-web-sdk.js'];

let Utils = require('./scripts/buildfile-utils');
let combineModuleCss = require('./scripts/combine-module-css');
let ENV = require('./config/environment')(process.env.EMBER_ENV);

module.exports = function(defaults) {
    let { OPTIONS } = ENV;

    // Added sassOptions here, because of we cannot able to run the ember build due the error.
		// IF this snippet is in the environment.js again the issue will happenes. So moved here.
    OPTIONS.sassOptions = {
        implementation: NodeSass,
        includePaths: ['node_modules/ember-power-calendar/app/styles', 'node_modules/gridstack/dist/']
    };

    let env = EmberApp.env();
    let appTree = null;
    let mergedTree = null;

    let compilationAssets = [];
    let trees = {};

    if (env === 'production' || !ENV.APP.renderInEmber) {
        trees.app = new Funnel('app', {
            exclude: [
                'components/app-components/search-textbox/**',
                'components/app-layout/app-container/**',
                'components/app-layout/app-footer/**',
                'components/app-layout/app-header/**',
                'components/app-layout/app-navigation/**',
								// Any further component exclusion added here should also be added in .istanbul.yml excludes section to avoid coverage issues
                'styles/app-components/**',
                'styles/app-layout/app-header/**',
                'styles/app-navigation/**',
                'styles/app-layout-dev/**',
                // Excluding just the js files for storybook as mdx files are excluded by default by ember
                '**/**.stories.js'
            ]
        });

        OPTIONS.trees = trees;
    }

    let app = new EmberApp(defaults, OPTIONS);

    // Use `app.import` to add additional libraries to the generated
		// output files.
		//
		// If you need to use different assets in different
		// environments, specify an object as the first parameter. That
		// object's keys should be the environment name and the values
		// should be the asset to use in that environment.
		//
		// If the library that you are including contains AMD or ES6
		// modules that you would like to import into your application
		// please specify an object with the list of modules as keys
		// along with the exports of each module as its value.
    Utils.walkDir('vendor', function(filePath) {
        if (filePath.includes('javascripts') || filePath.includes('stylesheets')) {
            app.import(filePath);
        }
    });

    appTree = app.toTree(compilationAssets);

    // For test env we combine all module css to a single file to avoid multiple css calls
    if (['test', 'story'].includes(env)) {
        mergedTree = MergeTrees([combineModuleCss(appTree, ENV.APP.rootElement), appTree]);
    } else {
        mergedTree = appTree;
    }

		// Test runner doesn't support gzipped files
    if (['test', 'story', 'development'].includes(env)) {
        let excludedFiles = [...FILES_TO_BE_EXCLUDED_FROM_BUILD];
        if (env === 'test') {
            excludedFiles.push(
                'assets/modules/**/*.css',
                'assets/ember-standalone-specific*.css',
                'assets/freshservice.*css',
                'assets/inline-svg/**/*.svg'
            );
        }
        return new Funnel(mergedTree, { exclude: excludedFiles });
    }

		// file: freshservice.js with br compression
    let brotliTree = new Brotli(new Funnel(mergedTree, {
        include: [COMPRESS_ON_BUILD_FILE_PATTERN]
    }), {
        extensions: ['js'],
        appendSuffix: false
    });

    return MergeTrees([new Funnel(mergedTree, {
        exclude: [COMPRESS_ON_BUILD_FILE_PATTERN].concat(FILES_TO_BE_EXCLUDED_FROM_BUILD)
    }), brotliTree]);
};
