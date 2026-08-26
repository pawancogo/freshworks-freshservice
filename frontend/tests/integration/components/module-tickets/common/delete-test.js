/* eslint-disable qunit/require-expect */
import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import Delete from 'freshservice/tests/pages/components/module-tickets/common/delete';
import sinon from 'sinon';
import { getOwner } from '@ember/application';
import { A } from '@ember/array';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { DELETE_SR_WITH_CHILD_INCIDENTS } from 'freshservice/constants/tickets/details';

module('Integration | Component | module-tickets/common/delete', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function() {
		this.server.loadFixtures('tickets');
		this.setProperties({
			store: this.owner.lookup('service:store'),
			flashMessages: this.owner.lookup('service:flashMessages'),
			router: this.owner.lookup('service:router'),
			agentsGroupsService: this.owner.lookup('service:agents-groups'),
			module: 'Ticket',
			modules: 'Tickets',
			config: {
				showPageUrl: `/a/tickets/%@`,
			}
		});
		const tickets = await this.store.findAll('ticket');
		this.set('tickets', [...tickets.toArray()]);
	});

	test('Renders a restore success message on successful bulk restore of tickets', async function(assert) {
		const onBulkActionSuccessCallbackSpy = sinon.spy(() => {});
		this.set('onBulkActionSuccessCallback', onBulkActionSuccessCallbackSpy);

		const successSpy = sinon.spy((message) => {
			assert.equal(message, this.intl.t('fs.tickets.restore_success_message', {
				count: this.tickets.length,
				module: this.intl.t(`fs.modules.${this.modules}`),
			}));
		});
		this.flashMessages.success = successSpy;

		await render(hbs`<ModuleTickets::Common::Delete
			@canRestore={{true}}
			@isShowPage={{false}}
			@selectedRows={{this.tickets}}
			@onBulkActionSuccessCallback={{this.onBulkActionSuccessCallback}}
			@module={{this.module}}
			@modulePlural={{this.modules}}
		/>`);

		assert.true(Delete.restore.isPresent);
		assert.true(Delete.deleteForever.isPresent);
		assert.equal(Delete.restore.text, this.intl.t('fs.tickets.restore'));
		assert.equal(Delete.deleteForever.text, this.intl.t('fs.tickets.delete_forever'));

		await Delete.restore.click();

		assert.true(onBulkActionSuccessCallbackSpy.calledOnce);
		assert.true(successSpy.calledOnce);
	});

	test('Renders a danger flash message when then tickets are partially restored', async function(assert) {
		const onBulkActionSuccessCallbackSpy = sinon.spy(() => {});
		this.set('onBulkActionSuccessCallback', onBulkActionSuccessCallbackSpy);

		const updateModalSpy = sinon.spy();
		this.set('updateModal', updateModalSpy);

		const dangerSpy = sinon.spy((message, config) => {
			assert.equal(message, null);
			assert.true(config.sticky);
			assert.equal(config.messages.length, 3);
			assert.equal(config.messages[1].text, this.intl.t('fs.tickets.restore_failure_message'));
			assert.equal(config.messages[2].text, this.intl.t('fs.tickets.restore_success_message', {
				count: 30,
				module: this.intl.t(`fs.modules.${this.modules}`),
			}));
		});
		this.flashMessages.danger = dangerSpy;

		this.server.put('/api/_/tickets/restore_multiple', () => ({
			success: 'partial',
			errors: [{
				ids: [...this.tickets.map((ticket) => ticket.id).slice(0, 2)]
			}],
		}), 200);

		await render(hbs`<ModuleTickets::Common::Delete
			@canRestore={{true}}
			@isShowPage={{false}}
			@selectedRows={{this.tickets}}
			@onBulkActionSuccessCallback={{this.onBulkActionSuccessCallback}}
			@updateModal={{this.updateModal}}
			@module={{this.module}}
			@modulePlural={{this.modules}}
		/>`);

		assert.true(Delete.restore.isPresent);
		assert.true(Delete.deleteForever.isPresent);
		assert.equal(Delete.restore.text, this.intl.t('fs.tickets.restore'));
		assert.equal(Delete.deleteForever.text, this.intl.t('fs.tickets.delete_forever'));

		await Delete.restore.click();

		assert.true(onBulkActionSuccessCallbackSpy.calledOnce);
		assert.true(updateModalSpy.calledTwice);
		assert.ok(updateModalSpy.withArgs('bulkFailedItemsInfo').calledOnce);
		assert.ok(updateModalSpy.withArgs('bulkSelectedItems').calledOnce);
		assert.true(dangerSpy.calledOnce);
	});

	test('Renders a something went wrong flash message when bulk restore fails due to server issue', async function (assert) {
		const resetSelectionCallbackSpy = sinon.spy(() => {});
		this.set('resetSelectionCallback', resetSelectionCallbackSpy);

		const onBulkActionSuccessCallbackSpy = sinon.spy(() => {});
		this.set('onBulkActionSuccessCallback', onBulkActionSuccessCallbackSpy);

		const dangerSpy = sinon.spy((message) => {
			assert.equal(message, this.intl.t('fs.errors.something_went_wrong'));
		});
		this.flashMessages.danger = dangerSpy;

		this.server.put('/api/_/tickets/restore_multiple', () => null, 500);

		await render(hbs`<ModuleTickets::Common::Delete
			@canRestore={{true}}
			@isShowPage={{false}}
			@selectedRows={{this.tickets}}
			@resetSelectionCallback={{this.resetSelectionCallback}}
			@onBulkActionSuccessCallback={{this.onBulkActionSuccessCallback}}
		/>`);

		assert.true(Delete.restore.isPresent);
		assert.true(Delete.deleteForever.isPresent);
		assert.equal(Delete.restore.text, this.intl.t('fs.tickets.restore'));
		assert.equal(Delete.deleteForever.text, this.intl.t('fs.tickets.delete_forever'));

		await Delete.restore.click();

		assert.true(onBulkActionSuccessCallbackSpy.notCalled);
		assert.true(resetSelectionCallbackSpy.calledOnce);
		assert.true(dangerSpy.calledOnce);
	});

	test('Renders a success message when a single ticket is selected and successfully restored', async function (assert) {
		this.set('newTicket', this.tickets.slice(0, 1));

		const successSpy = sinon.spy((message) => {
			assert.equal(message, this.intl.t('fs.tickets.restore_success_message_show', {
				count: 1,
				module: this.intl.t(`fs.modules.${this.module}`),
			}));
		});
		this.flashMessages.success = successSpy;

		const transitionToSpy = sinon.spy();
		this.router.transitionTo = transitionToSpy;

		await render(hbs`<ModuleTickets::Common::Delete
			@canRestore={{true}}
			@isShowPage={{false}}
			@selectedRows={{this.newTicket}}
			@restoreToasterKey={{'fs.tickets.restore_success_message_show'}}
			@module={{this.module}}
			@modulePlural={{this.modules}}
		/>`);

		assert.true(Delete.restore.isPresent);
		assert.true(Delete.deleteForever.isPresent);
		assert.equal(Delete.restore.text, this.intl.t('fs.tickets.restore'));
		assert.equal(Delete.deleteForever.text, this.intl.t('fs.tickets.delete_forever'));

		await Delete.restore.click();

		assert.true(successSpy.calledOnce);
		assert.true(transitionToSpy.calledWith('tickets.show.index', this.newTicket[0].displayId));
	});



	test('Renders a success message on single ticket restore and also page is refreshed', async function (assert) {
		this.set('newTicket', this.tickets.slice(0, 1));

		const successSpy = sinon.spy((message) => {
			assert.equal(message, this.intl.t('fs.tickets.restore_success_message_show', {
				count: 1,
				module: this.intl.t(`fs.modules.${this.module}`),
			}));
		});
		this.flashMessages.success = successSpy;

		const refreshStub = sinon.stub(getOwner(this).lookup('route:tickets.show.index'), 'refresh');

		await render(hbs`<ModuleTickets::Common::Delete
			@canRestore={{true}}
			@isShowPage={{true}}
			@selectedRows={{this.newTicket}}
			@restoreToasterKey={{'fs.tickets.restore_success_message_show'}}
			@module={{this.module}}
			@modulePlural={{this.modules}}
		/>`);

		assert.true(Delete.restore.isPresent);
		assert.true(Delete.deleteForever.isPresent);
		assert.equal(Delete.restore.text, this.intl.t('fs.tickets.restore'));
		assert.equal(Delete.deleteForever.text, this.intl.t('fs.tickets.delete_forever'));

		await Delete.restore.click();

		assert.true(successSpy.calledOnce);
		assert.true(refreshStub.calledOnce);
	});

	test('Renders a access denied message when a ticket without right access is restored along with other tickets', async function (assert) {
		const dangerSpy = sinon.spy((message, config) => {
			assert.equal(config.messages[1].text, this.intl.t(`fs.bulk_actions.error_heading.access_denied`));
		});
		this.flashMessages.danger = dangerSpy;

		const onBulkActionSuccessCallbackSpy = sinon.spy();
		this.set('onBulkActionSuccessCallback', onBulkActionSuccessCallbackSpy);

		this.server.put('/api/_/tickets/restore_multiple', async () => {
			return {
				success: 'partial',
				errors: [
					{
						'ids': [...this.tickets.slice(0, 1).map((ticket) => ticket.displayId)],
						'code': 'access_denied'
					}
				]
			}
		}, 200);

		await render(hbs`<ModuleTickets::Common::Delete
			@canRestore={{true}}
			@selectedRows={{this.tickets}}
			@module={{this.module}}
			@modulePlural={{this.modules}}
			@onBulkActionSuccessCallback={{this.onBulkActionSuccessCallback}}
		/>`);

		assert.true(Delete.restore.isPresent);
		assert.true(Delete.deleteForever.isPresent);
		assert.equal(Delete.restore.text, this.intl.t('fs.tickets.restore'));
		assert.equal(Delete.deleteForever.text, this.intl.t('fs.tickets.delete_forever'));

		await Delete.restore.click();

		assert.true(dangerSpy.calledOnce);
		assert.true(onBulkActionSuccessCallbackSpy.calledOnce);
	});

	test('Renders a danger message when single ticket is restored but fails with errors', async function (assert) {
		this.set('newTicket', this.tickets.slice(0, 1));

		const dangerSpy = sinon.spy((message) => {
			assert.equal(message, this.intl.t('fs.tickets.restore_single_failure', {
				parent_ticket_id: `<a href='/a/tickets/${this.newTicket[0].id}' target='_blank' rel='noreferrer noreferrer'>#${this.newTicket[0].humanDisplayId}</a>`
			}));
		});
		this.flashMessages.danger = dangerSpy;

		const resetSelectionCallbackSpy = sinon.spy();
		this.set('resetSelectionCallback', resetSelectionCallbackSpy);


		this.server.put('/api/_/tickets/:id/restore', async () => {
			return {
				errors: [
					{
						detail: {
							human_display_id: this.newTicket[0].humanDisplayId,
							display_id: this.newTicket[0].displayId,
						}
					}
				]
			}
		}, 403);

		await render(hbs`<ModuleTickets::Common::Delete
			@canRestore={{true}}
			@isShowPage={{true}}
			@selectedRows={{this.newTicket}}
			@restoreToasterKey={{'fs.tickets.restore_success_message_show'}}
			@module={{this.module}}
			@modulePlural={{this.modules}}
			@resetSelectionCallback={{this.resetSelectionCallback}}
			@config={{this.config}}
		/>`);

		assert.true(Delete.restore.isPresent);
		assert.true(Delete.deleteForever.isPresent);
		assert.equal(Delete.restore.text, this.intl.t('fs.tickets.restore'));
		assert.equal(Delete.deleteForever.text, this.intl.t('fs.tickets.delete_forever'));

		await Delete.restore.click();

		assert.true(resetSelectionCallbackSpy.calledOnce);
	});

	test('Renders an access denied message when a single ticket is restored but fails with access denied error', async function(assert) {
		this.set('newTicket', this.tickets.slice(0, 1));

		const dangerSpy = sinon.spy((message, config) => {
			assert.true(message == null);
			assert.equal(config.messages[1].text, this.intl.t(`fs.bulk_actions.error_heading.access_denied`));
		});
		this.flashMessages.danger = dangerSpy;

		const resetSelectionCallbackSpy = sinon.spy();
		this.set('resetSelectionCallback', resetSelectionCallbackSpy);

		this.server.put('/api/_/tickets/:id/restore', async () => {
			return {
				errors: [
					{
						'ids': [this.newTicket[0].displayId],
						'code': 'access_denied',
					}
				]
			}
		}, 403);

		await render(hbs`<ModuleTickets::Common::Delete
			@canRestore={{true}}
			@isShowPage={{true}}
			@selectedRows={{this.newTicket}}
			@restoreToasterKey={{'fs.tickets.restore_success_message_show'}}
			@module={{this.module}}
			@modulePlural={{this.modules}}
			@resetSelectionCallback={{this.resetSelectionCallback}}
			@config={{this.config}}
		/>`);

		assert.true(Delete.restore.isPresent);
		assert.true(Delete.deleteForever.isPresent);
		assert.equal(Delete.restore.text, this.intl.t('fs.tickets.restore'));
		assert.equal(Delete.deleteForever.text, this.intl.t('fs.tickets.delete_forever'));

		await Delete.restore.click();

		assert.true(resetSelectionCallbackSpy.calledOnce);
		assert.true(dangerSpy.calledOnce);
	});

	test('Successfully deletes a ticket forever on clicking delete forever', async function(assert) {
		const onBulkActionSuccessCallbackSpy = sinon.spy();
		this.set('onBulkActionSuccessCallback', onBulkActionSuccessCallbackSpy);

		const successSpy = sinon.spy((message) => {
			assert.equal(message, this.intl.t('fs.tickets.delete_forever_success', {
				module: this.intl.t(`fs.modules.${this.modules}`)
			}));
		});
		this.flashMessages.success = successSpy;

		await render(hbs`<ModuleTickets::Common::Delete
			@deleteForever={{true}}
			@selectedRows={{this.tickets}}
			@onBulkActionSuccessCallback={{this.onBulkActionSuccessCallback}}
			@module={{this.module}}
			@modulePlural={{this.modules}}
		/>`);

		assert.true(Delete.deleteForever.isPresent);
		assert.equal(Delete.deleteForever.text, this.intl.t('fs.tickets.delete_forever'));

		await Delete.deleteForever.click();

		assert.true(onBulkActionSuccessCallbackSpy.calledOnce);
		assert.true(successSpy.calledOnce);
	});

	test('Successfully deletes a ticket forever in the background on clicking delete forever with ticket list enhancements', async function(assert) {
		const onBulkActionSuccessCallbackSpy = sinon.spy();
		this.set('onBulkActionSuccessCallback', onBulkActionSuccessCallbackSpy);

		const successSpy = sinon.spy((message) => {
			assert.equal(message, this.intl.t('fs.tickets.delete_forever_success_shortly', {
				module: this.intl.t(`fs.modules.${this.modules}`)
			}));
		});
		this.flashMessages.success = successSpy;

		await render(hbs`<ModuleTickets::Common::Delete
			@deleteForever={{true}}
			@selectedRows={{this.tickets}}
			@onBulkActionSuccessCallback={{this.onBulkActionSuccessCallback}}
			@module={{this.module}}
			@modulePlural={{this.modules}}
			@actionsHandledInBG={{true}}
		/>`);

		assert.true(Delete.deleteForever.isPresent);
		assert.equal(Delete.deleteForever.text, this.intl.t('fs.tickets.delete_forever'));

		await Delete.deleteForever.click();

		assert.true(onBulkActionSuccessCallbackSpy.calledOnce);
		assert.true(successSpy.calledOnce);
	});

	test('Renders a custom message when on delete forever success when deleteForeverToasterKey is passed', async function(assert) {
		const onBulkActionSuccessCallbackSpy = sinon.spy();
		this.set('onBulkActionSuccessCallback', onBulkActionSuccessCallbackSpy);

		const successSpy = sinon.spy((message) => {
			assert.equal(message, this.intl.t('fs.tickets.delete_forever_success_show', {
				module: this.intl.t(`fs.modules.${this.module}`)
			}));
		});
		this.flashMessages.success = successSpy;

		await render(hbs`<ModuleTickets::Common::Delete
			@deleteForever={{true}}
			@selectedRows={{this.tickets}}
			@deleteForeverToasterKey={{'fs.tickets.delete_forever_success_show'}}
			@onBulkActionSuccessCallback={{this.onBulkActionSuccessCallback}}
			@module={{this.module}}
			@modulePlural={{this.modules}}
		/>`);

		assert.true(Delete.deleteForever.isPresent);
		assert.equal(Delete.deleteForever.text, this.intl.t('fs.tickets.delete_forever'));

		await Delete.deleteForever.click();

		assert.true(onBulkActionSuccessCallbackSpy.calledOnce);
		assert.true(successSpy.calledOnce);
	});

	test('Renders a something went wrong message when clicking on delete forever and server throws an error', async function(assert) {
		const onBulkActionSuccessCallbackSpy = sinon.spy();
		this.set('onBulkActionSuccessCallback', onBulkActionSuccessCallbackSpy);

		const dangerSpy = sinon.spy((message) => {
			assert.equal(message, this.intl.t('fs.errors.something_went_wrong'));
		});
		this.flashMessages.danger = dangerSpy;

		this.server.delete('/api/_/tickets/delete_forever', () => {}, 403);

		await render(hbs`<ModuleTickets::Common::Delete
			@deleteForever={{true}}
			@selectedRows={{this.tickets}}
			@onBulkActionSuccessCallback={{this.onBulkActionSuccessCallback}}
		/>`);

		assert.true(Delete.deleteForever.isPresent);
		assert.equal(Delete.deleteForever.text, this.intl.t('fs.tickets.delete_forever'));

		await Delete.deleteForever.click();

		assert.true(onBulkActionSuccessCallbackSpy.notCalled);
		assert.true(dangerSpy.calledOnce);
	});

	test('Renders a success message on click on delete button', async function(assert) {
		const successSpy = sinon.spy((message, config) => {
			assert.equal(config.messages.length, 2);
			assert.equal(config.messages[0].text, this.intl.t('fs.tickets.delete_success_message', {
				count: this.tickets.length,
				module: this.intl.t(`fs.modules.${this.modules}`),
			}));
			assert.equal(config.messages[1].link.text, this.intl.t('fs.common.undo'));
			assert.true(config.sticky);
		});
		this.flashMessages.success = successSpy;

		const onBulkActionSuccessCallbackSpy = sinon.spy((cbObj) => {
			assert.true(typeof cbObj.restoreAction === 'function');
		});
		this.set('onBulkActionSuccessCallback', onBulkActionSuccessCallbackSpy);

		await render(hbs`<ModuleTickets::Common::Delete
			@renderAsButton={{true}}
			@selectedRows={{this.tickets}}
			@onBulkActionSuccessCallback={{this.onBulkActionSuccessCallback}}
			@module={{this.module}}
			@modulePlural={{this.modules}}
		/>`);

		assert.true(Delete.commonDelete.isBtnPresent);
		assert.equal(Delete.commonDelete.text, this.intl.t('fs.common.delete'));

		await Delete.commonDelete.click();

		assert.true(successSpy.calledOnce);
		assert.true(onBulkActionSuccessCallbackSpy.calledOnce);
	});

	test('Calls the passed callback (updateModal) on partial success of delete', async function(assert) {
		const onBulkActionSuccessCallbackSpy = sinon.spy((cbObj) => {
			assert.true(typeof cbObj.restoreAction === 'function');
		});
		this.set('onBulkActionSuccessCallback', onBulkActionSuccessCallbackSpy);

		this.server.delete('/api/_/tickets/delete_multiple', async () => {
			return {
				success: 'partial',
				errors: [
					{
						'ids': [...this.tickets.slice(0, 3).map((ticket) => ticket.displayId)]
					}
				]
			}
		}, 200);

		const updateModalSpy = sinon.spy();
		this.set('updateModal', updateModalSpy);

		await render(hbs`<ModuleTickets::Common::Delete
			@renderAsButton={{true}}
			@selectedRows={{this.tickets}}
			@onBulkActionSuccessCallback={{this.onBulkActionSuccessCallback}}
			@updateModal={{this.updateModal}}
		/>`);

		assert.true(Delete.commonDelete.isBtnPresent);
		assert.equal(Delete.commonDelete.text, this.intl.t('fs.common.delete'));

		await Delete.commonDelete.click();

		assert.true(updateModalSpy.calledTwice);
		assert.true(onBulkActionSuccessCallbackSpy.calledOnce);
	});

	test('Renders a something went wrong message on clicking simple delete button', async function(assert) {
		const dangerSpy = sinon.spy((message) => {
			assert.equal(message, this.intl.t("fs.errors.something_went_wrong"));
		});
		this.flashMessages.danger = dangerSpy;

		const resetSelectionCallbackSpy = sinon.spy();
		this.set('resetSelectionCallback', resetSelectionCallbackSpy);

		await render(hbs`<ModuleTickets::Common::Delete
			@renderAsButton={{true}}
			@selectedRows={{this.tickets}}
			@resetSelectionCallback={{this.resetSelectionCallback}}
		/>`);

		assert.true(Delete.commonDelete.isBtnPresent);
		assert.equal(Delete.commonDelete.text, this.intl.t('fs.common.delete'));

		await Delete.commonDelete.click();

		assert.true(dangerSpy.calledOnce);
		assert.true(resetSelectionCallbackSpy.calledOnce);
	});

	test('toggleShowActionConfirmation is called with appropriate arguments on click of the delete button', async function(assert) {
		this.set('newTicket', this.tickets.slice(0, 1));

		const toggleShowActionConfirmationSpy = sinon.spy((arg) => {
			assert.equal(arg, 'delete');
		});
		this.set('toggleShowActionConfirmation', toggleShowActionConfirmationSpy);

		await render(hbs`<ModuleTickets::Common::Delete
			@renderAsButton={{true}}
			@selectedRows={{this.newTicket}}
			@toggleShowActionConfirmation={{this.toggleShowActionConfirmation}}
		/>`);

		assert.true(Delete.commonDelete.isBtnPresent);
		assert.equal(Delete.commonDelete.text, this.intl.t('fs.common.delete'));

		await Delete.commonDelete.click();

		assert.true(toggleShowActionConfirmationSpy.calledOnce);
	});

	test('Incident deleted popup shown while deleting ticket', async function(assert) {
		this.set('newTicket', this.tickets.slice(6, 7));

		const toggleShowActionConfirmationSpy = sinon.spy();

		this.set('toggleShowActionConfirmation', toggleShowActionConfirmationSpy);

		await render(hbs`<ModuleTickets::Common::Delete
			@renderAsButton={{true}}
			@selectedRows={{this.newTicket}}
			@toggleShowActionConfirmation={{this.toggleShowActionConfirmation}}
		/>`);

		assert.true(Delete.commonDelete.isBtnPresent);
		assert.equal(Delete.commonDelete.text, this.intl.t('fs.common.delete'));

		await Delete.commonDelete.click();

		assert.true(toggleShowActionConfirmationSpy.calledWith('status_incident_delete'));
	});

	test('Dropdown is closed after successful delete', async function(assert) {
		this.set('newTicket', this.tickets.slice(0, 1));

		const successSpy = sinon.spy((message, config) => {
			assert.equal(message, null);
			assert.equal(config.messages.length, 2);
			assert.true(config.sticky);
		})
		this.flashMessages.success = successSpy;

		await render(hbs`<ModuleTickets::Common::Delete
			@renderAsButton={{true}}
			@selectedRows={{this.newTicket}}
		/>`);

		assert.true(Delete.commonDelete.isBtnPresent);
		assert.equal(Delete.commonDelete.text, this.intl.t('fs.common.delete'));

		await Delete.commonDelete.click();

		assert.true(successSpy.calledOnce);
	});

	test('Danger message is rendered after a failed ticket delete, the dropdown is also closed', async function(assert) {
		this.set('newTicket', this.tickets.slice(0, 1));

		const dangerSpy = sinon.spy((msg) => {
			assert.equal(msg, this.intl.t('fs.errors.something_went_wrong'));
		});
		this.flashMessages.danger = dangerSpy;

		const resetSelectionCallbackSpy = sinon.spy();
		this.set('resetSelectionCallback', resetSelectionCallbackSpy);

		this.server.delete('/api/_/tickets/:id', () => null, 403);

		await render(hbs`<ModuleTickets::Common::Delete
			@renderAsButton={{true}}
			@selectedRows={{this.newTicket}}
			@resetSelectionCallback={{this.resetSelectionCallback}}
		/>`);
		assert.true(Delete.commonDelete.isBtnPresent);
		assert.equal(Delete.commonDelete.text, this.intl.t('fs.common.delete'));

		await Delete.commonDelete.click();

		assert.true(dangerSpy.calledOnce, 'danger spy');
		assert.true(resetSelectionCallbackSpy.calledOnce);
	});

	test('Delete success message is rendered on clicking delete button', async function(assert) {
		// same flow as simple render
		this.set('newTicket', this.tickets.slice(0, 1));

		const successSpy = sinon.spy((msg, config) => {
			assert.equal(msg, null);
			assert.equal(config.messages[0].text, this.intl.t('fs.tickets.delete_success_message', {
				count: 1,
				module: this.intl.t(`fs.modules.${this.module}`)
			}));
		});
		this.flashMessages.success = successSpy;

		await render(hbs`<ModuleTickets::Common::Delete
			@canDelete={{true}}
			@selectedRows={{this.newTicket}}
			@module={{this.module}}
			@modulePlural={{this.modules}}
		/>`);

		assert.true(Delete.delete.isBtnPresent);
		assert.equal(Delete.delete.text, this.intl.t('fs.common.delete'));

		await Delete.delete.click();

		assert.true(successSpy.calledOnce);
	});

	test('Renders a delete forever success message on clicking empty trash', async function (assert) {
		const successSpy = sinon.spy((message) => {
			assert.equal(message, this.intl.t('fs.tickets.delete_forever_success', {
				'module': this.intl.t(`fs.modules.${this.modules}`),
			}));
		});
		this.flashMessages.success = successSpy;

		const onBulkActionSuccessCallbackSpy = sinon.spy();
		this.set('onBulkActionSuccessCallback', onBulkActionSuccessCallbackSpy);

		await render(hbs`<ModuleTickets::Common::Delete
			@showEmptyTrash={{true}}
			@onBulkActionSuccessCallback={{this.onBulkActionSuccessCallback}}
			@modulePlural={{this.modules}}
		/>`);

		assert.true(Delete.emptyTrash.isBtnPresent);
		assert.equal(Delete.emptyTrash.text, this.intl.t('fs.tickets.empty_trash'));

		await Delete.emptyTrash.click();

		assert.true(onBulkActionSuccessCallbackSpy.calledOnce);
		assert.true(successSpy.calledOnce);
	});

	test('Renders a something went wrong message when empty trash is clicked and there is an API failure', async function (assert) {
		const dangerSpy = sinon.spy((message) => {
			assert.equal(message, this.intl.t('fs.errors.something_went_wrong'));
		});
		this.flashMessages.danger = dangerSpy;

		const onBulkActionSuccessCallbackSpy = sinon.spy();
		this.set('onBulkActionSuccessCallback', onBulkActionSuccessCallbackSpy);

		this.server.delete('/api/_/tickets/empty_trash', () => {}, 403);

		await render(hbs`<ModuleTickets::Common::Delete
			@showEmptyTrash={{true}}
			@onBulkActionSuccessCallback={{this.onBulkActionSuccessCallback}}
		/>`);

		assert.true(Delete.emptyTrash.isBtnPresent);
		assert.equal(Delete.emptyTrash.text, this.intl.t('fs.tickets.empty_trash'));

		await Delete.emptyTrash.click();

		assert.true(onBulkActionSuccessCallbackSpy.notCalled);
		assert.true(dangerSpy.calledOnce);
	});

	test('Should call toggleShowActionConfirmation with DELETE_SR_WITH_CHILD_INCIDENTS when deleting a SR ticket with child incidents', async function (assert) {


		const ticketId = 181;

		this.server.get(`/api/_/tickets/${ticketId}/child_tickets_count`, () => ({
			incident: 0,
			major_incident: 1
		}), 200);

		const toggleShowActionConfirmationSpy = sinon.spy();
		this.set('toggleShowActionConfirmation', toggleShowActionConfirmationSpy);
		const currentModel = await this.store.findRecord('ticket', ticketId);
		this.set('currentModel', A([currentModel]));
		await render(hbs`<ModuleTickets::Common::Delete
			@canDelete 						= {{true}}
			@selectedRows					= {{this.currentModel}}
			@module  				 		= {{'ticket'}}
			@modulePlural		 			= {{'tickets'}}
			@toggleShowActionConfirmation = {{this.toggleShowActionConfirmation}}
			@deleteToasterKey				= {{"fs.tickets.delete_success_message_show"}}
		/>`);

		await Delete.delete.click();
		assert.ok(toggleShowActionConfirmationSpy.calledWith(DELETE_SR_WITH_CHILD_INCIDENTS));
	});
});
