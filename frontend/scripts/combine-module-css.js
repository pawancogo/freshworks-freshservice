/* eslint-disable node/no-extraneous-require */

const Funnel = require('broccoli-funnel');
const { BroccoliMergeFiles } = require('broccoli-merge-files');
const MergeTrees = require('broccoli-merge-trees');

module.exports = function(appTree, wrapperId) {
		/**
		 * Merge all the css files into a single file and by replacing
		 * #ember-body-content with the wrapperId
		 */
		function mergeStyleFiles(inputNode, outputFileName) {
			return new BroccoliMergeFiles([inputNode], {
				merge: entries => {
					return entries.reduce((combinedCss, currentCss) => combinedCss + currentCss[1].replace(/#ember-body-content/g, wrapperId), '')
				},
				outputFileName
			});
		}

    // Filter required files - module files
    let moduleCSS = new Funnel(appTree, {
        include: ['assets/modules/styles/*.css'],
        exclude: ['assets/modules/styles/*.map', 'assets/modules/styles/*.rtl*.css']
    });

    // Filter required files - ui component and common files
    let commonCSS = new Funnel(appTree, {
			include: ['assets/freshservice*.css', 'assets/ember-standalone-specific*.css'],
      exclude: [
				'assets/freshservice*.map', 'assets/freshservice*.rtl*.css',
				'assets/ember-standalone-specific*.map', 'assets/ember-standalone-specific*.rtl*.css'
			]
    });

    // Combine all module styles into a single file
		let combinedCSSTree = mergeStyleFiles(moduleCSS, 'fs-modules-test.css');

    // Generate a separate file for test by replacing the root selector
		let commonCSSTree = mergeStyleFiles(commonCSS, 'freshservice-test.css');

    // Write in desired path - here funnel is used to change the path of file
    combinedCSSTree = new Funnel(combinedCSSTree, {
        files: ['fs-modules-test.css'],
        destDir: 'assets'
    });

    commonCSSTree = new Funnel(commonCSSTree, {
        files: ['freshservice-test.css'],
        destDir: 'assets'
    });

    return MergeTrees([commonCSSTree, combinedCSSTree])
}
