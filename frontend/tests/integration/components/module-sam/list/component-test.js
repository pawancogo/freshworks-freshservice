import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import EmberObject from '@ember/object';
import { A } from '@ember/array';

import hbs from 'htmlbars-inline-precompile';
import sams from 'freshservice/mirage/fixtures/sams';
import sinon from 'sinon';

import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';

import samList from 'freshservice/tests/pages/components/module-sam/sam-list';
import form from 'freshservice/tests/pages/components/module-sam/form';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import workspaceListData from "freshservice/mirage/fixtures/workspaces/list";
import { set } from '@ember/object';
import moduleSamData from 'freshservice/mirage/constants/module-sam';
import EmptyState from 'freshservice/tests/pages/components/ui-components/common-module/empty-states';

import insightCardsContainer
	from 'freshservice/tests/pages/components/module-sam/new-insights-cards-container';
import formFields from 'freshservice/tests/pages/components/utils/form-fields';
import { DEFAULT_CARD_FILTER } from 'freshservice/constants/sam/list-filter';
import * as commonUtils from 'freshservice/utils/common';

// this data will be used to create software record
const SOFTWARE_DATA = sams.find((app) => app.id === 3);

const META = {
	count: 1,
	source_list: []
};

const ROUTER_STUB = {
	queryParams: {
		filter: ''
	}
};

const CATEGORY_NAME = 'accounts';

module('Integration | Component | module-sam | list', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function () {
		let curUser = {
			privileges: ['manage_ci', 'view_ci', 'export_ci']
		};
		stubCurrentUser(curUser);
		stubCurrentAccount({
			features: ['contract'],
			isMultiWorkspaceMode: false,
			subscription: {
				non_asset_plan: false
			}
		});

		let loadModelData = {
			lastPerformed: {}
		};
		let router = this.owner.lookup("router:main");

		this.set('loadModelData', loadModelData);

		router.currentRoute = ROUTER_STUB;
		router.setupRouter();
		this.store = this.owner.lookup('service:store');
		this.store.pushPayload(workspaceListData);
	});

	hooks.afterEach(function () {
		this.owner.destroy('service:store');
	});

	/* Access control and empty state checks - start */

	test('it should show access denied error if the user does not have view ci permission', async function (assert) {
		// Arrange - default state, no view_ci permission
		stubCurrentUser();

		this.set('model', {});

		// Act
		await render(hbs`<ModuleSam::List
			@model = {{model}}
			@loadModelData = {{loadModelData}}
    	/>`);

		// Assert
		assert.ok(samList.isAccessDeniedVisible);

	});

	test('it should show empty state when no software is present', async function (assert) {
		// Arrange
		this.set('model', undefined);
		this.set('loadModelData.lastPerformed.isFinished', true);

		// Act
		await render(hbs`<ModuleSam::List
			@model= {{model}}
			@loadModelData = {{loadModelData}}
		/>`);
		// Assert
		assert.ok(samList.isTableEmpty);

	});

	test('it should not show add software and select all button if the user does not have manage ci permission', async function (assert) {
		// Arrange - only view_ci, no manage_ci
		let curUser = {
			privileges: ['view_ci']
		};

		stubCurrentUser(curUser);

		this.set('model', A([SOFTWARE_DATA]));
		// Act
		await render(hbs`<ModuleSam::List
			@model= {{model}}
			@loadModelData = {{loadModelData}}
		/>`);

		// Assert
		assert.notOk(form.addSamExists);
		assert.notOk(samList.isSelectAllVisible);

	});
	test('it should display contract column only if user has view_contracts permission', async function (assert) {
		stubCurrentUser({
			privileges: ["view_ci", "view_contracts"]
		})

		this.set('model', A([SOFTWARE_DATA]));
		this.set('model.meta', META);

		// Act
		await render(hbs`<ModuleSam::List
			@model= {{model}}
			@loadModelData = {{loadModelData}}
		/>`);

		assert.ok(samList.tableRows.objectAt(0).isContractVisible, "Contract is visible");
	});

	/* Access control and empty state checks - end */

	/* bulk actions test - start */

	test('clearing selected category should display the placeholder', async function (assert) {
		// Arrange
		this.server.loadFixtures('applicationCategories');

		this.set('model', A([EmberObject.create(SOFTWARE_DATA)]));

		// Act
		await render(hbs`<ModuleSam::List
			@model= {{model}}
			@loadModelData = {{loadModelData}}
		/>`);

		await samList.selectRows()
			.triggerCategoryModel();

		await samList.formUtils.autocompleteSelectMultiple('assign-category-dd', CATEGORY_NAME, 1);
		await samList.clearCategorySelection();

		assert.equal(samList.categoryPlaceholderText, this.intl.t('fs.applications.list.software_update_placeholder'));
	});
	/* bulk actions test - end */

	/* pagination and sorting - starts */

	test('list table should trigger pageTransition with proper arguments on pagination', async function (assert) {
		// Arrange
		let spy = sinon.spy();

		let meta = {
			count: 100
		};

		// page should be 1 and 3 in prePageParams and nxtPageParams as current page is passed as 2
		let prePageParams = {
			queryParams: {
				page: 1
			}
		};

		let nxtPageParams = {
			queryParams: {
				page: 3
			}
		};

		this.set('model', A([EmberObject.create(SOFTWARE_DATA)]));
		this.set('model.meta', meta);
		this.set('pageTransition', spy);

		// Act
		await render(hbs`<ModuleSam::List
			@model= {{model}}
			@loadModelData = {{loadModelData}}
			@page = {{2}}
			@perPage = {{30}}
			@pageTransition={{pageTransition}}
    	/>`);

		await samList.navigateToNext()
			.navigateToPrev();

		// Assert
		assert.ok(spy.calledTwice);
		assert.ok(spy.calledWithMatch(prePageParams));
		assert.ok(spy.calledWithMatch(nxtPageParams));

	});

	test('list table should trigger sortTransition with proper arguments on sorting', async function (assert) {
		// Arrange
		let spy = sinon.spy();

		let meta = {
			count: 100
		};

		let ascParams = {
			queryParams: {
				sort: 'asc',
				sort_by: 'name'
			}
		};

		this.set('model', A([EmberObject.create(SOFTWARE_DATA)]));
		this.set('model.meta', meta);
		this.set('sortTransition', spy);

		// Act
		await render(hbs`<ModuleSam::List
			@model= {{model}}
			@loadModelData = {{loadModelData}}
			@page = {{2}}
			@sortTransition={{sortTransition}}
    	/>`);

		await samList.sortByName();

		// Assert
		assert.ok(spy.calledOnce);
		assert.ok(spy.calledWithMatch(ascParams));

	});

	test('triggering select all should select all rows', async function (assert) {
		// Arrange

		this.set('model', A([EmberObject.create(SOFTWARE_DATA)]));
		this.set('model.meta', META);

		// Act
		await render(hbs`<ModuleSam::List
			@model= {{model}}
			@loadModelData = {{loadModelData}}
    	/>`);

		await samList.triggerSelectAll();

		// Assert
		assert.equal(samList.isRowSelected, 'on');

	});

	/* pagination and sorting - ends */

	test('it doen`t have workspace column in software list page when it is single workspace account', async function (assert) {
		stubCurrentAccount({
			isMultiWorkspaceMode: false,
			subscription: {
				non_asset_plan: true
			}
		})
		this.set('model', A([EmberObject.create(SOFTWARE_DATA)]));
		this.set('model.meta', META);

		await render(hbs`<ModuleSam::List
			@model= {{model}}
			@loadModelData = {{loadModelData}}
			@toggleSidebar={{toggleSidebar}}
			/>`);

		assert.dom('[data-test-id="sam-list-table"]').doesNotExist(this.intl.t('fs.common.workspace'));
	});

	test('it has workspace column in software list page when it is multi workspace account', async function (assert) {
		stubCurrentAccount(moduleSamData.MULTI_WORKSPACE_WITH_SUBSCRIPTION)
		let worksapce = this.store.peekRecord('workspace', 8);
		set(SOFTWARE_DATA, 'workspace', worksapce);
		this.set('model', A([EmberObject.create(SOFTWARE_DATA)]));
		this.set('model.meta', META);

		await render(hbs`<ModuleSam::List
			@model= {{model}}
			@loadModelData = {{loadModelData}}
			@toggleSidebar={{toggleSidebar}}
			/>`);

		assert.dom('[data-test-id="sam-list-table"]').hasTextContaining(this.intl.t('fs.common.workspace'));
		assert.dom('[data-test-id="sam-list-table"] table tr td:last-child ').hasTextContaining('HR Admin');
	});

	test('displays the new list page header when the feature is active',
		async function (assert) {
			stubCurrentAccount({
				features: [
					'saas_app_management',
					'saas_app_management_trial',
					'contract'],
				...moduleSamData.MULTI_WORKSPACE_WITH_SUBSCRIPTION,
				currencySymbol: '$',
			});
			stubCurrentUser({
				privileges: ['view_ci', 'view_contracts'],
			});

			this.set('model', A([SOFTWARE_DATA]));
			this.set('model.meta', {
				...META, ...{
					discovered: 1,
					managed: 2,
					in_review: 3,
					current_spend: 100,
					potential_savings: 10,
				},
			});

			await render(
				hbs`<ModuleSam::List @model={{model}} @loadModelData={{loadModelData}} />`);

			assert.equal(insightCardsContainer.cards.objectAt(0).heading,
				this.intl.t('fs.applications.new_insights.discovery_overview'));
			assert.equal(
				insightCardsContainer.discoveryStatus.status.objectAt(0).value,
				this.model.meta.discovered);

			await insightCardsContainer.cards.objectAt(0).
				carouselCollection.
				objectAt(1).
				click();
			assert.equal(
				insightCardsContainer.discoveryStatus.status.objectAt(0).value,
				this.model.meta.managed);
			assert.equal(
				insightCardsContainer.discoveryStatus.status.objectAt(1).value,
				this.model.meta.in_review);

			// coming from saas-app-stats api
			await insightCardsContainer.cards.objectAt(0).
				carouselCollection.
				objectAt(2).
				click();
			assert.equal(
				insightCardsContainer.discoveryStatus.status.objectAt(0).value, 1);
			assert.equal(
				insightCardsContainer.discoveryStatus.status.objectAt(1).value, 1);

			assert.equal(insightCardsContainer.cards.objectAt(2).heading,
				this.intl.t('fs.applications.list.potential_savings'));
			assert.equal(insightCardsContainer.savings.body.objectAt(0).delta,
				`$ ${this.model.meta.potential_savings}`);
			const current_spend = this.model.meta.current_spend || 0;
			const potential_savings = this.model.meta.potential_savings || 0;
			const saving_in_percent = current_spend > 0 ? Math.round(
				100 * potential_savings / current_spend) : 0;
			assert.equal(insightCardsContainer.savings.body.objectAt(0).change.text,
				`${saving_in_percent}%`);

			await insightCardsContainer.cards.objectAt(2).
				carouselCollection.
				objectAt(1).
				click();
			assert.equal(insightCardsContainer.savings.body.objectAt(0).delta,
				`$ ${this.model.meta.current_spend}`);
			assert.equal(insightCardsContainer.cards.objectAt(1).heading,
				this.intl.t('fs.applications.new_insights.sync_status'));
			assert.equal(insightCardsContainer.syncOverview.label,
				this.intl.t('fs.common.in-progress'));

			assert.true(insightCardsContainer.syncOverview.isPresent);
			assert.true(insightCardsContainer.discoveryStatus.isPresent);
			assert.true(insightCardsContainer.savings.isPresent);
		});

	test('spend card is not shown when view contract permission is not present',
		async function (assert) {
			stubCurrentAccount({
				features: [
					'saas_app_management',
					'saas_app_management_trial',
					'contract'],
				...moduleSamData.MULTI_WORKSPACE_WITH_SUBSCRIPTION,
				currencySymbol: '$',
			});
			stubCurrentUser({
				privileges: ['view_ci'],
			});

			this.set('model', A([SOFTWARE_DATA]));
			this.set('model.meta', {
				...META, ...{
					discovered: 1,
					managed: 2,
					in_review: 3,
					current_spend: 100,
					potential_savings: 10,
				},
			});

			await render(
				hbs`<ModuleSam::List @model={{model}} @loadModelData={{loadModelData}} />`);

			assert.false(insightCardsContainer.savings.isPresent);
			assert.true(insightCardsContainer.syncOverview.isPresent);
			assert.true(insightCardsContainer.discoveryStatus.isPresent);
		});

	test(
		'spend and sync overview is not shown when product directory integration is not present',
		async function (assert) {
			stubCurrentAccount({
				features: ['contract'],
				...moduleSamData.MULTI_WORKSPACE_WITH_SUBSCRIPTION,
				currencySymbol: '$',
			});
			stubCurrentUser({
				privileges: ['view_ci', 'view_contracts'],
			});

			this.set('model', A([SOFTWARE_DATA]));
			this.set('model.meta', {
				...META, ...{
					discovered: 1,
					managed: 2,
					in_review: 3,
					current_spend: 100,
					potential_savings: 10,
				},
			});

			await render(
				hbs`<ModuleSam::List @model={{model}} @loadModelData={{loadModelData}} />`);

			assert.false(insightCardsContainer.savings.isPresent);
			assert.false(insightCardsContainer.syncOverview.isPresent);
			assert.true(insightCardsContainer.discoveryStatus.isPresent);
		});

	test(
		'sync overview is not shown when subscription plan is one of these [\'Estate\', \'Forest\', \'EstateFeb2018\', \'ForestFeb2018\', \'Pro\', \'Enterprise\'] and product directory integration is not present',
		async function (assert) {
			stubCurrentAccount({
				subscription: {
					subscription_plan: 'Enterprise',
				},
				features: ['contract'],
				...moduleSamData.MULTI_WORKSPACE_WITH_SUBSCRIPTION,
				currencySymbol: '$',
			});
			stubCurrentUser({
				privileges: ['view_ci', 'view_contracts'],
			});

			this.set('model', A([SOFTWARE_DATA]));
			this.set('model.meta', {
				...META, ...{
					discovered: 1,
					managed: 2,
					in_review: 3,
					current_spend: 100,
					potential_savings: 10,
				},
			});

			await render(
				hbs`<ModuleSam::List @model={{model}} @loadModelData={{loadModelData}} />`);

			assert.false(insightCardsContainer.savings.isPresent);
			assert.false(insightCardsContainer.syncOverview.isPresent);
			assert.true(insightCardsContainer.discoveryStatus.isPresent);
		});

	test(
		'sync overview is shown when subscription plan is one of these [\'Estate\', \'Forest\', \'EstateFeb2018\', \'ForestFeb2018\', \'Pro\', \'Enterprise\'] and product directory integration is present',
		async function (assert) {
			stubCurrentAccount({
				subscription: {
					subscription_plan: 'Enterprise',
				},
				features: ['saas_app_management',
					'saas_app_management_trial',
					'contract'],
				...moduleSamData.MULTI_WORKSPACE_WITH_SUBSCRIPTION,
				currencySymbol: '$',
			});
			stubCurrentUser({
				privileges: ['view_ci', 'view_contracts'],
			});

			this.set('model', A([SOFTWARE_DATA]));
			this.set('model.meta', {
				...META, ...{
					discovered: 1,
					managed: 2,
					in_review: 3,
					current_spend: 100,
					potential_savings: 10,
				},
			});

			await render(
				hbs`<ModuleSam::List @model={{model}} @loadModelData={{loadModelData}} />`);

			assert.true(insightCardsContainer.savings.isPresent);
			assert.true(insightCardsContainer.syncOverview.isPresent);
			assert.true(insightCardsContainer.discoveryStatus.isPresent);
		});

	test('it renders the sync column', async function (assert) {
		stubCurrentAccount({
			features: [
				'saas_app_management',
				'saas_app_management_trial',
				'contract'],
			...moduleSamData.MULTI_WORKSPACE_WITH_SUBSCRIPTION,
			currencySymbol: '$',
			subscription: {
				non_asset_plan: false
			},
		});

		this.set('model', A(sams.filter((sam) => sam.application_type = 'saas')));
		this.loadModelData.lastPerformed.isFinished = true;
		await render(
			hbs`<ModuleSam::List @model={{model}} @loadModelData={{loadModelData}} />`);

		for (let i = 0; i < sams.length; i++) {
			assert.equal(samList.tableRows.objectAt(0).statusIcon,
				'status-icon grey-icon');
		}
	});

	test('sync overview is disabled when subscription plan is not one of these [\'Estate\', \'Forest\', \'EstateFeb2018\', \'ForestFeb2018\', \'Pro\', \'Enterprise\'] and product directory integration is present', async function (assert) {
		stubCurrentAccount({
			subscription: {
				subscription_plan: 'Growth',
			},
			features: ['saas_app_management',
				'saas_app_management_trial',
				'contract'],
			...moduleSamData.MULTI_WORKSPACE_WITH_SUBSCRIPTION,
			currencySymbol: '$',
		});
		stubCurrentUser({
			privileges: ['view_ci', 'view_contracts'],
		});

		this.set('model', A([SOFTWARE_DATA]));
		this.set('model.meta', {
			...META, ...{
				discovered: 1,
				managed: 2,
				in_review: 3,
				current_spend: 100,
				potential_savings: 10,
			},
		});

		await render(
			hbs`<ModuleSam::List @model={{model}} @loadModelData={{loadModelData}} />`);

		assert.true(insightCardsContainer.savings.isPresent);
		assert.true(insightCardsContainer.syncOverview.isPresent);
		assert.dom('.sync-overview').hasClass('overview-list-disable');
		assert.true(insightCardsContainer.discoveryStatus.isPresent);
	});

	//Empty State
	test('it should show new empty state when conditions are met - without discover assets card', async function (assert) {
		/**
			* Conditions for loading Empty State
			* User belongs to NA region
			* User has manage access for the module
			* No data is present for the module
			* Trial account
			* Single Workspace mode
			*/
			const spy = sinon.spy();

			this.emptyStateService = this.owner.lookup('service:empty-state');
			const mockResponseLoadSampleDataSuccess = {
				failed_modules: [],
				success_modules: ['software']
			}
			this.server.post('/api/_/load-sample-data', () => mockResponseLoadSampleDataSuccess);

		stubCurrentUser({
			privileges: ['manage_ci']
		});
		stubCurrentAccount({
			features: ['contract'],
			isSingleWsMode: true,
			NARegionSignup: true,
			subscription: {
				non_asset_plan: false,
				account_in_trail: true
			}
		});

		this.set('model', []);
		this.set('loadModelData.lastPerformed.isFinished', true);
		this.set('refresh', spy)


		await render(hbs`<ModuleSam::List
			@model= {{model}}
			@loadModelData = {{loadModelData}}
			@refresh = {{refresh}}
		/>`);

		assert.ok(EmptyState.emptyStateVisible, 'Empty state component is visible');
		assert.ok(EmptyState.cta.cardCTA[0].cardIconVisible, 'icon is visible');
		assert.equal(EmptyState.cta.cardCTA.length, 1, 'Discover Assets card is not present as user doesnt have the required access');
		assert.equal(EmptyState.cta.cardCTA[0].cardTitleText, this.intl.t('fs.applications.empty_state.cta.create_assets.title'), 'title is as expected');
		assert.equal(EmptyState.cta.cardCTA[0].cardDescText, this.intl.t('fs.applications.empty_state.cta.create_assets.desc'), 'desc is as expected');

		await EmptyState.clickLoadSampleData();
		assert.ok(spy.calledOnce);
	})

	//Empty States - 2
	test('Should show new empty states when conditions are met - With discover assets card', async function (assert) {
		stubCurrentUser({
			privileges: ['manage_ci', 'manage_configuration_settings']
		});
		stubCurrentAccount({
			features: ['contract'],
			isSingleWsMode: true,
			NARegionSignup: true,
			subscription: {
				non_asset_plan: false,
				account_in_trail: true
			}
		});

		this.set('model', []);
		this.set('loadModelData.lastPerformed.isFinished', true);


		await render(hbs`<ModuleSam::List
			@model= {{model}}
			@loadModelData = {{loadModelData}}
		/>`);

		assert.ok(EmptyState.emptyStateVisible, 'Empty state component is visible');
		assert.equal(EmptyState.cta.cardCTA.length, 2, 'discover assets card is  present as user has the required access');
		assert.equal(EmptyState.cta.cardCTA[0].cardTitleText, this.intl.t('fs.applications.empty_state.cta.discover_assets.title'), 'title is as expected');
		assert.equal(EmptyState.cta.cardCTA[0].cardDescText, this.intl.t('fs.applications.empty_state.cta.discover_assets.desc'), 'desc is as expected');
		assert.equal(EmptyState.cta.cardCTA[1].cardTitleText, this.intl.t('fs.applications.empty_state.cta.create_assets.title'), 'title is as expected');
		assert.equal(EmptyState.cta.cardCTA[1].cardDescText, this.intl.t('fs.applications.empty_state.cta.create_assets.desc'), 'desc is as expected');
		await EmptyState.cta.cardCTA[1].item.click();
		assert.ok(form.exists, 'Create software form is opened');
	});

	test('should be able to navigate to discovery view and newly filter discovered softwares', async function(assert) {
		const applyFilterSpy = sinon.spy();
		const pageTransitionSpy = sinon.spy();
		this.set('xfilter', JSON.stringify([DEFAULT_CARD_FILTER]));
		this.set('model', A([EmberObject.create(SOFTWARE_DATA)]));
		this.set('model.meta', META);
		this.set('loadModelData.lastPerformed.isFinished', true);
		this.set('applyFilter', () => {
			this.set('currentView', 'discovered');
			applyFilterSpy();
		});
		this.set('pageTransition', pageTransitionSpy);

		await render(hbs`<ModuleSam::List
			@model= {{model}}
			@view={{currentView}}
			@loadModelData = {{loadModelData}}
			@applyFilter={{applyFilter}}
			@pageTransition={{pageTransition}}
			@filter={{xfilter}}
		/>`);
		await samList.gotoDiscoveredView();
		await samList.navigateToNext();
		assert.ok(applyFilterSpy.calledOnce, 'Apply filter is called on dashboard card click');
		assert.ok(samList.isBackBtnVisible, 'Back button should be visisble for discovery view');
	});

	test('should be able to apply and reset filter', async function(assert) {
		const toggleSidebarSpy = sinon.spy();
		const applyFilterSpy = sinon.spy();
		const resetFilterSpy = sinon.spy();

		this.set('model', A([EmberObject.create(SOFTWARE_DATA)]));
		this.set('model.meta', META);
		this.set('loadModelData.lastPerformed.isFinished', true);
		this.set('toggleSidebar', () => {
			this.set('isSideBarEnabled', true);
			this.set('showSidebar', true);
			toggleSidebarSpy();
		});
		this.set('applyFilter', applyFilterSpy);
		this.set('resetFilter', resetFilterSpy);
		await render(hbs`<ModuleSam::List
			@model= {{model}}
			@loadModelData = {{loadModelData}}
			@toggleSidebar={{toggleSidebar}}
			@isSideBarEnabled={{isSideBarEnabled}}
			@showSidebar={{showSidebar}}
			@applyFilter={{applyFilter}}
			@resetFilter={{resetFilter}}
		/>`);
		await samList.openFilterSidepane();
		await formFields.selectSingle('status_id', 0);
		console.log(formFields.getPSMultiSelectTextsByName('status_id'));
		assert.equal(formFields.getPSMultiSelectTextsByName('status_id'), this.intl.t('fs.applications.list.status_map.managed'), 'Should be able to select filter values');
		await samList.applyFilter();
		assert.ok(applyFilterSpy.calledOnce, 'Apply filter called')
		await samList.resetFilter();
		assert.ok(resetFilterSpy.calledOnce, 'Reset filter called');
	});

	test('should redirect to the approriate entity on cell click', async function(assert) {
		let curUser = {
			privileges: ['view_ci']
		};

		stubCurrentUser(curUser);
		const routerService = this.owner.lookup('service:router');
		const transitionToStub = sinon.stub(routerService, 'transitionTo');
		const openUrlStub = sinon.stub(commonUtils, 'openUrl');

		this.set('model', A(sams.filter(obj => obj.id === 2)));
		this.set('model.meta', META);
		await render(hbs`<ModuleSam::List
			@model= {{model}}
			@loadModelData = {{loadModelData}}
		/>`);
		await samList.tableRows.objectAt(0).clickName();
		assert.ok(transitionToStub.calledOnceWith('sam.show', 2, { queryParams: { filter: null } }));
		await samList.tableRows.objectAt(0).clickManufacturer();
		assert.ok(openUrlStub.calledOnceWith('vendors', 4, true), 'redirect to vendors page');
		await samList.tableRows.objectAt(0).clickManagedBy();
		assert.ok(openUrlStub.calledWith('users', 2, true), 'redirect to users page');

		openUrlStub.restore();
	});

	test('Check presence of export icon with temp feature and privilege', async function (assert) {
		stubCurrentAccount({
			features: ['contract'],
			isMultiWorkspaceMode: true,
			subscription: {
				non_asset_plan: false
			}
		});

		this.set('model', A([SOFTWARE_DATA]));
		this.set('model.meta', META);
		this.set('filter', JSON.stringify([{"condition":"status_id","operator":"is_in","value":"managed"},{"condition":"workspace_id","operator":"is_in","value":"2"}]))

		await render(hbs`<ModuleSam::List
			@model= {{model}}
			@loadModelData = {{loadModelData}}
			@toggleSidebar={{toggleSidebar}}
			@filter={{this.filter}}
			/>`);

		assert.ok(samList.isExportVisible, 'Export button is visible');

	});

	test('Check absence of export icon with temp feature and no privilege', async function (assert) {
		stubCurrentUser({
			privileges: ['manage_ci', 'view_ci']
		});
		stubCurrentAccount({
			features: ['contract'],
			isMultiWorkspaceMode: false,
			subscription: {
				non_asset_plan: false
			}
		});

		this.set('model', A([SOFTWARE_DATA]));
		this.set('model.meta', META);
		this.set('filter', JSON.stringify([{"condition":"status_id","operator":"is_in","value":"managed"},{"condition":"workspace_id","operator":"is_in","value":"2"}]))

		await render(hbs`<ModuleSam::List
			@model= {{model}}
			@loadModelData = {{loadModelData}}
			@toggleSidebar={{toggleSidebar}}
			@filter={{this.filter}}
			/>`);
		assert.notOk(samList.isExportVisible, 'Export button is not visible');
	});
});
