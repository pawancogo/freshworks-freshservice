import sinon from 'sinon';
import { module, skip, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import window, { setupWindowMock } from 'ember-window-mock';

import editTicketForm from 'freshservice/tests/pages/components/module-tickets/edit-form';

const TEST_USER = {
	privileges: ["edit_ticket_properties"]
};

const TEST_INC_TICKET = {
	id: 1000,
	displayId: 1000,
	type: 'Incident',
	subject: 'Hello new test ticket',
	description: 'Hello new test ticket',
	descriptionText: 'Hello new test ticket',
	requester: null,
	department: null,
	createdAt: "2020-07-17T12:09:24Z",
	updatedAt: "2020-07-30T15:14:55Z"
};

const MOCK_UPDATE_DATA = {
	editTicket: {
		subject: 'updated title of ticket',
		description: 'updating description of ticket',
		requester: 'admin'
	}
};


const requesterSearchStub = (context) => {
	const requestersUrl = 'api/_/search/autocomplete/requesters';
		let requestHandlerStub = sinon.stub().returns({ results: []});
		context.server.get(requestersUrl, requestHandlerStub);
	return {
		requestersUrl,
		requestHandlerStub
	};
}

module('Integration | Component | module-tickets | details | edit-form', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);
	setupWindowMock(hooks);

	hooks.beforeEach(async function(){
		this.store = this.owner.lookup('service:store');
		this.server.loadFixtures("users");
		this.server.loadFixtures('tickets');
		this.server.loadFixtures("requesters");
		this.server.loadFixtures('ticketFormFields');

		const router = this.owner.lookup("router:main");
		router.setupRouter();

		const mockTicket = await this.store.findRecord('ticket', 375);
		this.model = mockTicket;
		this.ticketFormFields = await this.store.findAll('ticketFormField');
	});

	hooks.after(function () {
		this.owner.destroy("service:current-user");
	});

	// Due to changes in ticket model, these cases needs to be updated and fixed in final Edit PR changes.
	skip('Should load edit form for Incident', async function(assert) {
		stubCurrentUser(TEST_USER);

		await render(hbs`<ModuleTickets::Details::EditForm
			@ticketModel = {{this.model}} />`);
		await editTicketForm.triggerEdit();

		assert.ok(editTicketForm.exists);
		assert.ok(editTicketForm.hasFieldSubject);
		assert.ok(editTicketForm.hasFieldDescription);
		assert.ok(editTicketForm.hasFieldRequester);
		assert.notOk(editTicketForm.hasFieldRequestedFor);
		assert.ok(editTicketForm.hasFieldDepartment);

		await editTicketForm.closeSideModal();

		assert.notOk(editTicketForm.exists);
	});

	test('Should load edit form for Service Request', async function(assert) {
		stubCurrentUser(TEST_USER);
		const mockTicket = await this.store.findRecord('ticket', 16);
		this.model = mockTicket;
		await render(hbs`<ModuleTickets::Details::EditForm
			@model = {{this.model}} />`);
		await editTicketForm.triggerEdit();

		assert.ok(editTicketForm.exists);
		assert.ok(editTicketForm.hasFieldSubject);
		assert.ok(editTicketForm.hasFieldDescription);
		assert.ok(editTicketForm.hasFieldRequester);
		assert.ok(editTicketForm.hasFieldRequestedForId);
		assert.ok(editTicketForm.hasFieldDepartment);

		await editTicketForm.closeSideModal();

		assert.notOk(editTicketForm.exists);
	});

	skip('Should load and try to edit the ticket', async function(assert) {
		stubCurrentUser(TEST_USER);

		const ticket = this.store.createRecord("ticket", TEST_INC_TICKET);
		this.model = ticket;
		await render(hbs`<ModuleTickets::Details::EditForm
			@ticketModel = {{this.model}} />`);
		await editTicketForm.triggerEdit();

		await editTicketForm.fillSubject(MOCK_UPDATE_DATA.editTicket.subject);

		await editTicketForm.update();

		assert.ok(editTicketForm.hasErrorRequester);
		assert.ok(editTicketForm.exists);
	});

	skip('Should load and edit the ticket edit form', async function(assert) {
		stubCurrentUser(TEST_USER);

		await render(hbs`<ModuleTickets::Details::EditForm
			@ticketModel = {{this.model}} />`);
		await editTicketForm.triggerEdit();

		await editTicketForm.fillSubject(MOCK_UPDATE_DATA.editTicket.subject);

		// await editTicketForm.update();
		await editTicketForm.closeSideModal();
		// assert.equal(currentURL(), editTicketForm.url.showPage(375), 'after update of ticket, should land in show page');
		assert.notOk(editTicketForm.exists);
	});

	skip('should not show edit button if user doesnot have edit ticket privilege', async function(assert) {
		await render(hbs`<ModuleTickets::Details
			@model = {{this.model}} />`);

		assert.notOk(editTicketForm.exists);
	});

	test('MSP_ENV: Should search requesters with workspace_id', async function(assert) {
		let { requestersUrl, requestHandlerStub } = requesterSearchStub(this);
		window.WorkspaceStrategiesUtils = {
			getsearchVisiblityStrategy: function () {
				return 3;
			}
		}
		stubCurrentUser(TEST_USER);
		const mockTicket = await this.store.findRecord('ticket', 164);
		this.model = mockTicket;
		await render(hbs`<ModuleTickets::Details::EditForm
			@model = {{this.model}} />`);
		await editTicketForm.triggerEdit();
		await editTicketForm.fillRequester(MOCK_UPDATE_DATA.editTicket.requester);

		let requestCall = requestHandlerStub.getCall(0).args[1];
		assert.ok(requestCall.url.includes(requestersUrl), `should call the search on ${requestersUrl} endpoint`);
		assert.equal(requestCall.queryParams.include_workspaces, "true", 'should call with include_workspaces=true in the queryParams');
		assert.equal(requestCall.queryParams.belongs_to_workspace_id, 8, 'should call with workspace_id=8 in the queryParams');

		await editTicketForm.closeSideModal();

		assert.notOk(editTicketForm.exists);
	});

	test('MSP_ENV: SR - Should search requested_for with workspace_id', async function(assert) {
		let { requestersUrl, requestHandlerStub } = requesterSearchStub(this);
		window.WorkspaceStrategiesUtils = {
			getsearchVisiblityStrategy: function () {
				return 3;
			}
		}
		stubCurrentUser(TEST_USER);
		const mockTicket = await this.store.findRecord('ticket', 181);
		this.model = mockTicket;
		await render(hbs`<ModuleTickets::Details::EditForm
			@model = {{this.model}} />`);
		await editTicketForm.triggerEdit();
		await editTicketForm.fillRequestedForId('jane');

		let requestCall = requestHandlerStub.getCall(0).args[1];
		assert.ok(requestCall.url.includes(requestersUrl), `should call the search on ${requestersUrl} endpoint`);
		assert.equal(requestCall.queryParams.include_workspaces, "true", 'should call with include_workspaces=true in the queryParams');
		assert.equal(requestCall.queryParams.belongs_to_workspace_id, 30, 'should call with workspace_id=8 in the queryParams');

		await editTicketForm.closeSideModal();

		assert.notOk(editTicketForm.exists);
	});

	test('MSP_ENV: Changing requester/requested_for does not update department', async function(assert) {
		let userDeptCalls = 0;
		this.server.get('/itil/departments/user_departments', () => { userDeptCalls++; return { results: [] }; });
		window.WorkspaceStrategiesUtils = {
			getsearchVisiblityStrategy: function () {
				return 3;
			}
		}
		stubCurrentUser(TEST_USER);
		const mockTicket = await this.store.findRecord('ticket', 181);
		this.model = mockTicket;
		await render(hbs`<ModuleTickets::Details::EditForm
			@model = {{this.model}} />`);
		await editTicketForm.triggerEdit();
		await editTicketForm.fillRequester('john');
		await editTicketForm.fillRequestedForId('jane');

		assert.equal(userDeptCalls, 0, 'should not call user_departments endpoint when requester/requested_for changes');

		await editTicketForm.closeSideModal();

		assert.notOk(editTicketForm.exists);
	});
});
