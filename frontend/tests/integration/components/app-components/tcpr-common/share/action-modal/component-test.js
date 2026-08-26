import sinon from 'sinon';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import ShareModalPage from 'freshservice/tests/pages/components/app-components/tcpr-common/share-modal';

import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render } from '@ember/test-helpers';
import { triggerKeyDown } from 'ember-keyboard';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupWindowMock } from 'ember-window-mock';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { assertTooltipRendered } from 'ember-tooltips/test-support';
import { triggerCopySuccess } from 'ember-cli-clipboard/test-support';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";

const USER_TICKET_PRIVILEGES = {
	edit : {
		scoped_privileges: { 0: ['manage_tickets', 'edit_ticket_properties'] },
	},
	view: {
		scoped_privileges: { 0: ['manage_tickets'] },
	},
	noAccess: {
		scoped_privileges: { 0: ['manage_problems', 'manage_changes'] },
	}
}

const setupComponentData = async (context, module, id) => {
	const model = await context.store.findRecord(module, id);
	context.set('model', model);
	context.set('module', module);
};

const renderComponent = async () => {
	await render(hbs`<AppComponents::TcprCommon::Share::ActionModal
		@moduleName = {{this.module}}
		@module= {{this.module}}
		@model = {{this.model}}
		@parentModel = {{this.model}}/>`);
}

const setupServerData = ({ context, secretGroupTicket, secretWorkspace }) => {
	context.store.pushPayload({
		groups: [
			{id: 1, name: 'Normal group', restricted: false, agent_ids: [1]},
			{id: 2, name: 'Test restricted group 1', restricted: true, agent_ids: [1,2]}
		],
		workspace: [
			{ id: 1001, name: 'IT', restricted: false },
			{ id: 1002, name: 'Restricted workspace 1', restricted: true }
		]
	});
	context.server.get('/api/_/tickets/:display_id', (schema, request) => {
		const { display_id } = request.params;
		const ticket = schema.db.tickets.findBy({ display_id: display_id });
		return { ticket: Object.assign({}, ticket,
			{
				group_id: secretGroupTicket ? 2 : 1,
				workspace_id: secretWorkspace ? 1002 : 1001
			}
		)};
	});
}

const agentSearchStub = (context) => {
	const agentUrl = '/search/autocomplete/agents';
		let requestHandlerStub = sinon.stub().returns({ results: [
			{ id: 101, details: 'Test user <sample@freshservice.com>', value: 'Support Test'},
			{ id: 102, details: 'Christopher Nolan Team dancing <christopher.nolan@freshservice.com>', value: 'Christopher Nolan team'}
		]});
		context.server.get('/search/autocomplete/agents', requestHandlerStub);
	return {
		agentUrl,
		requestHandlerStub
	};
}

const requesterSearchStub = (context) => {
	const requestersUrl = '/search/autocomplete/requesters';
		let requestHandlerStub = sinon.stub().returns({ results: []});
		context.server.get('/search/autocomplete/requesters', requestHandlerStub);
	return {
		requestersUrl,
		requestHandlerStub
	};
}

module('Integration | Component | app-components/tcpr-common/share/action-modal', function(hooks) {
  setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);
	setupWindowMock(hooks);
	hooks.beforeEach(function () {
		this.store = this.owner.lookup('service:store');
		stubCurrentAccount();
		this.server.loadFixtures('tickets');
		this.server.createList('sharer', 5);
	});

  test('should render the list of sharers', async function(assert) {
		stubCurrentUser(USER_TICKET_PRIVILEGES.view);
		let displayId = 368;
		await setupComponentData(this, 'ticket', displayId);
		await renderComponent();
		await ShareModalPage.openDropdown();
		assert.equal(ShareModalPage.sharerList.cards.length, 5, 'render the sharer cards');
  });

	test('should able add new sharer with edit_ticket_privilege', async function(assert) {
		stubCurrentUser(USER_TICKET_PRIVILEGES.edit);
		let displayId = 368;
		await setupComponentData(this, 'ticket', displayId);
		await renderComponent();
		await ShareModalPage.openDropdown();
		assert.equal(ShareModalPage.sharerList.cards.length, 5, 'render the sharer cards');
		// search
		assert.ok(ShareModalPage.addSharer.addButton.isVisible, 'should show the add sharer button');
		await ShareModalPage.addSharer.searchFillIn('Team');
		assert.ok(ShareModalPage.addSharer.addButton.disabled, 'share button should be disabled');
		assert.equal(ShareModalPage.addSharer.options.length, 2, 'should list the options for user search');
		let firstOption = ShareModalPage.addSharer.options.objectAt(0);
		await firstOption.select();
		assert.notOk(ShareModalPage.addSharer.addButton.disabled, 'share should be enabled once the value selected');
		await ShareModalPage.addSharer.addButton.click();
		assert.equal(ShareModalPage.sharerList.cards.length, 6, '6 card should be render after the new sharer');
  });

	test('should able to search the users from the endpoint /search/autocomplete/agents for restricted group if account has secret_groups feature enabled', async function(assert) {
		let { agentUrl, requestHandlerStub } = agentSearchStub(this);
		stubCurrentAccount({features: ['secret_groups']});
		setupServerData({ context: this, secretGroupTicket: true });
		stubCurrentUser(USER_TICKET_PRIVILEGES.edit);
		let displayId = 368;
		await setupComponentData(this, 'ticket', displayId);
		await renderComponent();
		await ShareModalPage.openDropdown();
		await ShareModalPage.addSharer.searchFillIn('Christopher');
		// assertion for the request call
		let reqeustCall = requestHandlerStub.getCall(0).args[1];
		assert.ok(reqeustCall.url.includes(agentUrl), `should call the search on ${agentUrl} endpoint`);
		assert.equal(reqeustCall.queryParams.group_id, 2, 'should call with group_id=2 in the queryParams');
  });

	test('should call with include_basic_info as true for restricted group search users', async function(assert) {
		let { requestHandlerStub } = agentSearchStub(this);
		stubCurrentAccount({features: ['secret_groups']});
		setupServerData({ context: this, secretGroupTicket: true });
		stubCurrentUser(USER_TICKET_PRIVILEGES.edit);
		let displayId = 368;
		await setupComponentData(this, 'ticket', displayId);
		await renderComponent();
		await ShareModalPage.openDropdown();
		await ShareModalPage.addSharer.searchFillIn('Christopher');
		// assertion for the request call
		assert.ok(requestHandlerStub.calledOnce, 'should have called the stub search function');
		let reqeustCall = requestHandlerStub.getCall(0).args[1];
		assert.equal(reqeustCall.queryParams.include_basic_info, "true", 'should call with include_basic_info=true in the queryParams');
  });

	test('should not search users on the endpoint /search/autocomplete/agents, if secret_groups feature not available, even if the group is secret', async function(assert) {
		let { requestHandlerStub } = agentSearchStub(this);
		setupServerData({ context: this, secretGroupTicket: true });
		stubCurrentUser(USER_TICKET_PRIVILEGES.edit);
		let displayId = 368;
		await setupComponentData(this, 'ticket', displayId);
		await renderComponent();
		await ShareModalPage.openDropdown();
		await ShareModalPage.addSharer.searchFillIn('Christopher');
		// assertion for the request call
		assert.notOk(requestHandlerStub.calledOnce, 'should not call the stub search function');
  });

	test('should not search users on the endpoint /search/autocomplete/agents, if secret_groups feature is available, and group is not secret', async function(assert) {
		let { requestHandlerStub } = agentSearchStub(this);
		stubCurrentAccount({features: ['secret_groups']});
		setupServerData({ context: this, secretGroupTicket: false });
		stubCurrentUser(USER_TICKET_PRIVILEGES.edit);
		let displayId = 368;
		await setupComponentData(this, 'ticket', displayId);
		await renderComponent();
		await ShareModalPage.openDropdown();
		await ShareModalPage.addSharer.searchFillIn('Christopher');
		// assertion for the request call
		assert.notOk(requestHandlerStub.calledOnce, 'should not call the stub search function');
  });

	test('should not search users on the endpoint /search/autocomplete/agents, workspace is not secret', async function(assert) {
		let { requestHandlerStub } = agentSearchStub(this);
		stubCurrentAccount({temp_features: []});
		setupServerData({ context: this, secretWorkspace: false });
		stubCurrentUser(USER_TICKET_PRIVILEGES.edit);
		let displayId = 368;
		await setupComponentData(this, 'ticket', displayId);
		await renderComponent();
		await ShareModalPage.openDropdown();
		await ShareModalPage.addSharer.searchFillIn('Christopher');
		// assertion for the request call
		assert.notOk(requestHandlerStub.calledOnce, 'should not call the stub search function');
  });

	test('should able to search the users from the endpoint /search/autocomplete/agents for restricted workspace if account has secret workspace', async function(assert) {
		let { agentUrl, requestHandlerStub } = agentSearchStub(this);
		stubCurrentAccount({ features: ['secret_groups'], temp_features: [] });
		setupServerData({ context: this, secretWorkspace: true, secretGroupTicket: true });
		stubCurrentUser(USER_TICKET_PRIVILEGES.edit);
		let displayId = 368;
		await setupComponentData(this, 'ticket', displayId);
		await renderComponent();
		await ShareModalPage.openDropdown();
		await ShareModalPage.addSharer.searchFillIn('Christopher');
		// assertion for the request call
		assert.ok(requestHandlerStub.calledOnce, 'should have called the stub search function');
		let reqeustCall = requestHandlerStub.getCall(0).args[1];
		assert.ok(reqeustCall.url.includes(agentUrl), `should call the search on ${agentUrl} endpoint`);
		assert.equal(reqeustCall.queryParams.group_id, 2, 'should call with group_id=2 in the queryParams');
		assert.equal(reqeustCall.queryParams.workspace_id, 1002, 'should call with workspace_id=1002 in the queryParams');
		assert.equal(reqeustCall.queryParams.include_basic_info, "true", 'should call with include_basic_info=true in the queryParams');
  });

	test('should search all the users, if ticketSharingConfigs.ticket_sharing_restricted_group_or_workspace setting is enabled, even secret_groups or workspace is restricted', async function(assert) {
		let { requestHandlerStub } = agentSearchStub(this);
		stubCurrentAccount({ features: ['secret_groups'], temp_features: [], ticketSharingConfigs: { ticket_sharing_restricted_group_or_workspace: true }});
		setupServerData({ context: this, secretWorkspace: true, secretGroupTicket: true });
		stubCurrentUser(USER_TICKET_PRIVILEGES.edit);
		let displayId = 368;
		await setupComponentData(this, 'ticket', displayId);
		await renderComponent();
		await ShareModalPage.openDropdown();
		await ShareModalPage.addSharer.searchFillIn('Christopher');
		// assertion for the request call
		assert.notOk(requestHandlerStub.calledOnce, 'should not call the stub search function');
  });

	test('should search the users from the endpoint /search/autocomplete/agents, if ticketSharingConfigs.ticket_sharing_restricted_group_or_workspace setting is disabled', async function(assert) {
		let { agentUrl, requestHandlerStub } = agentSearchStub(this);
		stubCurrentAccount({ features: ['secret_groups'], temp_features: [], ticketSharingConfigs: { ticket_sharing_restricted_group_or_workspace: false } });
		setupServerData({ context: this, secretWorkspace: true, secretGroupTicket: true });
		stubCurrentUser(USER_TICKET_PRIVILEGES.edit);
		let displayId = 368;
		await setupComponentData(this, 'ticket', displayId);
		await renderComponent();
		await ShareModalPage.openDropdown();
		await ShareModalPage.addSharer.searchFillIn('Christopher');
		// assertion for the request call
		assert.ok(requestHandlerStub.calledOnce, 'should not called the stub search function');
		let reqeustCall = requestHandlerStub.getCall(0).args[1];
		assert.ok(reqeustCall.url.includes(agentUrl), `should call the search on ${agentUrl} endpoint`);
		assert.equal(reqeustCall.queryParams.group_id, 2, 'should call with group_id=2 in the queryParams');
		assert.equal(reqeustCall.queryParams.workspace_id, 1002, 'should call with workspace_id=1002 in the queryParams');
		assert.equal(reqeustCall.queryParams.include_basic_info, "true", 'should call with include_basic_info=true in the queryParams');
  });

	test('should not able to see the add new sharer button, on user does not ticket access', async function(assert) {
		stubCurrentUser(USER_TICKET_PRIVILEGES.noAccess);
		let displayId = 368;
		await setupComponentData(this, 'ticket', displayId);
		await renderComponent();
		await ShareModalPage.openDropdown();
		assert.equal(ShareModalPage.sharerList.cards.length, 5, 'render the sharer cards');
		assert.notOk(ShareModalPage.addSharer.addButton.isVisible, 'should not show the add sharer button');
  });

	test('should not able to see the add new sharer button, on user does not have edit_ticket_properties', async function(assert) {
		stubCurrentUser(USER_TICKET_PRIVILEGES.view);
		let displayId = 368;
		await setupComponentData(this, 'ticket', displayId);
		await renderComponent();
		await ShareModalPage.openDropdown();
		assert.equal(ShareModalPage.sharerList.cards.length, 5, 'render the sharer cards');
		assert.notOk(ShareModalPage.addSharer.addButton.isVisible, 'should not show the add sharer button');
  });

	test('should not able remove sharer, on does not edit_ticket_privileges', async function(assert) {
		stubCurrentUser(USER_TICKET_PRIVILEGES.view);
		let displayId = 368;
		await setupComponentData(this, 'ticket', displayId);
		await renderComponent();
		await ShareModalPage.openDropdown();
		assert.equal(ShareModalPage.sharerList.cards.length, 5, 'render the sharer cards');
		// 2nd sharer info
		let sharerInfoCard = ShareModalPage.sharerList.cards.objectAt(1);
		assert.notOk(sharerInfoCard.removeSharerBtn.isVisible, 'should not show the remove share button');
  });

	test('should not able to see the add new sharer button, on user does not have ticket access', async function(assert) {
		stubCurrentUser(USER_TICKET_PRIVILEGES.noAccess);
		let displayId = 368;
		await setupComponentData(this, 'ticket', displayId);
		await renderComponent();
		await ShareModalPage.openDropdown();
		assert.equal(ShareModalPage.sharerList.cards.length, 5, 'render the sharer cards');
		// 2nd sharer info
		let sharerInfoCard = ShareModalPage.sharerList.cards.objectAt(1);
		assert.notOk(sharerInfoCard.removeSharerBtn.isVisible, 'should not show the remove share button');
  });

	test('should able remove sharer, on user does have edit_ticket_properties', async function(assert) {
		stubCurrentUser(USER_TICKET_PRIVILEGES.edit);
		let displayId = 368;
		await setupComponentData(this, 'ticket', displayId);
		await renderComponent();
		await ShareModalPage.openDropdown();
		assert.equal(ShareModalPage.sharerList.cards.length, 5, 'render the sharer cards');
		// 2nd sharer info
		let sharerInfoCard = ShareModalPage.sharerList.cards.objectAt(1);
		assert.ok(sharerInfoCard.removeSharerBtn.isVisible, 'should show the remove share button');
		// click on remove button
		await sharerInfoCard.removeSharerBtn.click();
		assert.equal(ShareModalPage.sharerList.cards.length, 4, '4 cards should be shown after remove');
  });

	test('should able to turn on the notification for current logged in user', async function(assert) {
		stubCurrentUser(USER_TICKET_PRIVILEGES.edit);
		let displayId = 368;
		await setupComponentData(this, 'ticket', displayId);
		await renderComponent();
		await ShareModalPage.openDropdown();
		assert.equal(ShareModalPage.sharerList.cards.length, 5, 'render the sharer cards');
		let firstSharer = ShareModalPage.sharerList.cards.objectAt(0);
		let dbFirstSharer = this.server.db.sharers[0];
		// db first user, id=1
		assert.equal(firstSharer.name, dbFirstSharer.name);
		assert.equal(firstSharer.email, dbFirstSharer.email);
		assert.notOk(firstSharer.notification.on.isVisible, 'Should not show the on notification button icon');
		assert.ok(firstSharer.notification.off.isVisible, 'Should show the off notification button icon');
		// switch on the notification
		await firstSharer.notification.off.click();
		assert.ok(firstSharer.notification.on.isVisible, 'after toggle, Should show the on notification button icon');
		assert.notOk(firstSharer.notification.off.isVisible, 'after toggle, Should not show the off notification button icon');
  });

	test('should not able to see other user turn on/off the notification', async function(assert) {
		stubCurrentUser(USER_TICKET_PRIVILEGES.edit);
		let displayId = 368;
		await setupComponentData(this, 'ticket', displayId);
		await renderComponent();
		await ShareModalPage.openDropdown();
		assert.equal(ShareModalPage.sharerList.cards.length, 5, 'render the sharer cards');
		// first sharer is logged in user, matched based on id
		let firstSharer = ShareModalPage.sharerList.cards.objectAt(0);
		// db first user, id=1
		let dbFirstSharer = this.server.db.sharers[0];
		assert.equal(firstSharer.email, dbFirstSharer.email);
		assert.ok(firstSharer.notification.off.isVisible, 'Should show the off notification button icon, for the current user');
		// 2nd sharer, not a logged in user
		let secondSharer = ShareModalPage.sharerList.cards.objectAt(1);
		// db 2nd user, id=1
		let dbSecondSharer = this.server.db.sharers[1];
		assert.equal(secondSharer.email,  dbSecondSharer.email);
		assert.notOk(secondSharer.notification.on.isVisible, 'Should not show the on notification button icon, of other sharer');
		assert.notOk(secondSharer.notification.off.isVisible, 'Should not show the off notification button icon, of other sharer');
  });

	test('should show error flash message on error while fetching the list of sharers', async function(assert) {
		let successToastrSpy = spyFlashMessage('danger');
		this.server.get('/api/_/:parentEntity/:parentId/sharers', { errors: ['There was an error'] }, 500);
		stubCurrentUser(USER_TICKET_PRIVILEGES.edit);
		let displayId = 368;
		await setupComponentData(this, 'ticket', displayId);
		await renderComponent();
		await ShareModalPage.openDropdown();
		assert.equal(ShareModalPage.sharerList.cards.length, 0, 'No cards should be rendered as api thrown error');
		assert.ok(
			successToastrSpy.calledWith(
				this.intl.t('fs.errors.something_went_wrong')
			)
		);
  });

	test('should show error flash message on error while adding the new sharer', async function(assert) {
		let successToastrSpy = spyFlashMessage('danger');
		this.server.post('/api/_/:parentEntity/:parentId/sharers', { errors: ['There was an error'] }, 500);
		stubCurrentUser(USER_TICKET_PRIVILEGES.edit);
		let displayId = 368;
		await setupComponentData(this, 'ticket', displayId);
		await renderComponent();
		await ShareModalPage.openDropdown();
		// search
		assert.ok(ShareModalPage.addSharer.addButton.isVisible, 'should show the add sharer button');
		await ShareModalPage.addSharer.searchFillIn('Team');
		assert.ok(ShareModalPage.addSharer.addButton.disabled, 'share button should be disabled');
		assert.equal(ShareModalPage.addSharer.options.length, 2, 'should list the options for user search');
		let firstOption = ShareModalPage.addSharer.options.objectAt(0);
		await firstOption.select();
		// share button
		await ShareModalPage.addSharer.addButton.click();
		assert.ok(
			successToastrSpy.calledWith(
				this.intl.t('fs.errors.something_went_wrong')
			)
		);
  });

	test('should show error flash message on error while removing sharer', async function(assert) {
		let successToastrSpy = spyFlashMessage('danger');
		this.server.delete('/api/_/:parentEntity/:parentId/sharers/:sharerId', { errors: ['There was an error'] }, 500);
		stubCurrentUser(USER_TICKET_PRIVILEGES.edit);
		let displayId = 368;
		await setupComponentData(this, 'ticket', displayId);
		await renderComponent();
		await ShareModalPage.openDropdown();
		assert.equal(ShareModalPage.sharerList.cards.length, 5, 'render the sharer cards');
		// 2nd sharer info
		let sharerInfoCard = ShareModalPage.sharerList.cards.objectAt(1);
		assert.ok(sharerInfoCard.removeSharerBtn.isVisible, 'should show the remove share button');
		// click on remove button
		await sharerInfoCard.removeSharerBtn.click();
		assert.ok(
			successToastrSpy.calledWith(
				this.intl.t('fs.errors.something_went_wrong')
			)
		);
  });

	test('should show error flash message on error while toggling the notification', async function(assert) {
		let successToastrSpy = spyFlashMessage('danger');
		this.server.put('/api/_/:parentEntity/:parentId/sharers/:sharerId/email-notification', { errors: ['There was an error'] }, 500);
		stubCurrentUser(USER_TICKET_PRIVILEGES.edit);
		let displayId = 368;
		await setupComponentData(this, 'ticket', displayId);
		await renderComponent();
		await ShareModalPage.openDropdown();
		assert.equal(ShareModalPage.sharerList.cards.length, 5, 'render the sharer cards');
		let firstSharer = ShareModalPage.sharerList.cards.objectAt(0);
		// db first user, id=1
		let dbFirstSharer = this.server.db.sharers[0];
		assert.equal(firstSharer.email, dbFirstSharer.email);
		assert.ok(firstSharer.notification.off.isVisible, 'Should show the off notification button icon');
		// switch on the notification
		await firstSharer.notification.off.click();
		assert.ok(
			successToastrSpy.calledWith(
				this.intl.t('fs.errors.something_went_wrong')
			)
		);
  });

	test('should show error flash message on error while searching requesters', async function(assert) {
		let successToastrSpy = spyFlashMessage('danger');
		this.server.get('search/autocomplete/requesters', { errors: ['There was an error'] }, 500);
		stubCurrentUser(USER_TICKET_PRIVILEGES.edit);
		let displayId = 368;
		await setupComponentData(this, 'ticket', displayId);
		await renderComponent();
		await ShareModalPage.openDropdown();
		// search
		assert.ok(ShareModalPage.addSharer.addButton.isVisible, 'should show the add sharer button');
		await ShareModalPage.addSharer.searchFillIn('Team');
		assert.ok(
			successToastrSpy.calledWith(
				this.intl.t('fs.errors.something_went_wrong')
			)
		);
  });

	test('should not show copy public link if ticket_sharing_public_url setting is false', async function(assert) {
		stubCurrentAccount({ ticketSharingConfigs: { ticket_sharing_public_url: false } });
		stubCurrentUser(USER_TICKET_PRIVILEGES.view);
		let displayId = 368;
		await setupComponentData(this, 'ticket', displayId);
		await renderComponent()
		await ShareModalPage.openDropdown();
		assert.notOk(ShareModalPage.copyPublicLink.isVisible, 'should not show the copy public link button, since ticket_sharing_public_url setting is false');
  });

	test('should not show copy public link if ticket_sharing_configs undefined', async function(assert) {
		stubCurrentUser(USER_TICKET_PRIVILEGES.view);
		let displayId = 368;
		await setupComponentData(this, 'ticket', displayId);
		await renderComponent()
		await ShareModalPage.openDropdown();
		assert.notOk(ShareModalPage.copyPublicLink.isVisible, 'should not show the copy public link button, since ticketSharingConfigs is undefined');
  });

	test('should render the copy public if ticket_sharing_public_url setting is true', async function(assert) {
		stubCurrentAccount({ ticketSharingConfigs: { ticket_sharing_public_url: true } });
		stubCurrentUser(USER_TICKET_PRIVILEGES.view);
		let displayId = 368;
		await setupComponentData(this, 'ticket', displayId);
		await renderComponent()
		await ShareModalPage.openDropdown();
		assert.ok(ShareModalPage.copyPublicLink.isVisible, 'should show the copy public link button');
  });

	test('on click on copy link should copy the public link', async function(assert) {
		assert.expect(2);
		stubCurrentAccount({ ticketSharingConfigs: { ticket_sharing_public_url: true } });
		stubCurrentUser(USER_TICKET_PRIVILEGES.view);
		let displayId = 368;
		await setupComponentData(this, 'ticket', displayId);
		await renderComponent();
		await ShareModalPage.openDropdown();
		assert.ok(ShareModalPage.copyPublicLink.isVisible, 'should show the copy public link button');
		triggerCopySuccess(ShareModalPage.copyPublicLink.copyLinkBtnSelector);
		assertTooltipRendered(assert); // this assertion ensure that tooltip is rendered
  });

	test('on Escape key press should close the share modal', async function(assert) {
		stubCurrentAccount({ ticketSharingConfigs: { ticket_sharing_public_url: true }});
		stubCurrentUser(Object.assign({}, USER_TICKET_PRIVILEGES.view, { preferences: { shortcuts_enabled: true} }));
		let displayId = 368;
		await setupComponentData(this, 'ticket', displayId);
		await renderComponent();
		await ShareModalPage.openDropdown();
		assert.ok(ShareModalPage.isModalRendered, 'should open share-modal')
		triggerKeyDown('Escape');
		assert.notOk(ShareModalPage.isModalRendered, 'should close share-modal');
  });

	test('should close share modal for keyboard-user, once focus on the tag with data-attribute [data-test-id="share-action-focus-autoclose"]', async function(assert) {
		stubCurrentAccount({ ticketSharingConfigs: { ticket_sharing_public_url: true }});
		stubCurrentUser(Object.assign({}, USER_TICKET_PRIVILEGES.view, { preferences: { shortcuts_enabled: true} }));
		// setting as keyboardUser
		// to assert closing the modal on focusing on the tag data-attribute [data-test-id="share-action-focus-autoclose"]
		window.keyboardUser = true;
		let displayId = 368;
		await setupComponentData(this, 'ticket', displayId);
		await renderComponent();
		await ShareModalPage.openDropdown();
		assert.ok(ShareModalPage.isModalRendered, 'should open share-modal')
		await ShareModalPage.autoclose.focus();
		// reset keyboard user
		window.keyboardUser = false;
		assert.notOk(ShareModalPage.isModalRendered, 'should close share-modal');
  });

	test('should toggle the share modal on clicking on share trigger button', async function(assert) {
		stubCurrentAccount({ ticketSharingConfigs: { ticket_sharing_public_url: true }});
		stubCurrentUser(Object.assign({}, USER_TICKET_PRIVILEGES.view, { preferences: { shortcuts_enabled: true} }));
		let displayId = 368;
		await setupComponentData(this, 'ticket', displayId);
		await renderComponent();
		await ShareModalPage.openDropdown();
		assert.ok(ShareModalPage.isModalRendered, 'should open share-modal')
		// again click on the trigger, to toggle share modal
		await ShareModalPage.openDropdown();
		assert.notOk(ShareModalPage.isModalRendered, 'should close share-modal');
  });

	test('should show max share error message, if error thrown with max_sharer_emails_added code', async function(assert) {
		let dangerToastrSpy = spyFlashMessage('danger');
		this.server.post('/api/_/tickets/2/sharers',  {  errors: [{ code: 'max_sharer_emails_added'}]}, 400);
		stubCurrentUser(USER_TICKET_PRIVILEGES.edit);
		let displayId = 368;
		await setupComponentData(this, 'ticket', displayId);
		await renderComponent();
		await ShareModalPage.openDropdown();
		// search
		assert.ok(ShareModalPage.addSharer.addButton.isVisible, 'should show the add sharer button');
		await ShareModalPage.addSharer.searchFillIn('Team');
		assert.ok(ShareModalPage.addSharer.addButton.disabled, 'share button should be disabled');
		assert.equal(ShareModalPage.addSharer.options.length, 2, 'should list the options for user search');
		let firstOption = ShareModalPage.addSharer.options.objectAt(0);
		await firstOption.select();
		// share button
		await ShareModalPage.addSharer.addButton.click();
		assert.ok(
			dangerToastrSpy.calledWith(
				this.intl.t('fs.common.shared_entity.share_action.max_sharer_emails_added')
			), 'should show error flash message'
		);
  });

	test('MSP_ENV: should able to search the users from the endpoint /search/autocomplete/requesters with workspace_id queryparam', async function(assert) {
		let { requestersUrl, requestHandlerStub } = requesterSearchStub(this);
		window.WorkspaceStrategiesUtils = {
			getsearchVisiblityStrategy: function () {
				return 3;
			}
		}
		stubCurrentAccount({mode: 'msp', msp: true, features: ['secret_groups']});
		setupServerData({ context: this, secretGroupTicket: false, secretWorkspace: false });
		stubCurrentUser(USER_TICKET_PRIVILEGES.edit);
		let displayId = 368;
		await setupComponentData(this, 'ticket', displayId);
		await renderComponent();
		await ShareModalPage.openDropdown();
		await ShareModalPage.addSharer.searchFillIn('Christopher');

		// assertion for the request call
		let requestCall = requestHandlerStub.getCall(0).args[1];
		assert.ok(requestCall.url.includes(requestersUrl), `should call the search on ${requestersUrl} endpoint`);
		assert.equal(requestCall.queryParams.include_workspaces, "true", 'should call with include_workspaces=true in the queryParams');
		assert.equal(requestCall.queryParams.belongs_to_workspace_id, 1001, 'should call with belongs_to_workspace_id=1001 in the queryParams');
	});
});
