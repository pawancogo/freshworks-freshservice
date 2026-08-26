import { module, test, skip } from 'qunit';
import sinon from 'sinon';

import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';

import { click, render, waitFor, settled } from '@ember/test-helpers';
import { A } from '@ember/array';
import Service from '@ember/service';
import { task, timeout } from 'ember-concurrency';
import { setupMirage } from 'ember-cli-mirage/test-support';

import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";

import relatedTickets from 'freshservice/tests/pages/components/module-tickets/related-tickets';
import NewTicket from 'freshservice/tests/pages/components/module-tickets/new-ticket';

import ticketFormFields from 'freshservice/mirage/fixtures/ticket-form-fields';
import PARENT_TICKET_DATA from 'freshservice/mirage/fixtures/related-tickets/parent-ticket';
import childTickets from 'freshservice/mirage/fixtures/related-tickets/child_tickets';
import requesters from 'freshservice/mirage/fixtures/requesters';
import tickets from 'freshservice/mirage/fixtures/tickets';
import agentGroups from 'freshservice/mirage/fixtures/agents_groups';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { setupD3 } from 'freshservice/tests/lib/test-helpers/setup-d3';
import PLAY_GOD_USER from 'freshservice/tests/constants/play-god-user';
import workspaceListData from "freshservice/mirage/fixtures/workspaces/list";
import eobTickets from 'freshservice/tests/pages/components/module-tickets/eob-tickets';
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import Associations from 'freshservice/tests/pages/components/module-tickets/associations';
import similarIncidents from 'freshservice/mirage/fixtures/related-tickets/similar_incidents';

const SUBJECT_OF_TICKET_WITH_ALL_CUSTOM_FIELDS = 'Test ticket (With all custom fields set)';

class MockModuleFieldsService extends Service {
	ticketFormFields = A([...ticketFormFields]);
	ticketSourceFieldValuesMap = new Map([[1, "Email"], [2, "Portal"], [3, "Phone"], [4, "Chat"], [5, "Feedback Widget"]]);;
	ticketFormFieldHash = Object.freeze({
		status: { choices: [{ id: 2, value: 'Open' }, { id: 3, value: 'Pending' }, { id: 4, value: 'Resolved' }, { id: 5, value: 'Closed' }] },
		priority: { choices: [{ id: 1, value: 'Low' }, { id: 2, value: 'Medium' }, { id: 3, value: 'High' }] }
	});
	getModuleFieldLabel(fieldName, module) {
		let field = this[`${module}FormFields`].find((ele) => { return ele.name === fieldName; });
		return field.label;
	}
	@task(function* () {
		yield timeout(50);
	}).restartable() fetchModuleFields;
}

module('Integration | Component | module-tickets/details/related-tickets', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);
	setupD3(hooks);

	const CURRENT_USER = {
		privileges: ['edit_ticket_properties'],
		scoped_privileges: { 0: ['edit_ticket_properties', 'similar_incident_suggester'], 1: [], 2: [], 3: [] },
		language: 'en',
		userData:{
			privileged_workspaces:{
				manage_tickets: [8]
			}
		}
	};

	const TEST_ACCOUNT = {
		incidentEnabledWorkspaces: [8, 9, 11, 12, 23, 30],
		isSingleWsMode: true,
		isMultiWorkspaceMode: false,
		features: ['employee_onboarding', 'service_catalog']
	};
	const STUB_CURRENT_USER_PROBLEM = {
		privileges: ['edit_ticket_properties', 'manage_problems', 'view_problems', 'create_problems', 'merge_or_split_ticket'],
		scoped_privileges: { 0: ['edit_ticket_properties', 'view_problems', 'similar_incident_suggester'], 1: [], 2: [], 3: [] },
		language: 'en'
	};

	const SIMILAR_TICKET_TEST_ACCOUNT = { features: ['predictive_intelligence'], isFreddyCopilotEnabled: true, isSimilarIncidentSuggesterEnabled: true };

	hooks.beforeEach(async function () {
		stubCurrentAccount(TEST_ACCOUNT);
		stubCurrentUser(PLAY_GOD_USER);
		this.store = this.owner.lookup('service:store');
		this.store.unloadAll('ticket');
		this.server.loadFixtures('tickets');
		await this.store.findAll('ticket');
		this.store.pushPayload(workspaceListData);

		const ticketWithAllTypesOfField = A(tickets).findBy('subject', SUBJECT_OF_TICKET_WITH_ALL_CUSTOM_FIELDS);
		const id = ticketWithAllTypesOfField.id;

		const ticketWithAllFields = await this.store.findRecord('ticket', id);
		ticketWithAllFields.customFields = ticketWithAllTypesOfField.custom_fields;

		ticketWithAllFields.hierarchy = 2;
		this.model = ticketWithAllFields;
		this.currentTab = {
			child_tickets_count: this.model.isParentTicket ? 1 : 0,
			archived_child_tickets_count: 0
		};
	});

	async function renderBaseComponent() {
		await render(hbs`<ModuleTickets::Details::RelatedTickets @model={{this.model}} @currentTab={{this.currentTab}} />`);
	}

	async function renderBaseComponentWithOps() {
		await render(hbs`<ModuleTickets::Details::RelatedTickets @model={{this.model}} @currentTab={{this.currentTab}} @additionalOps = {{this.additionalOps}} />`);
	}

	test('Should downvote a ticket from modal downvote', async function(assert) {
		const ACCOUNT_WITH_FEEDBACK = SIMILAR_TICKET_TEST_ACCOUNT;
		stubCurrentAccount(ACCOUNT_WITH_FEEDBACK);
		stubCurrentUser(CURRENT_USER);

		this.owner.register('service:module-fields', MockModuleFieldsService);
		const mockTicket = await this.store.findRecord('ticket', 44);
		this.model = mockTicket;
		await renderBaseComponent();
		this.server.get('/api/_/tickets/:id/parent_ticket', () => ({
			parent_ticket: tickets.find(t => t.id === 10)
		}));

		await relatedTickets.unresolvedSimilarTicketsTab();
		await relatedTickets.similarTicketsTicketLink();
		await relatedTickets.clickDownvoteButtonInModal();
		await relatedTickets.closeModalAfterDownvote();

		assert.ok(relatedTickets.similarTicketsEmptyStateVisible, 'On downvoting last ticket from modal, downvote happens outside');
	});

	test('Should show exception on downvoting last unresolved ticket', async function (assert) {
		const ACCOUNT_WITH_FEEDBACK = SIMILAR_TICKET_TEST_ACCOUNT;
		stubCurrentAccount(ACCOUNT_WITH_FEEDBACK);
		stubCurrentUser(CURRENT_USER);

		this.server.createList('ticket', 10, { type: 'Incident', status: 2, source: 3, priority: 1, workspace_id: 8 });
		this.model = await this.store.findRecord('ticket', 7);

		await renderBaseComponent();
		await relatedTickets.unresolvedSimilarTicketsTab();
		await relatedTickets.clickDownvoteButton();

		assert.ok(relatedTickets.similarTicketsUnresolvedEmptyStateVisible, 'On downvoting last ticket, empty state shown');
	});

	test('Should continue showing older tickets link, if last recent ticket was downvoted', async function (assert) {
		const ACCOUNT_WITH_FEEDBACK = SIMILAR_TICKET_TEST_ACCOUNT;
		stubCurrentAccount(ACCOUNT_WITH_FEEDBACK);
		stubCurrentUser(CURRENT_USER);

		this.server.createList('ticket', 25, { type: 'Incident', status: 2, source: 3, priority: 1, workspace_id: 8 });
		const mockTicket = await this.store.findRecord('ticket', 21);
		this.model = mockTicket;
		await renderBaseComponent();
		await relatedTickets.clickDownvoteButton();
		assert.notOk(relatedTickets.similarTicketsUnresolvedEmptyStateVisible, 'On downvoting last recent ticket, with older ticket pending, empty state not shown');
		assert.ok(relatedTickets.allRecentViewedException, 'All recent tickets viewed exception is showed');
		assert.ok(relatedTickets.similarTicketsShowOlderTickets, 'Show older tickets button is showed');
	});

	test('should show related tickets', async function(assert) {
		const mockTicket = await this.store.findRecord('ticket', 332);
		this.model = mockTicket;
		this.additionalOps = { isNotIncident: true, closedEntity: false, resolvedEntity: false }
		await render(hbs`<ModuleTickets::Details::RelatedTickets
			@model = {{this.model}}
			@currentTab={{this.currentTab}}
			@additionalOps = {{this.additionalOps}}
		/>`);
		assert.ok(relatedTickets.relatedTicketsExist);
	});

	test('should not show eob tickets', async function(assert) {
		stubCurrentUser(CURRENT_USER)

		const mockTicket = await this.store.findRecord('ticket', 341);
		this.model = mockTicket;
		this.additionalOps = { isNotIncident: false, closedEntity: false, resolvedEntity: false }
		await render(hbs`<ModuleTickets::Details::RelatedTickets
			@model = {{this.model}}
			@currentTab={{this.currentTab}}
			@additionalOps = {{this.additionalOps}}
		/>`);
		assert.ok(relatedTickets.relatedTicketsExist);
		assert.notOk(relatedTickets.eobTicketsExist);
		assert.ok(relatedTickets.ticketExist);
		assert.ok(relatedTickets.ticketDeleteExist);
		assert.ok(relatedTickets.ticketDueInfoExist);
		assert.ok(relatedTickets.ticketLink);
		assert.ok(relatedTickets.ticketImgExist);
		assert.ok(relatedTickets.ticketStateExist);
		assert.ok(relatedTickets.ticketStatusName);
		assert.ok(relatedTickets.ticketAgentName);
		assert.equal(relatedTickets.ticketDisplayId, `#${PARENT_TICKET_DATA.parent_ticket.human_display_id}`, 'display id should begin with #');
	});

	test('should show existing related tickets', async function (assert) {
		await renderBaseComponent();

		assert.equal(relatedTickets.childTickets.length, childTickets.length);
	});

	test('should show add related tickets button', async function (assert) {
		stubCurrentUser(CURRENT_USER);
		await renderBaseComponent();

		assert.ok(relatedTickets.hasAddChildTicketsBtn);
	});

	test('should load new ticket side modal on click of add related tickets link', async function (assert) {
		stubCurrentUser(CURRENT_USER);
		await renderBaseComponent();

		await relatedTickets.openAddOrAssociateChildTicketsModal();
		await relatedTickets.createChildForm(); //Added as default behav
		assert.ok(relatedTickets.hasAddChildTicketSideModal);
	});

	test('should close the add related tickets side modal once child ticket is created and associated', async function (assert) {
		stubCurrentUser(CURRENT_USER);
		// Mandatory to resolve such third party dependencies before rendering the component.
		await import('froala-editor');

		this.updateTabCount = sinon.spy();
		this.model.requesterId = requesters[0];

		await render(hbs`<ModuleTickets::Details::RelatedTickets @model={{this.model}} @currentTab={{this.currentTab}} @updateTabCount={{this.updateTabCount}} @page='ticket' />`);

		await relatedTickets.openAddOrAssociateChildTicketsModal();
		await relatedTickets.createChildForm();
		await NewTicket.toggleCopyParentTktDetailsCheckbox();
		await NewTicket.save();

		assert.notOk(relatedTickets.hasAddChildTicketSideModal);
	});

	test('should update related tickets tab count once child ticket is added', async function (assert) {
		stubCurrentUser(CURRENT_USER);
		// Mandatory to resolve such third party dependencies before rendering the component.
		await import('froala-editor');


		this.updateTabCount = sinon.spy();
		this.model.requesterId = requesters[0];

		await render(hbs`<ModuleTickets::Details::RelatedTickets @model={{this.model}} @currentTab={{this.currentTab}} @updateTabCount={{this.updateTabCount}} @page='ticket' />`);

		await relatedTickets.openAddOrAssociateChildTicketsModal();
		await relatedTickets.createChildForm();
		await NewTicket.toggleCopyParentTktDetailsCheckbox();
		await NewTicket.save();

		assert.ok(this.updateTabCount.calledWith(1), 'Successfully updated related tickets tab count after new child ticket is associated');
	});

	// /********** Add New Child SR cases***********/

	test('Should not show add Child button if SR is closed', async function(assert) {
		stubCurrentUser(CURRENT_USER);
		const serviceRequest = await this.store.findRecord('ticket', 30);
		this.set('model', serviceRequest);

		this.additionalOps = { isNotIncident: true, closedEntity: true, resolvedEntity: false }

		await renderBaseComponentWithOps();

		assert.notOk(relatedTickets.hasAddChildTicketsBtn, 'Add child button not visible');
	});

	test('Should not show add child button if SR is deleted', async function(assert) {
		stubCurrentUser(CURRENT_USER);
		const serviceRequest = await this.store.findRecord('ticket', 31);
		this.set('model', serviceRequest);


		await renderBaseComponent();

		assert.notOk(relatedTickets.hasAddChildTicketsBtn, 'Add child button not visible');
	});

	test('Should not show add child button if SR is resolved', async function(assert) {
		stubCurrentUser(CURRENT_USER);
		const serviceRequest = await this.store.findRecord('ticket', 32);
		this.set('model', serviceRequest);
		this.additionalOps = { isNotIncident: true, closedEntity: false, resolvedEntity: true }

		await renderBaseComponentWithOps();

		assert.notOk(relatedTickets.hasAddChildTicketsBtn, 'Add child button not visible');
	});

	test('Should not show add child button if SR is spam', async function(assert) {
		stubCurrentUser(CURRENT_USER);
		const serviceRequest = await this.store.findRecord('ticket', 33);
		this.set('model', serviceRequest);

		await renderBaseComponent();

		assert.notOk(relatedTickets.hasAddChildTicketsBtn, 'Add child button not visible');
	});

	test('Should not show add child button if SR is under approval', async function(assert) {
		stubCurrentUser(CURRENT_USER);
		const serviceRequest = await this.store.findRecord('ticket', 34);
		this.set('model', serviceRequest);

		this.additionalOps = { isNotIncident: true, closedEntity: false, resolvedEntity: true }

		await renderBaseComponentWithOps();

		assert.notOk(relatedTickets.hasAddChildTicketsBtn, 'Add child button not visible');
	});

	test('Should not show add child button if SR is approved', async function(assert) {
		stubCurrentUser(CURRENT_USER);
		const serviceRequest = await this.store.findRecord('ticket', 35);
		this.set('model', serviceRequest);

		this.additionalOps = { isNotIncident: true, closedEntity: false, resolvedEntity: true }

		await renderBaseComponentWithOps();

		assert.notOk(relatedTickets.hasAddChildTicketsBtn, 'Add child button not visible');
	});

	test('Should not show add child button if user cannot edit SR', async function(assert) {
		const CURRENT_USER = {
			privileges: [],
			scoped_privileges: { 0: [], 1: [], 2: [], 3: [] },
			language: 'en'
		};
		const serviceRequest = await this.store.findRecord('ticket', 12);
		this.set('model', serviceRequest);

		stubCurrentUser(CURRENT_USER);

		await renderBaseComponent();

		assert.notOk(relatedTickets.hasAddChildTicketsBtn, 'Add child button not visible');
	});

	test('Should create a child SR successfully', async function(assert) {
		//Arrange
		const successFlash = spyFlashMessage('success');
		this.server.loadFixtures('service-categories');
		this.server.loadFixtures('service-items');

		const serviceRequest = await this.store.findRecord('ticket', 12);
		this.set('model', serviceRequest);
		this.updateTabCount = sinon.spy();

		stubCurrentUser(CURRENT_USER);

		this.additionalOps = { isNotIncident: true, closedEntity: false, resolvedEntity: false }

		await render(hbs`<ModuleTickets::Details::RelatedTickets @model={{this.model}} @currentTab={{this.currentTab}} @updateTabCount={{this.updateTabCount}} @additionalOps={{this.additionalOps}} @page='ticket' />`);

		//Act
		await relatedTickets.openAddOrAssociateChildTicketsModal();
		await relatedTickets.adobeCardClickable();
		await relatedTickets.placeAddItemRequestBtnClick();

		assert.ok(successFlash.calledOnce);
	});

	skip('Should associate an exisiting SR successfully', async function(assert) {
		//Arrange
		const successFlash = spyFlashMessage('success');
		this.server.loadFixtures('service-categories');
		this.server.loadFixtures('service-items');
		this.server.post('api/_/tickets/:id/associate-child-tickets', { success: true }, 200);
		const serviceRequest = await this.store.findRecord('ticket', 12);
		this.set('model', serviceRequest);
		this.updateTabCount = sinon.spy();

		stubCurrentUser(CURRENT_USER);

		this.additionalOps = { isNotIncident: true, closedEntity: false, resolvedEntity: false }

		await render(hbs`<ModuleTickets::Details::RelatedTickets @model={{this.model}} @currentTab={{this.currentTab}} @updateTabCount={{this.updateTabCount}} @additionalOps={{this.additionalOps}} @page='ticket' />`);

		//Act
		await relatedTickets.openAddOrAssociateChildTicketsModal();
		await relatedTickets.associateExistingSR.objectAt(1).select();
		assert.ok(relatedTickets.associateExistingSRSectionVisible);
		relatedTickets.tktSearchInput('test');
		await relatedTickets.tktSearchInputTrigger({code: 'Enter'});
		await waitFor('[data-test-id="associate-checkbox"]');
		await relatedTickets.associateFirstSearchResult();
		await relatedTickets.associateSRSave();

		assert.ok(successFlash.calledOnce);
	});

	test('Should associate an existing child ticket successfully', async function(assert) {
		stubCurrentAccount({ ...TEST_ACCOUNT, temp_features: ['itsm_parent_association'] });
		const successFlash = spyFlashMessage('success');
		this.server.post('api/_/tickets/:id/associate-child-tickets', { success: true }, 200);

		const ticket = this.server.create('ticket', 'withRequester', { hierarchy: 0, type: 'Incident' });
		this.model = await this.store.findRecord('ticket', ticket.id);
		this.updateTabCount = sinon.spy();
		this.currentTab = {
			child_tickets_count: 0,
			archived_child_tickets_count: 0
		};
		stubCurrentUser(CURRENT_USER);
		await render(hbs`<ModuleTickets::Details::RelatedTickets @model={{this.model}} @currentTab={{this.currentTab}} @updateTabCount={{this.updateTabCount}} @additionalOps={{this.additionalOps}} @page='ticket' />`);

		await relatedTickets.openRelatedTicketsDropdown();
		await relatedTickets.openAddOrAssociateChildTicketsModal();
		await relatedTickets.associateExistingSR.objectAt(1).select();
		assert.ok(relatedTickets.associateExistingSRSectionVisible, 'Associate existing section is visible');
		relatedTickets.tktSearchInput('test');
		await relatedTickets.tktSearchInputTrigger({code: 'Enter'});

		await waitFor('[data-test-id="associate-checkbox"]');
		// Select first ticket
		await relatedTickets.associateChildCheckboxButtons.objectAt(0).select();
		// Select second ticket - first should be deselected
		await relatedTickets.associateChildCheckboxButtons.objectAt(1).select();
		// uncheck the first ticket
		await relatedTickets.associateChildCheckboxButtons.objectAt(0).select();
		assert.notOk(relatedTickets.associateChildCheckboxButtons.objectAt(0).selected, 'First ticket is deselected');
		assert.ok(relatedTickets.associateChildCheckboxButtons.objectAt(1).selected, 'Second ticket is selected');
		await relatedTickets.associateSRSave();
		assert.ok(successFlash.calledOnce, 'Success flash message is shown');
	});

	test(`Should display child creation form and SR catalog when adding child tickets for incidents`, async function(assert) {
		//Arrange
		this.store.pushPayload(workspaceListData);
		this.server.loadFixtures('service-categories');
		this.server.loadFixtures('service-items');

		const incidentTicket = await this.store.findRecord('ticket', 164);
		this.set('model', incidentTicket);
		this.updateTabCount = sinon.spy();
		this.additionalOps = undefined;

		stubCurrentAccount({
			features: ['form_templates'],
			isMultiWorkspaceMode: true,
		});

		stubCurrentUser({
			...CURRENT_USER,
			userId: 15,
			scoped_privileges: {
				0: ['edit_ticket_properties', 'manage_tickets'],
			}
		});

		await render(hbs`
			<ModuleTickets::Details::RelatedTickets
				@model={{this.model}}
				@currentTab={{this.currentTab}}
				@updateTabCount={{this.updateTabCount}}
				@additionalOps={{this.additionalOps}}
				@page="ticket"
			/>
		`);

		await relatedTickets.openAddOrAssociateChildTicketsModal();

		// validate switcher between Form and Catalog
		assert.ok(relatedTickets.createChildFormVisible, 'Child Creation Form button is visible');
		assert.ok(relatedTickets.createChildViaCatalogVisible, 'Child Creation Catalog button is visible');

		// Add from form
		await relatedTickets.openAddOrAssociateChildTicketsModal();
		await relatedTickets.createChildForm();

		assert.ok(relatedTickets.hasAddChildTicketSideModal, 'Add Child Form is visible');
		// workspace dropdown is present
		assert.ok(relatedTickets.addNewChildWorkspaceDropdownVisible, 'Workspace dropdown is visible in child form');
		assert.ok(relatedTickets.templateSelectorVisible, 'Template selector is visible in child form');

		// Catalog form
		await relatedTickets.createChildSRForm();
		assert.ok(relatedTickets.srCatalogWorkspaceFilterVisible, 'Catalog workspace filter is visible');
		assert.equal(relatedTickets.srCatalogWorkspaceFilterText, this.intl.t('fs.common.all_workspaces'), 'Catalog workspace filter is set to All Workspaces placeholder');

		await relatedTickets.clickSrCatalogWorkspaceFilter();
		await click('[data-option-index="0"]');

		const workspaceModel = this.store.peekRecord('workspace', 8);
		const workspaceSelected = `HR ${workspaceModel.name}`;

		assert.equal(relatedTickets.srCatalogWorkspaceFilterText, workspaceSelected, 'Catalog workspace filter is set to HR Workspaces');
	});

	test(`MSP_ENV: Should display child creation form and SR catalog when adding child tickets for incidents without workspace dropdown`, async function(assert) {
		//Arrange
		this.store.pushPayload(workspaceListData);
		this.server.loadFixtures('service-categories');
		this.server.loadFixtures('service-items');

		const incidentTicket = await this.store.findRecord('ticket', 164);
		this.set('model', incidentTicket);
		this.updateTabCount = sinon.spy();
		this.additionalOps = undefined;

		stubCurrentAccount({
			features: ['form_templates', 'service_catalog'],
			isMultiWorkspaceMode: true,
		});

		stubCurrentUser({
			...CURRENT_USER,
			userId: 15,
			scoped_privileges: {
				0: ['edit_ticket_properties', 'manage_tickets'],
			}
		});

		await render(hbs`
			<ModuleTickets::Details::RelatedTickets
				@model={{this.model}}
				@currentTab={{this.currentTab}}
				@updateTabCount={{this.updateTabCount}}
				@additionalOps={{this.additionalOps}}
				@page="ticket"
			/>
		`);

		await relatedTickets.openAddOrAssociateChildTicketsModal();

		// validate switcher between Form and Catalog
		assert.ok(relatedTickets.createChildFormVisible, 'Child Creation Form button is visible');
		assert.ok(relatedTickets.createChildViaCatalogVisible, 'Child Creation Catalog button is visible');

		// Add from form
		await relatedTickets.openAddOrAssociateChildTicketsModal();
		await relatedTickets.createChildForm();

		assert.ok(relatedTickets.hasAddChildTicketSideModal, 'Add Child Form is visible');
		// workspace dropdown is present
		assert.ok(relatedTickets.addNewChildWorkspaceDropdownVisible, 'Workspace dropdown is visible in child form');
		assert.ok(relatedTickets.templateSelectorVisible, 'Template selector is visible in child form');

		// Catalog form
		await relatedTickets.createChildSRForm();
		assert.notOk(relatedTickets.srCatalogWorkspaceFilterVisible, 'Catalog workspace filter is not visible');
	});

	test('Should show eob predescessor ticket', async function(assert) {
		const mockTicket = await this.store.findRecord('ticket', 332);
		this.model = mockTicket;
		await render(hbs`<ModuleTickets::Details::RelatedTickets
			@model = {{this.model}}
			@currentTab={{this.currentTab}}
		/>`);
		assert.ok(eobTickets.predecessorTicketExist);
		await relatedTickets.clickPredecessorTicketNavTab();
		assert.equal(eobTickets.predecessorTicketCount, 1, '1 Predecessor ticket should exist');
		assert.notOk(eobTickets.predecessorTicketDelete);
	});

	test('should show eob successor tickets', async function(assert) {
		const mockTicket = await this.store.findRecord('ticket', 332);
		this.model = mockTicket;
		await render(hbs`<ModuleTickets::Details::RelatedTickets
			@model = {{this.model}}
			@currentTab={{this.currentTab}}
		/>`);
		assert.ok(eobTickets.successorTicketsExist);
		await relatedTickets.clickSuccessorTicketNavTab();
		assert.equal(eobTickets.successorTicketsCount, 2, '2 Successor tickets should exist');
		assert.notOk(eobTickets.successorTicketsDelete);
	});

	test('should show toaster or any error', async function(assert) {
		this.server.get('api/_/tickets/:id/mappings', {}, 500);
		const mockTicket = await this.store.findRecord('ticket', 332);
		this.model = mockTicket;
		let failureToastrSpy = spyFlashMessage("danger");
		await render(hbs`<ModuleTickets::Details::RelatedTickets
			@model = {{this.model}}
			@currentTab={{this.currentTab}}
		/>`);
		assert.ok(await failureToastrSpy.calledWith(this.intl.t("fs.errors.something_went_wrong")), "Expected failure toastr is shown");
	});

	test('Should show the Child Ticket as Nav tabs under related tickets', async function(assert) {
		stubCurrentAccount({ ...TEST_ACCOUNT });
		await renderBaseComponent();

		assert.ok(relatedTickets.hasChildTicketsNavBtn, 'Child Ticket Navbar button is shown')
		assert.equal(relatedTickets.childTickets.length, childTickets.length);
	})

	test('Should show the Similar Tickets section in related tickets ', async function (assert) {
		stubCurrentAccount(SIMILAR_TICKET_TEST_ACCOUNT);
		stubCurrentUser(CURRENT_USER);
		const mockTicket = await this.store.findRecord('ticket', 44);
		this.model = mockTicket;
		await renderBaseComponent();

		assert.ok(relatedTickets.similarTicketsListVisible, 'Similar tickets is shown');
	});

	test('similar tickets list has freddy-border when copilot sidebar is enabled and similarTicketsCount > 0', async function (assert) {
		stubCurrentAccount(SIMILAR_TICKET_TEST_ACCOUNT);
		stubCurrentUser(CURRENT_USER);
		const currentUser = this.owner.lookup('service:current-user');
		getSinonContext().stub(currentUser, 'isCopilotSidebarEnabled').returns(true);
		const mockTicket = await this.store.findRecord('ticket', 44);
		this.model = mockTicket;
		await renderBaseComponent();
		await settled();

		assert.ok(relatedTickets.similarTicketsListVisible, 'Similar tickets list is rendered');
		assert.ok(
			relatedTickets.similarTicketsListHasFreddyBorder,
			'freddy-border is applied when copilot is on and (gt similarTicketsCount 0)'
		);
	});

	test('similar tickets list does not have freddy-border when copilot is enabled but similarTicketsCount is 0', async function (assert) {
		stubCurrentAccount(SIMILAR_TICKET_TEST_ACCOUNT);
		stubCurrentUser(CURRENT_USER);
		const currentUser = this.owner.lookup('service:current-user');
		getSinonContext().stub(currentUser, 'isCopilotSidebarEnabled').returns(true);
		const mockTicket = await this.store.findRecord('ticket', 342);
		this.model = mockTicket;
		await renderBaseComponent();
		await settled();

		assert.ok(relatedTickets.similarTicketsListVisible, 'Similar tickets wrapper is still rendered for empty state');
		assert.notOk(
			relatedTickets.similarTicketsListHasFreddyBorder,
			'freddy-border is not applied when similarTicketsCount is 0'
		);
	});

	test('isCopilotSidebarEnabled delegates to current-user with ticket model', async function (assert) {
		stubCurrentAccount(SIMILAR_TICKET_TEST_ACCOUNT);
		stubCurrentUser(CURRENT_USER);
		const currentUser = this.owner.lookup('service:current-user');
		const stub = getSinonContext().stub(currentUser, 'isCopilotSidebarEnabled').returns(false);
		const mockTicket = await this.store.findRecord('ticket', 44);
		this.model = mockTicket;
		await renderBaseComponent();
		await settled();
		assert.ok(stub.calledWith(this.model), 'current-user receives the related ticket model');
	});

	test('Should show the empty state when there are no similar tickets suggested', async function (assert) {
		stubCurrentAccount(SIMILAR_TICKET_TEST_ACCOUNT);
		stubCurrentUser(CURRENT_USER);
		const mockTicket = await this.store.findRecord('ticket', 342);
		this.model = mockTicket;
		await renderBaseComponent();

		assert.ok(relatedTickets.similarTicketsEmptyStateVisible, 'Empty state is shown');
	});

	test('Should show the empty state in resolved tab when there are no resolved similar tickets suggested', async function (assert) {
		stubCurrentAccount(SIMILAR_TICKET_TEST_ACCOUNT);
		stubCurrentUser(CURRENT_USER);
		// Ticket with only unresolved suggested ticket and no resolved suggested ticket
		this.server.createList('ticket', 1, { type: 'Incident', status: 2, source: 3, priority: 1, workspace_id: 8 });
		const mockTicket = await this.store.findRecord('ticket', 1);
		this.model = mockTicket;
		await renderBaseComponent();

		assert.notOk(relatedTickets.similarTicketsEmptyStateVisible, 'The main empty state is not visible');
		assert.notOk(relatedTickets.similarTicketsUnresolvedEmptyStateVisible, 'The empty state inside unresolved tab is not visible');

		await relatedTickets.resolvedSimilarTicketsTab();
		assert.ok(relatedTickets.similarTicketsResolvedEmptyStateVisible, 'The empty state inside resolved tab is visible');
		await relatedTickets.unresolvedSimilarTicketsTab();
		assert.notOk(relatedTickets.similarTicketsUnresolvedEmptyStateVisible, 'The empty state inside unresolved tab is not visible');
	});

	test('Should show the empty state in unresolved tab when there are no unresolved similar tickets suggested', async function (assert) {
		stubCurrentAccount(SIMILAR_TICKET_TEST_ACCOUNT);
		stubCurrentUser(CURRENT_USER);
		// Ticket with only resolved suggested ticket and no unresolved suggested ticket
		this.server.createList('ticket', 10, { type: 'Incident', status: 2, source: 3, priority: 1, workspace_id: 8 });
		const mockTicket = await this.store.findRecord('ticket', 8);
		this.model = mockTicket;
		await renderBaseComponent();

		// If there are no unresolved tickets present, resolved tab is shown by default
		assert.ok(relatedTickets.resolvedSimilarTicketsVisible, 'Resolved similar tickets is present');

		await relatedTickets.unresolvedSimilarTicketsTab();
		assert.ok(relatedTickets.similarTicketsUnresolvedEmptyStateVisible, 'The empty state inside unresolved tab is visible');
	});

	test('Should show similar tickets in both tabs if both unresolved/resolved tickets are suggested', async function (assert) {
		stubCurrentAccount(SIMILAR_TICKET_TEST_ACCOUNT);
		stubCurrentUser(CURRENT_USER);
		// Ticket with both resolved suggested ticket and unresolved suggested ticket
		this.server.createList('ticket', 10, { type: 'Incident', status: 2, source: 3, priority: 1, workspace_id: 8 });
		const mockTicket = await this.store.findRecord('ticket', 7);
		this.model = mockTicket;
		await renderBaseComponent();

		assert.ok(relatedTickets.unresolvedSimilarTicketsVisible, 'Unresolved similar tickets is present');
		await relatedTickets.resolvedSimilarTicketsTab();
		assert.ok(relatedTickets.resolvedSimilarTicketsVisible, 'Resolved similar tickets is present');
	});

	test('Should show linked ticket count, linked problem count and open linked items modal with respective tab for similar tickets', async function (assert) {
		stubCurrentAccount(SIMILAR_TICKET_TEST_ACCOUNT);
		stubCurrentUser(CURRENT_USER);
		this.server.createList('ticket', 10, { type: 'Incident', status: 2, source: 3, priority: 1, workspace_id: 8 });
		const mockTicket = await this.store.findRecord('ticket', 7);
		this.model = mockTicket;
		await renderBaseComponent();

		assert.ok(relatedTickets.similarTicketsLinkedProblemVisible, 'Linked problem shown');
		assert.ok(relatedTickets.similarTicketsLinkedTicketVisible, 'Linked ticket shown');

		assert.notOk(relatedTickets.linkedTicketsModalVisible, 'Modal not visible');
		await relatedTickets.similarTicketsLinkedProblemClick();
		assert.ok(relatedTickets.linkedTicketsModalVisible, 'Modal visible');
		assert.ok(relatedTickets.linkedTicketsModalProblemTabActive, 'Problem tab active');
		assert.ok(relatedTickets.linkedTicketsModalProblemContent, 'Problems visible');
		assert.ok(relatedTickets.linkedTicketsModalTicketTabVisible, 'Ticket tab visible');
		assert.notOk(relatedTickets.linkedTicketsModalTicketTabActive, 'Ticket tab not active');
		assert.notOk(relatedTickets.linkedTicketsModalTicketContent, 'Ticket content not visible');
		await relatedTickets.linkedTicketsModalClose();
		assert.notOk(relatedTickets.linkedTicketsModalVisible, 'Modal not visible');
		await relatedTickets.similarTicketsLinkedTicketClick();
		assert.ok(relatedTickets.linkedTicketsModalTicketTabActive, 'Ticket tab active');
		assert.ok(relatedTickets.linkedTicketsModalTicketContent, 'Ticket content visible');
		assert.ok(relatedTickets.linkedTicketsModalProblemTabVisible, 'Problem tab is visible');
		assert.notOk(relatedTickets.linkedTicketsModalProblemTabActive, 'Problem tab is not active');
		assert.notOk(relatedTickets.linkedTicketsModalProblemContent, 'Problems is not visible');
		assert.ok(relatedTickets.linkedTicketsModalVisible, 'Modal visible');
		await relatedTickets.linkedTicketsModalClose();
		assert.notOk(relatedTickets.linkedTicketsModalVisible, 'Modal not visible');
	});

	test('Should not show child tickets tab in linked tickets modal for similar ticket with only linked problem and no linked ticket', async function (assert) {
		stubCurrentAccount(SIMILAR_TICKET_TEST_ACCOUNT);
		stubCurrentUser(CURRENT_USER);
		const mockTicket = await this.store.findRecord('ticket', 341);
		this.model = mockTicket;
		await renderBaseComponent();

		assert.ok(relatedTickets.similarTicketsLinkedProblemVisible, 'Linked problem shown');
		assert.notOk(relatedTickets.similarTicketsLinkedTicketVisible, 'Linked ticket not shown');

		assert.notOk(relatedTickets.linkedTicketsModalVisible, 'Modal not visible');
		await relatedTickets.similarTicketsLinkedProblemClick();
		assert.ok(relatedTickets.linkedTicketsModalVisible, 'Modal visible');
		assert.ok(relatedTickets.linkedTicketsModalProblemTabActive, 'Problem tab active');
		assert.ok(relatedTickets.linkedTicketsModalProblemContent, 'Problems visible');
		assert.notOk(relatedTickets.linkedTicketsModalTicketTabVisible, 'Ticket tab not visible');
		assert.notOk(relatedTickets.linkedTicketsModalTicketTabActive, 'Ticket tab not active');
		assert.notOk(relatedTickets.linkedTicketsModalTicketContent, 'Ticket content not visible');
		await relatedTickets.linkedTicketsModalCloseBtn();
		assert.notOk(relatedTickets.linkedTicketsModalVisible, 'Modal not visible');
	});

	test('Should show parent ticket in linked tickets modal for similar ticket with child hierarchy', async function (assert) {
		this.owner.register('service:module-fields', MockModuleFieldsService);
		stubCurrentAccount(SIMILAR_TICKET_TEST_ACCOUNT);
		stubCurrentUser(CURRENT_USER);
		const mockTicket = await this.store.findRecord('ticket', 44);
		this.model = mockTicket;
		await renderBaseComponent();
		this.server.get('/api/_/tickets/:id/parent_ticket', () => ({
			parent_ticket: tickets.find(t => t.id === 10)
		}));

		await relatedTickets.similarTicketsLinkedTicketClick();
		assert.ok(relatedTickets.linkedTicketsModalTicketContent, 'Ticket content visible');
		await relatedTickets.linkedTicketsModalTicketLink();
		assert.ok(relatedTickets.similarTicketsSummaryModalVisible, 'Summary modal opened');
		await relatedTickets.similarTicketsSummaryModalBackBtn();
		assert.ok(relatedTickets.linkedTicketsModalTicketContent, 'Back to ticket list from summary');
		await relatedTickets.linkedTicketsModalTicketLink();
		assert.ok(relatedTickets.similarTicketsSummaryModalVisible, 'Summary modal opened again');
		await relatedTickets.similarTicketsSummaryModalCloseBtn();
		assert.notOk(relatedTickets.similarTicketsSummaryModalVisible, 'Summary modal closed');
		assert.notOk(relatedTickets.linkedTicketsModalVisible, 'Linked Modal closed');
	});

	test('Should open ticket summary modal from linked tickets modal for linked child tickets', async function (assert) {
		this.owner.register('service:module-fields', MockModuleFieldsService);
		stubCurrentUser(CURRENT_USER);
		stubCurrentAccount(SIMILAR_TICKET_TEST_ACCOUNT);
		this.server.createList('ticket', 10, { type: 'Incident', status: 2, source: 3, priority: 1, workspace_id: 8 });
		const mockTicket = await this.store.findRecord('ticket', 7);
		this.model = mockTicket;
		this.server.get('/api/_/tickets/:id/child-tickets', () => ({
			child_tickets: tickets.filter(t => t.id === 10)
		}));
		await renderBaseComponent();

		await relatedTickets.similarTicketsLinkedTicketClick();
		assert.ok(relatedTickets.linkedTicketsModalTicketContent, 'Ticket content visible');
		await relatedTickets.linkedTicketsModalTicketLink();
		assert.ok(relatedTickets.similarTicketsSummaryModalVisible, 'Summary modal opened');
		assert.ok(relatedTickets.skillBadgeVisible, 'Skill badge is visible');
	});

	test('Should show error toaster for ticket summary modal for linked child ticket for which user does not have access', async function (assert) {
		const dangerFlashSpy = spyFlashMessage('danger');
		this.owner.register('service:module-fields', MockModuleFieldsService);
		stubCurrentUser(CURRENT_USER);
		stubCurrentAccount(SIMILAR_TICKET_TEST_ACCOUNT);
		this.server.createList('ticket', 10, { type: 'Incident', status: 2, source: 3, priority: 1, workspace_id: 8 });
		const mockTicket = await this.store.findRecord('ticket', 7);
		this.model = mockTicket;
		this.server.get('/api/_/tickets/:id/child-tickets', () => ({
			child_tickets: tickets.filter(t => t.id === 10)
		}));
		this.server.get('/api/_/tickets/:id', {}, 403);
		await renderBaseComponent();

		await relatedTickets.similarTicketsLinkedTicketClick();
		assert.ok(relatedTickets.linkedTicketsModalTicketContent, 'Ticket content visible');
		await relatedTickets.linkedTicketsModalTicketLink();
		assert.ok(dangerFlashSpy.calledOnce);
		assert.notOk(relatedTickets.similarTicketsSummaryModalVisible, 'Summary modal should not visible');
		assert.ok(relatedTickets.linkedTicketsModalTicketContent, 'Ticket list still visible');
	});

	test('Should not show linked ticket count or linked problem count even if present for resolved similar tickets', async function (assert) {
		stubCurrentAccount(SIMILAR_TICKET_TEST_ACCOUNT);
		stubCurrentUser(CURRENT_USER);
		this.server.createList('ticket', 10, { type: 'Incident', status: 2, source: 3, priority: 1, workspace_id: 8 });
		const mockTicket = await this.store.findRecord('ticket', 7);
		this.model = mockTicket;
		await renderBaseComponent();

		await relatedTickets.resolvedSimilarTicketsTab();
		assert.notOk(relatedTickets.similarTicketsLinkedProblemVisible, 'Linked problem not shown');
		assert.notOk(relatedTickets.similarTicketsLinkedTicketVisible, 'Linked ticket not shown');
	});

	test('Should be able to select the Similar Tickets and add it as Child Tickets to the Main ticket', async function (assert) {
		stubCurrentAccount(SIMILAR_TICKET_TEST_ACCOUNT);
		stubCurrentUser(CURRENT_USER);
		this.server.createList('ticket', 15, { type: 'Incident', status: 2, source: 3, priority: 1, workspace_id: 8 });
		const mockTicket = await this.store.findRecord('ticket', 14);
		this.model = mockTicket;
		this.updateTabCount = sinon.spy();
		this.model.requesterId = requesters[0];
		await render(hbs`<ModuleTickets::Details::RelatedTickets @model={{this.model}} @currentTab={{this.currentTab}} @updateTabCount={{this.updateTabCount}} @page='ticket' />`);

		await relatedTickets.associateCheckBoxes.objectAt(0).select();
		await relatedTickets.clickAddToChildSimilarTickets();
		assert.equal(relatedTickets.relatedChildTicketsCount, 2, 'Child Ticket is added to the related tickets');
		assert.ok(this.updateTabCount.calledOnce, 'Successfully updated related tickets tab count after new child ticket is associated');
	});

	test('Should show the toaster incase of 1 partial failure while adding the similar ticket as a child ticket to Main ticket', async function (assert) {
		stubCurrentAccount(SIMILAR_TICKET_TEST_ACCOUNT);
		stubCurrentUser(CURRENT_USER);
		const partialSuccessResp = {
			"success": "partial",
			"total_count": 2,
			"success_count": 1,
			"failed_count": 1,
			"errors": [
					{
							"ids": [ 12 ],
							"code": "access_denied",
							"message": "You are not authorized to perform this action."
					}
			]
		}
		this.server.post('api/_/tickets/:id/associate-child-tickets', {...partialSuccessResp}, 200);
		this.server.createList('ticket', 15, { type: 'Incident', status: 2, source: 3, priority: 1, workspace_id: 8 });
		const mockTicket = await this.store.findRecord('ticket', 14);
		this.model = mockTicket;
		this.updateTabCount = sinon.spy();
		let errorFlashSpy = spyFlashMessage('danger');
		this.model.requesterId = requesters[0];
		await render(hbs`<ModuleTickets::Details::RelatedTickets @model={{this.model}} @currentTab={{this.currentTab}} @updateTabCount={{this.updateTabCount}} @page='ticket' />`);

		await relatedTickets.associateCheckBoxes.objectAt(0).select();
		await relatedTickets.clickAddToChildSimilarTickets();
		assert.equal(relatedTickets.relatedChildTicketsCount, 1, 'Similar Tickets is added to the related tickets as Child Tickets');
		assert.ok(this.updateTabCount.calledOnce, 'Successfully updated related tickets tab count after new similar ticket is associated');
		assert.ok(await errorFlashSpy.calledOnce, 'Error toast message is shown');
	});

	test('Should show the toaster incase of multiple partial failure while adding the similar ticket as a child ticket to Main ticket', async function (assert) {
		stubCurrentAccount(SIMILAR_TICKET_TEST_ACCOUNT);
		stubCurrentUser(CURRENT_USER);
		const failureResponse = {
			"success": "partial",
			"total_count": 2,
			"success_count": 0,
			"failed_count": 2,
			"errors": [
					{
							"ids": [ 12, 3 ],
							"code": "access_denied",
							"message": "You are not authorized to perform this action."
					}
			]
		};
		this.server.post('api/_/tickets/:id/associate-child-tickets', {...failureResponse}, 200);
		this.server.createList('ticket', 15, { type: 'Incident', status: 2, source: 3, priority: 1, workspace_id: 8 });
		const mockTicket = await this.store.findRecord('ticket', 14);
		this.model = mockTicket;
		this.model.requesterId = requesters[0];
		await render(
			hbs`
				<UiComponents::AppToaster />
				<ModuleTickets::Details::RelatedTickets
					@model={{this.model}}
					@currentTab={{this.currentTab}}
					@page='ticket'
				/>`
		);

		await relatedTickets.associateCheckBoxes.objectAt(0).select();
		await relatedTickets.clickAddToChildSimilarTickets();
		await relatedTickets.clickFailedCountInToaster();
		assert.ok(relatedTickets.isFailedTicketsErrorModalVisible, 'Failed Tickets List Modal is opened');
		assert.equal(relatedTickets.failedTicketsErrorMessage, this.intl.t(`fs.bulk_actions.error_heading.${failureResponse.errors[0].code}`, {count: failureResponse.errors[0].ids.length}), 'Failed Tickets Error Message is Shown');
		assert.equal(relatedTickets.failedTicketsCount, failureResponse.errors[0].ids.length, 'Failed Tickets are Shown in Modal');
		assert.notOk(relatedTickets.relatedChildTicketsCount, 'Similar Tickets are not added to the related tickets as Child Tickets');
	});

	test('Should throw an error message incase of API failure while adding the similar ticket as a child ticket to Main ticket', async function (assert) {
		stubCurrentAccount(SIMILAR_TICKET_TEST_ACCOUNT);
		stubCurrentUser(CURRENT_USER);
		this.server.post('api/_/tickets/:id/associate-child-tickets', {}, 500);
		this.server.createList('ticket', 15, { type: 'Incident', status: 2, source: 3, priority: 1, workspace_id: 8 });
		const mockTicket = await this.store.findRecord('ticket', 14);
		let errorFlashSpy = spyFlashMessage('danger');
		this.model = mockTicket;
		this.model.requesterId = requesters[0];
		await render(hbs`<ModuleTickets::Details::RelatedTickets @model={{this.model}} @currentTab={{this.currentTab}} @updateTabCount={{this.updateTabCount}} @page='ticket' />`);

		await relatedTickets.associateCheckBoxes.objectAt(0).select();
		await relatedTickets.clickAddToChildSimilarTickets();
		assert.ok(await errorFlashSpy.calledWith(this.intl.t("fs.errors.something_went_wrong")), "Error toast message is shown");
	});

	test('Should able to merge the similar tickets to the main ticket', async function (assert) {
		stubCurrentAccount(SIMILAR_TICKET_TEST_ACCOUNT);
		stubCurrentUser(STUB_CURRENT_USER_PROBLEM);
		this.server.createList('ticket', 15, { type: 'Incident', status: 2, source: 3, priority: 1, workspace_id: 8 });
		const mockTicket = await this.store.findRecord('ticket', 14);
		const successFlash = spyFlashMessage('success');
		this.router = this.owner.lookup('route:tickets.show.index')
		this.sinon = getSinonContext();
		this.sinon.stub(this.router, 'refresh');
		this.model = mockTicket;
		await render(hbs`<ModuleTickets::Details::RelatedTickets @model={{this.model}} @currentTab={{this.currentTab}} @updateTabCount={{this.updateTabCount}} @page='ticket' />`);

		await relatedTickets.associateCheckBoxes.objectAt(0).select();
		await relatedTickets.clickMergeSimilarTickets();
		assert.true(relatedTickets.isMergeModalVisible, 'Merge Modal is visible');
		assert.equal(relatedTickets.mergeTicketsCount, 3, 'Checking the Merge tickets count')
		await relatedTickets.canMergeSimilarTickets();
		assert.true(relatedTickets.isMergeEntitiesVisible, 'Merge Entities View is visible');
		await relatedTickets.confirmMergeSimilarTickets();
		assert.ok(successFlash.calledOnce, 'Success Toaster is called');
		assert.ok(this.router.refresh.calledOnce, 'Router refresh method is called after the successful merge');
		assert.false(relatedTickets.isMergeModalVisible, 'Merge Modal is Closed');
	});

	test('Should be able create and add a problem to the Main ticket from Similar Tickets', async function (assert) {
		stubCurrentAccount({ features: ['predictive_intelligence', 'itil_modules'], isFreddyCopilotEnabled: true, isSimilarIncidentSuggesterEnabled: true });
		stubCurrentUser(STUB_CURRENT_USER_PROBLEM);

		let successFlash = spyFlashMessage('success');
		this.server.createList('ticket', 15, { type: 'Incident', status: 2, source: 3, priority: 1, workspace_id: 8 });
		const mockTicket = await this.store.findRecord('ticket', 14);
		this.model = mockTicket;
		await render(
			hbs`
				<ModuleTickets::Details::RelatedTickets
					@model={{this.model}}
					@currentTab={{this.currentTab}}
					@updateTabCount={{this.updateTabCount}}
					@page='ticket' />
			`);

		await relatedTickets.associateCheckBoxes.objectAt(0).select();
		await relatedTickets.clickCreateProblemSimilarTickets();
		assert.true(relatedTickets.isProblemAssociateModalVisible, 'Problem Associate Modal is visible');
		await FormFields.autocompleteSelectMultiple('requesterId', 'Support', '0');
		await relatedTickets.createProblemAndAssociate();
		assert.ok(successFlash.calledOnce, 'Success Toaster is shown');
	});

	test('Should show the error toaster while trying to create and associate a problem incase if the main ticket already has a problem associated with it', async function (assert) {
		stubCurrentAccount({ features: ['predictive_intelligence', 'itil_modules'], isFreddyCopilotEnabled: true, isSimilarIncidentSuggesterEnabled: true });
		stubCurrentUser(STUB_CURRENT_USER_PROBLEM);

		this.server.post('/api/_/problems', () => {
			return { errors: [{ detail: { field: 'already_associated', code: 'invalid_value' }, title: 'Invalid Attribute' }] };
		}, 500);
		let errorFlashSpy = spyFlashMessage('danger');
		this.server.createList('ticket', 15, { type: 'Incident', status: 2, source: 3, priority: 1, workspace_id: 8 });
		const mockTicket = await this.store.findRecord('ticket', 14);
		this.model = mockTicket;
		await render(
			hbs`
				<ModuleTickets::Details::RelatedTickets
					@model={{this.model}}
					@currentTab={{this.currentTab}}
					@updateTabCount={{this.updateTabCount}}
					@page='ticket' />
			`);

		await relatedTickets.associateCheckBoxes.objectAt(0).select();
		await relatedTickets.clickCreateProblemSimilarTickets();
		assert.true(relatedTickets.isProblemAssociateModalVisible, 'Problem Associate Modal is visible');
		await FormFields.autocompleteSelectMultiple('requesterId', 'Support', '0');
		await relatedTickets.createProblemAndAssociate();
		assert.ok(await errorFlashSpy.calledWith(this.intl.t('fs.tickets.errors.already_associated')), 'Error toast message is shown');
	});

	test('Should be able to associate the existing problem to the Main ticket from Similar Tickets', async function (assert) {
		stubCurrentAccount({ features: ['predictive_intelligence', 'itil_modules'], isFreddyCopilotEnabled: true, isSimilarIncidentSuggesterEnabled: true });
		stubCurrentUser(STUB_CURRENT_USER_PROBLEM);
		let successFlash = spyFlashMessage('success');
		this.server.createList('ticket', 15, { type: 'Incident', status: 2, source: 3, priority: 1, workspace_id: 8 });
		const mockTicket = await this.store.findRecord('ticket', 14);
		this.model = mockTicket;
		await render(
			hbs`
				<ModuleTickets::Details::RelatedTickets
					@model={{this.model}}
					@currentTab={{this.currentTab}}
					@updateTabCount={{this.updateTabCount}}
					@page='ticket' />
			`);

		await relatedTickets.associateCheckBoxes.objectAt(0).select();
		await relatedTickets.clickCreateProblemSimilarTickets();
    await Associations.changeToExistingEntitiesSection();
		await Associations.selectFirstResult();
		await Associations.linkExistingEntity();
		assert.ok(successFlash.calledOnce, 'Success Toaster is shown');
	});

	test('Should show the toaster incase of partial success while associating the existing problem from similar tickets', async function (assert) {
		stubCurrentAccount({ features: ['predictive_intelligence', 'itil_modules'], isFreddyCopilotEnabled: true, isSimilarIncidentSuggesterEnabled: true });
		stubCurrentUser(STUB_CURRENT_USER_PROBLEM);
		const failureResponse = {
			"success": "partial",
			"total_count": 2,
			"success_count": 0,
			"failed_count": 2,
			"errors": [
				{
					"ids": [ 2, 3 ],
					"code": "access_denied",
					"message": "You are not authorized to perform this action."
				}
			]
		};
		this.server.put('api/_/problems/:id/tickets/associate', {...failureResponse}, 200);
		this.server.createList('ticket', 15, { type: 'Incident', status: 2, source: 3, priority: 1, workspace_id: 8 });
		const mockTicket = await this.store.findRecord('ticket', 14);
		this.model = mockTicket;
		await render(
			hbs`
				<UiComponents::AppToaster />
				<ModuleTickets::Details::RelatedTickets
					@model={{this.model}}
					@currentTab={{this.currentTab}}
					@updateTabCount={{this.updateTabCount}}
					@page='ticket' />
			`);

		await relatedTickets.associateCheckBoxes.objectAt(0).select();
		await relatedTickets.clickCreateProblemSimilarTickets();
		await Associations.changeToExistingEntitiesSection();
		await Associations.selectFirstResult();
		await Associations.linkExistingEntity();
		await relatedTickets.clickFailedCountInToaster();
		assert.ok(relatedTickets.isFailedTicketsErrorModalVisible, 'Failed Tickets List Modal is opened');
		assert.equal(relatedTickets.failedTicketsErrorMessage, this.intl.t(`fs.bulk_actions.error_heading.${failureResponse.errors[0].code}`, {count: failureResponse.errors[0].ids.length}), 'Failed Tickets Error Message is Shown');
	});

	test('Should show the error toaster incase of API failure while associating the existing problem from similar tickets', async function (assert) {
		stubCurrentAccount({ features: ['predictive_intelligence', 'itil_modules'], isFreddyCopilotEnabled: true, isSimilarIncidentSuggesterEnabled: true });
		stubCurrentUser(STUB_CURRENT_USER_PROBLEM);
		this.server.put('api/_/problems/:id/tickets/associate', { errors: [{ status: 500 }] }, 500);
		let errorFlashSpy = spyFlashMessage('danger');
		this.server.createList('ticket', 15, { type: 'Incident', status: 2, source: 3, priority: 1, workspace_id: 8 });
		const mockTicket = await this.store.findRecord('ticket', 14);
		this.model = mockTicket;
		await render(
			hbs`
				<ModuleTickets::Details::RelatedTickets
					@model={{this.model}}
					@currentTab={{this.currentTab}}
					@updateTabCount={{this.updateTabCount}}
					@page='ticket' />
			`);

		await relatedTickets.associateCheckBoxes.objectAt(0).select();
		await relatedTickets.clickCreateProblemSimilarTickets();
		await Associations.changeToExistingEntitiesSection();
		await Associations.selectFirstResult();
		await Associations.linkExistingEntity();
		assert.ok(await errorFlashSpy.calledWith(this.intl.t('fs.errors.something_went_wrong')), 'Error toast message is shown');
	});

	test('Should show the error toaster incase if a similar ticket is already associated with problem', async function (assert) {
		stubCurrentAccount({ features: ['predictive_intelligence', 'itil_modules'], isFreddyCopilotEnabled: true, isSimilarIncidentSuggesterEnabled: true });
		stubCurrentUser(STUB_CURRENT_USER_PROBLEM);
		let errorFlashSpy = spyFlashMessage('danger');
		this.server.createList('ticket', 15, { type: 'Incident', status: 2, source: 3, priority: 1, workspace_id: 8 });
		const mockTicket = await this.store.findRecord('ticket', 14);
		this.model = mockTicket;
		await render(
			hbs`
				<ModuleTickets::Details::RelatedTickets
					@model={{this.model}}
					@currentTab={{this.currentTab}}
					@updateTabCount={{this.updateTabCount}}
					@page='ticket' />
			`);

		await relatedTickets.associateCheckBoxes.objectAt(1).select();
		await relatedTickets.clickCreateProblemSimilarTickets();
		assert.ok(await errorFlashSpy.calledWith(this.intl.t('fs.bulk_actions.error_heading.single_incident_association_exists')), 'Error toast message is shown');
	});

	test('Should show the actions (Add as Child, Re-assign and so on) when similar tickets are selected', async function (assert) {
		stubCurrentAccount(SIMILAR_TICKET_TEST_ACCOUNT);
		stubCurrentUser(CURRENT_USER);
		this.server.createList('ticket', 1, { type: 'Incident', status: 2, source: 3, priority: 1, workspace_id: 8 });
		const mockTicket = await this.store.findRecord('ticket', 1);
		this.model = mockTicket;
		await renderBaseComponent();

		assert.strictEqual(relatedTickets.similarTicketsActions.length, 0, 'Actions not shown');
		await relatedTickets.similarTicketsSelectAll();
		assert.ok(relatedTickets.similarTicketsActions.length > 0, 'Actions shown');
		await relatedTickets.similarTicketsSelectAll();
		assert.strictEqual(relatedTickets.similarTicketsActions.length, 0, 'Actions not shown');
		await relatedTickets.similarTicketsSelectFirstItem();
		assert.ok(relatedTickets.similarTicketsActions.length > 0, 'Actions shown');
		await relatedTickets.similarTicketsSelectFirstItem();
		assert.strictEqual(relatedTickets.similarTicketsActions.length, 0, 'Actions not shown');
	});

	test('Should show "show older tickets" button when there are tickets created in last 7 days', async function (assert) {
		stubCurrentAccount(SIMILAR_TICKET_TEST_ACCOUNT);
		stubCurrentUser(CURRENT_USER);
		this.server.createList('ticket', 25, { type: 'Incident', status: 2, source: 3, priority: 1, workspace_id: 8 });
		const mockTicket = await this.store.findRecord('ticket', 21);
		this.model = mockTicket;
		await renderBaseComponent();

		assert.strictEqual(relatedTickets.unresolvedSimilarTicketsList.length, 1, 'Only one ticket (recent) shown');
		await relatedTickets.similarTicketsShowOlderTickets();
		assert.strictEqual(relatedTickets.unresolvedSimilarTicketsList.length, 2, 'Two tickets (recent and old) shown');
	});

	test('Should show details of similar ticket in a modal when clicking on ticket link', async function (assert) {
		this.owner.register('service:module-fields', MockModuleFieldsService);
		stubCurrentUser(CURRENT_USER);
		stubCurrentAccount(SIMILAR_TICKET_TEST_ACCOUNT);
		this.server.createList('ticket', 10, { type: 'Incident', status: 2, source: 3, priority: 1, workspace_id: 8 });
		const mockTicket = await this.store.findRecord('ticket', 7);
		this.model = mockTicket;
		await renderBaseComponent();

		assert.ok(relatedTickets.similarTicketsListVisible, 'Similar tickets is shown');
		assert.notOk(relatedTickets.similarTicketsSummaryModalVisible, 'Summary modal not open');
		await relatedTickets.similarTicketsTicketLink();
		assert.ok(relatedTickets.similarTicketsSummaryModalVisible, 'Summary modal opened');
	});

	test('should show child/parent/successor/predecessor tickets in navigation tabs under related tickets tab', async function(assert) {
		stubCurrentAccount(SIMILAR_TICKET_TEST_ACCOUNT);
		stubCurrentUser(CURRENT_USER);
		this.server.get('/api/_/tickets/:id/child-tickets', { child_tickets: tickets }, 200);
		const mockTicket = await this.store.findRecord('ticket', 181);
		this.model = mockTicket;
		this.currentTab = {
			child_tickets_count: tickets.length,
			archived_child_tickets_count: tickets.length
		};
		await renderBaseComponent();
		assert.ok(relatedTickets.relatedTicketsNavTabs, 'child and Archived child tickets are rendered as tabs');
		assert.equal(relatedTickets.relatedChildTicketsCount, 3, 'Initially 3 tickets are shown in the list');
		await relatedTickets.clickViewMoreChildTickets();
		assert.equal(relatedTickets.relatedChildTicketsCount, tickets.length, 'All the tickets are shown on click of view more button');
		await relatedTickets.clickViewLessChildTickets();
		assert.equal(relatedTickets.relatedChildTicketsCount, 3, '3 tickets are shown in the list');
		await relatedTickets.clickArchivedChildTicketNavTab();
		assert.equal(relatedTickets.relatedArchivedChildTicketsCount, 3, 'Initially 3 Archived tickets are shown in the list');
		await relatedTickets.clickViewMoreChildArchivedTickets();
		assert.equal(relatedTickets.relatedArchivedChildTicketsCount, tickets.length, 'All the tickets are shown on click of view more button');
	});

	test('should be able to delete the child ticket in related tickets tab', async function(assert) {
		const successFlash = spyFlashMessage('success');
		stubCurrentUser(CURRENT_USER);
		this.server.get('/api/_/tickets/:id/child-tickets', () => ({
			child_tickets: tickets.filter(t => t.id === 10)
		}));
		this.server.delete('/api/_/tickets/:id/remove_child', {});
		const mockTicket = await this.store.findRecord('ticket', 181);
		this.model = mockTicket;
		this.updateTabCount = sinon.spy();
		await render(hbs`<ModuleTickets::Details::RelatedTickets @model={{this.model}} @currentTab={{this.currentTab}} @updateTabCount={{this.updateTabCount}} @page='ticket' />`);
		assert.equal(relatedTickets.relatedChildTicketsCount, 1, 'Initially 1 ticket is shown in the list');
		await relatedTickets.clickTicketCardDeleteBtn();
		assert.ok(successFlash.calledOnce, 'Delete Child ticket notification is shown');
		assert.equal(relatedTickets.relatedChildTicketsCount, 0, 'Child ticket deleted successfully');
	});

	test('should not show view more/view less for revamped related tickets if the tickets are not more than 3', async function(assert) {
		const mockTicket = await this.store.findRecord('ticket', 181);
		this.model = mockTicket;
		await renderBaseComponent();
		assert.ok(relatedTickets.relatedChildTicketsCount, 'Child Tickets are listed');
		assert.false(relatedTickets.isViewMoreChildTicketsVisible, 'View More button is hidden');
	});

	test('should not restrict the list to three in related tickets if there are no similar tickets', async function(assert) {
		this.server.get('/api/_/tickets/:id/similar-ticket-suggestions', { similar_ticket_suggestions: { resolved: [], unresolved: [] }}, 200);
		let ticketsList;
		this.server.get('/api/_/tickets/:id/child-tickets', (schema) => {
			ticketsList = A(schema.db.tickets);
			return { child_tickets: ticketsList }
		});
		const mockTicket = await this.store.findRecord('ticket', 181);
		this.model = mockTicket;
		this.currentTab = {
			child_tickets_count: 44,
			archived_child_tickets_count: 44
		};
		await renderBaseComponent();
		assert.ok(relatedTickets.relatedChildTicketsCount > 3, 'Child Tickets are listed');
		await relatedTickets.clickViewMoreChildTickets();
		assert.equal(relatedTickets.relatedChildTicketsCount, ticketsList.length, 'All the tickets are shown on click of view more button');
	});

	test('should show empty state in similar tickets if the similar ticket suggestions API fails', async function(assert) {
		stubCurrentAccount(SIMILAR_TICKET_TEST_ACCOUNT);
		stubCurrentUser(CURRENT_USER);
		this.server.get('/api/_/tickets/:id/similar-ticket-suggestions', { }, 500);
		let failureToastrSpy = spyFlashMessage("danger");
		const mockTicket = await this.store.findRecord('ticket', 181);
		this.model = mockTicket;
		await renderBaseComponent();
		assert.ok(await failureToastrSpy.calledWith(this.intl.t("fs.errors.something_went_wrong")), "Expected failure toastr is shown");
	});

	test('should use cached response for similar ticket suggestions API if the similar tickets service already has response', async function(assert) {
		stubCurrentAccount(SIMILAR_TICKET_TEST_ACCOUNT);
		stubCurrentUser(CURRENT_USER);
		this.server.createList('ticket', 10, { type: 'Incident', status: 2, source: 3, priority: 1, workspace_id: 8 });
		const mockTicket = await this.store.findRecord('ticket', 7);
		this.model = mockTicket;
		const similarTicketIds = similarIncidents[this.model.id];
		const similarTicketSuggestions = {
			resolved: similarTicketIds.similar_ticket_suggestions?.resolved,
		  unresolved: similarTicketIds.similar_ticket_suggestions?.unresolved
		};
		this.similarTickets = this.owner.lookup('service:similar-tickets');
		this.similarTickets._similarTicketSuggestionsResponse = similarTicketSuggestions;
		await renderBaseComponent();
		assert.ok(relatedTickets.similarTicketsListVisible, 'Similar tickets is shown');
	});

	test('should update the tab count once the child ticket is added and associated for revamped related tickets ', async function(assert) {
		stubCurrentUser(CURRENT_USER);
		// Mandatory to resolve such third party dependencies before rendering the component.
		await import('froala-editor');
		this.updateTabCount = sinon.spy();
		this.model.requesterId = requesters[0];

		await render(hbs`<ModuleTickets::Details::RelatedTickets @model={{this.model}} @currentTab={{this.currentTab}} @updateTabCount={{this.updateTabCount}} @page='ticket' />`);
		await relatedTickets.openAddOrAssociateChildTicketsModal();
		await relatedTickets.createChildForm();
		await NewTicket.toggleCopyParentTktDetailsCheckbox();
		await NewTicket.save();

		assert.ok(this.updateTabCount.calledWith(1), 'Successfully updated related tickets tab count after new child ticket is associated');
	});

	test('Should show main ticket group/agent pre-selected as default option for reassign popup in similar tickets', async function (assert) {
		stubCurrentAccount(SIMILAR_TICKET_TEST_ACCOUNT);
		stubCurrentUser(CURRENT_USER);
		this.server.createList('ticket', 1, { type: 'Incident', status: 2, source: 3, priority: 1, workspace_id: 8, group_id: 9 });
		const mockTicket = await this.store.findRecord('ticket', 1);
		const mainTicketGroupName = agentGroups.groups.find(g => g.id === mockTicket.groupId).name;
		this.model = mockTicket;
		await renderBaseComponent();

		await relatedTickets.associateCheckBoxes.objectAt(0).select();
		await relatedTickets.clickReassignSimilarTickets();

		assert.equal(relatedTickets.similarTicketsReassignPreselected, mainTicketGroupName, 'Main ticket group name preselected');
	});

	test('Should successfully reassign group/agent from reassign popup in similar tickets', async function (assert) {
		const successFlash = spyFlashMessage('success');
		stubCurrentAccount(SIMILAR_TICKET_TEST_ACCOUNT);
		stubCurrentUser(CURRENT_USER);
		this.server.createList('ticket', 10, { type: 'Incident', status: 2, source: 3, priority: 1, workspace_id: 8 });
		const mockTicket = await this.store.findRecord('ticket', 7);
		this.model = mockTicket;
		await renderBaseComponent();

		await relatedTickets.associateCheckBoxes.objectAt(0).select();
		await relatedTickets.clickReassignSimilarTickets();
		await relatedTickets.similarTicketsReassignSelect();
		await relatedTickets.similarTicketsReassignNestedSelect();

		assert.ok(successFlash.calledOnce);
	});

	test('Should show error toaster when reassign group/agent is failed in similar tickets', async function (assert) {
		const dangerFlashSpy = spyFlashMessage('danger');
		stubCurrentAccount(SIMILAR_TICKET_TEST_ACCOUNT);
		stubCurrentUser(CURRENT_USER);
		this.server.createList('ticket', 10, { type: 'Incident', status: 2, source: 3, priority: 1, workspace_id: 8 });
		const mockTicket = await this.store.findRecord('ticket', 7);
		this.model = mockTicket;
		this.server.put("/api/_/tickets/assign_multiple", () => {
			return { errors: [{ code: "violated_agent_groups_items", ids: [12], message: "Invalid agent group combination" }] }
		});
		await renderBaseComponent();

		await relatedTickets.associateCheckBoxes.objectAt(0).select();
		await relatedTickets.clickReassignSimilarTickets();
		await relatedTickets.similarTicketsReassignSelect();
		await relatedTickets.similarTicketsReassignNestedSelect();

		assert.ok(dangerFlashSpy.calledOnce);
	});

	test('Should show error toaster when multiple failed for reassign group/agent in similar tickets', async function (assert) {
		stubCurrentAccount(SIMILAR_TICKET_TEST_ACCOUNT);
		stubCurrentUser(CURRENT_USER);
		this.server.createList('ticket', 30, { type: 'Incident', status: 5, source: 14, priority: 1, workspace_id: 8 }, 'withResponder', 'withRequester');
		const mockTicket = await this.store.findRecord('ticket', 21);
		this.model = mockTicket;
		this.server.put("/api/_/tickets/assign_multiple", () => {
			return { errors: [{ code: "violated_agent_groups_items", ids: [11, 12], message: "Invalid agent group combination" }] }
		});
		await render(
			hbs`
				<UiComponents::AppToaster />
				<ModuleTickets::Details::RelatedTickets
					@model={{this.model}}
					@currentTab={{this.currentTab}}
					@updateTabCount={{this.updateTabCount}}
					@page='ticket' />
			`);

		await relatedTickets.similarTicketsShowOlderTickets();
		await relatedTickets.similarTicketsSelectAll();
		await relatedTickets.clickReassignSimilarTickets();
		await relatedTickets.similarTicketsReassignSelect();
		await relatedTickets.similarTicketsReassignNestedSelect();
		await relatedTickets.clickFailedCountInReassignToaster();
		assert.ok(relatedTickets.isFailedTicketsErrorModalVisible, 'Failed Tickets List Modal is opened');
	});

	test('[TC-61826912] Verify unresolved similar tickets can be assigned to agents', async function (assert) {
		let assignMultipleCalled = false;
		stubCurrentAccount(SIMILAR_TICKET_TEST_ACCOUNT);
		stubCurrentUser(CURRENT_USER);
		this.server.createList('ticket', 10, { type: 'Incident', status: 2, source: 3, priority: 1, workspace_id: 8 });
		this.server.put('/api/_/tickets/assign_multiple', () => {
			assignMultipleCalled = true;
			return { success: true };
		}, 200);
		const mockTicket = await this.store.findRecord('ticket', 7);
		this.model = mockTicket;
		await renderBaseComponent();

		await relatedTickets.unresolvedSimilarTicketsTab();
		await relatedTickets.associateCheckBoxes.objectAt(0).select();
		await relatedTickets.clickReassignSimilarTickets();
		await relatedTickets.similarTicketsReassignSelect();
		await relatedTickets.similarTicketsReassignNestedSelect();
		await settled();

		assert.ok(assignMultipleCalled, 'Unresolved similar ticket reassignment API is called');
	});

	test('[TC-61826911] Verify resolved similar tickets details are correctly displayed', async function (assert) {
		this.owner.register('service:module-fields', MockModuleFieldsService);
		stubCurrentAccount(SIMILAR_TICKET_TEST_ACCOUNT);
		stubCurrentUser(CURRENT_USER);
		this.server.createList('ticket', 10, { type: 'Incident', status: 2, source: 3, priority: 1, workspace_id: 8 });
		const mockTicket = await this.store.findRecord('ticket', 7);
		this.model = mockTicket;
		await renderBaseComponent();

		await relatedTickets.resolvedSimilarTicketsTab();
		assert.dom('[data-test-id="panel_resolved"] [data-test-id="ticket-card"]').exists('Resolved similar tickets are shown');
		assert.notOk(relatedTickets.similarTicketsSummaryModalVisible, 'Summary modal is not open initially');
		await relatedTickets.similarTicketsTicketLink();
		assert.ok(relatedTickets.similarTicketsSummaryModalVisible, 'Resolved similar ticket details open in summary modal');
	});

	test('[TC-61826910] Verify unresolved similar tickets details are correctly displayed', async function (assert) {
		this.owner.register('service:module-fields', MockModuleFieldsService);
		stubCurrentAccount(SIMILAR_TICKET_TEST_ACCOUNT);
		stubCurrentUser(CURRENT_USER);
		this.server.createList('ticket', 10, { type: 'Incident', status: 2, source: 3, priority: 1, workspace_id: 8 });
		const mockTicket = await this.store.findRecord('ticket', 7);
		this.model = mockTicket;
		await renderBaseComponent();

		await relatedTickets.unresolvedSimilarTicketsTab();
		assert.dom('[data-test-id="panel_unresolved"] [data-test-id="ticket-card"]').exists('Unresolved similar tickets are shown');
		assert.notOk(relatedTickets.similarTicketsSummaryModalVisible, 'Summary modal is not open initially');
		await relatedTickets.similarTicketsTicketLink();
		assert.ok(relatedTickets.similarTicketsSummaryModalVisible, 'Unresolved similar ticket details open in summary modal');
	});

	test('[TC-61826905] Verify unresolved similar tickets are not accessible from Ticket details page', async function (assert) {
		stubCurrentAccount(SIMILAR_TICKET_TEST_ACCOUNT);
		stubCurrentUser({
			privileges: ['edit_ticket_properties'],
			scoped_privileges: { 0: ['edit_ticket_properties'], 1: [], 2: [], 3: [] },
			language: 'en'
		});
		this.server.createList('ticket', 15, { type: 'Incident', status: 2, source: 3, priority: 1, workspace_id: 8 });
		this.server.get('/api/_/tickets/:id/similar-ticket-suggestions', () => ({
			similar_ticket_suggestions: { resolved: [], unresolved: [12, 3] }
		}));
		const mockTicket = await this.store.findRecord('ticket', 14);
		this.model = mockTicket;
		await renderBaseComponent();

		assert.notOk(relatedTickets.similarTicketsListVisible, 'Similar tickets section is hidden when unresolved similar tickets are not accessible');
	});

	test('should show EOB tickets in navigation tabs', async function(assert) {
		stubCurrentAccount({ features: ['predictive_intelligence', 'employee_onboarding'], isFreddyCopilotEnabled: true });
		this.server.createList('ticket', 10, { type: 'Incident', status: 2, source: 13, priority: 1, workspace_id: 8, hierarchy: 1 });
		const mockTicket = await this.store.findRecord('ticket', 7);
		this.model = mockTicket;
		await renderBaseComponent();
		assert.ok(relatedTickets.relatedTicketsNavTabs, 'Predecessor/Successor are rendered as tabs');
		await relatedTickets.clickPredecessorTicketNavTab();
		assert.ok(relatedTickets.eobTicketsExist);
	});

	test('MSP_ENV: should load new ticket side modal on click of add related tickets link', async function (assert) {
		stubCurrentUser(CURRENT_USER);
		stubCurrentAccount({
			features: ['form_templates'],
			isMultiWorkspaceMode: true,
		});

		await renderBaseComponent();
		await relatedTickets.openAddOrAssociateChildTicketsModal();
		// By default the new ticket side modal should be loaded
		assert.ok(relatedTickets.hasAddChildTicketSideModal);
	});

	test('[test-id: 61804206, 61804236] Should create a parent ticket successfully using the new Incident form', async function(assert) {
		const successFlash = spyFlashMessage('success');
		stubCurrentAccount({ ...TEST_ACCOUNT, temp_features: ['itsm_parent_association'] });
		stubCurrentUser(CURRENT_USER);
		await import('froala-editor');

		this.server.get('/api/_/ticket_form_fields', () => ({
			ticket_fields: ticketFormFields
		}));
		const ticket = this.server.create('ticket', 'withRequester', { hierarchy: 0, type: 'Incident',  status: 2, source: 13, priority: 1, custom_fields: { 'custom_text': 'abcd' } });

		this.model = await this.store.findRecord('ticket', ticket.id);
		this.updateTabCount = sinon.spy();
		this.currentTab = {
			child_tickets_count: 0,
			archived_child_tickets_count: 0
		};

		await render(hbs`<ModuleTickets::Details::RelatedTickets @model={{this.model}} @currentTab={{this.currentTab}} @updateTabCount={{this.updateTabCount}} @page='ticket' />`);

		await relatedTickets.openRelatedTicketsDropdown();
		await relatedTickets.openAddOrAssociateParentTicketsModal();
		await relatedTickets.createChildForm();
		await NewTicket.toggleCopyParentTktDetailsCheckbox();
		await FormFields.autocompleteSelectMultiple('requesterId', 'Support', '0');

		await NewTicket.fillCustomTextField('test');
		await FormFields.selectSingle('customFields.cust_dd_1', '1');
		await FormFields.selectSingle('customFields.msf_cust_multi_dd', '1');
		await FormFields.selectSingle('customFields.cust_sec_parent_dd', '2');
		await NewTicket.fillCustomSection2TextField('test');

		await NewTicket.save();

		assert.ok(successFlash.calledOnce, 'Success flash message is shown');
		assert.notOk(relatedTickets.hasAddChildTicketSideModal, 'Parent ticket modal is closed after creation');
		assert.notOk(relatedTickets.hasAddRelatedTicketsDropdown, 'Add Parent/Child ticket button is not displayed in the top section after adding a parent ticket');
	});

	test('[test-id: 61804208] Verify checking "capture details from child ticket" captures all default and custom fields data to the new INC form', async function(assert) {
		stubCurrentAccount({ ...TEST_ACCOUNT, temp_features: ['itsm_parent_association'] });
		stubCurrentUser(CURRENT_USER);
		await import('froala-editor');

		this.server.get('/api/_/ticket_form_fields', () => ({
			ticket_fields: ticketFormFields
		}));
		const ticket = this.server.create('ticket', 'withRequester', {
			hierarchy: 0,
			type: 'Incident',
			status: 2,
			source: 13,
			priority: 1,
			subject: 'Child ticket subject for capture',
			description: '<p>Child ticket description for capture</p>',
			custom_fields: { 'cust_text': 'captured_custom_value' }
		});

		this.model = await this.store.findRecord('ticket', ticket.id);
		this.model.customFields = ticket.custom_fields || {};
		this.updateTabCount = sinon.spy();
		this.currentTab = {
			child_tickets_count: 0,
			archived_child_tickets_count: 0
		};

		await render(hbs`<ModuleTickets::Details::RelatedTickets @model={{this.model}} @currentTab={{this.currentTab}} @updateTabCount={{this.updateTabCount}} @page='ticket' />`);

		await relatedTickets.openRelatedTicketsDropdown();
		await relatedTickets.openAddOrAssociateParentTicketsModal();
		await relatedTickets.createChildForm();
		await NewTicket.toggleCopyParentTktDetailsCheckbox();
		await settled();

		assert.ok(NewTicket.descriptionContent.includes('Child ticket'), 'Description is captured from child ticket');

		const priorityField = await FormFields.getDataForField('priority', true);
		const statusField = await FormFields.getDataForField('status', true);
		assert.equal(priorityField.selected, 'Low', 'Priority is captured from child ticket');
		assert.equal(statusField.selected, 'Open', 'Status is captured from child ticket');

		assert.equal(NewTicket.customTextFieldContent, 'captured_custom_value', 'Custom text field is captured from child ticket');
	});

	test('[test-id: 61804212] Verify error message when leaving mandatory fields and saving new INC form', async function(assert) {
		stubCurrentAccount({ ...TEST_ACCOUNT, temp_features: ['itsm_parent_association'] });
		stubCurrentUser(CURRENT_USER);
		await import('froala-editor');

		this.server.get('/api/_/ticket_form_fields', () => ({
			ticket_fields: ticketFormFields
		}));
		const ticket = this.server.create('ticket', 'withRequester', { hierarchy: 0, type: 'Incident', status: 2, source: 13, priority: 1 });

		this.model = await this.store.findRecord('ticket', ticket.id);
		this.updateTabCount = sinon.spy();
		this.currentTab = {
			child_tickets_count: 0,
			archived_child_tickets_count: 0
		};

		await render(hbs`<ModuleTickets::Details::RelatedTickets @model={{this.model}} @currentTab={{this.currentTab}} @updateTabCount={{this.updateTabCount}} @page='ticket' />`);

		await relatedTickets.openRelatedTicketsDropdown();
		await relatedTickets.openAddOrAssociateParentTicketsModal();
		await relatedTickets.createChildForm();

		await NewTicket.save();

		assert.ok(relatedTickets.hasAddChildTicketSideModal, 'Modal remains open when mandatory fields are left empty');
		assert.notOk(NewTicket.isFormValid, 'Form validation fails when mandatory fields are left empty');
		assert.ok(NewTicket.visibleRequiredFieldErrors.length > 0, 'Error message for mandatory field(s) is displayed');
	});

	test('[test-id: 61804217] Should associate an existing ticket as parent successfully', async function(assert) {
		stubCurrentAccount({ ...TEST_ACCOUNT, temp_features: ['itsm_parent_association'] });
		const successFlash = spyFlashMessage('success');
		this.server.post('api/_/tickets/:id/associate-parent-ticket', { success: true }, 200);

		const ticket = this.server.create('ticket', 'withRequester', { hierarchy: 0, type: 'Service Request', status: 2 });
		this.model = await this.store.findRecord('ticket', ticket.id);
		this.updateTabCount = sinon.spy();
		this.currentTab = {
			child_tickets_count: 0,
			archived_child_tickets_count: 0
		};

		stubCurrentUser(CURRENT_USER);

		this.additionalOps = { isNotIncident: true, closedEntity: false, resolvedEntity: false }

		await render(hbs`<ModuleTickets::Details::RelatedTickets @model={{this.model}} @currentTab={{this.currentTab}} @updateTabCount={{this.updateTabCount}} @additionalOps={{this.additionalOps}} @page='ticket' />`);

		await relatedTickets.openRelatedTicketsDropdown();
		await relatedTickets.openAddOrAssociateParentTicketsModal();
		await relatedTickets.associateExistingSR.objectAt(1).select();
		assert.ok(relatedTickets.associateExistingSRSectionVisible, 'Associate existing section is visible');
		relatedTickets.tktSearchInput('test');
		await relatedTickets.tktSearchInputTrigger({code: 'Enter'});
		await waitFor('[data-test-id="associate-radio"]');
		await relatedTickets.associateFirstParentSearchResult();
		await relatedTickets.associateSRSave();

		assert.ok(successFlash.calledOnce, 'Success flash message is shown');
	});

	test('[test-id: 61804216] Associating existing parent ticket: should enforce single selection and show success message', async function(assert) {
		stubCurrentAccount({ ...TEST_ACCOUNT, temp_features: ['itsm_parent_association'] });
		const successFlash = spyFlashMessage('success');
		this.server.post('api/_/tickets/:id/associate-parent-ticket', { success: true }, 200);

		const ticket = this.server.create('ticket', 'withRequester', { hierarchy: 0, type: 'Incident' });
		this.model = await this.store.findRecord('ticket', ticket.id);
		this.updateTabCount = sinon.spy();
		this.currentTab = {
			child_tickets_count: 0,
			archived_child_tickets_count: 0
		};
		stubCurrentUser(CURRENT_USER);
		await render(hbs`<ModuleTickets::Details::RelatedTickets @model={{this.model}} @currentTab={{this.currentTab}} @updateTabCount={{this.updateTabCount}} @additionalOps={{this.additionalOps}} @page='ticket' />`);

		await relatedTickets.openRelatedTicketsDropdown();
		await relatedTickets.openAddOrAssociateParentTicketsModal();
		await relatedTickets.associateExistingSR.objectAt(1).select();
		assert.ok(relatedTickets.associateExistingSRSectionVisible, 'Associate existing section is visible');
		relatedTickets.tktSearchInput('test');
		await relatedTickets.tktSearchInputTrigger({code: 'Enter'});
		await waitFor('[data-test-id="associate-radio"]');
		// Verify radio buttons are present (not checkboxes)
		assert.ok(relatedTickets.associateParentRadioButtons.length, 'Radio buttons are shown for parent ticket selection');

		// Select first ticket
		await relatedTickets.associateParentRadioButtons.objectAt(0).select();
		assert.ok(relatedTickets.associateParentRadioButtons.objectAt(0).selected, 'First ticket is selected');
		assert.notOk(relatedTickets.associateParentRadioButtons.objectAt(1).selected, 'Second ticket is not selected');

		// Select second ticket - first should be deselected
		await relatedTickets.associateParentRadioButtons.objectAt(1).select();
		assert.notOk(relatedTickets.associateParentRadioButtons.objectAt(0).selected, 'First ticket is deselected when second is selected');
		assert.ok(relatedTickets.associateParentRadioButtons.objectAt(1).selected, 'Second ticket is selected');

		await relatedTickets.associateSRSave();
		assert.ok(successFlash.calledOnce, 'Success flash message is shown');
	});

	test('[test-id: 61804215] Should create a parent SR successfully using the new Service Request form', async function(assert) {
		stubCurrentAccount({ ...TEST_ACCOUNT, temp_features: ['itsm_parent_association'] });
		const successFlash = spyFlashMessage('success');
		this.server.loadFixtures('service-categories');
		this.server.loadFixtures('service-items');

		const ticket = this.server.create('ticket', 'withRequester', { hierarchy: 0, type: 'Service Request' });
		this.model = await this.store.findRecord('ticket', ticket.id);
		this.updateTabCount = sinon.spy();
		this.currentTab = {
			child_tickets_count: 0,
			archived_child_tickets_count: 0
		};

		stubCurrentUser(CURRENT_USER);

		this.additionalOps = { isNotIncident: true, closedEntity: false, resolvedEntity: false }

		await render(hbs`<ModuleTickets::Details::RelatedTickets @model={{this.model}} @currentTab={{this.currentTab}} @updateTabCount={{this.updateTabCount}} @additionalOps={{this.additionalOps}} @page='ticket' />`);

		await waitFor('.add-related-tickets-dropdown-trigger', { timeout: 5000 });
		await relatedTickets.openRelatedTicketsDropdown();
		await relatedTickets.openAddOrAssociateParentTicketsModal();
		await relatedTickets.adobeCardClickable();

		await waitFor('[data-test-id="place-req"]', { timeout: 5000 });
		await relatedTickets.placeAddItemRequestBtnClick();

		assert.ok(successFlash.calledOnce, 'Success flash message is shown');
	});

	test('[test-id: 61804223] Should be able to select the Similar Tickets and add it as Parent Ticket to the Main ticket', async function (assert) {
		stubCurrentAccount({ ...SIMILAR_TICKET_TEST_ACCOUNT, temp_features: ['itsm_parent_association'] });
		stubCurrentUser(CURRENT_USER);

		const ticket = this.server.create('ticket', 'withRequester', { hierarchy: 0, type: 'Incident', status: 2, source: 3, priority: 1, workspace_id: 8 });
		this.model = await this.store.findRecord('ticket', ticket.id);

		this.updateTabCount = sinon.spy();
		this.currentTab = {
			child_tickets_count: 0,
			archived_child_tickets_count: 0
		};
		await render(hbs`<ModuleTickets::Details::RelatedTickets @model={{this.model}} @currentTab={{this.currentTab}} @updateTabCount={{this.updateTabCount}} @page='ticket' />`);

		await relatedTickets.associateCheckBoxes.objectAt(0).select();
		await relatedTickets.clickAddAsParentSimilarTickets();
		assert.ok(this.updateTabCount.calledOnce, 'Successfully updated related tickets tab count after similar ticket is associated as parent');
	});

	test('[test-id: 61804224] Should be able to select the existing parent ticket from Similar Tickets and add it as Parent Ticket to the Main ticket', async function (assert) {
		stubCurrentAccount({ ...SIMILAR_TICKET_TEST_ACCOUNT, temp_features: ['itsm_parent_association'] });
		stubCurrentUser(CURRENT_USER);

		const ticket = this.server.create('ticket', 'withRequester', { hierarchy: 0, type: 'Incident', status: 2, source: 3, priority: 1, workspace_id: 8 });
		this.model = await this.store.findRecord('ticket', ticket.id);

		const similarOne = this.server.create('ticket', 'withRequester', { hierarchy: 2, type: 'Incident', status: 2, source: 3, priority: 1, workspace_id: 8 });

		this.server.get('/api/_/tickets/:id/similar-ticket-suggestions', () => {
			return {
				similar_ticket_suggestions: {
					resolved: [],
					unresolved: [similarOne.id]
				}
			};
		});

		this.server.get('/api/_/tickets/:id/similar-ticket-details', () => {
			return [similarOne]
		});

		this.updateTabCount = sinon.spy();
		this.currentTab = {
			child_tickets_count: 0,
			archived_child_tickets_count: 0
		};
		await render(hbs`<ModuleTickets::Details::RelatedTickets @model={{this.model}} @currentTab={{this.currentTab}} @updateTabCount={{this.updateTabCount}} @page='ticket' />`);

		await relatedTickets.associateCheckBoxes.objectAt(0).select();
		await relatedTickets.clickAddAsParentSimilarTickets();
		assert.ok(this.updateTabCount.calledOnce, 'Successfully updated related tickets tab count after similar ticket is associated as parent');
	});

	test('[test-id: 61804225] Should be able to select the existing child ticket from Similar Tickets and add it as Parent Ticket to the Main ticket', async function (assert) {
		stubCurrentAccount({ ...SIMILAR_TICKET_TEST_ACCOUNT, temp_features: ['itsm_parent_association'] });
		stubCurrentUser(CURRENT_USER);
		const dangerFlashSpy = spyFlashMessage('danger');

		const intlService = this.owner.lookup('service:intl');
		intlService.exists = sinon.stub().returns(true);

		const ticket = this.server.create('ticket', 'withRequester', { hierarchy: 0, type: 'Incident', status: 2, source: 3, priority: 1, workspace_id: 8 });
		this.model = await this.store.findRecord('ticket', ticket.id);

		const similarOne = this.server.create('ticket', 'withRequester', { hierarchy: 2, type: 'Incident', status: 2, source: 3, priority: 1, workspace_id: 8 });

		this.server.get('/api/_/tickets/:id/similar-ticket-suggestions', () => {
			return {
				similar_ticket_suggestions: {
					resolved: [],
					unresolved: [similarOne.id]
				}
			};
		});

		this.server.get('/api/_/tickets/:id/similar-ticket-details', () => {
			return [similarOne]
		});

		this.server.post('api/_/tickets/:id/associate-parent-ticket', () => {
			return { errors: [{ detail: { field: 'parent_ticket', code: 'ticket_already_has_parent' } }] };
		}, 500);

		this.updateTabCount = sinon.spy();
		this.currentTab = {
			child_tickets_count: 0,
			archived_child_tickets_count: 0
		};
		await render(hbs`<ModuleTickets::Details::RelatedTickets @model={{this.model}} @currentTab={{this.currentTab}} @updateTabCount={{this.updateTabCount}} @page='ticket' />`);

		await relatedTickets.associateCheckBoxes.objectAt(0).select();
		await relatedTickets.clickAddAsParentSimilarTickets();
		assert.ok(await dangerFlashSpy.calledWith(this.intl.t('fs.bulk_actions.error_heading.ticket_already_has_parent')), 'Error flash message is shown (fallback when translation key missing)');
	});

	test('[test-id: 61804226] When main ticket is parent, verify Add parent button is not shown in similar tickets section', async function (assert) {
		stubCurrentAccount({ ...SIMILAR_TICKET_TEST_ACCOUNT, temp_features: ['itsm_parent_association'] });
		stubCurrentUser(CURRENT_USER);

		const ticket = this.server.create('ticket', 'withRequester', { hierarchy: 2, type: 'Incident', status: 2, source: 3, priority: 1, workspace_id: 8 });
		this.model = await this.store.findRecord('ticket', ticket.id);

		this.server.createList('ticket', 2, 'withRequester', { hierarchy: 0, type: 'Incident', status: 2, source: 3, priority: 1, workspace_id: 8 });

		this.updateTabCount = sinon.spy();
		this.currentTab = {
			child_tickets_count: 0,
			archived_child_tickets_count: 0
		};
		await render(hbs`<ModuleTickets::Details::RelatedTickets @model={{this.model}} @currentTab={{this.currentTab}} @updateTabCount={{this.updateTabCount}} @page='ticket' />`);

		await relatedTickets.associateCheckBoxes.objectAt(0).select();
		assert.notOk(relatedTickets.hasAddAsParentSimilarTicketsBtn, 'Add as Parent button is not shown in freddy section when main ticket is parent');
	});

	test('[test-id: 61804230][FCT] Verify agent can remove the linked parent ticket', async function (assert) {
		stubCurrentAccount({ ...TEST_ACCOUNT, temp_features: ['itsm_parent_association'] });
		stubCurrentUser(CURRENT_USER);

		const successFlash = spyFlashMessage('success');
		const ticket = this.server.create('ticket', 'withRequester', { hierarchy: 1, type: 'Incident', status: 2, source: 3, priority: 1, workspace_id: 8 });
		this.model = await this.store.findRecord('ticket', ticket.id);

		const parentTicket = this.server.create('ticket', 'withRequester', { hierarchy: 2, type: 'Incident', status: 2, source: 3, priority: 1, workspace_id: 8 });
		this.server.get('/api/_/tickets/:id/parent_ticket', () => ({ parent_ticket: parentTicket}));
		this.server.delete('/api/_/tickets/:id/remove_parent', { success: true }, 200);

		this.currentTab = {
			child_tickets_count: parentTicket.child_tickets_count,
			archived_child_tickets_count: 0
		};
		this.additionalOps = { isNotIncident: false, closedEntity: false, resolvedEntity: false };
		this.updateTabCount = sinon.spy();

		await render(hbs`<ModuleTickets::Details::RelatedTickets @model={{this.model}} @currentTab={{this.currentTab}} @updateTabCount={{this.updateTabCount}} @additionalOps={{this.additionalOps}} @page='ticket' />`);

		assert.ok(relatedTickets.ticketDeleteExist, 'Linked parent ticket and delete button are visible');
		await relatedTickets.clickTicketCardDeleteBtn();
		assert.ok(successFlash.calledOnce, 'Success flash message is shown after removing parent ticket');
		assert.equal(relatedTickets.relatedChildTicketsCount, 0, 'Child ticket deleted successfully');
	});

	test('[test-id: 61804228, 61804229][FCT] Should not show add parent button if SR is under approval', async function(assert) {
		stubCurrentAccount({ ...SIMILAR_TICKET_TEST_ACCOUNT, temp_features: ['itsm_parent_association'] });
		stubCurrentUser(CURRENT_USER);

		const ticket = this.server.create('ticket', 'withRequester', { hierarchy: 0, type: 'Service Request', status: 2, source: 3, priority: 1, workspace_id: 8, approval_status: 0 });
		this.model = await this.store.findRecord('ticket', ticket.id);

		this.updateTabCount = sinon.spy();
		this.currentTab = {
			child_tickets_count: 0,
			archived_child_tickets_count: 0
		};
		await render(hbs`<ModuleTickets::Details::RelatedTickets @model={{this.model}} @currentTab={{this.currentTab}} @updateTabCount={{this.updateTabCount}} @page='ticket' />`);

		assert.notOk(relatedTickets.hasOpenRelatedTicketsDropdown, 'Related tickets dropdown is not visible');
		assert.notOk(relatedTickets.hasAddParentTicketsBtn, 'Add parent button not visible in main ticket section');

		await relatedTickets.associateCheckBoxes.objectAt(0).select();
		assert.notOk(relatedTickets.hasAddAsParentSimilarTicketsBtn, 'Add as parent button not visible in similar tickets section');
	});
});
