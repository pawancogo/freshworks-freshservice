import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { setLocaleAndTimeZoneForMoment } from "freshservice/tests/lib/set-locale-timezone-moment";
import hbs from 'htmlbars-inline-precompile';

import samDetails from 'freshservice/tests/pages/components/module-sam/sam-details';

const REFDATE = '2020-03-18';
const REFDATEFORMATED = '18 Mar, 2020';
const MILISECINADAY = 86400000;

// Stub currentAccount service
const CURRENT_ACCOUNT_STUB = {
	currencySymbol: '$',
	dateFormat: '1', // US Date format
	timeFormat: '12h'
};

module('Integration | Component | module-sam | details | license-overview', function(hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);
	setLocaleAndTimeZoneForMoment(hooks);

	hooks.beforeEach(async function() {
		stubCurrentAccount(CURRENT_ACCOUNT_STUB);
	});

	test('it should render license overview with total contract value and next expiry/renewal date depending on contract state', async function(assert) {

		// Arrange
		let licenseConfig =  {
			total_contract_value: 1000.0,
			exp_or_renewal_type: 'expiry',
			exp_or_renewal_date: REFDATE
		};

		this.set('licenseConfig', licenseConfig);

		// Act
		await render(hbs`<ModuleSam::Details::licenseOverview
			@data = {{this.licenseConfig}}
		/>`);

		// Assertassert.ok(samDetails.chart.isChartVisible);
		assert.equal(samDetails.contractValueText, '$1000');
		assert.equal(samDetails.expLabelText, this.intl.t('fs.applications.detail.visuals.upcoming_expiry'));
		assert.equal(samDetails.expDateText, REFDATEFORMATED);

		// Arrange (modifications)
		this.set('licenseConfig.exp_or_renewal_type', 'renewal');

		// Assert
		assert.equal(samDetails.expLabelText, this.intl.t('fs.applications.detail.visuals.upcoming_renewal'));
	});

	test('it should display expiry note only if the expiry date is in 30 days from current date', async function(assert) {
		// Arrange
		let licenseConfig =  {
			total_contract_value: 1000.0,
			exp_or_renewal_type: 'expiry',
			exp_or_renewal_date: new Date(new Date().getTime() + MILISECINADAY * 15)// 15 days from current date
		};

		this.set('licenseConfig', licenseConfig);

		// Act
		await render(hbs`<ModuleSam::Details::licenseOverview
			@data = {{this.licenseConfig}}
		/>`);

		// Assert
		assert.equal(samDetails.expDateText.split('(')[1], this.intl.t('fs.pluralize.sam_licence_expiry_plural').slice(0, -2));

		// Arrange (modifications)
		this.set('licenseConfig.exp_or_renewal_date', new Date(new Date().getTime() + MILISECINADAY * 31)); // 31 days from current date

		// Assert
		assert.notOk(samDetails.expDateText.split('(')[1]);

	});

});
