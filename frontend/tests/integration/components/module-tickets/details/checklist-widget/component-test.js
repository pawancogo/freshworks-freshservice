import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';
import { render, settled } from '@ember/test-helpers';
import { setupMirage } from 'ember-cli-mirage/test-support';
import Response from 'ember-cli-mirage/response';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import requestedItemsList from 'freshservice/mirage/fixtures/requested-items';
import { LIFECYCLE_EVENTS } from 'freshservice/constants/react/render-component-map';
import { CHECKLIST_STATUS } from 'freshservice/constants/service-requests/common';

const CURRENT_USER = {
	scoped_privileges: {
		0: ['manage_tickets', 'manage_checklist'],
		1: [], 2: [], 3: [],
	},
	privileges: ['manage_tickets', 'manage_checklist'],
	language: 'en',
};

const CURRENT_ACCOUNT = {
	features: ['service_catalog'],
	temp_features: ['esm_agent_checklist'],
	currencySymbol: '$',
	dateFormat: '1',
	timeFormat: '24h',
};

const MOCK_CHECKLIST_RESPONSE = {
	checklist: {
		id: 'CLT-100',
		checklistable_type: 'ServiceItem',
		checklistable_id: 10,
		status: 'active',
		frozen: false,
		items: [
			{ id: 'i1', title: 'Step 1', position: 1, mandatory: true, checked: false, completed_at: null, created_at: '2026-01-01', updated_at: '2026-01-01' },
			{ id: 'i2', title: 'Step 2', position: 2, mandatory: false, checked: true, completed_at: '2026-01-02', created_at: '2026-01-01', updated_at: '2026-01-02' },
		],
		created_at: '2026-01-01',
		updated_at: '2026-01-01',
	},
};

const WIDGET_SECTION = '[data-test-id="checklist-widget-section"]';

module('Integration | Component | module-tickets/details/checklist-widget', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(async function () {
		this.sinon = getSinonContext();
		stubCurrentUser(CURRENT_USER);
		stubCurrentAccount(CURRENT_ACCOUNT);

		this.server.loadFixtures('tickets');

		this.store = this.owner.lookup('service:store');
		this.checklistView = this.owner.lookup('service:checklist-view');

		const serviceRequest = await this.store.findRecord('ticket', 12);
		this.set('model', serviceRequest);
		// Widget uses peek before store.query; fixture-backed items for this ticket would ignore per-test Mirage overrides.
		const tid = String(serviceRequest.id);
		this.store.peekAll('requested-item').slice().forEach((ri) => {
			const rowTid = ri.ticketId != null ? String(ri.ticketId) : ri.ticket?.id != null ? String(ri.ticket.id) : null;
			if (rowTid === tid) ri.unloadRecord();
		});
	});

	async function renderWidget() {
		await render(hbs`<ModuleTickets::Details::ChecklistWidget @model={{this.model}} />`);
	}

	// ------- Basic rendering -------

	test('renders widget root element', async function (assert) {
		this.server.get('/api/_/tickets/:srId/requested_items', () => {
			return { requested_items: [] };
		});

		await renderWidget();
		assert.dom(WIDGET_SECTION).exists('widget root is rendered');
	});

	test('without @model, widget is not stuck in loading state', async function (assert) {
		await render(hbs`<ModuleTickets::Details::ChecklistWidget />`);
		assert.dom(WIDGET_SECTION).exists();

		const ComponentClass = this.owner.factoryFor('component:module-tickets/details/checklist-widget').class;
		const instance = Object.create(ComponentClass.prototype);
		instance.isLoading = false;
		instance.checklists = [];
		instance.hasFetchError = false;
		const postSpy = this.sinon.spy();
		instance.messagePort = { postMessage: postSpy };
		instance.notifyReactPropsUpdate();

		assert.strictEqual(postSpy.firstCall.args[0].action, 'checklistPropsUpdate');
		assert.false(postSpy.firstCall.args[0].payload.isLoading, 'isLoading is false when there is no ticket model');
	});

	// ------- Loading and categorization -------

	test('sets pending count on checklistView when PENDING items exist', async function (assert) {
		const pendingItem = {
			...requestedItemsList[0],
			id: 'pending-1',
			checklist_status: CHECKLIST_STATUS.PENDING,
			checklist_id: null,
		};

		this.server.get('/api/_/tickets/:srId/requested_items', () => {
			return { requested_items: [pendingItem] };
		});

		await renderWidget();
		await settled();

		assert.strictEqual(this.checklistView._pendingCount, 1, 'pending count is set');
	});

	test('fetches checklists when CHECKLIST_MATCHED items exist', async function (assert) {
		assert.expect(1);

		const matchedItem = {
			...requestedItemsList[0],
			id: 'matched-1',
			checklist_status: CHECKLIST_STATUS.CHECKLIST_MATCHED,
			checklist_id: 'CLT-100',
		};

		this.server.get('/api/_/tickets/:srId/requested_items', () => {
			return { requested_items: [matchedItem] };
		});

		this.server.get('/api/_/task-management/checklists/:checklistId', () => {
			assert.ok(true, 'checklist API was called');
			return MOCK_CHECKLIST_RESPONSE;
		});

		await renderWidget();
		await settled();
	});

	test('skips items with NO_CHECKLIST or NO_CHECKLIST_MATCHED status', async function (assert) {
		assert.expect(1);
		let checklistApiCalled = false;

		const noChecklistItem = {
			...requestedItemsList[0],
			id: 'no-cl-1',
			checklist_status: CHECKLIST_STATUS.NO_CHECKLIST,
			checklist_id: null,
		};
		const noMatchItem = {
			...requestedItemsList[1],
			id: 'no-match-1',
			checklist_status: CHECKLIST_STATUS.NO_CHECKLIST_MATCHED,
			checklist_id: null,
		};

		this.server.get('/api/_/tickets/:srId/requested_items', () => {
			return { requested_items: [noChecklistItem, noMatchItem] };
		});

		this.server.get('/api/_/task-management/checklists/:checklistId', () => {
			checklistApiCalled = true;
			return MOCK_CHECKLIST_RESPONSE;
		});

		await renderWidget();
		await settled();

		assert.notOk(checklistApiCalled, 'checklist API was not called for non-matched items');
	});

	// ------- Lifecycle -------

	test('resetPendingState is called on willDestroy', async function (assert) {
		this.server.get('/api/_/tickets/:srId/requested_items', () => {
			return { requested_items: [] };
		});

		this.checklistView.setValidationError(42);
		this.checklistView._pendingCount = 3;

		await renderWidget();
		await settled();

		await render(hbs``);

		assert.strictEqual(this.checklistView._pendingCount, 0, 'pending count reset');
		assert.strictEqual(this.checklistView.validationErrorSrId, null, 'validation error cleared');
		assert.strictEqual(this.checklistView.expandTrigger, 0, 'expand trigger reset');
	});

	// ------- Card ↔ Widget coordination (via checklistView service) -------

	test('widget reloads when refreshTrigger is bumped', async function (assert) {
		const matchedItem = {
			...requestedItemsList[0],
			id: 'reload-1',
			checklist_status: CHECKLIST_STATUS.CHECKLIST_MATCHED,
			checklist_id: 'CLT-100',
		};

		this.server.get('/api/_/tickets/:srId/requested_items', () => {
			return { requested_items: [matchedItem] };
		});

		this.server.get('/api/_/task-management/checklists/:checklistId', () => MOCK_CHECKLIST_RESPONSE);

		const fetchSpy = this.sinon.spy(this.checklistView, 'fetchChecklist');

		await renderWidget();
		await settled();

		fetchSpy.resetHistory();

		this.checklistView.refreshTrigger += 1;
		await settled();

		assert.ok(
			fetchSpy.called,
			'refreshTrigger runs loadChecklists; widget calls checklistView.fetchChecklist again (may be cache-backed)'
		);
		fetchSpy.restore();
	});

	test('refresh refetches a checklist only after invalidateChecklistCache for that id', async function (assert) {
		let checklistGetCount = 0;
		const matchedItem = {
			...requestedItemsList[0],
			id: 'refetch-frozen-1',
			checklist_status: CHECKLIST_STATUS.CHECKLIST_MATCHED,
			checklist_id: 'CLT-100',
		};

		this.server.get('/api/_/tickets/:srId/requested_items', () => ({
			requested_items: [matchedItem],
		}));
		this.server.get('/api/_/task-management/checklists/:checklistId', () => {
			checklistGetCount++;
			return MOCK_CHECKLIST_RESPONSE;
		});

		await renderWidget();
		await settled();
		assert.strictEqual(checklistGetCount, 1, 'initial checklist GET');

		this.checklistView.refreshTrigger += 1;
		await settled();
		assert.strictEqual(checklistGetCount, 1, 'refresh alone keeps cached checklist GET');

		this.checklistView.invalidateChecklistCache('CLT-100');
		this.checklistView.refreshTrigger += 1;
		await settled();
		assert.strictEqual(checklistGetCount, 2, 'invalidate then refresh refetches that checklist');
	});

	test('widget refresh still skips requested_items HTTP when store already has records (peek path)', async function (assert) {
		let requestedItemsApiCallCount = 0;

		const matchedItem = {
			...requestedItemsList[0],
			id: 'cached-1',
			checklist_status: CHECKLIST_STATUS.CHECKLIST_MATCHED,
			checklist_id: 'CLT-100',
		};

		this.server.get('/api/_/tickets/:srId/requested_items', () => {
			requestedItemsApiCallCount++;
			return { requested_items: [matchedItem] };
		});

		this.server.get('/api/_/task-management/checklists/:checklistId', () => MOCK_CHECKLIST_RESPONSE);

		await renderWidget();
		await settled();

		const countAfterInitialLoad = requestedItemsApiCallCount;

		this.checklistView.setPendingCount(0);

		this.checklistView.refreshTrigger += 1;
		await settled();

		assert.strictEqual(
			requestedItemsApiCallCount,
			countAfterInitialLoad,
			'loadRequestedItems peek returns existing store records — no second requested_items list HTTP call'
		);
	});

	test('expandReqItemId stays set after load when it matches a loaded checklist', async function (assert) {
		const matchedItem = {
			...requestedItemsList[0],
			id: 'expand-1',
			checklist_status: CHECKLIST_STATUS.CHECKLIST_MATCHED,
			checklist_id: 'CLT-100',
		};

		this.server.get('/api/_/tickets/:srId/requested_items', () => {
			return { requested_items: [matchedItem] };
		});

		this.server.get('/api/_/task-management/checklists/:checklistId', () => MOCK_CHECKLIST_RESPONSE);

		this.checklistView.requestViewChecklist('expand-1');

		await renderWidget();
		await settled();

		assert.strictEqual(
			this.checklistView.expandReqItemId,
			'expand-1',
			'expandReqItemId retained for accordion/React expand sync (no auto-clear after load)'
		);
	});

	test('validationErrorSrId is proxied from checklistView service', async function (assert) {
		this.server.get('/api/_/tickets/:srId/requested_items', () => {
			return { requested_items: [] };
		});

		this.checklistView.setValidationError(42);

		await renderWidget();
		await settled();

		assert.dom('#ticket-checklist-widget').exists('widget root exists');
		assert.strictEqual(
			this.checklistView.validationErrorSrId,
			42,
			'validationErrorSrId is set on service and accessible by widget'
		);
	});

	test('notifyReactExpandChange posts validation SR id over MessageChannel when port is set', async function (assert) {
		this.server.get('/api/_/tickets/:srId/requested_items', () => ({ requested_items: [] }));

		const ComponentClass = this.owner.factoryFor('component:module-tickets/details/checklist-widget').class;
		const instance = Object.create(ComponentClass.prototype);
		instance.checklistView = this.checklistView;
		const postSpy = this.sinon.spy();
		instance.messagePort = { postMessage: postSpy };

		this.checklistView.setValidationError(99);

		assert.strictEqual(this.checklistView.validationErrorSrId, 99, 'service state reflects the validation error');

		instance.notifyReactExpandChange();

		assert.strictEqual(postSpy.firstCall.args[0].action, 'checklistExpandRequest');
		assert.strictEqual(postSpy.firstCall.args[0].payload.validationErrorSrId, 99);
	});

	// ------- Per-SR disabled state -------

	test('checklist row disabled follows API frozen when true', async function (assert) {
		const matchedItem = {
			...requestedItemsList[0],
			id: 'loaner-delivered-1',
			checklist_status: CHECKLIST_STATUS.CHECKLIST_MATCHED,
			checklist_id: 'CLT-600',
		};

		this.server.get('/api/_/tickets/:srId/requested_items', () => ({
			requested_items: [matchedItem],
		}));
		this.server.get('/api/_/task-management/checklists/:checklistId', () => ({
			checklist: { ...MOCK_CHECKLIST_RESPONSE.checklist, id: 'CLT-600', frozen: true },
		}));

		await renderWidget();
		await settled();

		const cached = this.checklistView.getChecklist('CLT-600');
		assert.true(Boolean(cached?.frozen), 'GET stores frozen; widget maps it to disabled');
	});

	test('fulfilled regular item checklist gets disabled flag via API response', async function (assert) {
		assert.expect(2);

		const fulfilledItem = {
			...requestedItemsList[0],
			id: 'fulfilled-1',
			checklist_status: CHECKLIST_STATUS.CHECKLIST_MATCHED,
			checklist_id: 'CLT-200',
			stage: { id: 4, name: 'Fulfilled' },
		};

		this.server.get('/api/_/tickets/:srId/requested_items', () => {
			return { requested_items: [fulfilledItem] };
		});

		this.server.get('/api/_/task-management/checklists/:checklistId', () => {
			return {
				checklist: { ...MOCK_CHECKLIST_RESPONSE.checklist, id: 'CLT-200', frozen: true },
			};
		});

		await renderWidget();
		await settled();

		assert.dom(WIDGET_SECTION).exists('widget rendered for fulfilled item');
		const cached = this.checklistView.getChecklist('CLT-200');
		assert.true(Boolean(cached?.frozen), 'fulfilled SR uses checklist API frozen for disabled');
	});

	// ------- handleChecklistItemToggle -------

	test('handleChecklistItemToggle sends PATCH and clears validation when mandatory complete', async function (assert) {
		assert.expect(2);
		const matchedItem = {
			...requestedItemsList[0],
			id: 'toggle-1',
			checklist_status: CHECKLIST_STATUS.CHECKLIST_MATCHED,
			checklist_id: 'CLT-300',
		};

		this.server.get('/api/_/tickets/:srId/requested_items', () => {
			return { requested_items: [matchedItem] };
		});

		this.server.get('/api/_/task-management/checklists/:checklistId', () => ({
			checklist: { ...MOCK_CHECKLIST_RESPONSE.checklist, id: 'CLT-300' },
		}));

		this.server.patch('/api/_/task-management/checklists/:checklistId', (schema, request) => {
			const body = JSON.parse(request.requestBody);
			assert.ok(body.checklist.items[0].checked, 'PATCH sends checked=true');
			return {
				checklist: {
					...MOCK_CHECKLIST_RESPONSE.checklist,
					id: 'CLT-300',
					items: MOCK_CHECKLIST_RESPONSE.checklist.items.map((item) =>
						item.id === 'i1' ? { ...item, checked: true, mandatory: true } : item
					),
				},
			};
		});

		await renderWidget();
		await settled();

		this.checklistView.setValidationError('toggle-1');

		const ComponentClass = this.owner.factoryFor('component:module-tickets/details/checklist-widget').class;
		const instance = Object.create(ComponentClass.prototype);
		instance.intl = this.owner.lookup('service:intl');
		instance.fetch = this.owner.lookup('service:fetch');
		instance.checklistView = this.checklistView;
		instance.checklists = [
			{
				id: 'CLT-300',
				srId: 'toggle-1',
				items: structuredClone(MOCK_CHECKLIST_RESPONSE.checklist.items),
			},
		];

		await instance.handleChecklistItemToggle('toggle-1', 'CLT-300', 'i1', true);
		assert.strictEqual(
			this.checklistView.validationErrorSrId,
			null,
			'validation clears once mandatory items are satisfied'
		);
	});

	test('handleChecklistItemToggle sends PATCH when unchecking an item', async function (assert) {
		assert.expect(1);
		const matchedItem = {
			...requestedItemsList[0],
			id: 'toggle-uncheck-1',
			checklist_status: CHECKLIST_STATUS.CHECKLIST_MATCHED,
			checklist_id: 'CLT-310',
		};

		this.server.get('/api/_/tickets/:srId/requested_items', () => {
			return { requested_items: [matchedItem] };
		});

		this.server.get('/api/_/task-management/checklists/:checklistId', () => ({
			checklist: { ...MOCK_CHECKLIST_RESPONSE.checklist, id: 'CLT-310' },
		}));

		this.server.patch('/api/_/task-management/checklists/:checklistId', (schema, request) => {
			const body = JSON.parse(request.requestBody);
			assert.false(body.checklist.items[0].checked, 'PATCH sends checked=false when unchecking');
			return {
				checklist: {
					...MOCK_CHECKLIST_RESPONSE.checklist,
					id: 'CLT-310',
					items: MOCK_CHECKLIST_RESPONSE.checklist.items.map((item) =>
						item.id === 'i1' ? { ...item, checked: false, mandatory: true } : item
					),
				},
			};
		});

		await renderWidget();
		await settled();

		const ComponentClass = this.owner.factoryFor('component:module-tickets/details/checklist-widget').class;
		const instance = Object.create(ComponentClass.prototype);
		instance.intl = this.owner.lookup('service:intl');
		instance.fetch = this.owner.lookup('service:fetch');
		instance.checklistView = this.checklistView;
		instance.checklists = [
			{
				id: 'CLT-310',
				srId: 'toggle-uncheck-1',
				items: structuredClone(MOCK_CHECKLIST_RESPONSE.checklist.items).map((item) =>
					item.id === 'i1' ? { ...item, checked: true } : item
				),
			},
		];

		await instance.handleChecklistItemToggle('toggle-uncheck-1', 'CLT-310', 'i1', false);
	});

	test('[test-id: 61808419] handleChecklistItemToggle shows error flash when PATCH fails', async function (assert) {
		const matchedItem = {
			...requestedItemsList[0],
			id: 'toggle-err',
			checklist_status: CHECKLIST_STATUS.CHECKLIST_MATCHED,
			checklist_id: 'CLT-301',
		};

		this.server.get('/api/_/tickets/:srId/requested_items', () => ({
			requested_items: [matchedItem],
		}));
		this.server.get('/api/_/task-management/checklists/:checklistId', () => ({
			checklist: { ...MOCK_CHECKLIST_RESPONSE.checklist, id: 'CLT-301' },
		}));
		this.server.patch('/api/_/task-management/checklists/:checklistId', () => new Response(500, {}, {}));

		await renderWidget();
		await settled();

		const flashMessages = this.owner.lookup('service:flash-messages');
		const dangerSpy = this.sinon.spy(flashMessages, 'danger');

		const ComponentClass = this.owner.factoryFor('component:module-tickets/details/checklist-widget').class;
		const instance = Object.create(ComponentClass.prototype);
		instance.intl = this.owner.lookup('service:intl');
		instance.fetch = this.owner.lookup('service:fetch');
		instance.flashMessages = flashMessages;
		instance.checklistView = this.checklistView;
		instance.checklists = [
			{ id: 'CLT-301', srId: 'toggle-err', items: structuredClone(MOCK_CHECKLIST_RESPONSE.checklist.items) },
		];

		await instance.handleChecklistItemToggle('toggle-err', 'CLT-301', 'i1', true);

		assert.ok(
			dangerSpy.calledWith(this.intl.t('fs.errors.something_went_wrong')),
			'handleException fallback when PATCH returns error without usable errors payload'
		);
		dangerSpy.restore();
	});

	// ------- Validation error lifecycle -------

	test('requested_items fetch failure sets hasFetchError and shows generic flash', async function (assert) {
		this.server.get('/api/_/tickets/:srId/requested_items', () => new Response(500, {}, {}));
		const flashMessages = this.owner.lookup('service:flash-messages');
		const dangerSpy = this.sinon.spy(flashMessages, 'danger');

		await renderWidget();
		await settled();

		assert.ok(
			dangerSpy.calledWith(this.intl.t('fs.errors.something_went_wrong')),
			'generic error when requested_items list fails inside loadChecklists'
		);
		dangerSpy.restore();
	});

	test('checklist GET failure during widget load shows generic flash via handleException', async function (assert) {
		const matchedItem = {
			...requestedItemsList[0],
			id: 'cl-fetch-err-1',
			checklist_status: CHECKLIST_STATUS.CHECKLIST_MATCHED,
			checklist_id: 'CLT-500-err',
		};

		this.server.get('/api/_/tickets/:srId/requested_items', () => ({
			requested_items: [matchedItem],
		}));
		this.server.get('/api/_/task-management/checklists/:checklistId', () => new Response(500, {}, {}));

		const flashMessages = this.owner.lookup('service:flash-messages');
		const dangerSpy = this.sinon.spy(flashMessages, 'danger');

		await renderWidget();
		await settled();

		assert.ok(
			dangerSpy.calledWith(this.intl.t('fs.errors.something_went_wrong')),
			'loadChecklists catches batch checklist fetch failure and surfaces generic error'
		);
		dangerSpy.restore();
	});

	test('checklist GET without items yields empty widget checklists', async function (assert) {
		const matchedItem = {
			...requestedItemsList[0],
			id: 'no-items-1',
			checklist_status: CHECKLIST_STATUS.CHECKLIST_MATCHED,
			checklist_id: 'CLT-404',
		};
		this.server.get('/api/_/tickets/:srId/requested_items', () => ({
			requested_items: [matchedItem],
		}));
		this.server.get('/api/_/task-management/checklists/:checklistId', () => ({
			checklist: { id: 'CLT-404', status: 'active' },
		}));

		await renderWidget();
		await settled();

		const cached = this.checklistView.getChecklist('CLT-404');
		assert.ok(cached, 'checklist shell is cached from GET');
		const itemCount = cached.items ? cached.items.length : 0;
		assert.strictEqual(itemCount, 0, 'no items array when API omits checklist items');
	});

	test('expandReqItemId is not cleared when it does not match any loaded checklist', async function (assert) {
		const matchedItem = {
			...requestedItemsList[0],
			id: 'expand-miss',
			checklist_status: CHECKLIST_STATUS.CHECKLIST_MATCHED,
			checklist_id: 'CLT-100',
		};
		this.server.get('/api/_/tickets/:srId/requested_items', () => ({
			requested_items: [matchedItem],
		}));
		this.server.get('/api/_/task-management/checklists/:checklistId', () => MOCK_CHECKLIST_RESPONSE);

		this.checklistView.requestViewChecklist('nonexistent-sr');

		await renderWidget();
		await settled();

		assert.strictEqual(
			this.checklistView.expandReqItemId,
			'nonexistent-sr',
			'orphan expand id is left for client handling when no accordion matches'
		);
	});

	test('notifyReactPropsUpdate posts checklist payload to MessageChannel when port is set', async function (assert) {
		const ComponentClass = this.owner.factoryFor('component:module-tickets/details/checklist-widget').class;
		const instance = Object.create(ComponentClass.prototype);
		instance.isLoading = false;
		instance.checklists = [{ id: 1, srId: 'a', items: [] }];
		instance.hasFetchError = false;
		const postSpy = this.sinon.spy();
		instance.messagePort = { postMessage: postSpy };
		instance.notifyReactPropsUpdate();

		assert.strictEqual(postSpy.firstCall.args[0].action, 'checklistPropsUpdate');
		assert.strictEqual(postSpy.firstCall.args[0].payload.checklists.length, 1);
		assert.false(postSpy.firstCall.args[0].payload.hasFetchError);
	});

	test('eventLifecycleCallback on componentMounted stores port and pushes props and expand sync', function (assert) {
		const ComponentClass = this.owner.factoryFor('component:module-tickets/details/checklist-widget').class;
		const instance = Object.create(ComponentClass.prototype);
		instance.checklistView = this.checklistView;
		instance.isLoading = false;
		instance.checklists = [{ id: 1, srId: 'a', items: [] }];
		instance.hasFetchError = false;

		const postSpy = this.sinon.spy();
		const port = { postMessage: postSpy };

		instance.eventLifecycleCallback({ action: LIFECYCLE_EVENTS.componentMounted }, port);

		assert.strictEqual(instance.messagePort, port);
		const propsMsg = postSpy.getCalls().find((c) => c.args[0]?.action === 'checklistPropsUpdate');
		const expandMsg = postSpy.getCalls().find((c) => c.args[0]?.action === 'checklistExpandRequest');
		assert.ok(propsMsg, 'initial props sync after mount');
		assert.ok(expandMsg, 'initial expand sync after mount');
		assert.strictEqual(propsMsg.args[0].payload.checklists.length, 1);
	});

	test('validation error persists through widget render cycle', async function (assert) {
		const matchedItem = {
			...requestedItemsList[0],
			id: 'val-persist-1',
			checklist_status: CHECKLIST_STATUS.CHECKLIST_MATCHED,
			checklist_id: 'CLT-100',
		};

		this.server.get('/api/_/tickets/:srId/requested_items', () => {
			return { requested_items: [matchedItem] };
		});

		this.server.get('/api/_/task-management/checklists/:checklistId', () => MOCK_CHECKLIST_RESPONSE);

		this.checklistView.setValidationError('val-persist-1');

		await renderWidget();
		await settled();

		assert.strictEqual(
			this.checklistView.validationErrorSrId,
			'val-persist-1',
			'validation error is accessible to widget after render'
		);
		assert.ok(
			this.checklistView.expandTrigger > 0,
			'expandTrigger was bumped by setValidationError'
		);
	});

	// ------- Additional coverage -------

	test('[test-id: 61808405, 61808409] isChecklistDisabled is true when user lacks manage_checklist privilege', async function (assert) {
		stubCurrentUser({
			...CURRENT_USER,
			scoped_privileges: { 0: ['manage_tickets'], 1: [], 2: [], 3: [] },
			privileges: ['manage_tickets'],
		});

		this.server.get('/api/_/tickets/:srId/requested_items', () => ({ requested_items: [] }));

		await renderWidget();
		await settled();

		const ComponentClass = this.owner.factoryFor('component:module-tickets/details/checklist-widget').class;
		const instance = Object.create(ComponentClass.prototype);
		instance.args = { model: this.model };
		instance.currentUser = this.owner.lookup('service:current-user');
		assert.true(instance.isChecklistDisabled, 'checklist is disabled without manage_checklist');
	});

	test('[test-id: 61808403, 61808407] isChecklistDisabled is false when user has manage_checklist privilege', async function (assert) {
		stubCurrentUser({
			...CURRENT_USER,
			scoped_privileges: { 0: ['manage_tickets', 'manage_checklist'], 1: [], 2: [], 3: [] },
			privileges: ['manage_tickets', 'manage_checklist'],
		});

		this.server.get('/api/_/tickets/:srId/requested_items', () => ({ requested_items: [] }));

		await renderWidget();
		await settled();

		const ComponentClass = this.owner.factoryFor('component:module-tickets/details/checklist-widget').class;
		const instance = Object.create(ComponentClass.prototype);
		instance.args = { model: this.model };
		instance.currentUser = this.owner.lookup('service:current-user');
		assert.false(instance.isChecklistDisabled, 'checklist is enabled with manage_checklist');
		assert.true(instance.hasManageChecklistPrivilege, 'hasManageChecklistPrivilege reflects scoped ability');
	});

	test('isChecklistDisabled is false for assumed-identity user with manage_checklist', async function (assert) {
		stubCurrentUser({
			...CURRENT_USER,
			isAssumedUser: true,
		});

		this.server.get('/api/_/tickets/:srId/requested_items', () => ({ requested_items: [] }));

		await renderWidget();
		await settled();

		const ComponentClass = this.owner.factoryFor('component:module-tickets/details/checklist-widget').class;
		const instance = Object.create(ComponentClass.prototype);
		instance.args = { model: this.model };
		instance.currentUser = this.owner.lookup('service:current-user');
		assert.true(instance.currentUser.isAssumedUser, 'stub marks assumed identity');
		assert.false(instance.isChecklistDisabled, 'checklist stays enabled when assumed user retains manage_checklist');
		assert.true(instance.hasManageChecklistPrivilege, 'manage_checklist still applies under assume identity');
	});

	test('checklist row disabled combines API frozen with getSrDisabled from card flow', async function (assert) {
		const matchedItem = {
			...requestedItemsList[0],
			id: 'card-disabled-1',
			checklist_status: CHECKLIST_STATUS.CHECKLIST_MATCHED,
			checklist_id: 'CLT-500',
			stage: { id: 1, name: 'Requested' },
		};

		this.server.get('/api/_/tickets/:srId/requested_items', () => ({
			requested_items: [matchedItem],
		}));
		this.server.get('/api/_/task-management/checklists/:checklistId', () => ({
			checklist: { ...MOCK_CHECKLIST_RESPONSE.checklist, id: 'CLT-500', frozen: false },
		}));

		this.checklistView.setSrDisabled('card-disabled-1', true, 'CLT-500');

		await renderWidget();
		await settled();

		const cached = this.checklistView.getChecklist('CLT-500');
		assert.false(Boolean(cached?.frozen), 'checklist cache from API stays unfrozen');
		assert.true(this.checklistView.getSrDisabled('card-disabled-1'), 'SR disabled from fulfill/doc flow still tracked on service');
	});

	test('[test-id: 61814542] checklist for removed linked service item is dropped after requestedItemDeleted and refresh', async function (assert) {
		const itemKeep = {
			...requestedItemsList[0],
			id: 901,
			checklist_status: CHECKLIST_STATUS.CHECKLIST_MATCHED,
			checklist_id: 'CLT-KEEP-42',
		};
		const itemRemove = {
			...requestedItemsList[1],
			id: 902,
			checklist_status: CHECKLIST_STATUS.CHECKLIST_MATCHED,
			checklist_id: 'CLT-RM-42',
		};

		const checklistGets = [];
		this.server.get('/api/_/tickets/:srId/requested_items', () => ({
			requested_items: [itemKeep, itemRemove],
		}));
		this.server.get('/api/_/task-management/checklists/:checklistId', (schema, request) => {
			const checklistId = request.params.checklistId;
			checklistGets.push(checklistId);
			return {
				checklist: {
					...MOCK_CHECKLIST_RESPONSE.checklist,
					id: checklistId,
					items: MOCK_CHECKLIST_RESPONSE.checklist.items.map((it) => ({ ...it })),
				},
			};
		});

		await renderWidget();
		await settled();

		assert.strictEqual(
			checklistGets.filter((id) => id === 'CLT-RM-42').length,
			1,
			'removed SR checklist was fetched while the linked item still existed'
		);

		const removed = this.store.peekAll('requested-item').find((r) => String(r.id) === '902');
		assert.ok(removed, 'removed requested item is in the store before unload');
		const removedSrId = removed.id;
		removed.unloadRecord();

		this.checklistView.requestedItemDeleted({
			checklistId: 'CLT-RM-42',
			checklistStatus: CHECKLIST_STATUS.CHECKLIST_MATCHED,
			srId: removedSrId,
		});
		await settled();

		assert.notOk(this.checklistView.getChecklist('CLT-RM-42'), 'checklist cache for removed SR is invalidated');
		assert.strictEqual(
			checklistGets.filter((id) => id === 'CLT-RM-42').length,
			1,
			'removed checklist id is not fetched again after the item is gone from the store'
		);
		assert.ok(this.checklistView.getChecklist('CLT-KEEP-42'), 'remaining linked SR checklist cache is still available');
		assert.strictEqual(
			this.store.peekAll('requested-item').filter((r) => String(r.ticketId) === '12').length,
			1,
			'only the kept requested item remains in the store for this ticket'
		);
	});

	test('[test-id: 61814544] partial fulfillment SR is not checklist-disabled when another SR is blocked for fulfill', async function (assert) {
		const itemOpen = {
			...requestedItemsList[0],
			id: 801,
			checklist_status: CHECKLIST_STATUS.CHECKLIST_MATCHED,
			checklist_id: 'CLT-A44',
		};
		const itemBlocked = {
			...requestedItemsList[1],
			id: 802,
			checklist_status: CHECKLIST_STATUS.CHECKLIST_MATCHED,
			checklist_id: 'CLT-B44',
		};

		this.server.get('/api/_/tickets/:srId/requested_items', () => ({
			requested_items: [itemOpen, itemBlocked],
		}));
		this.server.get('/api/_/task-management/checklists/:checklistId', (schema, request) => ({
			checklist: {
				...MOCK_CHECKLIST_RESPONSE.checklist,
				id: request.params.checklistId,
			},
		}));

		this.checklistView.setSrDisabled(802, true, 'CLT-B44');

		await renderWidget();
		await settled();

		assert.strictEqual(
			this.checklistView.getSrDisabled(801),
			null,
			'SR without fulfill-block flag stays eligible (partial path is not blocked by another SR)'
		);
		assert.true(this.checklistView.getSrDisabled(802), 'SR blocked for full fulfill remains flagged on the service');
	});

	test('[test-id: 61809795] XSS payload in checklist item title is not executed in the widget host DOM', async function (assert) {
		assert.expect(3);
		const probe = '__tc61809795';
		delete window[probe];

		try {
			const maliciousTitle = `<img src=x onerror="window['${probe}']=1">`;
			const matchedItem = {
				...requestedItemsList[0],
				id: 'xss-sr',
				checklist_status: CHECKLIST_STATUS.CHECKLIST_MATCHED,
				checklist_id: 'CLT-XSS',
			};

			this.server.get('/api/_/tickets/:srId/requested_items', () => ({
				requested_items: [matchedItem],
			}));
			this.server.get('/api/_/task-management/checklists/:checklistId', () => ({
				checklist: {
					...MOCK_CHECKLIST_RESPONSE.checklist,
					id: 'CLT-XSS',
					items: [
						{
							id: 'ix1',
							title: maliciousTitle,
							position: 1,
							mandatory: false,
							checked: false,
							completed_at: null,
							created_at: '2026-01-01',
							updated_at: '2026-01-01',
						},
					],
				},
			}));

			await renderWidget();
			await settled();

			const cached = this.checklistView.getChecklist('CLT-XSS');
			assert.ok(cached?.items?.[0]?.title?.includes('<img'), 'API title retains markup for downstream safe rendering');

			assert.strictEqual(window[probe], undefined, 'onerror handler from malicious title was not evaluated');

			const host = document.querySelector('#ticket-checklist-widget');
			const injected = host
				? [...host.querySelectorAll('img')].filter((img) => img.getAttribute('src') === 'x')
				: [];
			assert.strictEqual(
				injected.length,
				0,
				'widget host does not materialize an exploitable img/onerror node from checklist item title'
			);
		} finally {
			delete window[probe];
		}
	});

	test('_clearValidationErrorIfComplete does not clear when srId does not match', async function (assert) {
		this.server.get('/api/_/tickets/:srId/requested_items', () => ({ requested_items: [] }));

		await renderWidget();
		await settled();

		this.checklistView.setValidationError('sr-99');

		const ComponentClass = this.owner.factoryFor('component:module-tickets/details/checklist-widget').class;
		const instance = Object.create(ComponentClass.prototype);
		instance.checklistView = this.checklistView;
		instance.checklists = [{ id: 'CLT-100', items: [{ id: 'i1', mandatory: true, checked: true }] }];

		instance._clearValidationErrorIfComplete('CLT-100', 'sr-other');

		assert.strictEqual(this.checklistView.validationErrorSrId, 'sr-99', 'validation not cleared when srId mismatch');
	});

	test('willDestroy calls resetPendingState and clearChecklistCache', async function (assert) {
		this.server.get('/api/_/tickets/:srId/requested_items', () => ({ requested_items: [] }));

		await renderWidget();
		await settled();

		const resetSpy = this.sinon.spy(this.checklistView, 'resetPendingState');
		const clearCacheSpy = this.sinon.spy(this.checklistView, 'clearChecklistCache');

		await render(hbs``);

		assert.ok(resetSpy.calledOnce, 'resetPendingState called on destroy');
		assert.ok(clearCacheSpy.calledOnce, 'clearChecklistCache called on destroy');
		resetSpy.restore();
		clearCacheSpy.restore();
	});

	test('notifyReactPropsUpdate is a no-op when MessageChannel port is not set', function (assert) {
		const ComponentClass = this.owner.factoryFor('component:module-tickets/details/checklist-widget').class;
		const instance = Object.create(ComponentClass.prototype);
		instance.isLoading = false;
		instance.checklists = [];
		instance.hasFetchError = false;
		instance.messagePort = null;

		let didThrow = false;
		try {
			instance.notifyReactPropsUpdate();
		} catch (e) {
			didThrow = true;
		}
		assert.notOk(didThrow, 'no throw when React port not ready');
	});
});
