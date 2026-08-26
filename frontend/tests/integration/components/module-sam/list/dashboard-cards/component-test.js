import { module, test } from 'qunit';
import { render } from '@ember/test-helpers';

import hbs from 'htmlbars-inline-precompile';
import sinon from 'sinon';
import sams from 'freshservice/mirage/fixtures/sams';
import { A } from '@ember/array';

import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import samList from 'freshservice/tests/pages/components/module-sam/sam-list';
const SOFTWARE_DATA = sams.find((app) => app.id === 2);

const META = {
	"count": 1,
	"restricted": 0,
	"ignored": 1,
	"managed": 1,
	"discovered": 0,
	"disabled": 0,
	"discovered_with_publisher": 1,
	"inReview": 0,
	"current_spend": 0.0,
	"potential_savings": 0.0
};

const SPEND_CARDS = {
	"managed": 1,
	"discovered": 0,
	"inReview": 0,
	"current_spend": 99.0,
	"potential_savings": 340.0
}

const ROUTER_STUB  = {
	queryParams : {
		filter: ''
	}
};

const ACCOUNT_STUB = {
	features: ['saas_app_management', 'saas_app_management_trial']
};

module('Integration | Component | module-sam | list | dashboard-cards', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);

	hooks.beforeEach(async function() {
		let router = this.owner.lookup("router:main");

		router.currentRoute = ROUTER_STUB;
		router.setupRouter();
	});

	test('it renders the list view with cards', async function (assert) {
		// Act
		let spy = sinon.spy();
		let param = '[{"condition":"status_id","operator":"is_in","value":"discovered","view":"discovered"}]';
		this.setProperties({
			frameQueryParams:  (filter, view) => {
				let queryParams = {
					filter: filter,
					view: view
				};
				return queryParams;
			},
			callApplyFilter:  spy,
			model: A([SOFTWARE_DATA]),
			meta : META
		});

		await render(hbs `<ModuleSam::List::DashboardCards
		@frameQueryParams = {{this.frameQueryParams}}
		@dashboardCardFilter = {{this.callApplyFilter}}
		@isDiscoveredView = {{false}}
		@meta = {{this.meta}}
		/>`);

		await assert.ok(samList.isDashboardCardsVisible);
		await assert.ok(samList.isListViewVisible);

		await samList.gotoDiscoveredView();

		await assert.ok(spy.calledWithMatch(param));

	});

	test('it should not display spendcards when feature is disabled', async function (assert) {
		// Act
		let spy = sinon.spy();
		this.setProperties({
			frameQueryParams:  (filter) => {
				let queryParams = {
					filter: filter
				};
				return queryParams;
			},
			callApplyFilter:  spy,
			model: A([SOFTWARE_DATA]),
			meta : SPEND_CARDS
		});

		await render(hbs `<ModuleSam::List::DashboardCards
		@frameQueryParams = {{this.frameQueryParams}}
		@dashboardCardFilter = {{this.callApplyFilter}}
		@isDiscoveredView = {{false}}
		@meta = {{this.meta}}
		/>`);

		assert.notOk(samList.isCurrentSpendCardVisible, 'Current spend card should not be visible');
		assert.notOk(samList.isPotentialSavingsCardVisible, 'Potential savings card should not be visible');
	});

	test('it should display spendcards when feature is enabled', async function (assert) {
		// Act
		stubCurrentAccount(ACCOUNT_STUB);
		let spy = sinon.spy();
		this.setProperties({
			frameQueryParams:  (filter) => {
				let queryParams = {
					filter: filter
				};
				return queryParams;
			},
			callApplyFilter:  spy,
			model: A([SOFTWARE_DATA]),
			meta : SPEND_CARDS
		});

		await render(hbs `<ModuleSam::List::DashboardCards
		@frameQueryParams = {{this.frameQueryParams}}
		@dashboardCardFilter = {{this.callApplyFilter}}
		@isDiscoveredView = {{false}}
		@isShowSpendCards = {{true}}
		@meta = {{this.meta}}
		/>`);

		assert.ok(samList.isCurrentSpendCardVisible, 'Current spend card should be visible');
		assert.ok(samList.isPotentialSavingsCardVisible, 'Potential savings card should be visible');
	});

	test('it should display correct value for the Discovered Card', async function (assert) {
		// Act
		this.setProperties({
			model: A([SOFTWARE_DATA]),
			frameQueryParams:  () => {},
			callApplyFilter:() =>{},
			meta: META
		});

		await render(hbs `<ModuleSam::List::DashboardCards
		@frameQueryParams = {{this.frameQueryParams}}
		@dashboardCardFilter = {{this.callApplyFilter}}
		@isDiscoveredView = {{true}}
		@meta = {{this.meta}}
		/>`);
		await assert.equal(samList.discoveredCardText, this.meta.discovered)
	});


	test('it shows managed software when managed card is clicked', async function (assert) {
		// Act
		let spy = sinon.spy();
		let queryParams = '[{"condition":"status_id","operator":"is_in","value":"managed","view":"discovered"}]';
		this.setProperties({
			model: A([SOFTWARE_DATA]),
			frameQueryParams:  (filter, view) => {
				let queryParams = {
					filter: filter,
					view: view
				};
				return queryParams;
			},
			callApplyFilter: spy,
			meta: META

		});

		await render(hbs `<ModuleSam::List::DashboardCards
		@frameQueryParams = {{this.frameQueryParams}}
		@dashboardCardFilter = {{this.callApplyFilter}}
		@isDiscoveredView = {{true}}
		@meta = {{this.meta}}
		/>`);

		await samList.showManagedSoftware();
		await assert.ok(spy.calledWith(queryParams,"managed"));
	});



	test('it shows inReview software when move to review button is clicked', async function (assert) {
		// Act
		let spy = sinon.spy();
		let queryParams = '[{"condition":"status_id","operator":"is_in","value":"in_review","view":"discovered"}]';
		this.setProperties({
			model: A([SOFTWARE_DATA]),
			frameQueryParams:  (filter, view) => {
				let queryParams = {
					filter: filter,
					view: view
				};
				return queryParams;
			},
			callApplyFilter: spy,
			meta: META
		});

		await render(hbs `<ModuleSam::List::DashboardCards
		@frameQueryParams = {{this.frameQueryParams}}
		@dashboardCardFilter = {{this.callApplyFilter}}
		@isDiscoveredView = {{true}}
		@meta = {{this.meta}}
		/>`);

		await samList.moveToReview();

		await assert.ok(spy.calledWith(queryParams, "in_review"));
	});

});
