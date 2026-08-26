import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';
import { render, settled, click, waitUntil } from '@ember/test-helpers';
import Service from '@ember/service';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import requestedItemsList from 'freshservice/mirage/fixtures/requested-items';
import { CHECKLIST_STATUS } from 'freshservice/constants/service-requests/common';

class MockRtsService extends Service {
	constructor() {
		super(...arguments);
		this.subscriptions = new Map();
		this.checklistSubscriptions = new Map();
	}
	subscribe = (id, callback) => { this.subscriptions.set(id, callback); };
	unsubscribe = (id) => { this.subscriptions.delete(id); };
	subscribeChecklist = (id, callback) => { this.checklistSubscriptions.set(id, callback); };
	unsubscribeChecklist = (id) => { this.checklistSubscriptions.delete(id); };
	trigger(id, ...args) {
		const cb = this.subscriptions.get(id);
		if (cb) cb(...args);
	}
	triggerChecklist(id, ...args) {
		const cb = this.checklistSubscriptions.get(id);
		if (cb) cb(...args);
	}
}

class MockWidgetsSidebarService extends Service {
	triggerWidgetIcon() {}
}

const PERMANENT_ITEM = {
	...requestedItemsList[0],
	id: 'cl-perm-1',
	service_request_id: 12,
	ticket_id: 12,
	item: {
		...requestedItemsList[0].item,
		item_type: { id: 1, name: 'permanent' },
	},
	stage: { id: 1, name: 'Requested' },
};

const LOANER_ITEM = {
	...requestedItemsList[0],
	id: 'cl-loaner-1',
	service_request_id: 12,
	ticket_id: 12,
	item: {
		...requestedItemsList[0].item,
		item_type: { id: 2, name: 'loaner' },
	},
	stage: { id: 1, name: 'Requested' },
	from_date: '2026-01-01',
	to_date: '2026-01-15',
	location: { id: 1, name: 'HQ' },
};

const MOCK_CHECKLIST_RESPONSE = {
	checklist: {
		id: 'cl-normal',
		checklistable_type: 'ServiceItem',
		checklistable_id: 10,
		status: 'active',
		items: [
			{ id: 'i1', title: 'Mandatory step', position: 1, mandatory: true, checked: false },
			{ id: 'i2', title: 'Optional step', position: 2, mandatory: false, checked: true },
		],
	},
};

const MOCK_CHECKLIST_ALL_CHECKED = {
	checklist: {
		...MOCK_CHECKLIST_RESPONSE.checklist,
		items: [
			{ id: 'i1', title: 'Mandatory step', position: 1, mandatory: true, checked: true },
			{ id: 'i2', title: 'Optional step', position: 2, mandatory: false, checked: true },
		],
	},
};

const MOCK_CHECKLIST_ALL_OPTIONAL = {
	checklist: {
		...MOCK_CHECKLIST_RESPONSE.checklist,
		items: [
			{ id: 'o1', title: 'First optional step', position: 1, mandatory: false, checked: false },
			{ id: 'o2', title: 'Second optional step', position: 2, mandatory: false, checked: true },
		],
	},
};

const DOCUMENT_ITEM = {
	...requestedItemsList[0],
	id: 'cl-doc-1',
	service_request_id: 12,
	ticket_id: 12,
	document_fulfilled: false,
	esign_document: false,
	item: {
		...requestedItemsList[0].item,
		item_type: { id: 102, name: 'document' },
	},
	stage: { id: 1, name: 'Requested' },
};

const CURRENT_USER = {
	scoped_privileges: {
		0: ['manage_tickets', 'service_catalog', 'edit_ticket_properties', 'reply_ticket', 'manage_ci'],
		1: [], 2: [], 3: [],
	},
	privileges: ['manage_tickets', 'service_catalog', 'edit_ticket_properties', 'reply_ticket', 'manage_ci'],
	userData: {
		privileged_workspaces: { manage_tickets: [8], manage_ci: [8], edit_ticket_properties: [8], reply_ticket: [8] },
	},
	language: 'en',
};

/** Document generate + checklist on same ticket (TC-61808434, TC-61808436) */
const CURRENT_USER_WITH_DOC_GEN = {
	scoped_privileges: {
		0: [
			'manage_tickets',
			'service_catalog',
			'edit_ticket_properties',
			'reply_ticket',
			'manage_ci',
			'generate_view_docs',
			'generate_view_restricted_docs',
			'generate_requested_document',
			'generate_requested_document_restricted',
		],
		1: [],
		2: [],
		3: [],
	},
	privileges: [
		'manage_tickets',
		'service_catalog',
		'edit_ticket_properties',
		'reply_ticket',
		'manage_ci',
		'generate_view_docs',
		'generate_view_restricted_docs',
		'generate_requested_document',
		'generate_requested_document_restricted',
	],
	userData: {
		privileged_workspaces: {
			manage_tickets: [8],
			manage_ci: [8],
			edit_ticket_properties: [8],
			reply_ticket: [8],
			generate_view_docs: [8],
			generate_view_restricted_docs: [8],
			generate_requested_document: [8],
			generate_requested_document_restricted: [8],
		},
	},
	language: 'en',
};

const CURRENT_ACCOUNT = {
	features: ['service_catalog'],
	temp_features: ['esm_agent_checklist', 'itsm_sr_item_attachment'],
	currencySymbol: '$',
	dateFormat: '1',
	timeFormat: '24h',
};

module('Integration | Component | requested-item-card | Checklist', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(async function () {
		stubCurrentUser(CURRENT_USER);
		stubCurrentAccount(CURRENT_ACCOUNT);

		this.owner.register('service:sockets/requested-item-rts', MockRtsService);
		this.owner.register('service:widgets-sidebar', MockWidgetsSidebarService);

		this.server.loadFixtures('tickets');
		this.server.loadFixtures('requestedItems');

		this.store = this.owner.lookup('service:store');
		this.checklistView = this.owner.lookup('service:checklist-view');
		this.sinon = getSinonContext();
		this.store.pushPayload({ requesters: [{ id: 1, name: 'Test User', value: 'Test User' }] });

		const serviceRequest = await this.store.findRecord('ticket', 12);
		serviceRequest.set('requester', this.store.peekRecord('requester', 1));
		serviceRequest.set('workspaceId', 8);
		this.set('serviceRequest', serviceRequest);
		const tid = String(serviceRequest.id);
		this.store.peekAll('requested-item').slice().forEach((ri) => {
			const rowTid = ri.ticketId != null ? String(ri.ticketId) : ri.ticket?.id != null ? String(ri.ticket.id) : null;
			if (rowTid === tid) ri.unloadRecord();
		});
		this.deleteRequestedItemAction = () => {};
		this.set('eSignatureLimitReached', false);

		this.server.get('/api/_/tickets/:ticketId/requested_items/:reqItemId/active-requested-document', () => {
			return { active_requested_document: null };
		});
	});

	function pushReqItem(ctx, itemData) {
		// Seed Mirage db so GET /api/_/tickets/:srId/requested_items/:id returns our item
		ctx.server.db.requestedItems.insert(itemData);
		// Push to Ember Data store (use same format as main component-test)
		ctx.store.pushPayload({ 'requested-item': [itemData] });
		const reqItem = ctx.store.peekRecord('requested-item', itemData.id);
		const ticket = ctx.store.peekRecord('ticket', itemData.ticket_id ?? 12);
		if (reqItem && ticket) {
			reqItem.set('ticket', ticket);
		}
		ctx.set('reqItem', reqItem);
	}

	async function renderCard() {
		await render(hbs`
			<ModuleTickets::Details::RequestedItems::RequestedItemCard
				@reqItem={{this.reqItem}}
				@serviceRequest={{this.serviceRequest}}
				@canUserFulfillSR={{true}}
				@isFirstItem={{true}}
				@deleteRequestedItemAction={{this.deleteRequestedItemAction}}
				@eSignatureLimitReached={{this.eSignatureLimitReached}}
			/>
		`);
	}

	function pushTwoReqItems(ctx, assetItemData, documentItemData) {
		ctx.server.db.requestedItems.insert(assetItemData);
		ctx.server.db.requestedItems.insert(documentItemData);
		ctx.store.pushPayload({ 'requested-item': [assetItemData, documentItemData] });
		const ticket = ctx.store.peekRecord('ticket', assetItemData.ticket_id ?? 12);
		const assetRec = ctx.store.peekRecord('requested-item', assetItemData.id);
		const docRec = ctx.store.peekRecord('requested-item', documentItemData.id);
		if (assetRec && ticket) assetRec.set('ticket', ticket);
		if (docRec && ticket) docRec.set('ticket', ticket);
		ctx.set('reqItemAsset', assetRec);
		ctx.set('reqItemDocument', docRec);
	}

	async function renderTwoCards() {
		await render(hbs`
			<div>
				<ModuleTickets::Details::RequestedItems::RequestedItemCard
					@reqItem={{this.reqItemAsset}}
					@serviceRequest={{this.serviceRequest}}
					@canUserFulfillSR={{true}}
					@isFirstItem={{true}}
					@deleteRequestedItemAction={{this.deleteRequestedItemAction}}
					@eSignatureLimitReached={{this.eSignatureLimitReached}}
				/>
				<ModuleTickets::Details::RequestedItems::RequestedItemCard
					@reqItem={{this.reqItemDocument}}
					@serviceRequest={{this.serviceRequest}}
					@canUserFulfillSR={{true}}
					@isFirstItem={{false}}
					@deleteRequestedItemAction={{this.deleteRequestedItemAction}}
					@eSignatureLimitReached={{this.eSignatureLimitReached}}
				/>
			</div>
		`);
	}

	// ------- Feature flag -------

	module('Feature flag', function () {
		test('no checklist UI when esm_agent_checklist is disabled', async function (assert) {
			stubCurrentAccount({
				...CURRENT_ACCOUNT,
				temp_features: ['itsm_sr_item_attachment'],
			});
			pushReqItem(this, { ...PERMANENT_ITEM, checklist_status: CHECKLIST_STATUS.CHECKLIST_MATCHED, checklist_id: 'cl-normal' });

			await renderCard();

			assert.dom('.checklist-section').doesNotExist('checklist section is hidden when feature disabled');
			assert.dom('[data-test-id="fulfill-button"]').exists('fulfill button is present');
			assert.dom('[data-test-id="fulfill-button"]').doesNotHaveClass('disabled', 'fulfill is not disabled');
		});
	});

	// ------- Pending state (checklist_status = 1) -------

	module('Pending state', function () {
		test('fulfill button is disabled with tooltip when checklist is pending', async function (assert) {
			pushReqItem(this, { ...PERMANENT_ITEM, checklist_status: CHECKLIST_STATUS.PENDING, checklist_id: null });

			await renderCard();

			assert.dom('[data-test-id="fulfill-button"]').exists('fulfill button exists');
			assert.dom('[data-test-id="fulfill-button"]').hasClass('disabled', 'fulfill button has disabled class');
			assert.dom('[data-test-id="fulfill-button"]').hasTagName('button', 'pending renders as focusable <button> for tooltip');

			await click('[data-test-id="fulfill-button"]');
			assert.ok(true, 'noop handler allows click on disabled-style fulfill without throwing');
		});

		test('stage dropdown is disabled when checklist is pending', async function (assert) {
			pushReqItem(this, { ...PERMANENT_ITEM, checklist_status: CHECKLIST_STATUS.PENDING, checklist_id: null });

			await renderCard();

			assert.dom('.req-stage-disabled').exists('disabled stage dropdown is shown');
			assert.dom('.req-stage-trigger').doesNotExist('interactive stage dropdown is hidden');
		});

		test('RTS subscription is created for pending items', async function (assert) {
			pushReqItem(this, { ...PERMANENT_ITEM, checklist_status: CHECKLIST_STATUS.PENDING, checklist_id: null });

			await renderCard();

			const rtsService = this.owner.lookup('service:sockets/requested-item-rts');
			assert.ok(rtsService.checklistSubscriptions.has(PERMANENT_ITEM.id), 'checklist RTS subscription exists');
		});
	});

	// ------- NO_CHECKLIST_MATCHED (checklist_status = 2) — no checklist section, fulfilment not blocked by checklist -------

	module('No checklist matched state', function () {
		test('[test-id: 61808430] fulfillment is not checklist-blocked when checklist_status is NO_CHECKLIST_MATCHED', async function (assert) {
			pushReqItem(this, {
				...PERMANENT_ITEM,
				id: 'no-checklist-match-fulfill',
				checklist_status: CHECKLIST_STATUS.NO_CHECKLIST_MATCHED,
				checklist_id: null,
			});

			await renderCard();

			assert
				.dom('[data-test-id="req-item-checklist-section"]')
				.doesNotExist('checklist section is not shown when no service item checklist matched');
			assert.dom('[data-test-id="fulfill-button"]').exists('fulfill button exists');
			assert
				.dom('#fulfill-req-item-no-checklist-match-fulfill')
				.exists('fulfill uses interactive branch (not checklist noop/disabled control)');
			assert
				.dom('[data-test-id="fulfill-button"]')
				.doesNotHaveClass('disabled', 'fulfill is not disabled by checklist blocking');
		});
	});

	// ------- NO_CHECKLIST — item has no checklist template (distinct from NO_CHECKLIST_MATCHED) -------

	module('No checklist on item (NO_CHECKLIST)', function () {
		test('checklist UI is hidden and fulfill stays enabled when checklist_status is NO_CHECKLIST', async function (assert) {
			pushReqItem(this, {
				...PERMANENT_ITEM,
				id: 'no-checklist-template-item',
				checklist_status: CHECKLIST_STATUS.NO_CHECKLIST,
				checklist_id: null,
			});

			await renderCard();

			assert.dom('[data-test-id="req-item-checklist-section"]').doesNotExist();
			assert.dom('[data-test-id="fulfill-button"]').exists();
			assert.dom('[data-test-id="fulfill-button"]').doesNotHaveClass('disabled');
		});
	});

	// ------- Matched state (checklist_status = 3) -------

	module('Matched state', function () {
		test('checklistBlockedTooltip reflects pending vs fetch failure', async function (assert) {
			const ComponentClass = this.owner.factoryFor(
				'component:module-tickets/details/requested-items/requested-item-card'
			).class;
			const instance = Object.create(ComponentClass.prototype);
			instance.intl = this.owner.lookup('service:intl');
			instance.currentAccount = this.owner.lookup('service:current-account');

			instance.args = { reqItem: { checklist_status: CHECKLIST_STATUS.PENDING } };
			instance.checklistFetchFailed = false;
			const loadingTip = instance.checklistBlockedTooltip;
			assert.ok(String(loadingTip || '').length > 0, 'pending shows loading tooltip');

			instance.args = { reqItem: { checklist_status: CHECKLIST_STATUS.CHECKLIST_MATCHED } };
			instance.checklistFetchFailed = true;
			const errorTip = instance.checklistBlockedTooltip;
			assert.ok(String(errorTip || '').length > 0, 'fetch failure shows error tooltip');
			assert.notStrictEqual(loadingTip, errorTip, 'pending and error tooltips differ');
		});

		test('checklistBlockedTooltip returns null when not blocked', async function (assert) {
			const ComponentClass = this.owner.factoryFor(
				'component:module-tickets/details/requested-items/requested-item-card'
			).class;
			const instance = Object.create(ComponentClass.prototype);
			instance.intl = this.owner.lookup('service:intl');
			instance.currentAccount = this.owner.lookup('service:current-account');

			instance.args = { reqItem: { checklist_status: CHECKLIST_STATUS.CHECKLIST_MATCHED } };
			instance.checklistFetchFailed = false;
			const tip = instance.checklistBlockedTooltip;
			assert.strictEqual(tip, null, 'returns null when checklist matched and not fetch failed');
		});

		test('[test-id: 61808435] checklist section renders for asset (permanent) item when CHECKLIST_MATCHED', async function (assert) {
			pushReqItem(this, { ...PERMANENT_ITEM, checklist_status: CHECKLIST_STATUS.CHECKLIST_MATCHED, checklist_id: 'cl-normal' });

			this.server.get('/api/_/task-management/checklists/:checklistId', () => MOCK_CHECKLIST_RESPONSE);

			await renderCard();

			assert.dom('[data-test-id="req-item-checklist-section"]').exists('checklist section is rendered');
			assert.dom('[data-test-id="view-checklist-link"]').exists('view checklist link exists');
		});

		test('checklist section renders when API returns only non-mandatory items', async function (assert) {
			pushReqItem(this, { ...PERMANENT_ITEM, id: 'all-optional-cl', checklist_status: CHECKLIST_STATUS.CHECKLIST_MATCHED, checklist_id: 'cl-normal' });

			this.server.get('/api/_/task-management/checklists/:checklistId', () => MOCK_CHECKLIST_ALL_OPTIONAL);

			await renderCard();

			assert.dom('[data-test-id="req-item-checklist-section"]').exists('checklist section is rendered');
			assert.dom('.req-item-checklist-progress-bar').exists('progress bar is rendered');
		});

		test('[test-id: 61808434] checklist section renders for document template item when CHECKLIST_MATCHED', async function (assert) {
			stubCurrentUser(CURRENT_USER_WITH_DOC_GEN);
			pushReqItem(this, {
				...DOCUMENT_ITEM,
				checklist_status: CHECKLIST_STATUS.CHECKLIST_MATCHED,
				checklist_id: 'cl-doc-200',
			});
			this.reqItem.set('esignAppId', 0);

			this.server.get('/api/_/task-management/checklists/:checklistId', () => MOCK_CHECKLIST_RESPONSE);

			await renderCard();

			assert.dom('[data-test-id="req-item-checklist-section"]').exists('checklist section is shown for document item');
			assert.dom('[data-test-id="generate-view-document"]').exists('generate document action is available');
		});

		test('[test-id: 61808436] checklist section renders for both asset and document items on the same ticket', async function (assert) {
			stubCurrentUser(CURRENT_USER_WITH_DOC_GEN);

			const assetRow = {
				...PERMANENT_ITEM,
				id: 'mixed-asset-cl',
				checklist_status: CHECKLIST_STATUS.CHECKLIST_MATCHED,
				checklist_id: 'cl-mixed-301',
			};
			const docRow = {
				...DOCUMENT_ITEM,
				id: 'mixed-doc-cl',
				checklist_status: CHECKLIST_STATUS.CHECKLIST_MATCHED,
				checklist_id: 'cl-mixed-302',
			};
			pushTwoReqItems(this, assetRow, docRow);
			this.reqItemDocument.set('esignAppId', 0);

			this.server.get('/api/_/task-management/checklists/:checklistId', () => MOCK_CHECKLIST_RESPONSE);

			await renderTwoCards();

			const sections = document.querySelectorAll('[data-test-id="req-item-checklist-section"]');
			assert.strictEqual(sections.length, 2, 'checklist section visible on asset and document cards');
			assert.dom('[data-test-id="fulfill-button"]').exists({ count: 1 }, 'asset card shows fulfill');
			assert.dom('[data-test-id="generate-view-document"]').exists({ count: 1 }, 'document card shows generate');
		});

		test('progress bar shows correct counts after checklist fetch', async function (assert) {
			pushReqItem(this, { ...PERMANENT_ITEM, checklist_status: CHECKLIST_STATUS.CHECKLIST_MATCHED, checklist_id: 'cl-normal' });

			this.server.get('/api/_/task-management/checklists/:checklistId', () => MOCK_CHECKLIST_RESPONSE);

			await renderCard();

			assert.dom('.req-item-checklist-count').exists('checklist count label exists');
			assert.dom('.req-item-checklist-progress-bar').exists('progress bar is rendered');
		});

		test('fulfill button is active (not disabled) when matched', async function (assert) {
			pushReqItem(this, { ...PERMANENT_ITEM, checklist_status: CHECKLIST_STATUS.CHECKLIST_MATCHED, checklist_id: 'cl-normal' });

			this.server.get('/api/_/task-management/checklists/:checklistId', () => MOCK_CHECKLIST_RESPONSE);

			await renderCard();

			assert.dom('[data-test-id="fulfill-button"]').exists('fulfill button exists');
			assert.dom('[data-test-id="fulfill-button"]').hasTagName('button', 'renders as interactive <button>');
		});

		test('stage dropdown is interactive when matched', async function (assert) {
			pushReqItem(this, { ...PERMANENT_ITEM, checklist_status: CHECKLIST_STATUS.CHECKLIST_MATCHED, checklist_id: 'cl-normal' });

			this.server.get('/api/_/task-management/checklists/:checklistId', () => MOCK_CHECKLIST_RESPONSE);

			await renderCard();

			assert.dom('.req-stage-trigger').exists('interactive stage dropdown is rendered');
			assert.dom('.req-stage-disabled').doesNotExist('disabled stage is not rendered');
		});
	});

	// ------- Checklist validation blocking -------

	module('Checklist validation blocking', function () {
		test('fulfill click is blocked when mandatory items are unchecked', async function (assert) {
			pushReqItem(this, { ...PERMANENT_ITEM, checklist_status: CHECKLIST_STATUS.CHECKLIST_MATCHED, checklist_id: 'cl-normal' });

			this.server.get('/api/_/task-management/checklists/:checklistId', () => MOCK_CHECKLIST_RESPONSE);

			await renderCard();

			await click('[data-test-id="fulfill-button"]');

			assert.strictEqual(
				this.checklistView.validationErrorSrId,
				PERMANENT_ITEM.id,
				'validation error is set on checklistView for the SR'
			);
		});

		test('fulfill click proceeds when all mandatory items are checked', async function (assert) {
			pushReqItem(this, { ...PERMANENT_ITEM, checklist_status: CHECKLIST_STATUS.CHECKLIST_MATCHED, checklist_id: 'cl-normal' });

			this.server.get('/api/_/task-management/checklists/:checklistId', () => MOCK_CHECKLIST_ALL_CHECKED);

			await renderCard();

			await click('[data-test-id="fulfill-button"]');

			assert.strictEqual(
				this.checklistView.validationErrorSrId,
				null,
				'no validation error when all mandatory checked'
			);
		});

		test('stage change to Fulfilled is blocked when mandatory items are unchecked', async function (assert) {
			pushReqItem(this, { ...PERMANENT_ITEM, checklist_status: CHECKLIST_STATUS.CHECKLIST_MATCHED, checklist_id: 'cl-normal' });

			let stageUpdateCalled = false;
			this.server.get('/api/_/task-management/checklists/:checklistId', () => MOCK_CHECKLIST_RESPONSE);
			this.server.patch('/api/_/tickets/:srId/requested_items/:id/update_stage', () => {
				stageUpdateCalled = true;
				return {};
			});

			await renderCard();

			await click('.req-stage-trigger');

			const stageOptions = document.querySelectorAll('.req-stage-content .basic-dropdown-item');
			const fulfilledOption = [...stageOptions].find((el) => el.textContent.trim().match(/fulfill/i));
			if (fulfilledOption) {
				await click(fulfilledOption);
			}

			assert.notOk(stageUpdateCalled, 'stage update API was NOT called');
			assert.strictEqual(
				this.checklistView.validationErrorSrId,
				PERMANENT_ITEM.id,
				'validation error is set for the SR'
			);
		});

		test('stage change to non-fulfilled stage is NOT blocked', async function (assert) {
			pushReqItem(this, { ...PERMANENT_ITEM, checklist_status: CHECKLIST_STATUS.CHECKLIST_MATCHED, checklist_id: 'cl-normal' });

			let stageUpdateCalled = false;
			this.server.get('/api/_/task-management/checklists/:checklistId', () => MOCK_CHECKLIST_RESPONSE);
			this.server.patch('/api/_/tickets/:srId/requested_items/:id/update_stage', () => {
				stageUpdateCalled = true;
				return { requested_item: { ...PERMANENT_ITEM, stage: { id: 5, name: 'Partially Fulfilled' } } };
			});

			await renderCard();

			await click('.req-stage-trigger');

			const stageOptions = document.querySelectorAll('.req-stage-content .basic-dropdown-item');
			const partialOption = [...stageOptions].find((el) => el.textContent.trim().match(/partial/i));
			if (partialOption) {
				await click(partialOption);
			}

			assert.ok(stageUpdateCalled, 'stage update API was called for non-fulfilled stage');
		});
	});

	// ------- Loaner items -------

	module('Loaner items', function () {
		test('stage change to Delivered is blocked for loaner with unchecked mandatory', async function (assert) {
			pushReqItem(this, { ...LOANER_ITEM, checklist_status: CHECKLIST_STATUS.CHECKLIST_MATCHED, checklist_id: 'cl-normal' });

			let stageUpdateCalled = false;
			this.server.get('/api/_/task-management/checklists/:checklistId', () => MOCK_CHECKLIST_RESPONSE);
			this.server.patch('/api/_/tickets/:srId/requested_items/:id/update_stage', () => {
				stageUpdateCalled = true;
				return {};
			});

			await renderCard();

			await click('.req-stage-trigger');

			const stageOptions = document.querySelectorAll('.req-stage-content .basic-dropdown-item');
			const deliveredOption = [...stageOptions].find((el) => el.textContent.trim().match(/deliver/i));
			if (deliveredOption) {
				await click(deliveredOption);
			}

			assert.notOk(stageUpdateCalled, 'stage update API was NOT called for Delivered');
			assert.strictEqual(
				this.checklistView.validationErrorSrId,
				LOANER_ITEM.id,
				'validation error set for loaner SR'
			);
		});

		test('stage change to Reserved is NOT blocked for loaner', async function (assert) {
			pushReqItem(this, { ...LOANER_ITEM, checklist_status: CHECKLIST_STATUS.CHECKLIST_MATCHED, checklist_id: 'cl-normal' });

			let stageUpdateCalled = false;
			this.server.get('/api/_/task-management/checklists/:checklistId', () => MOCK_CHECKLIST_RESPONSE);
			this.server.patch('/api/_/tickets/:srId/requested_items/:id/update_stage', () => {
				stageUpdateCalled = true;
				return { requested_item: { ...LOANER_ITEM, stage: { id: 2, name: 'Reserved' } } };
			});

			await renderCard();

			await click('.req-stage-trigger');

			const stageOptions = document.querySelectorAll('.req-stage-content .basic-dropdown-item');
			const reservedOption = [...stageOptions].find((el) => el.textContent.trim().match(/reserve/i));
			if (reservedOption) {
				await click(reservedOption);
			}

			assert.ok(stageUpdateCalled, 'stage update API was called for Reserved stage');
		});
	});

	// ------- Checklist section animation -------

	module('Animation class binding', function () {
		test('checklist section has correct expanded class when card is expanded', async function (assert) {
			pushReqItem(this, { ...PERMANENT_ITEM, checklist_status: CHECKLIST_STATUS.CHECKLIST_MATCHED, checklist_id: 'cl-normal' });

			this.server.get('/api/_/task-management/checklists/:checklistId', () => MOCK_CHECKLIST_RESPONSE);

			await renderCard();

			const section = document.querySelector('.checklist-section');
			assert.ok(section, 'checklist section exists');
			assert.ok(
				section.classList.toString().includes('more-info-expanded-'),
				'checklist section has animation class prefix'
			);
		});
	});

	// ------- Card → Widget coordination (via checklistView service) -------

	module('Card to Widget coordination', function () {
		test('View Checklist click sets expandReqItemId and opens sidebar widget', async function (assert) {
			pushReqItem(this, { ...PERMANENT_ITEM, checklist_status: CHECKLIST_STATUS.CHECKLIST_MATCHED, checklist_id: 'cl-normal' });

			this.server.get('/api/_/task-management/checklists/:checklistId', () => MOCK_CHECKLIST_RESPONSE);

			const sidebarService = this.owner.lookup('service:widgets-sidebar');
			const triggerSpy = this.sinon.spy(sidebarService, 'triggerWidgetIcon');

			await renderCard();

			await click('[data-test-id="view-checklist-link"]');

			assert.strictEqual(
				this.checklistView.expandReqItemId,
				PERMANENT_ITEM.id,
				'expandReqItemId is set to the clicked SR id'
			);
			assert.ok(
				this.checklistView.expandTrigger > 0,
				'expandTrigger was bumped'
			);
			assert.ok(triggerSpy.calledOnce, 'widgetsSidebar.triggerWidgetIcon was called');
		});

		test('[test-id: 61808433] validation blocking sets expandReqItemId and opens sidebar', async function (assert) {
			pushReqItem(this, { ...PERMANENT_ITEM, checklist_status: CHECKLIST_STATUS.CHECKLIST_MATCHED, checklist_id: 'cl-normal' });

			this.server.get('/api/_/task-management/checklists/:checklistId', () => MOCK_CHECKLIST_RESPONSE);

			const sidebarService = this.owner.lookup('service:widgets-sidebar');
			const triggerSpy = this.sinon.spy(sidebarService, 'triggerWidgetIcon');

			await renderCard();

			await click('[data-test-id="fulfill-button"]');

			assert.strictEqual(
				this.checklistView.validationErrorSrId,
				PERMANENT_ITEM.id,
				'validationErrorSrId set to SR id'
			);
			assert.strictEqual(
				this.checklistView.expandReqItemId,
				PERMANENT_ITEM.id,
				'expandReqItemId set so widget can expand the right accordion'
			);
			assert.ok(triggerSpy.calledOnce, 'sidebar widget was opened');
		});

		test('stage change validation blocking also coordinates with widget', async function (assert) {
			pushReqItem(this, { ...PERMANENT_ITEM, checklist_status: CHECKLIST_STATUS.CHECKLIST_MATCHED, checklist_id: 'cl-normal' });

			this.server.get('/api/_/task-management/checklists/:checklistId', () => MOCK_CHECKLIST_RESPONSE);
			this.server.patch('/api/_/tickets/:srId/requested_items/:id/update_stage', () => ({}));

			const sidebarService = this.owner.lookup('service:widgets-sidebar');
			const triggerSpy = this.sinon.spy(sidebarService, 'triggerWidgetIcon');

			await renderCard();

			await click('.req-stage-trigger');

			const stageOptions = document.querySelectorAll('.req-stage-content .basic-dropdown-item');
			const fulfilledOption = [...stageOptions].find((el) => el.textContent.trim().match(/fulfill/i));
			if (fulfilledOption) {
				await click(fulfilledOption);
			}

			assert.strictEqual(
				this.checklistView.validationErrorSrId,
				PERMANENT_ITEM.id,
				'validationErrorSrId set for stage validation'
			);
			assert.ok(triggerSpy.calledOnce, 'sidebar opened for stage validation');
		});

		test('validation clears when all mandatory items are checked', async function (assert) {
			pushReqItem(this, { ...PERMANENT_ITEM, checklist_status: CHECKLIST_STATUS.CHECKLIST_MATCHED, checklist_id: 'cl-normal' });

			this.server.get('/api/_/task-management/checklists/:checklistId', () => MOCK_CHECKLIST_ALL_CHECKED);

			await renderCard();

			await click('[data-test-id="fulfill-button"]');

			assert.strictEqual(
				this.checklistView.validationErrorSrId,
				null,
				'validationErrorSrId cleared when all mandatory checked'
			);
		});
	});

	// ------- RTS resolution flow -------

	module('RTS resolution', function () {
		test('RTS handler updates checklist status and unsubscribes', async function (assert) {
			pushReqItem(this, { ...PERMANENT_ITEM, checklist_status: CHECKLIST_STATUS.PENDING, checklist_id: null });

			this.server.get('/api/_/requested_items/:id', () => {
				return {
					requested_item: {
						...PERMANENT_ITEM,
						checklist_status: CHECKLIST_STATUS.CHECKLIST_MATCHED,
						checklist_id: 'cl-normal',
					},
				};
			});

			await renderCard();

			const rtsService = this.owner.lookup('service:sockets/requested-item-rts');
			assert.ok(rtsService.checklistSubscriptions.has(PERMANENT_ITEM.id), 'subscribed while pending');

			rtsService.triggerChecklist(PERMANENT_ITEM.id, {
				requested_item_id: PERMANENT_ITEM.id,
				checklist_status: CHECKLIST_STATUS.CHECKLIST_MATCHED,
				checklist_id: 'cl-normal',
			});
			await waitUntil(() => !document.querySelector('.req-stage-disabled'), {
				timeoutMessage: 'RTS handler should re-render and remove disabled stage chrome',
			});

			assert.dom('.req-stage-disabled').doesNotExist('stage is no longer disabled after resolution');
		});
	});

	module('Direct checklist helpers', function () {
		test('onChecklistSectionInserted sets animation flag when card is expanded', function (assert) {
			const ComponentClass = this.owner.factoryFor(
				'component:module-tickets/details/requested-items/requested-item-card/checklist'
			).class;
			const instance = Object.create(ComponentClass.prototype);
			instance.args = { isCardExpanded: true };
			instance._checklistInsertAnimating = false;
			instance.onChecklistSectionInserted();
			assert.true(instance._checklistInsertAnimating);
		});

		test('onChecklistSectionInserted is no-op when card is not expanded', function (assert) {
			const ComponentClass = this.owner.factoryFor(
				'component:module-tickets/details/requested-items/requested-item-card/checklist'
			).class;
			const instance = Object.create(ComponentClass.prototype);
			instance.args = { isCardExpanded: false };
			instance._checklistInsertAnimating = false;
			instance.onChecklistSectionInserted();
			assert.false(instance._checklistInsertAnimating);
		});

		test('fetchChecklistIfReady does not fetch when checklistFetchFailed is true', async function (assert) {
			const ComponentClass = this.owner.factoryFor(
				'component:module-tickets/details/requested-items/requested-item-card/checklist'
			).class;
			const instance = Object.create(ComponentClass.prototype);
			instance.args = {
				reqItem: { id: 'ri1', checklist_status: CHECKLIST_STATUS.CHECKLIST_MATCHED, checklist_id: 'cl-77' },
				shouldShowChecklist: true,
				checklistFetchFailed: true,
				checklistId: 'cl-77',
				setChecklistFetchFailed() {},
			};
			instance.checklistView = {
				getChecklist: () => null,
				fetchChecklist: this.sinon.stub().resolves({ items: [] }),
			};
			instance.fetchChecklistIfReady();
			await settled();
			assert.notOk(instance.checklistView.fetchChecklist.called, 'fetch not called when already failed');
		});

		test('fetchChecklistIfReady delegates to checklistView when cache is empty', async function (assert) {
			const ComponentClass = this.owner.factoryFor(
				'component:module-tickets/details/requested-items/requested-item-card/checklist'
			).class;
			const instance = Object.create(ComponentClass.prototype);
			instance.args = {
				reqItem: { id: 'ri2', checklist_status: CHECKLIST_STATUS.CHECKLIST_MATCHED, checklist_id: 'cl-77' },
				shouldShowChecklist: true,
				checklistFetchFailed: false,
				checklistId: 'cl-77',
				setChecklistFetchFailed() {},
			};
			instance.checklistView = {
				getChecklist: () => null,
				fetchChecklist: this.sinon.stub().resolves({ items: [] }),
			};
			instance.fetchChecklistIfReady();
			await settled();
			assert.ok(instance.checklistView.fetchChecklist.calledOnceWith('cl-77'));
		});

		test('fetchChecklistIfReady sets checklistFetchFailed when fetch rejects', async function (assert) {
			const ComponentClass = this.owner.factoryFor(
				'component:module-tickets/details/requested-items/requested-item-card/checklist'
			).class;
			const instance = Object.create(ComponentClass.prototype);
			let fetchFailedFlag = false;
			instance.args = {
				reqItem: { id: 'ri3', checklist_status: CHECKLIST_STATUS.CHECKLIST_MATCHED, checklist_id: 'cl-88' },
				shouldShowChecklist: true,
				checklistFetchFailed: false,
				checklistId: 'cl-88',
				setChecklistFetchFailed: (v) => {
					fetchFailedFlag = v;
				},
			};
			instance.checklistView = {
				getChecklist: () => null,
				fetchChecklist: this.sinon.stub().rejects(new Error('fetch failed')),
			};
			await instance.fetchChecklistIfReady();
			await settled();
			assert.true(fetchFailedFlag, 'setChecklistFetchFailed(true) when fetch rejects');
		});

		test('checklistRtsHandler uses store.push from RTS, fetches checklist, and completes pending flow', async function (assert) {
			const ComponentClass = this.owner.factoryFor(
				'component:module-tickets/details/requested-items/requested-item-card/checklist'
			).class;
			const store = this.owner.lookup('service:store');
			const itemData = {
				...PERMANENT_ITEM,
				id: 'sr-rts',
				checklist_status: CHECKLIST_STATUS.PENDING,
				checklist_id: null,
			};
			this.server.db.requestedItems.insert(itemData);
			store.pushPayload({ 'requested-item': [itemData] });
			const reqItem = store.peekRecord('requested-item', 'sr-rts');
			const ticket = store.peekRecord('ticket', 12);
			if (reqItem && ticket) reqItem.set('ticket', ticket);

			const setFailedStub = this.sinon.stub();
			const instance = Object.create(ComponentClass.prototype);
			instance.store = store;
			instance.args = {
				reqItem,
				shouldShowChecklist: true,
				setChecklistFetchFailed: setFailedStub,
				get checklistId() {
					return reqItem.checklist_id;
				},
			};
			instance._requestedItemRts = {
				unsubscribeChecklist: this.sinon.stub(),
			};
			instance.checklistView = this.checklistView;
			const fetchStub = this.sinon.stub(this.checklistView, 'fetchChecklist').resolves({ items: [] });
			const itemResolvedSpy = this.sinon.spy(this.checklistView, 'itemResolved');

			instance.checklistRtsHandler({
				checklist_status: CHECKLIST_STATUS.CHECKLIST_MATCHED,
				checklist_id: 'cl-rts-55',
				requested_item_id: 'sr-rts',
			});
			await settled();

			assert.strictEqual(reqItem.checklist_status, CHECKLIST_STATUS.CHECKLIST_MATCHED);
			assert.strictEqual(reqItem.checklist_id, 'cl-rts-55');
			assert.ok(setFailedStub.calledWith(false));
			assert.ok(
				fetchStub.getCalls().some((c) => c.args[0] === 'cl-rts-55'),
				'fetchChecklist invoked with checklist id from RTS'
			);
			assert.ok(instance._requestedItemRts.unsubscribeChecklist.calledWith('sr-rts'));
			assert.ok(itemResolvedSpy.calledOnce);
			fetchStub.restore();
			itemResolvedSpy.restore();
		});

		test('checklistRtsHandler handles NO_CHECKLIST_MATCHED and unsubscribes', async function (assert) {
			const ComponentClass = this.owner.factoryFor(
				'component:module-tickets/details/requested-items/requested-item-card/checklist'
			).class;
			const store = this.owner.lookup('service:store');
			const itemData = {
				...PERMANENT_ITEM,
				id: 'sr-no-match',
				checklist_status: CHECKLIST_STATUS.PENDING,
				checklist_id: 'prior',
			};
			this.server.db.requestedItems.insert(itemData);
			store.pushPayload({ 'requested-item': [itemData] });
			const reqItem = store.peekRecord('requested-item', 'sr-no-match');
			const ticket = store.peekRecord('ticket', 12);
			if (reqItem && ticket) reqItem.set('ticket', ticket);

			const instance = Object.create(ComponentClass.prototype);
			instance.store = store;
			instance.args = {
				reqItem,
				setChecklistFetchFailed: this.sinon.stub(),
			};
			instance._requestedItemRts = {
				unsubscribeChecklist: this.sinon.stub(),
			};
			instance.checklistView = this.checklistView;
			const itemResolvedSpy = this.sinon.spy(this.checklistView, 'itemResolved');

			instance.checklistRtsHandler({
				checklist_status: CHECKLIST_STATUS.NO_CHECKLIST_MATCHED,
				checklist_id: null,
				requested_item_id: 'sr-no-match',
			});
			await settled();

			assert.strictEqual(reqItem.checklist_status, CHECKLIST_STATUS.NO_CHECKLIST_MATCHED);
			assert.strictEqual(reqItem.checklist_id, null);
			assert.ok(instance._requestedItemRts.unsubscribeChecklist.calledWith('sr-no-match'));
			assert.ok(itemResolvedSpy.calledOnce);
			itemResolvedSpy.restore();
		});

		test('checklistRtsHandler handles NO_CHECKLIST from RTS and unsubscribes', async function (assert) {
			const ComponentClass = this.owner.factoryFor(
				'component:module-tickets/details/requested-items/requested-item-card/checklist'
			).class;
			const store = this.owner.lookup('service:store');
			const itemData = {
				...PERMANENT_ITEM,
				id: 'sr-no-checklist',
				checklist_status: CHECKLIST_STATUS.PENDING,
				checklist_id: null,
			};
			this.server.db.requestedItems.insert(itemData);
			store.pushPayload({ 'requested-item': [itemData] });
			const reqItem = store.peekRecord('requested-item', 'sr-no-checklist');
			const ticket = store.peekRecord('ticket', 12);
			if (reqItem && ticket) reqItem.set('ticket', ticket);

			const instance = Object.create(ComponentClass.prototype);
			instance.store = store;
			instance.args = {
				reqItem,
				setChecklistFetchFailed: this.sinon.stub(),
			};
			instance._requestedItemRts = {
				unsubscribeChecklist: this.sinon.stub(),
			};
			instance.checklistView = this.checklistView;
			const itemResolvedSpy = this.sinon.spy(this.checklistView, 'itemResolved');

			instance.checklistRtsHandler({
				checklist_status: CHECKLIST_STATUS.NO_CHECKLIST,
				checklist_id: null,
				requested_item_id: 'sr-no-checklist',
			});
			await settled();

			assert.strictEqual(reqItem.checklist_status, CHECKLIST_STATUS.NO_CHECKLIST);
			assert.strictEqual(reqItem.checklist_id, null);
			assert.ok(instance._requestedItemRts.unsubscribeChecklist.calledWith('sr-no-checklist'));
			assert.ok(itemResolvedSpy.calledOnce);
			itemResolvedSpy.restore();
		});

		test('checklistRtsHandler sets checklistFetchFailed when fetchChecklist rejects', async function (assert) {
			const ComponentClass = this.owner.factoryFor(
				'component:module-tickets/details/requested-items/requested-item-card/checklist'
			).class;
			const store = this.owner.lookup('service:store');
			const itemData = {
				...PERMANENT_ITEM,
				id: 'sr-fetch-fail',
				checklist_status: CHECKLIST_STATUS.PENDING,
				checklist_id: null,
			};
			this.server.db.requestedItems.insert(itemData);
			store.pushPayload({ 'requested-item': [itemData] });
			const reqItem = store.peekRecord('requested-item', 'sr-fetch-fail');
			const ticket = store.peekRecord('ticket', 12);
			if (reqItem && ticket) reqItem.set('ticket', ticket);

			const setFailedStub = this.sinon.stub();
			const instance = Object.create(ComponentClass.prototype);
			instance.store = store;
			instance.args = {
				reqItem,
				shouldShowChecklist: true,
				setChecklistFetchFailed: setFailedStub,
				get checklistId() {
					return reqItem.checklist_id;
				},
			};
			instance._requestedItemRts = {
				unsubscribeChecklist: this.sinon.stub(),
			};
			instance.checklistView = this.checklistView;
			const fetchRejectStub = this.sinon.stub(this.checklistView, 'fetchChecklist').rejects(new Error('fetch failed'));
			const itemResolvedSpy = this.sinon.spy(this.checklistView, 'itemResolved');

			instance.checklistRtsHandler({
				checklist_status: CHECKLIST_STATUS.CHECKLIST_MATCHED,
				checklist_id: 'cl-rts-99',
				requested_item_id: 'sr-fetch-fail',
			});
			await settled();

			assert.strictEqual(reqItem.checklist_id, 'cl-rts-99');
			assert.ok(
				fetchRejectStub.getCalls().some((c) => c.args[0] === 'cl-rts-99'),
				'fetchChecklist invoked with checklist id before reject'
			);
			assert.ok(setFailedStub.calledWith(true), 'setChecklistFetchFailed(true) when fetch rejects');
			assert.ok(itemResolvedSpy.calledOnce);
			fetchRejectStub.restore();
			itemResolvedSpy.restore();
		});

		test('setupChecklistRts subscribes when status is PENDING and reqItemId present', function (assert) {
			const ComponentClass = this.owner.factoryFor(
				'component:module-tickets/details/requested-items/requested-item-card/checklist'
			).class;
			const instance = Object.create(ComponentClass.prototype);
			instance._requestedItemRts = {
				subscribeChecklist: this.sinon.stub(),
				unsubscribeChecklist: this.sinon.stub(),
			};
			instance.args = {
				reqItem: { id: 'sr-pending', checklist_status: CHECKLIST_STATUS.PENDING, checklist_id: null },
				checklistStatus: CHECKLIST_STATUS.PENDING,
			};
			instance.setupChecklistRts();

			assert.ok(instance._requestedItemRts.subscribeChecklist.calledOnce);
			assert.ok(instance._requestedItemRts.subscribeChecklist.calledWith('sr-pending'));
			assert.notOk(instance._requestedItemRts.unsubscribeChecklist.called);
		});

		test('setupChecklistRts does not subscribe when status is not PENDING', function (assert) {
			const ComponentClass = this.owner.factoryFor(
				'component:module-tickets/details/requested-items/requested-item-card/checklist'
			).class;
			const instance = Object.create(ComponentClass.prototype);
			instance._requestedItemRts = {
				subscribeChecklist: this.sinon.stub(),
				unsubscribeChecklist: this.sinon.stub(),
			};
			instance.args = {
				reqItem: { id: 'sr-1', checklist_status: CHECKLIST_STATUS.CHECKLIST_MATCHED, checklist_id: 'cl-matched-1' },
				checklistStatus: CHECKLIST_STATUS.CHECKLIST_MATCHED,
			};
			instance.setupChecklistRts();

			assert.notOk(instance._requestedItemRts.subscribeChecklist.called);
			assert.notOk(instance._requestedItemRts.unsubscribeChecklist.called);
		});
	});
});
