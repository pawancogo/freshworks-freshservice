/* eslint-disable */
/**
 * This check is currently enabled for new files only. To extend it to modified lines, adjustments are required in the 'getGitDiff' functions arguments.
 * Just modify the fileType arg to 'ALL' in getGitDiff function
 */
(async () => {
	try {
		const errorMessages = {
			'NEW': {
				text_1: 'New files:',
				text_2: 'New files require a minimum of 85% coverage.',
			},
			'MODIFIED': {
				text_1: 'Modified files:',
				text_2: 'All new lines need to be test covered for the below files.',
			},
		}

		const finalCovJSON = require('../coverage/coverage-final.json');
		const finalCovSummary = require('../coverage/coverage-summary.json');
		const prestagingCovSummary = require('../ember_prestaging_tracer/coverage-summary.json');

		const { getGitDiff, parseGitDiffLinesMapping } = require('./utils/git-helpers');

		const isWorkFlowRunning = process.env.GITHUB_ACTIONS === 'true';

		const newFilesDiff = await getGitDiff({ fileType: 'NEW', isWorkFlowRunning });
		const allNewFileToLinesMapping = parseGitDiffLinesMapping({ lineType: 'NEW', diff: newFilesDiff });

		const modifiedFilesDiff = await getGitDiff({ fileType: 'MODIFIED', isWorkFlowRunning });
		const allModifiedFileToLinesMapping = parseGitDiffLinesMapping({ lineType: 'NEW', diff: modifiedFilesDiff });

		//return if no ember files found
		if (!Object.keys(allNewFileToLinesMapping).length && !Object.keys(allModifiedFileToLinesMapping).length) {
			console.log("No new or modified ember files found");
			return;
		}

		let allUnCoveredLinesMapping  = {};
		filterUncoveredLines(allNewFileToLinesMapping, 'NEW', allUnCoveredLinesMapping);
		filterUncoveredLines(allModifiedFileToLinesMapping, 'MODIFIED', allUnCoveredLinesMapping);

		if (Object.keys(allUnCoveredLinesMapping).length) {
			console.log(`Please address the coverage issue`);
			process.exit(1);
		} else {
			console.log('All new lines have been successfully covered.');
		}

		function filterUncoveredLines(linesMapping, fileType, allUnCoveredLinesMapping) {
			let unCoveredLinesMapping = {};

			for (let filename in linesMapping) {
				const lines = linesMapping[filename];
				filename = filename.replace('frontend/', '');
				const coverage = finalCovJSON[filename];
				if (!coverage) continue;

				const { total: linesCount, pct: linesCovPct } = finalCovSummary[filename].lines;
				const { pct: stagingLinesCovPct } = prestagingCovSummary[filename] ? prestagingCovSummary[filename].lines : { pct: 0 };

				if (linesCount === 0) continue;
				if (fileType === 'NEW' && linesCovPct >= 85) continue;
				if (fileType === 'MODIFIED' && stagingLinesCovPct < 30) continue;

				unCoveredLinesMapping[filename] = {
					lines_coverage: `${linesCovPct}%`,
					uncovered_lines: []
				};

				const { statementMap, s } = coverage;

				lines.forEach((line) => {
					for (let key in statementMap) {
						if (statementMap[key].start.line === line && s[key] === 0) {
							unCoveredLinesMapping[filename].uncovered_lines.push(line);
							break;
						}
					}
				});

				// For specific scenario's such as comment update or we modified the line which is already covered there will be empty array thats why we deleting it
				if (!unCoveredLinesMapping[filename].uncovered_lines.length)
					delete unCoveredLinesMapping[filename];
			}

			printUncoveredFiles(unCoveredLinesMapping, fileType);

			allUnCoveredLinesMapping = Object.assign(allUnCoveredLinesMapping, unCoveredLinesMapping);
		}

		function printUncoveredFiles(unCoveredLinesMapping, fileType) {
			if (Object.keys(unCoveredLinesMapping).length) {
				const totalUncoveredLines = Object.values(unCoveredLinesMapping).reduce((acc, cur) => acc + cur.uncovered_lines.length, 0);

				if(isWorkFlowRunning) {
					console.log(`${errorMessages[fileType].text_1} Number of lines uncovered: ${totalUncoveredLines}. ${errorMessages[fileType].text_2}`);
				}
				
				console.log(unCoveredLinesMapping, '\n');
			}
		}
	} catch (e) {
		console.error(e);
		process.exit(1);
	}
})();
