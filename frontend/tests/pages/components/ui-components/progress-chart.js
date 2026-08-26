import {
	create,
	text,
	attribute,
	clickable,
	collection,
	isVisible
} from 'ember-cli-page-object';

let progressChart = '[data-test-id=progress-charts]';
let progressBarWrapper = '[data-test-id=graph-item-wrapper]';
let progressBar = '[data-test-id=progress-bar]';
let progressLine = '[data-test-id=progress-line]';
let overflowLine = '[data-test-id=overflow-line]';
let baseLine = '[data-test-id=base-line]';
let barTitle = '[data-test-id=bar-title]';
let barDescription = '[data-test-id=bar-description]';
let progressCount = '[data-test-id=progress-count]';
let totalText = '[data-test-id=total-text]';
let clickFirstItem = '[data-test-id="graph-item-wrapper"]:first-child';

export default create({

    // visible
	isChartVisible: isVisible(progressChart),

	//collection
	progressBars: collection({
		itemScope: progressBarWrapper,

		item: {
			totalText: text(totalText),
			progressCount: text(progressCount),
			barDescription: text(barDescription),
			barTitle: text(barTitle),
			progressLineColour: attribute('stroke', progressLine),
			baseLineColour: attribute('stroke', baseLine),
			overflowLineColour: attribute('stroke', overflowLine),
			barWidth: attribute('stroke-width', progressBar),
			isProgressLineVisible: isVisible(progressLine),
			isOverFlowLineVisible: isVisible(overflowLine)
		},
		
	}),

	// events
	clickFirstItem : clickable(clickFirstItem)

});
