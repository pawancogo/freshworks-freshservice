import Service from '@ember/service';
import { sendEvent } from "@ember/object/events";
import { A } from '@ember/array';
import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { click } from '@ember/test-helpers';
import sinon from 'sinon';
import { setupTranslations } from 'freshservice/tests/lib/intl';

// Mocks
class MockSocketsTicketAutoRefreshRtsService extends Service {
	createdTickets = A([]);
	updatedTickets = A([]);
	initializeRTSConnection = sinon.spy();
	closeRTSConnection = sinon.stub();
	updateFilters = sinon.spy();
	resetTickets = sinon.spy();
}
const MOCK_VIEW_1 = { id: 'new_and_my_open', name: 'New & My Open Tickets' /* , ... */ };
const MOCK_VIEW_2 = { id: 'all_tickets', name: 'All Tickets' /* , ... */ };

// Utils
const getNotificationText = (el) => {
	let sections = [...el.querySelectorAll('.notification-section')];
	let text = sections.reduce((result, section) => {
		[...section.children].forEach((el) => result.push(el.textContent.trim()));
		return result;
	}, []).join(' ').trim();

	return text;
}
async function renderComponent() {
	await render(hbs`<ModuleTickets::List::AutoRefresh
			@onAutoRefreshReload	=	{{this.onAutoRefreshReload}}
			@onTicketsUpdated			=	{{this.onTicketAutoUpdated}}
			@selectedView					=	{{this.selectedView}}
		/>`);
}

// Test module
module('Integration | Component | module-tickets/list/auto-refresh', function(hooks) {
  setupRenderingTest(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function () {
		this.owner.register('service:sockets.ticket-list-auto-refresh-rts', MockSocketsTicketAutoRefreshRtsService);
		this.ticketListAutoRefreshRtsService = this.owner.lookup('service:sockets.ticket-list-auto-refresh-rts');
		let stub = sinon.stub();

		this.setProperties({
			onAutoRefreshReload: stub,
			onTicketAutoUpdated: stub,
			selectedView: MOCK_VIEW_1,
		})
	});

	hooks.afterEach(function () {
		this.owner.destroy('service:sockets.ticket-list-auto-refresh-rts');
	});

	// 1.
	test('No notification bubble without incoming notifications', async function (assert) {
		await renderComponent();
		assert.notOk(this.element.querySelector('.refresh-notification-with-close'), 'Notification bubble is present, with close icon');
	})

	// 2.
	test('Check for notification bubble with new tickets notifications only', async function (assert) {
		const expectedValue = `2 ${this.intl.t('fs.tickets.auto_refresh.created.plural')}`;

		// Mock new ticket notification
		this.ticketListAutoRefreshRtsService.createdTickets = A(['0001', '0002']); 	// ticket display ids

		await renderComponent();
		sendEvent(this.ticketListAutoRefreshRtsService, 'tickets::updated');

		assert.ok(
			this.ticketListAutoRefreshRtsService.updateFilters.calledOnceWith(MOCK_VIEW_1),
			`'updateFilters()' was called as expected`
		);
		assert.ok(
			this.ticketListAutoRefreshRtsService.initializeRTSConnection.calledOnce,
			`'initializeRTSConnection()' was called as expected`
		);
		assert.equal(
			getNotificationText(this.element), expectedValue,
			`'${expectedValue}' text is present as expected`
		);
	});

	// 3.
	test('Check for notification bubble with ticket updates notifications only', async function (assert) {
		const expectedValue = `2 ${this.intl.t('fs.tickets.auto_refresh.updated.plural')}`;

		// Mock ticket update notification
		this.ticketListAutoRefreshRtsService.updatedTickets = A(['0003', '0004']);  // ticket display ids

		await renderComponent();
		sendEvent(this.ticketListAutoRefreshRtsService, 'tickets::updated');

		assert.equal(getNotificationText(this.element), expectedValue,
			`'${expectedValue}' text is present as expected`
		);
	});


	// 4.
	test('Check for notification bubble with both new and update notifications and click close button', async function (assert) {
		const expectedValue = '2 '+ this.intl.t('fs.tickets.auto_refresh.created.plural') + ' 2 ' +this.intl.t('fs.tickets.auto_refresh.updated.plural');

		// Mock both new & update notifications
		this.ticketListAutoRefreshRtsService.createdTickets = A(['0005', '0006']);  // ticket display ids
		this.ticketListAutoRefreshRtsService.updatedTickets = A(['0007', '0008']);  // ticket display ids

		await renderComponent();

		assert.equal(getNotificationText(this.element), expectedValue,
			`'${expectedValue}' text is present as expected`
		);

		await click(this.element.querySelector('.refresh-notification-close')); // click close button
		assert.notOk(this.element.querySelector('.refresh-notification-with-close'),
			'Notification bubble is dismissed after close icon click'
		);
	});

	// 5.
	test('Check notification reload icon click', async function (assert) {
		// Mock new notifications
		this.ticketListAutoRefreshRtsService.createdTickets = A(['0005', '0006']);  // ticket display ids
		this.set('reloadSpy', sinon.spy());

		await render(hbs`<ModuleTickets::List::AutoRefresh
			@onAutoRefreshReload	= {{this.reloadSpy}}
			@onTicketsUpdated			= {{this.onTicketAutoUpdated}}
			@selectedView					= {{this.selectedView}}
		/>`);

		await click(this.element.querySelector('button.refresh-notification')); 		// click refresh button

		assert.ok(this.reloadSpy.calledOnce, 'Reload callback was called on clicking reload icon');
		assert.ok(this.ticketListAutoRefreshRtsService.resetTickets.calledOnce);
	});

	// 6.
	test('Check action triggered to parent rts service on view param change', async function (assert) {
		// Mock new notifications
		this.ticketListAutoRefreshRtsService.createdTickets = A(['0005', '0006']);  // ticket display ids

		await renderComponent();

		this.set('selectedView', MOCK_VIEW_2);
		assert.ok(this.ticketListAutoRefreshRtsService.updateFilters.calledWith(MOCK_VIEW_2),
			`'updateFilter()' was called with new view id as expected`
		);
	});
});
