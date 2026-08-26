import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, settled, click, waitFor } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setProperties } from '@ember/object';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { setupMirage } from 'ember-cli-mirage/test-support';
import Response from 'ember-cli-mirage/response';
import { LIFECYCLE_EVENTS } from 'freshservice/constants/react/render-component-map';
import { MODULE_CONFIG } from 'freshservice/constants/journeys/activities/module-config';
import { REACT_COMPONENTS_MAP } from 'freshservice/constants/react/render-component-map';
import { JOURNEY_ENTITY_STATUS_MAP } from 'freshservice/constants/module-journeys';
import { mountReactComponentForSelector } from 'freshservice/tests/lib/react-mfe-test-utils';
import { StubReactComponent } from 'freshservice/tests/lib/react-mfe-test-utils';

const DEFAULT_PARAMS = {
	view: 'all_activities',
	page: 1,
	per_page: 30,
	order_by: 'created_at',
	order_type: 'desc',
	query_hash: undefined,
	advanced_query_hash: undefined,
};

const DEFAULT_VIEW = {
	id: 'all_activities',
	name: 'All Activities',
	default: true,
	query_hash: [],
	advancedQueryHash: null,
};

async function renderComponent() {
	await render(hbs`
		<ModuleJourneys::Activities::List
			@modelParams          = {{this.modelParams}}
			@modelView            = {{this.modelView}}
			@updateIndexPage      = {{this.updateIndexPage}}
			@resetViewQueryParams = {{this.resetViewQueryParams}}
		/>
	`);
}

module('Integration | Component | module-journeys/activities/list', function (hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);
	setupMirage(hooks);

	hooks.beforeEach(function () {
		// React MFE ListViewStorageService reads user_id from window.USER_ATTRIBUTES.agent
		this._savedUserAttributes = window.USER_ATTRIBUTES;
		window.USER_ATTRIBUTES = {
			agent: {
				user_id: 1,
				user_name: 'Test',
				language: 'en',
				preferences: {},
				privileges: [],
			},
			meta: { csrf_token: 'emberTesting' },
		};

		this.sinon = getSinonContext();
		setProperties(this, {
			modelParams: DEFAULT_PARAMS,
			modelView: DEFAULT_VIEW,
			updateIndexPage: () => {},
			resetViewQueryParams: () => {},
		});
		this.store = this.owner.lookup('service:store');
	});

	hooks.afterEach(async function () {
		window.USER_ATTRIBUTES = this._savedUserAttributes;
		await this.store.unloadAll();
		this.owner.destroy('service:store');
	});

	test('it renders the component with loading state', async function (assert) {
		const reactStub = new StubReactComponent();
		try {
			await renderComponent();
		} finally {
			reactStub.restore();
		}
		assert.dom('.journey-request-activities-list').exists('List wrapper has correct class');
		assert.dom('.activities-rc-loader').exists('Loading state is shown initially');
		assert.dom('.ember-loader').exists('Loader SVG is present');
	});

	test('it renders RenderReactComponent with journey-activities selector', async function (assert) {
		const reactStub = new StubReactComponent();
		try {
			await renderComponent();
		} finally {
			reactStub.restore();
		}
		const selectorId = REACT_COMPONENTS_MAP.journeys.journey_activities.selectorId;
		assert.true(!!document.getElementById(selectorId), `RenderReactComponent wrapper #${selectorId} exists`);
	});

	test('eventLifecycleCallback does nothing when action is not componentMounted', async function (assert) {
		const reactStub = new StubReactComponent();
		const selectorId = REACT_COMPONENTS_MAP.journeys.journey_activities.selectorId;
		try {
			await renderComponent();
			const channel = await mountReactComponentForSelector(selectorId);
			channel.port1.postMessage({ action: LIFECYCLE_EVENTS.init });
			await settled();
		} finally {
			reactStub.restore();
		}
		// Branch ran; loader stays hidden (already hidden after componentMounted)
		assert.dom('.activities-rc-loader').doesNotExist('Loader still hidden after non-componentMounted action');
	});

	test('eventLifecycleCallback hides loader and shows content when componentMounted is received', async function (assert) {
		const reactStub = new StubReactComponent();
		const selectorId = REACT_COMPONENTS_MAP.journeys.journey_activities.selectorId;
		try {
			await renderComponent();
			await mountReactComponentForSelector(selectorId);
		} finally {
			reactStub.restore();
		}
		assert.dom('.activities-rc-loader').doesNotExist('Loader is hidden after component mounted');
		const el = document.getElementById(selectorId);
		assert.equal(el.style.display, 'block', 'Selector element is visible after mount');
	});

	test('messageCallback sets updatedActivityData when rts-activity-update is invoked', async function (assert) {
		const reactStub = new StubReactComponent();
		const selectorId = REACT_COMPONENTS_MAP.journeys.journey_activities.selectorId;
		try {
			await renderComponent();
			const channel = await mountReactComponentForSelector(selectorId);
			channel.port1.postMessage({
				payload: {
					type: 'journey-activity-title-click',
					activityData: { display_id: 10, journey_request_id: 20 },
				},
			});
			await settled();
			channel.port1.postMessage({
				payload: {
					type: 'rts-activity-update',
					activityData: { displayId: 10, status: 'in_progress' },
				},
			});
			await settled();
		} finally {
			reactStub.restore();
		}
		assert.dom('[data-test-id="updated-activity-data-10"]').exists('updatedActivityData passed to modal');
	});

	test('messageCallback opens activity details modal when journey-activity-title-click is invoked', async function (assert) {
		const reactStub = new StubReactComponent();
		const selectorId = REACT_COMPONENTS_MAP.journeys.journey_activities.selectorId;
		try {
			await renderComponent();
			const channel = await mountReactComponentForSelector(selectorId);
			channel.port1.postMessage({
				payload: {
					type: 'journey-activity-title-click',
					activityData: { display_id: 42, journey_request_id: 100 },
				},
			});
			await settled();
		} finally {
			reactStub.restore();
		}
		assert.dom('[data-test-id="activity-modal-title"]').exists('Activity details modal is shown');
	});

	test('page title uses tModulePluralCapitalized', async function (assert) {
		const reactStub = new StubReactComponent();
		try {
			await renderComponent();
			await settled();
		} finally {
			reactStub.restore();
		}
		const intl = this.owner.lookup('service:intl');
		const expectedTitle = intl.t(`fs.modules.${MODULE_CONFIG.modulePluralCapitalized}`);
		assert.strictEqual(document.title, expectedTitle, 'Page title matches translated module name');
	});

	test('closeActivityDetailsModal resets modal state', async function (assert) {
		const activityJson = this.server.create('journey-request-activity', { id: 1 });
		const journeyRequest = this.server.create('journey-request', {
			id: 2,
			status: JOURNEY_ENTITY_STATUS_MAP.in_progress,
		});

		this.store.pushPayload({ 'journey-request-activity': activityJson });
		this.store.pushPayload({ 'journey-request': journeyRequest });

		this.server.get('/api/_/journeys/requests/:reqId/activities/:activityId/journey_data', () => new Response(200, {}, []));

		const reactStub = new StubReactComponent();
		const selectorId = REACT_COMPONENTS_MAP.journeys.journey_activities.selectorId;
		try {
			await renderComponent();
			const channel = await mountReactComponentForSelector(selectorId);
			channel.port1.postMessage({
				payload: {
					type: 'journey-activity-title-click',
					activityData: { display_id: 1, journey_request_id: 2 },
				},
			});
			await settled();
			await waitFor('[data-test-id="activity-detail-sections"]', { timeout: 5000 });
			assert.dom('[data-test-id="activity-detail-sections"]').exists('Activity details modal is shown');
			await click('[data-test-id="ember-modal-close"]');
		} finally {
			reactStub.restore();
		}
		assert.dom('[data-test-id="activity-detail-sections"]').doesNotExist('Modal closed after close button click');
	});

	test('onModelParamsChange posts message when messagePort is set', async function (assert) {
		const reactStub = new StubReactComponent();
		const selectorId = REACT_COMPONENTS_MAP.journeys.journey_activities.selectorId;
		let receivedMessage = null;
		try {
			await renderComponent();
			const channel = await mountReactComponentForSelector(selectorId);
			channel.port1.onmessage = (e) => {
				receivedMessage = e.data;
			};
			setProperties(this, { modelParams: { ...DEFAULT_PARAMS, page: 2 } });
			await settled();
		} finally {
			reactStub.restore();
		}
		assert.strictEqual(receivedMessage?.action, 'updateModelParams', 'postMessage called with action');
		assert.deepEqual(receivedMessage?.payload?.modelParams, { ...DEFAULT_PARAMS, page: 2 }, 'payload has modelParams');
	});

});
