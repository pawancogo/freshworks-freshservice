import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import sinon from "sinon";
import progressChart from 'freshservice/tests/pages/components/ui-components/progress-chart';

const DEFAULT_OPTIONS = {
	strokeWidth: 6,
	backgroundColor: '#EBEFF3',
	progressColour: '#039BE5',
	overflowColour: '#EF263C'
}

const CUSTOM_OPTIONS = {
	strokeWidth: 10,
	backgroundColor: 'grey',
	progressColour: 'blue',
	overflowColour: 'red'
}

const DATA = [{
	'title': 'Base Plan',
	'badgeContent': '1000_participants',
	'progress': 0,//zero data
	'total': 18,
	'totalText': 'out of 18'
}, {
	'title': 'Zoom Room Plans',
	'badgeContent': '500_participants',
	'progress': 8, //progress data
	'total': 10,
	'totalText': 'out of 10'
}, {
	'title': 'Webinar Plans',
	'badgeContent': '1000_participants',
	'progress': 20, //overflow data
	'total': 18,
	'totalText': 'out of 18'
}]

module('Integration | Component | ui-components | progress-chart', function (hooks) {
	setupRenderingTest(hooks);

	test('it should render the charts with default options when no option is passed', async function (assert) {
		// Arrange
    this.set('data', DATA);

		// Act
		await render(hbs `<UiComponents::ProgressChart
      @chartData = {{this.data}}
    />`);

    // Assert
    assert.equal(progressChart.progressBars(1).barWidth, DEFAULT_OPTIONS.strokeWidth);
    assert.equal(progressChart.progressBars(1).progressLineColour, DEFAULT_OPTIONS.progressColour);
    assert.equal(progressChart.progressBars(2).overflowLineColour, DEFAULT_OPTIONS.overflowColour);
    assert.equal(progressChart.progressBars(1).baseLineColour, DEFAULT_OPTIONS.backgroundColor);
	});

	test('it should render the charts with passed options when options are passed', async function (assert) {
		// Arrange
    this.set('data', DATA);
    this.set('options', CUSTOM_OPTIONS);

		// Act
		await render(hbs `<UiComponents::ProgressChart
      @chartData = {{this.data}}
      @options = {{this.options}}
    />`);

    // Assert
    assert.equal(progressChart.progressBars(1).barWidth, CUSTOM_OPTIONS.strokeWidth);
    assert.equal(progressChart.progressBars(1).progressLineColour, CUSTOM_OPTIONS.progressColour);
    assert.equal(progressChart.progressBars(2).overflowLineColour, CUSTOM_OPTIONS.overflowColour);
    assert.equal(progressChart.progressBars(1).baseLineColour, CUSTOM_OPTIONS.backgroundColor);
	});

	test('the data passed to the chart should be properly displayed with the bars', async function (assert) {
		// Arrange
    this.set('data', DATA);

		// Act
		await render(hbs `<UiComponents::ProgressChart
      @chartData =	{{this.data}}
    />`);

		// Assert - values
    assert.equal(progressChart.progressBars(1).totalText, DATA[1].totalText);
    assert.equal(progressChart.progressBars(1).progressCount, DATA[1].progress);
    assert.equal(progressChart.progressBars(1).barDescription, DATA[1].badgeContent);

    //Asset - line visibility
    assert.notOk(progressChart.progressBars(0).isProgressLineVisible);
    assert.notOk(progressChart.progressBars(1).isOverFlowLineVisible);
    assert.ok(progressChart.progressBars(1).isProgressLineVisible);
    assert.ok(progressChart.progressBars(2).isOverFlowLineVisible);
	});
	
	test('chart event should be emitted on click', async function(assert) {
		let chartEventSpy = sinon.spy();
		this.setProperties({
			data: DATA,
			chartEventSpy: chartEventSpy
		});
		// Act
		await render(hbs `<UiComponents::ProgressChart
			@chartData =	{{this.data}}
			@onChartClick = {{chartEventSpy}}
		/>`);
		await progressChart.clickFirstItem();
		assert.deepEqual(chartEventSpy.firstCall.args[0], DATA[0], 'Click event triggered and data payload should match');
	});
});
