/* eslint-disable qunit/require-expect */
import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import sinon from 'sinon';
import { getOwner } from '@ember/application';
import { setProperties } from '@ember/object';
import Spam from 'freshservice/tests/pages/components/module-tickets/common/spam'
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { A } from '@ember/array';
import { SPAM_SR_WITH_CHILD_INCIDENTS } from 'freshservice/constants/tickets/details';


module('Integration | Component | module-tickets/common/spam', function(hooks) {
  setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function () {
		this.server.loadFixtures('tickets');
		this.server.loadFixtures('requesters');
		setProperties(this, {
			store: this.owner.lookup('service:store'),
			flashMessages: this.owner.lookup('service:flashMessages'),
			router: this.owner.lookup('service:router'),
			agentsGroupsService: this.owner.lookup('service:agents-groups')
		});
		const tickets = await this.store.findAll('ticket');
		this.set('tickets', [...tickets.toArray()]);
	});

	test('Does render spam button when selectedRows is greater than 0', async function (assert) {
		await render(hbs`<ModuleTickets::Common::Spam
			@canSpam={{true}}
			@selectedRows={{this.tickets}}
		/>`);

		assert.ok(Spam.spam.isSpamBtnPresent);
		assert.equal(Spam.spam.text, this.intl.t('fs.tickets.mark_as_spam'));
	});

	test('Does render NotSpam button when selectedRows is greater than 0', async function (assert) {
		await render(hbs`<ModuleTickets::Common::Spam
			@canUndoSpam={{true}}
			@selectedRows={{this.tickets}}
		/>`);

		assert.ok(Spam.notSpam.isNotSpamBtnPresent);
		assert.equal(Spam.notSpam.text, this.intl.t('fs.tickets.not_spam'));
	});

	test('Does not render spam button when selectedRows is 0', async function (assert) {
		this.set('newTickets', this.tickets.slice(0, 0));

		await render(hbs`<ModuleTickets::Common::Spam
 			@canSpam={{true}}
 			@selectedRows={{this.newTickets}}
 		/>`);

		assert.notOk(Spam.notSpam.isNotSpamBtnPresent);
	});

	test('Does not render unspam button when selectedRows is 0', async function (assert) {
		this.set('newTickets', this.tickets.slice(0, 0));

		await render(hbs`<ModuleTickets::Common::Spam
 			@canUndoSpam={{true}}
 			@selectedRows={{this.newTickets}}
 		/>`);

		assert.notOk(Spam.notSpam.isNotSpamBtnPresent);
	});

	test('Passed argument onBulkActionSuccess is called on bulkaction success for undo spam', async function (assert) {
		const onBulkActionSuccessCallbackSpy = sinon.spy(() => {});
		this.set('onBulkActionSuccessCallback', onBulkActionSuccessCallbackSpy);

		await render(hbs`<ModuleTickets::Common::Spam
			@canUndoSpam={{true}}
			@selectedRows={{this.tickets}}
			@module={{'Ticket'}}
			@modulePlural={{'Tickets'}}
			@onBulkActionSuccessCallback={{this.onBulkActionSuccessCallback}}
		/>`);

		await Spam.notSpam.actions.click();
		assert.true(onBulkActionSuccessCallbackSpy.calledOnce);
	});

	test('Renders a success message when 1 ticket is successfully unspammed', async function (assert) {
		this.set('newTicket', this.tickets.slice(0,1));

		const routerTransitionSpy = sinon.spy((route, id) => {
			assert.equal(route, 'tickets.show.index');
			assert.equal(id, this.newTicket[0].id);
		});

		const successSpy = sinon.spy((message) => {
			assert.equal(message, this.intl.t("fs.tickets.unspam_success_message", {
				count: 1,
				module: this.intl.t('fs.modules.Ticket'),
			}));
		});

		this.router.transitionTo = routerTransitionSpy;
		this.flashMessages.success = successSpy;

		await render(hbs`<ModuleTickets::Common::Spam
			@canUndoSpam={{true}}
			@selectedRows={{this.newTicket}}
			@module={{'Ticket'}}
			@modulePlural={{'Tickets'}}
			@onBulkActionSuccessCallback={{onBulkActionSuccessCallbackSpy}}
		/>`);

		await Spam.notSpam.actions.click();
	});

	test('Incident deleted popup shown for spam tickets', async function(assert) {
		this.set('tickets', this.tickets.slice(6, 7));

		const toggleShowActionConfirmationSpy = sinon.spy();

		this.set('toggleShowActionConfirmation', toggleShowActionConfirmationSpy);

		const closeSpy = sinon.spy();
		const dropdownElement = {
			actions: {
				close: closeSpy,
			}
		}
		this.set('dropdownElement', dropdownElement);

		await render(hbs`<ModuleTickets::Common::Spam
			@canSpam={{true}}
			@selectedRows={{this.tickets}}
			@module={{'Ticket'}}
			@modulePlural={{'Tickets'}}
			@toggleShowActionConfirmation={{this.toggleShowActionConfirmation}}
		/>`);

		await Spam.spam.actions.click();

		assert.true(toggleShowActionConfirmationSpy.calledWith('status_incident_spam'));
	});

	test('When argument isShowPage is set to true, single unspam triggers a refresh on tickets::show route', async function (assert) {
		this.set('newTicket', this.tickets.slice(0,1));

		const successSpy = sinon.spy((message) => {
			assert.equal(message, this.intl.t("fs.tickets.unspam_success_message", {
				count: 1,
				module: this.intl.t('fs.modules.Ticket'),
			}));
		});
		this.flashMessages.success = successSpy;

		const refreshStub = sinon.stub(getOwner(this)
											.lookup('route:tickets.show.index'), 'refresh');

		await render(hbs`<ModuleTickets::Common::Spam
			@canUndoSpam={{true}}
			@selectedRows={{this.newTicket}}
			@module={{'Ticket'}}
			@modulePlural={{'Tickets'}}
			@isShowPage={{true}}
		/>`);

		await Spam.notSpam.actions.click();
		assert.true(refreshStub.calledOnce);
	});

	test('On single spam success, message list is rendered as flashMessage', async function (assert) {
		const newTicket = await this.store.find('ticket', 971);
		this.set('newTicket', [newTicket]);

		const successSpy = sinon.spy((str, config) => {
			const message1 = {
				text: this.intl.t('fs.tickets.spam_success_message', {
					count: 1,
					module: this.intl.t('fs.modules.Ticket')
				})
			}
			const message2 = {
				link: {
					text: this.intl.t('fs.common.undo'),
					params: [+this.newTicket[0].id]
				}
			}
			const { link: { text, params } } = config.messages[1];
			assert.true(config.sticky);
			assert.deepEqual(config.messages[0], message1);
			assert.deepEqual({
				link: {
					text,
					params
				}
			}, message2);
			assert.equal(config.messages.length, 2);
		});

		this.flashMessages.success = successSpy;

		const onBulkActionSuccessCallbackSpy = sinon.spy(() => {});
		this.set('onBulkActionSuccessCallback', onBulkActionSuccessCallbackSpy);

		await render(hbs`<ModuleTickets::Common::Spam
			@canSpam={{true}}
			@selectedRows={{this.newTicket}}
			@module={{'Ticket'}}
			@modulePlural={{'Tickets'}}
			@isShowPage={{true}}
			@onBulkActionSuccessCallback={{this.onBulkActionSuccessCallback}}
		/>`);

		await Spam.spam.actions.click();
		assert.true(successSpy.calledOnce);
		assert.true(onBulkActionSuccessCallbackSpy.calledOnce);
	});

	test('On bulkspam, message list is rendered in flashmessage', async function (assert) {
		const onBulkActionSuccessCallbackSpy = sinon.spy(() => {});
		this.set('onBulkActionSuccessCallback', onBulkActionSuccessCallbackSpy);

		const successSpy = sinon.spy((str, config) => {
			const message1 = {
				text: this.intl.t('fs.tickets.spam_success_message', {
					count: this.tickets.length,
					module: this.tickets.length > 1 ?  this.intl.t('fs.modules.Tickets') : this.intl.t('fs.modules.Ticket')
				})
			}
			const message2 = {
				link: {
					text: this.intl.t('fs.common.undo'),
					params: this.tickets.map((ticket) => +ticket.displayId),
				}
			}
			const { link: { text, params } } = config.messages[1];
			assert.true(config.sticky);
			assert.deepEqual(config.messages[0], message1);
			assert.deepEqual({
				link: {
					text,
					params
				}
			}, message2);
			assert.equal(config.messages.length, 2);
		});

		this.flashMessages.success = successSpy;

		await render(hbs`<ModuleTickets::Common::Spam
			@canSpam={{true}}
			@selectedRows={{this.tickets}}
			@module={{'Ticket'}}
			@modulePlural={{'Tickets'}}
			@onBulkActionSuccessCallback={{this.onBulkActionSuccessCallback}}
		/>`);

		await Spam.spam.actions.click();
		assert.true(successSpy.calledOnce);
		assert.true(onBulkActionSuccessCallbackSpy.calledOnce);
	});

	test('Access Denied API failure scenario for single spam', async function (assert) {
		const newTicket = await this.store.find('ticket', 971);
		this.set('newTicket', [newTicket]);

		const dangerSpy1 = sinon.spy((message, options) => {
			assert.true(message == null);
			assert.true(options.sticky);

			const message1 = {
				link: {
					text: `#${this.newTicket[0].humanDisplayId}`,
				}
			};
			const message2 = {
				text: this.intl.t(`fs.bulk_actions.error_heading.access_denied`),
			};

			assert.equal(options.messages[0].link.text, message1.link.text);
			assert.equal(options.messages[1].text, message2.text);
		});

		this.flashMessages.danger = dangerSpy1;

		this.server.put('/api/_/tickets/:id/spam', {}, 403);
		await render(hbs`<ModuleTickets::Common::Spam
			@canSpam={{true}}
			@selectedRows={{this.newTicket}}
			@module={{'Ticket'}}
			@modulePlural={{'Tickets'}}
		/>`);

		await Spam.spam.actions.click();
		assert.true(dangerSpy1.calledOnce);
	});

	test('Access Denied API Failure scenario for bulk spam', async function (assert) {
		const dangerSpy = sinon.spy((message) => {
			assert.equal(message, this.intl.t('fs.errors.something_went_wrong'));
		});
		this.flashMessages.danger = dangerSpy;

		const resetSelectionCallbackSpy = sinon.spy(() => {});
		this.set('resetSelectionCallback', resetSelectionCallbackSpy);

		this.server.post('/api/_/tickets/spam_multiple', {}, 403);
		await render(hbs`<ModuleTickets::Common::Spam
			@canSpam={{true}}
			@selectedRows={{this.tickets}}
			@module={{'Ticket'}}
			@modulePlural={{'Tickets'}}
			@resetSelectionCallback={{this.resetSelectionCallback}}
		/>`);

		await Spam.spam.actions.click();

		assert.true(dangerSpy.calledOnce);
		assert.true(resetSelectionCallbackSpy.called);
	});

	test('Access Denied API failure scenario for single unspam', async function (assert) {
		this.set('newTicket', this.tickets.slice(0, 1));

		const resetSelectionCallbackSpy = sinon.spy(() => {});
		this.set('resetSelectionCallback', resetSelectionCallbackSpy);

		const dangerSpy1 = sinon.spy(() => {});
		this.flashMessages.danger = dangerSpy1;

		await render(hbs`<ModuleTickets::Common::Spam
			@canUndoSpam={{true}}
			@selectedRows={{this.newTicket}}
			@module={{'Ticket'}}
			@modulePlural={{'Tickets'}}
			@resetSelectionCallback={{this.resetSelectionCallback}}
		/>`);

		await Spam.notSpam.actions.click();

		assert.true(resetSelectionCallbackSpy.called);
		assert.true(dangerSpy1.called);
	});

	test('Access Denied API failure scenario for bulk unspam', async function (assert) {
		const resetSelectionCallbackSpy = sinon.spy(() => {});
		this.set('resetSelectionCallback', resetSelectionCallbackSpy);

		const dangerSpy1 = sinon.spy((message) => {
			assert.equal(message, this.intl.t("fs.errors.something_went_wrong"));
		});
		this.flashMessages.danger = dangerSpy1;

		await render(hbs`<ModuleTickets::Common::Spam
			@canUndoSpam={{true}}
			@selectedRows={{this.tickets}}
			@module={{'Ticket'}}
			@modulePlural={{'Tickets'}}
			@resetSelectionCallback={{this.resetSelectionCallback}}
		/>`);

		await Spam.notSpam.actions.click();
		assert.true(resetSelectionCallbackSpy.called);
		assert.true(dangerSpy1.called);
	});

	test('Bulkspam with some failures and successes', async function (assert) {
		this.server.post('/api/_/tickets/spam_multiple', () => {
			return {
				'meta': {
					"requester_ids": [1]
				},
				'success': {
					'ids': [...this.tickets.map((ticket) => ticket.ids).slice(2)]
				},
				'errors':[
					{ 'ids': [...this.tickets.map((ticket) => ticket.id).slice(0, 2)] },
				]
			}
		}, 200);

		const updateModalSpy = sinon.spy();
		this.set('updateModal', updateModalSpy);

		const dangerSpy = sinon.spy((message, config) => {
			assert.true(message == null);
			assert.true(config.sticky);
		});

		this.flashMessages.danger = dangerSpy;

		const onBulkActionSuccessCallbackSpy = sinon.spy();
		this.set('onBulkActionSuccessCallback', onBulkActionSuccessCallbackSpy);

		await render(hbs`<ModuleTickets::Common::Spam
			@canSpam={{true}}
			@selectedRows={{this.tickets}}
			@module={{'Ticket'}}
			@modulePlural={{'Tickets'}}
			@updateModal={{this.updateModal}}
			@onBulkActionSuccessCallback={{this.onBulkActionSuccessCallback}}
		/>`);

		await Spam.spam.actions.click();

		assert.true(updateModalSpy.calledTwice);
		assert.equal(updateModalSpy.callCount, 2);
		assert.ok(updateModalSpy.withArgs('bulkFailedItemsInfo').calledOnce);
		assert.ok(updateModalSpy.withArgs('bulkSelectedItems').calledOnce);
		assert.true(onBulkActionSuccessCallbackSpy.calledOnce);
	});

	test('Bulk unspam with some successes and failures', async function (assert) {
		this.server.post('/api/_/tickets/unspam_multiple', () => {
			return {
				'meta': {
					"requester_ids": [1]
				},
				'success': {
					'ids': [...this.tickets.map((ticket) => ticket.ids).slice(2)]
				},
				'errors':[
					{ 'ids': [...this.tickets.map((ticket) => ticket.id).slice(0, 2)] },
				]
			}
		}, 200);

		const dangerSpy = sinon.spy((message, config) => {
			assert.true(message == null);
			assert.true(config.sticky);
		});

		this.flashMessages.danger = dangerSpy;

		const updateModalSpy = sinon.spy();
		this.set('updateModal', updateModalSpy);

		const onBulkActionSuccessCallbackSpy = sinon.spy();
		this.set('onBulkActionSuccessCallback', onBulkActionSuccessCallbackSpy);

		await render(hbs`<ModuleTickets::Common::Spam
			@canUndoSpam={{true}}
			@selectedRows={{this.tickets}}
			@module={{'Ticket'}}
			@modulePlural={{'Tickets'}}
			@updateModal={{this.updateModal}}
			@onBulkActionSuccessCallback={{this.onBulkActionSuccessCallback}}
		/>`);

		await Spam.notSpam.actions.click();

		assert.true(updateModalSpy.calledTwice);
		assert.equal(updateModalSpy.callCount, 2);
		assert.ok(updateModalSpy.withArgs('bulkFailedItemsInfo').calledOnce);
		assert.ok(updateModalSpy.withArgs('bulkSelectedItems').calledOnce);
		assert.true(onBulkActionSuccessCallbackSpy.calledOnce);
	});

	test('Bulk unspam success without API response', async function (assert) {
		this.server.post('/api/_/tickets/unspam_multiple', () => null, 200);

		const onBulkActionSuccessCallbackSpy = sinon.spy();
		this.set('onBulkActionSuccessCallback', onBulkActionSuccessCallbackSpy);

		const successSpy = sinon.spy((message) => {
			assert.equal(this.intl.t('fs.tickets.unspam_success_message', {
				count: this.tickets.length,
				module: this.intl.t('fs.modules.Tickets')
			}), message, 'success spy');
		});

		this.flashMessages.success = successSpy;

		await render(hbs`<ModuleTickets::Common::Spam
			@canUndoSpam={{true}}
			@selectedRows={{this.tickets}}
			@module={{'Ticket'}}
			@modulePlural={{'Tickets'}}
			@onBulkActionSuccessCallback={{this.onBulkActionSuccessCallback}}
		/>`);

		await Spam.notSpam.actions.click();
		assert.true(onBulkActionSuccessCallbackSpy.calledOnce);
		assert.equal(onBulkActionSuccessCallbackSpy.args[0].length, 0);
		assert.true(successSpy.calledOnce);
	});

	test('Spam action triggers ShowConfirmation when showSpamConfirmation is set to true', async function (assert) {
		this.set('newTicket', this.tickets.slice(0, 1));

		const toggleShowActionConfirmationSpy = sinon.spy();
		this.set('toggleShowActionConfirmation', toggleShowActionConfirmationSpy);

		const closeSpy = sinon.spy();
		const actions = {
			close: closeSpy,
		};
		this.set('dropdownElement', { actions });

		await render(hbs`<ModuleTickets::Common::Spam
			@canSpam={{true}}
			@showSpamConfirmation={{true}}
			@selectedRows={{this.newTicket}}
			@module={{'Ticket'}}
			@modulePlural={{'Tickets'}}
			@toggleShowActionConfirmation={{this.toggleShowActionConfirmation}}
			@dropdownElement={{this.dropdownElement}}
		/>`);

		await Spam.spam.actions.click();

		assert.true(toggleShowActionConfirmationSpy.withArgs('spam').calledOnce);
		assert.true(closeSpy.calledOnce);
	});

	test('Should call toggleShowActionConfirmation with SPAM_SR_WITH_CHILD_INCIDENTS when spam action is clicked on a SR ticket with child incidents', async function (assert) {

		const ticketId = 181;

		this.server.get(`/api/_/tickets/${ticketId}/child_tickets_count`, () => ({
			incident: 0,
			major_incident: 1
		}), 200);

		const toggleShowActionConfirmationSpy = sinon.spy();
		this.set('toggleShowActionConfirmation', toggleShowActionConfirmationSpy);
		const currentModel = await this.store.findRecord('ticket', ticketId);
		this.set('currentModel', A([currentModel]));

		await render(hbs`<ModuleTickets::Common::Spam
				@canSpam={{true}}
				@selectedRows={{this.currentModel}}
				@containerElement={{"bulk-more-content"}}
				@module={{'ticket'}}
				@modulePlural={{'tickets'}}
				@showSpamConfirmation={{true}}
				@toggleShowActionConfirmation={{this.toggleShowActionConfirmation}}
				@dropdownElement={{this.dropdownElement}}
			/>
		`);

		await Spam.spam.actions.click();
		assert.ok(toggleShowActionConfirmationSpy.calledWith(SPAM_SR_WITH_CHILD_INCIDENTS));
	});
});
