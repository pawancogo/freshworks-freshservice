import EmberObject from "@ember/object";
import { render, find, waitUntil } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setProperties } from '@ember/object';

import { module, test, skip } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import sinon from "sinon";

import { stubRouter } from 'freshservice/tests/lib/stub-router';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import spyFlashMessage from "freshservice/tests/lib/spy-flash-message";

import SERVICES from 'freshservice/mirage/fixtures/services';
import ACTIVITIES from 'freshservice/mirage/fixtures/service-activities';
import { FEATURE_DOWNGRADE_CODE } from 'freshservice/constants/app-constants';

import activitiesPage from 'freshservice/tests/pages/components/module-ams/services/activities';
import PLAY_GOD_USER from 'freshservice/tests/constants/play-god-user';

const TEST_ACCOUNT = {
	features: ['service_awareness'],
	temp_features: [],
};

const TEST_SERVICE = SERVICES[0];

const TEST_ACTIVITIES_WITH_MISSING_ACTOR = [
	{
		id: 1,
		created_at: new Date(),
		actor: { id: null, name: null }, // Missing actor
		content: 'Test activity with no actor'
	},
	{
		id: 2,
		created_at: new Date(),
		actor: { name: 'Test User' }, // Actor missing id
		content: 'Test activity with actor missing id'
	},
	{
		id: 3,
		created_at: new Date(),
		actor: { id: 123, name: 'Valid User', is_agent: false }, // Valid actor
		content: 'Test activity with valid actor'
	}
];

async function renderComponent() {
	await render(hbs`
  <AppComponents::Activities
    @hasExport = {{this.hasExport}}
    @groupByDate = {{this.groupByDate}}
    @stickOnlyIfSelector = {{this.stickOnlyIfSelector}}
    @altParentElemSelector = {{this.altParentElemSelector}}
    @activityForModule = {{this.activityForModule}}
    @showLoadingAlways = {{this.showLoadingAlways}}
    @modelUsed = {{this.model}}
    @isHypertrailActivities = {{this.isHypertrailActivities}}
    @perPage = {{this.perPage}}
		@hasAutoRefresh = {{this.hasAutoRefresh}}
  />
  `);
}

async function getComponentProps(store, additionalConfig = {}) {
	const mockTicket = await store.findRecord('ticket', 17);
  return {
		model: mockTicket,
		hasExport: true,
		groupByDate: true,
		stickOnlyIfSelector: '#panel_activities.selected',
		altParentElemSelector: '.ticket-show-page .page-content',
		activityForModule: 'ticket',
		showLoadingAlways: false,
		isHypertrailActivities: true,
		perPage: 20,
		hasAutoRefresh: false,
		...additionalConfig
	};
}

module('Integration | Component | app-components | activities', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(function () {
    this.store = this.owner.lookup('service:store');

		this.server.loadFixtures('tickets');
		stubCurrentAccount(TEST_ACCOUNT);
		stubCurrentUser(PLAY_GOD_USER);
		setProperties(this, { sinon: getSinonContext() });
		stubRouter();

		String.prototype.fs_parseQuery = sinon.stub();
		String.prototype.fs_parseQuery.returns({start_token: ACTIVITIES[1].meta.start_token});
	});

	hooks.afterEach(function () {
		this.owner.destroy('service:store');
		this.owner.destroy('service:current-account');

		delete String.prototype.fs_parseQuery;
	});

	// 1. Empty state check
	test('it should display empty state if no activities', async function (assert) {
    setProperties(this, await getComponentProps(this.store));

    let model = EmberObject.extend({
			fetchAllActivities: function() {return { activities:[] }}
		});
		this.set("model", model.create(TEST_SERVICE));

		await renderComponent();

		assert.ok(activitiesPage.isEmpty, 'Empty state is displayed successfully');
	});

	// 2. Display records
	test('it should display list of activities', async function (assert) {
    setProperties(this, await getComponentProps(this.store));
		await renderComponent();

		assert.equal(activitiesPage.numEntries, 30, 'Service activities are displayed successfully');
	});

	test('it should show error toaster if activities api throw error', async function (assert) {
		let dangerToastrSpy = spyFlashMessage("danger");

		this.server.get('/api/_/helpdesk/activities', { }, 500);

    setProperties(this, await getComponentProps(this.store, {
			activityForModule: 'dashboard',
			model: null
		}));
		await renderComponent();

		assert.ok(dangerToastrSpy.calledOnce);
	});

	test('it should show error toaster if activities api throw error due feature downgrade', async function (assert) {
		let dangerToastrSpy = spyFlashMessage("danger");
		this.router = this.owner.lookup('service:router');

		this.server.get('/api/_/helpdesk/activities', { code: FEATURE_DOWNGRADE_CODE }, 500);

		setProperties(this, await getComponentProps(this.store, {
			activityForModule: 'dashboard',
			model: null
		}));
		await renderComponent();

		assert.ok(dangerToastrSpy.calledOnce);
	});

	// 3. Lazy loading
	test('it should display list of activities with lazy loading', async function (assert) {
		setProperties(this, await getComponentProps(this.store, {
			groupByDate: true
		}));

		await renderComponent();

		let loader = await find('.infinity-loader');
		await loader?.scrollIntoView();

		assert.ok(activitiesPage.lazyLoaderExist, 'Loader is displayed');
	});

	skip('it should load more activities when scroll more', async function(assert) {
		const mockApiResp = (hasNextPage=true) => {
			const mockRequest = this.sinon.fake(() =>
				({
					activities: this.server.createList('activity', 30),
					...(hasNextPage ? {next_page_url: 'mock_url'} : {})
				}));
			this.server.get('/api/_/tickets/:id/activities', mockRequest);
			return mockRequest;
		}

		const loadMoreScroll = async (count) => {
			let loader = await find('.infinity-loader');
			await loader?.scrollIntoView();
			await waitUntil(() =>	activitiesPage.numEntries === count * 30);
		}

		setProperties(this, await getComponentProps(this.store));
		await renderComponent();
		let mockRequest = mockApiResp(false);
		String.prototype.parseQuery.returns({start_token: null});

		await loadMoreScroll(2);

		assert.ok(mockRequest.calledOnce, 'activities api request was called after load more');
		assert.equal(activitiesPage.numEntries, 2 * 30, 'activities count increased after load more');
	})

	test('it should display list of activities not based group by date', async function (assert) {
		let model = EmberObject.extend({
			fetchAllActivities: function() { return ACTIVITIES[1] }
		});
		setProperties(this, await getComponentProps(this.store, {
			groupByDate: false,
			perPage: 5,
			model: model.create(TEST_SERVICE)
		}));

		await renderComponent();

		assert.ok(activitiesPage.activityDate[0].date, this.intl.t('fs.common.date.today'));
	});

	test('it should display list of recent activities and open link in new tab on pressed cmd click', async function (assert) {
		this.router= this.owner.lookup('service:router');
		const windowStub = this.sinon.stub(window, 'open');

		setProperties(this, await getComponentProps(this.store, {
			groupByDate: false,
			perPage: 5,
			isHypertrailActivities: false,
			activityForModule: "dashboard",
			model: null
		}));

		await renderComponent();

		let loader = await find('.infinity-loader');
		await loader?.scrollIntoView();

		assert.equal(activitiesPage.numEntries, 30, 'recent activities are displayed successfully');

		await activitiesPage.clickEmberTransitionLink();

		let linkElem = await find('[data-ember-transition*="ticket"]');
		assert.ok(windowStub.calledWith(linkElem.href, "_blank"));

		windowStub.restore();
	});

	test('it should export activities', async function (assert) {
		let toastrSpy = spyFlashMessage("info");
		let dangerToastrSpy = spyFlashMessage("danger");
		setProperties(this, await getComponentProps(this.store));

		await renderComponent();
		await activitiesPage.exportActivity();

		assert.ok(toastrSpy.calledOnce);

		this.server.get("/api/_/tickets/:id/export_activities", { errors: ["Error"] }, 500);
		await activitiesPage.exportActivity();

		assert.ok(dangerToastrSpy.calledOnce);
	});

	test('it should handle activities with missing actor data', async function (assert) {
		// Mock activities with missing actor data to test getActorLink fallback
		// eslint-disable-next-line ember/no-classic-classes
		let model = EmberObject.extend({
			fetchAllActivities: function() {
				return {
					activities: TEST_ACTIVITIES_WITH_MISSING_ACTOR
				};
			}
		});

		setProperties(this, await getComponentProps(this.store, {
			model: model.create(TEST_SERVICE)
		}));

		await renderComponent();

		// Check that activities are rendered despite missing actor data
		assert.ok(activitiesPage.numEntries >= 3, 'Activities with missing actor data are handled gracefully');
		
		// Verify that activities are displayed using page object
		assert.notOk(activitiesPage.isEmpty, 'Activities component is rendered');
	});
});
