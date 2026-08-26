/* eslint-disable */
const fs = require('fs');
const nodePath = require('path');
const fg = require('fast-glob');
const { parse } = require('node-html-parser');
const libCoverage = require('istanbul-lib-coverage');
const libReport = require('istanbul-lib-report');
const reports = require('istanbul-reports');

const finalJson = require('../../coverage/coverage-final.json');
const coverageSummaryJson = require('../../coverage/coverage-summary.json');
const themePathMap = require('./theme-to-file-map.json');

const CUSTOM_COVERAGE_FILE_PREFIX = 'fs-custom-coverage';

(() => {
	const themeBasedCoverageJson = {}, themeCoverageSummary = {};

	filterAndAddThemeCoverage(themeBasedCoverageJson);
	filterAndAddUnMappedCoverage(themeBasedCoverageJson);

	// Manually nesting as Summarizer value through istanbul.yml is not working.
	fs.rmSync('./coverage', { recursive: true, force: true });
	fs.mkdirSync('coverage');
	fs.writeFileSync('./coverage/coverage-final.json', JSON.stringify(finalJson));
	fs.writeFileSync('./coverage/coverage-summary.json', JSON.stringify(coverageSummaryJson));
	generateHtmlNestedCoverage({ coverage: finalJson, dir: './coverage', summarizer: 'nested' });

	//generate nested coverage for each theme
	for (let themeName in themeBasedCoverageJson) {
		const { summary } = generateHtmlNestedCoverage({ coverage: themeBasedCoverageJson[themeName], dir: './coverage/custom', summarizer: 'flat' });
		themeCoverageSummary[themeName] = summary;

		fs.renameSync(`./coverage/custom/index.html`, `./coverage/${CUSTOM_COVERAGE_FILE_PREFIX}-${themeName}.html`);
		addHeaderToIndividualThemeCoverage(themeName);
	}

	createThemeSummaryFile(themeCoverageSummary);
	fs.copyFileSync(`./lib/custom-coverage/wrapper-index.html`, `./coverage/${CUSTOM_COVERAGE_FILE_PREFIX}-index.html`);
	fs.rmSync(`./coverage/custom`, { recursive: true, force: true }); //delete coverage/custom folder

	console.log('Theme-level coverage report generated.');
})();

function generateHtmlNestedCoverage({ coverage, dir, summarizer }) {
	let map = libCoverage.createCoverageMap();
	const jsonCoverageMap = libCoverage.createCoverageMap(coverage);
	map.merge(jsonCoverageMap);

	let summary = libCoverage.createCoverageSummary();
	map.files().forEach(function (f) {
		let fc = map.fileCoverageFor(f),
			s = fc.toSummary();
		summary.merge(s);
	});

	const context = libReport.createContext({
		dir,
		defaultSummarizer: summarizer,
		coverageMap: map,
	});
	const report = reports.create('html');
	report.execute(context);

	return { summary: summary.data };
}

//filter each theme files coverage from finalJson and add to themeBasedCoverageJson
function filterAndAddThemeCoverage(themeBasedCoverageJson) {
	for (const theme in themePathMap) {
		let pathsForCurrentTheme = [], coverageForCurTheme = {};
		const globArray = [];
		themePathMap[theme].forEach((path) => {
			if (fs.existsSync(path)) {
				const stats = fs.lstatSync(path);
				if (stats.isFile()) {
					pathsForCurrentTheme.push(path);
				} else if (stats.isDirectory()) {
					globArray.push(nodePath.join(path, "**", "*.js"));
				}
			}
		});
		const files = fg.sync(globArray);
		pathsForCurrentTheme.push(...files, "app/app.js"); //Add app.js file to each theme to avoid link breakage
		pathsForCurrentTheme.forEach((path) => {
			if (finalJson[path])
				coverageForCurTheme[path] = finalJson[path];
		});
		themeBasedCoverageJson[theme] = coverageForCurTheme;
	}
}

//filter unmapped files coverage from finalJson and add to themeBasedCoverageJson
function filterAndAddUnMappedCoverage(themeBasedCoverageJson) {
	const unMappedFilesCoverage = Object.keys(finalJson).reduce((acc, cur) => {
		let isPathMapped = false;
		for (let theme in themeBasedCoverageJson) {
			if (themeBasedCoverageJson[theme][cur]) {
				isPathMapped = true;
				break;
			}
		}
		if (!isPathMapped)
			acc[cur] = finalJson[cur];
		return acc;
	}, {});
	if(!Object.keys(unMappedFilesCoverage).length) return;
	unMappedFilesCoverage["app/app.js"] = finalJson["app/app.js"]; //Add app.js file to each theme to avoid link breakage
	themeBasedCoverageJson['Unmapped'] = unMappedFilesCoverage;
}

//Theme coverage summary file `fs-custom-coverage-summary-table.html` will be generated within coverage folder
function createThemeSummaryFile(themeCoverageSummary) {
	const html = fs.readFileSync('./lib/custom-coverage/theme-summary-template.html', "utf8");
	const root = parse(html);
	const table = root.querySelector('.coverage-summary');

	function getClassName(pct) {
		return pct > 80 ? 'high' : pct > 50 ? 'medium' : 'low';
	}

	for (let themeName in themeCoverageSummary) {
		const summary = themeCoverageSummary[themeName];
		let template = `
			<tr>
				<td class="${getClassName(summary.statements.pct)}"><a href="./${CUSTOM_COVERAGE_FILE_PREFIX}-${themeName}.html">${themeName}</a></td>
				<td class="pic ${getClassName(summary.statements.pct)}">
					<div class="chart">
						<div class="cover-fill" style="width: ${Math.floor(summary.statements.pct)}%"></div><div class="cover-empty" style="width: ${100 - Math.floor(summary.statements.pct)}%"></div>
					</div>
				</td>
				<td class="${getClassName(summary.statements.pct)}">${summary.statements.pct}%</td>
				<td class="abs ${getClassName(summary.statements.pct)}">${summary.statements.covered}/${summary.statements.total}</td>
				<td class="${getClassName(summary.branches.pct)}">${summary.branches.pct}%</td>
				<td class="abs ${getClassName(summary.statements.pct)}">${summary.branches.covered}/${summary.branches.total}</td>
				<td class="${getClassName(summary.functions.pct)}">${summary.functions.pct}%</td>
				<td class="abs ${getClassName(summary.statements.pct)}">${summary.functions.covered}/${summary.functions.total}</td>
				<td class="${getClassName(summary.lines.pct)}">${summary.lines.pct}%</td>
				<td class="abs ${getClassName(summary.statements.pct)}">${summary.lines.covered}/${summary.lines.total}</td>
			</tr>
		`;
		table.appendChild(parse(template));
	}
	fs.writeFileSync(`./coverage/${CUSTOM_COVERAGE_FILE_PREFIX}-summary-table.html`, root.toString());
}

//Append theme name to header in individual theme coverage file such as fs-custom-coverage-ITAM.html
function addHeaderToIndividualThemeCoverage(themeName) {
	const themeFilePath = `./coverage/${CUSTOM_COVERAGE_FILE_PREFIX}-${themeName}.html`;
	const html = fs.readFileSync(themeFilePath, "utf8");
	const root = parse(html);
	root.querySelector('h1').innerHTML = `All files - ${themeName}`;
	fs.writeFileSync(themeFilePath, root.toString());
}
