import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { render } from '@ember/test-helpers';
import hbs from 'htmlbars-inline-precompile';
import sinon from 'sinon';

import samDetails from 'freshservice/tests/pages/components/module-sam/sam-details';
import { setupHighCharts } from 'freshservice/tests/lib/test-helpers/setup-highcharts';


module('Integration | Component | module-sam | details | usage-overview', function(hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);
	setupHighCharts(hooks);

	test('it should render usage overview with the chart and legend details on standard input', async function(assert) {

		// Arrange
		let usageConfig =  {
			active: 0,
			no_usage: 1,
			low_usage: 1,
			no_usage_data: 0
		};

		this.set('usageConfig', usageConfig);

		// Act
		await render(hbs`<ModuleSam::Details::usageOverview
			@data = {{this.usageConfig}}
		/>`);

		// Assert
		assert.ok(samDetails.isChartVisible);
		assert.equal(samDetails.totalCount, usageConfig.no_usage + usageConfig.low_usage);
		assert.equal(samDetails.firstSectionLabel, `${this.intl.t('fs.applications.list.status_map.low_usage_users')}(${usageConfig.low_usage})`);
		assert.equal(samDetails.secondSectionLabel, `${this.intl.t('fs.applications.list.status_map.inactive_users')}(${usageConfig.no_usage})`);

	});

	test("it should redirect to user view when clicking on a chart pie", async function(assert) {
		const onNavigationSpy = sinon.spy();
		// Arrange
		let pieSlice;
		let usageConfig =  {
			active: 0,
			no_usage: 1,
			low_usage: 0,
			no_usage_data: 0
		};
		const payload = {
			page: 1, per_page: 20, view_name: 'no_usage',
			filter: '[{"condition":"usage_percentage","value":0,"operator":"is"}]'
		};

		this.setProperties({usageConfig: usageConfig, navigateToUserView: onNavigationSpy});

		// Act
		await render(hbs`<ModuleSam::Details::usageOverview
			@data = {{this.usageConfig}} @navigateToUserView = {{this.navigateToUserView}}
		/>`);
		pieSlice = this.element.querySelector(samDetails.pieSlice);
		pieSlice.point.series.eventOptions.click(pieSlice);
		assert.ok(onNavigationSpy.calledOnceWithExactly(payload), "Clicking a slice in pie chart should trigger user navigation event");
	});

	test('it should show coming soon wrapper if config data is not present (ie for desktop/mobile apps)', async function(assert) {

		// Arrange
		let usageConfig =  undefined;

		this.set('usageConfig', usageConfig);

		// Act
		await render(hbs`<ModuleSam::Details::usageOverview
			@data = {{this.usageConfig}}
		/>`);

		// Assert
		assert.notOk(samDetails.isChartVisible);
		assert.ok(samDetails.isComingSoonSectionVisible);

	});
});
