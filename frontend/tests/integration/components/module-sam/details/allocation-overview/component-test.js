import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { render } from '@ember/test-helpers';
import hbs from 'htmlbars-inline-precompile';
import samDetails from 'freshservice/tests/pages/components/module-sam/sam-details';
import { setupHighCharts } from 'freshservice/tests/lib/test-helpers/setup-highcharts';

const SAAS = 'saas';
const MOBILE = 'mobile';

module('Integration | Component | module-sam | details | allocation-overview', function(hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);
	setupHighCharts(hooks);

	test('it should render allocation overview with the user details for a saas app', async function(assert) {

		// Arrange
		let allocationConfig =  {
			licenses_purchased: 10,
			user_count: 4
		};

		let model = {
			applicationType : SAAS
		}

		this.set('allocationConfig', allocationConfig);
		this.set('model', model);

		// Act
		await render(hbs`<ModuleSam::Details::allocationOverview
			@data 	= {{this.allocationConfig}}
			@model 	= {{model}}
		/>`);

		// Assert
		assert.ok(samDetails.isChartVisible);
		assert.equal(samDetails.totalCount, allocationConfig.licenses_purchased);
		assert.equal(samDetails.firstSectionLabel, `${this.intl.t('fs.applications.detail.visuals.users')}(${allocationConfig.user_count})`);
		assert.equal(samDetails.secondSectionLabel, `${this.intl.t('fs.applications.detail.license.avilable')}(${allocationConfig.licenses_purchased - allocationConfig.user_count})`);

	});

	test('it should render allocation overview with the installation details for a desktop/mobile app', async function(assert) {

		// Arrange
		let allocationConfig =  {
			licenses_purchased: 10,
			installation_count: 4
		};

		let model = {
			applicationType : MOBILE
		}

		this.set('allocationConfig', allocationConfig);
		this.set('model', model);

		// Act
		await render(hbs`<ModuleSam::Details::allocationOverview
			@data 	= {{this.allocationConfig}}
			@model 	= {{model}}
		/>`);

		// Assert
		assert.ok(samDetails.isChartVisible);
		assert.equal(samDetails.totalCount, allocationConfig.licenses_purchased);
		assert.equal(samDetails.firstSectionLabel, `${this.intl.t('fs.applications.detail.visuals.installs')}(${allocationConfig.installation_count})`);
		assert.equal(samDetails.secondSectionLabel, `${this.intl.t('fs.applications.detail.license.avilable')}(${allocationConfig.licenses_purchased - allocationConfig.installation_count})`);

	});
});
