import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';
import { render, click, waitUntil } from '@ember/test-helpers';
import Service from '@ember/service';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { CHECKLIST_STATUS } from 'freshservice/constants/service-requests/common';

class MockWidgetsSidebar extends Service {
	triggerWidgetIcon() {}
}

class MockRequestedItemRts extends Service {
	subscribeChecklist() {}

	unsubscribeChecklist() {}
}

const DEFAULT_CHECKLIST_DISPLAY_ID = 'CLT-999';

const MATCHED_REQ_ITEM = (id, checklistId = DEFAULT_CHECKLIST_DISPLAY_ID) => ({
	id,
	checklist_id: checklistId,
	checklist_status: CHECKLIST_STATUS.CHECKLIST_MATCHED,
	reload: async () => {},
});

module('Integration | Component | module-tickets/details/requested-items/requested-item-card/checklist', function (hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(function () {
		this.sinon = getSinonContext();
		this.owner.register('service:widgets-sidebar', MockWidgetsSidebar);
		this.owner.register('service:sockets/requested-item-rts', MockRequestedItemRts);
		this.checklistView = this.owner.lookup('service:checklist-view');
		this.set('items', [
			{ id: 'a', checked: true, mandatory: false },
			{ id: 'b', checked: false, mandatory: false },
		]);
		this.sinon.stub(this.checklistView, 'getChecklist').callsFake((checklistId) =>
			checklistId === DEFAULT_CHECKLIST_DISPLAY_ID ? { items: this.items } : null
		);
		this.set('reqItem', MATCHED_REQ_ITEM('sr-1'));
		this.set('checklistId', DEFAULT_CHECKLIST_DISPLAY_ID);
		this.set('checklistStatus', CHECKLIST_STATUS.CHECKLIST_MATCHED);
		this.set('checklistData', this.checklistView.getChecklist(DEFAULT_CHECKLIST_DISPLAY_ID));
		this.set('isCardExpanded', true);
		this.set('checklistWidgetSyncDisabled', false);
		this.set('checklistFetchFailed', false);
		this.set('setChecklistFetchFailed', () => {});
	});

	const checklistTemplate = hbs`
		<ModuleTickets::Details::RequestedItems::RequestedItemCard::Checklist
			@reqItem={{this.reqItem}}
			@checklistId={{this.checklistId}}
			@checklistStatus={{this.checklistStatus}}
			@checklistData={{this.checklistData}}
			@shouldShowChecklist={{true}}
			@isCardExpanded={{this.isCardExpanded}}
			@checklistWidgetSyncDisabled={{this.checklistWidgetSyncDisabled}}
			@checklistFetchFailed={{this.checklistFetchFailed}}
			@setChecklistFetchFailed={{this.setChecklistFetchFailed}}
		/>
	`;

	test('it renders progress from checklist items', async function (assert) {
		await render(checklistTemplate);
		assert.dom('[data-test-id="req-item-checklist-section"]').exists();
		assert.dom('.req-item-checklist-count').exists();
		assert.dom('.req-item-checklist-progress-bar').hasAttribute('aria-valuenow', '50');
	});

	test('does not render checklist body until fetchChecklist populates cache', async function (assert) {
		this.checklistView.getChecklist.restore();
		this.set('checklistData', null);
		let releaseFetch;
		const fetchDone = new Promise((resolve) => {
			releaseFetch = resolve;
		});
		this.sinon.stub(this.checklistView, 'fetchChecklist').callsFake(async (checklistId) => {
			await fetchDone;
			const data = {
				items: [
					{ id: 'a', checked: true, mandatory: false },
					{ id: 'b', checked: false, mandatory: false },
				],
			};
			this.checklistView._checklistCache.set(checklistId, data);
			this.checklistView.checklistCacheVersion += 1;
			this.set('checklistData', data);
			return data;
		});

		await render(checklistTemplate);
		assert.dom('[data-test-id="req-item-checklist-section"]').doesNotExist();

		releaseFetch();
		await waitUntil(() => document.querySelector('[data-test-id="req-item-checklist-section"]'), {
			timeoutMessage: 'checklist section should appear after fetchChecklist resolves and cache updates',
		});
		assert.dom('[data-test-id="req-item-checklist-section"]').exists();
		assert.dom('.req-item-checklist-progress-bar').hasAttribute('aria-valuenow', '50');
	});

	test('[test-id: 61808379] onViewChecklist requests checklist expansion and opens sidebar with checklist widget params', async function (assert) {
		this.set('reqItem', MATCHED_REQ_ITEM(99));
		const requestSpy = this.sinon.spy(this.checklistView, 'requestViewChecklist');
		const sidebar = this.owner.lookup('service:widgets-sidebar');
		const sidebarSpy = this.sinon.spy(sidebar, 'triggerWidgetIcon');

		await render(checklistTemplate);

		await click('[data-test-id="view-checklist-link"]');

		assert.ok(requestSpy.calledOnceWith(99), 'checklistView receives SR id to expand');
		assert.ok(sidebarSpy.calledOnce, 'sidebar opens for checklist widget');
		assert.deepEqual(
			sidebarSpy.firstCall.args[0],
			{
				id: 'checklistWidget',
				widgetId: 'ticket-checklist-widget',
				isAccordion: true,
			},
			'triggerWidgetIcon uses checklist widget routing'
		);
		requestSpy.restore();
		sidebarSpy.restore();
	});

	test('view checklist is a no-op when reqItemId is missing', async function (assert) {
		this.set('reqItem', { ...MATCHED_REQ_ITEM('x'), id: null });
		const requestSpy = this.sinon.spy(this.checklistView, 'requestViewChecklist');

		await render(checklistTemplate);

		assert.dom('[data-test-id="view-checklist-link"]').doesNotExist();
		assert.notOk(requestSpy.called);
		requestSpy.restore();
	});

	test('progressPercentage returns 0 when checklistItems is empty', async function (assert) {
		this.set('items', []);
		this.set('checklistData', this.checklistView.getChecklist(DEFAULT_CHECKLIST_DISPLAY_ID));
		await render(checklistTemplate);
		assert.dom('.req-item-checklist-progress-bar').hasAttribute('aria-valuenow', '0');
	});

	test('progressPercentage returns 100 when all items are checked', async function (assert) {
		this.set('items', [
			{ id: 'a', checked: true, mandatory: false },
			{ id: 'b', checked: true, mandatory: false },
		]);
		this.set('checklistData', this.checklistView.getChecklist(DEFAULT_CHECKLIST_DISPLAY_ID));
		await render(checklistTemplate);
		assert.dom('.req-item-checklist-progress-bar').hasAttribute('aria-valuenow', '100');
	});

	test('[test-id: 61808427] when checklistFetchFailed is true, shows fetch error region and hides progress UI', async function (assert) {
		this.set('checklistFetchFailed', true);
		await render(checklistTemplate);

		assert.dom('[data-test-id="req-item-checklist-fetch-error"]').exists();
		assert.dom('.req-item-checklist-error-message').exists();
		assert.dom('[data-test-id="req-item-checklist-section"]').doesNotExist();
		assert.dom('.req-item-checklist-progress-bar').doesNotExist();
	});
});
