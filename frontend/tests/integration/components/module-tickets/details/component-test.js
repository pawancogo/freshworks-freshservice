import { A } from '@ember/array';
import { set } from '@ember/object';
import { hbs } from 'ember-cli-htmlbars';
import { module, skip, test } from 'qunit';
import { triggerKeyDown } from 'ember-keyboard';
import { getContext, render, settled, waitFor, click, triggerEvent, waitUntil, findAll, find, clearRender } from '@ember/test-helpers';
import { keyDown } from 'ember-keyboard/test-support/test-helpers';
import { selectChoose } from 'ember-power-select/test-support';

import sinon from 'sinon';
import spyFlashMessage from "freshservice/tests/lib/spy-flash-message";

// setups
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import Response from 'ember-cli-mirage/response';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupFroalaEditor } from 'freshservice/tests/lib/test-helpers/setup-froala-editor';
import windowMock, { setupWindowMock } from 'ember-window-mock';

// fixtures
import agentGroups from 'freshservice/mirage/fixtures/agents_groups';
import ticketFormFields from 'freshservice/mirage/fixtures/ticket-form-fields';
import workspaceListData from 'freshservice/mirage/fixtures/workspaces/list';
import multiWorkspaceFormFields from 'freshservice/mirage/fixtures/multi-workspace-ticket-form-fields';

// services
import Service from '@ember/service';
import ModuleFieldsService from 'freshservice/services/module-fields';
import FreddyTranslationService from 'freshservice/services/freddy/translations';
import { LANGUAGES } from 'freshservice/constants/common/languages';


// constants
import { MODULE_CONFIG } from 'freshservice/constants/tickets/module-config';
import { TICKET_DETAILS_FIELD_CONFIG } from 'freshservice/constants/common/form-field-configs/details/ticket';
import { TICKET_DETAILS_FIELDS_MAP, TICKET_EXCLUDED_FIELDS } from 'freshservice/constants/tickets/ticket-property';
import { COMMON_SHORTCUTS, TICKET_LIST, TICKET_VIEW, MODIFIER_KEYS, TABLE_SHORTCUTS } from 'freshservice/constants/keyboard-shortcut-trap';
import { SR_LIMITS } from 'freshservice/constants/tickets/attachments-widget';
import { REACT_COMPONENTS_MAP } from 'freshservice/constants/react/render-component-map';
import { FIREHYDRANT_SOURCE_ID } from 'freshservice/constants/ticket';
import { COPILOT_SIDEBAR_OPEN_LS } from 'freshservice/services/copilot-sidebar';

// pages
import Tasks from 'freshservice/tests/pages/components/module-tickets/tasks';
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import TicketDetails, {
	FIREHYDRANT_WIDGET_SIDEBAR_ICON_SELECTOR,
} from 'freshservice/tests/pages/components/module-tickets/detail';
import DetailsTab from 'freshservice/tests/pages/components/module-tickets/details-tab';
import Conversation from 'freshservice/tests/pages/components/module-tickets/conversation';
import TaskPage from 'freshservice/tests/pages/components/ui-components/common-module/tabs/tasks';
import PropertyForm from 'freshservice/tests/pages/components/module-tickets/property-form';
import RelatedTickets from 'freshservice/tests/pages/components/module-tickets/related-tickets';
import freddySummary from 'freshservice/tests/pages/components/module-tickets/freddy-summary';
import resolutionSummary from 'freshservice/tests/pages/components/module-tickets/resolution-summary';
import Summary from 'freshservice/tests/pages/components/module-tickets/summary';
import NewTicket from 'freshservice/tests/pages/components/module-tickets/new-ticket';
import { TRANSLATE_SELECTORS, FreddyTranslatorObj } from 'freshservice/tests/pages/components/app-components/freddy/translations';
import { meetingsListWidget } from 'freshservice/tests/pages/components/app-components/collab-widget/tools/zoom/meetings-list';
import statusPageTab from 'freshservice/tests/pages/components/app-components/collab-widget/tools/status-page/status-page-tab';
import AttachmentsWidget from 'freshservice/tests/pages/components/module-tickets/attachments-widget';
import editTicketForm from 'freshservice/tests/pages/components/module-tickets/edit-form';
import requestedItem from 'freshservice/tests/pages/components/module-tickets/requested-item';
import experienceScoreCardPage from 'freshservice/tests/pages/components/module-tickets/details/experience-score-card-widget';
import PLAY_GOD_USER from 'freshservice/tests/constants/play-god-user';
import Page from 'freshservice/tests/pages/components/app-components/time-entries/time-entries';
import AutoCompleteField from 'freshservice/tests/pages/components/form-fields/autocomplete-control-model-page';
import { FIREHYDRANT_APP_LOADING_FALLBACK_MS } from 'freshservice/constants/tickets/firehydrant';
import {
	resolveMarketplaceSidebarAppsListForStub,
} from 'freshservice/tests/lib/firehydrant';
const MOCK_DATA = {
	newTask: {
		title: "New Mock task",
		description: "description for task",
		ownerId: "1",
		groupId: "1",
		notifyBefore: "2",
		status: "1"
	}
};

const FREDDY_TEST_ACCOUNT = {
	isFreddyCopilotEnabled: true,
	skipFreddyAddonCheck: true,
	isTicketSummaryEnabled: true,
	subscription: {},
};

const user = {
	"department_ids": [],
	"group_ids": [],
	"reporting_manager_id": null,
	"role_ids": [1],
	"first_name": "Support",
	"last_name": null,
	"job_title": null,
	"email": "sample@freshservice.com",
	"phone": null,
	"mobile": null,
	"department_head": false,
	"time_zone": "Chennai",
	"time_format": "12h",
	"language": "en",
	"vip_user": false,
	"location_id": null
};

// eslint-disable-next-line ember/no-test-import-export
export class MockFieldsService extends ModuleFieldsService {
	ticketFormFields = A([...ticketFormFields]);

	ticketFormFieldHash = Object.freeze({
		status: {
			choices: [
				{ id: 2, value: 'Open' },
				{ id: 3, value: 'Pending' },
				{ id: 4, value: 'Resolved' },
				{ id: 5, value: 'Closed' }
			]
		}
	});

	getFormField(fieldName, module) {
		return this[`${module}FormFields`].findBy('name', fieldName);
	}
}

// eslint-disable-next-line ember/no-test-import-export
export class MockSocketsTicketDetailsAgentCollisionRtsService extends Service {
	viewersIds = [];
	repliersIds = [];

	subscribeReplyEvent() {}
	unSubscribeReplyEvent() {}
	channels() {}
}

class StubSimilarTicketsService extends Service {
	_similarTicketSuggestionsResponse = {
		resolved: [{ id: 1 }],
		unresolved: []
	};

	resetServiceState() {
    this._similarTicketSuggestionsResponse = null;
  }

}

class MockSocketsTicketDetailsFreddyRtsService extends Service {
	// dummy attr used to toggle whether the response should be received from cache or RTS
	fromCache = false;
	subscribeFreddyChannel(callback, messageHandler) {

		if (this.fromCache) {
			callback(); // cache
		} else {
			messageHandler({ msg: `{"generated_text": "Sample Data from RTS", "prompt_io_trace_id": "1234"}` }); // RTS
		}
	}
	unSubscribeFreddyChannel(callback) {
		callback?.();
	}
}

module('Integration | Component | module-tickets/details', function(hooks) {
	setupRenderingTest(hooks);
  setupTranslations(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupFroalaEditor(hooks);
	setupWindowMock(hooks);

	function freddyAccountRTSSetup(freddyAcctConfig) {
		this.server.create('conversation');
		stubCurrentAccount(freddyAcctConfig || FREDDY_TEST_ACCOUNT);
		//eslint-disable-next-line
		this.owner.register("service:socket-actions-rts", Service.extend({}));
		//eslint-disable-next-line
		this.owner.register("service:sockets.ticket-details-freddy-rts", MockSocketsTicketDetailsFreddyRtsService);
		this.freddyRTSService = this.owner.lookup('service:sockets.ticket-details-freddy-rts');
	}

	function resolutionSummaryBRSetup() {
		this.server.get(`/api/_/tickets/:id/tabs`, () => [{
			name: 'resolution_notes'
		}], 200);

		this.server.get('/api/_/ws/:id/business_rules', (schema, request) => {
			let wsId = parseInt(request.params.id);
			const { form_type } = request.queryParams;

			return {
				business_rules: schema.db.businessRules?.where({ workspace_id: wsId, form_type }),
				user: {...user, 'workspace_ids': [wsId]}
			};
		});

		const BR_TEST_ACCOUNT = {
			features: ['business_rules'],
			temp_features: [],
			subscription: {}
		};

		stubCurrentAccount(BR_TEST_ACCOUNT);
	}

	function overrideTabsServerData(server) {
		server.get(
			'/api/_/tickets/:id/tabs',
			() => [
				{
					name: 'related_tickets',
					hierarchy: 2,
					count: 2,
					archived_child_tickets_count: 0,
					child_tickets_count: 2,
					archived_successor_tickets_count: 0,
					successor_tickets_count: 0,
				},
			],
			200
		);
	}

	hooks.beforeEach(async function(){
		this.store = this.owner.lookup('service:store');
		this.server.loadFixtures("users");
		this.server.loadFixtures('ticketTaskFields');
		this.server.loadFixtures('ticketFormFields');
		this.server.loadFixtures('tickets');
		this.server.loadFixtures('conversations');
		this.server.loadFixtures('agents_groups');
		this.sinon = getSinonContext();

		this.store.pushPayload({...agentGroups});
		await this.store.findAll('workspace');

		stubCurrentUser({
			scoped_privileges: { 0: ['manage_tickets', 'edit_ticket_properties', 'reply_ticket', 'forward_ticket', 'view_time_entries', 'manage_ticket_tasks'], 1: [], 2: [], 3: [] },
			privileges: ['manage_tickets', 'edit_ticket_properties', 'reply_ticket', 'forward_ticket', 'view_time_entries', 'manage_ticket_tasks', 'view_solutions', 'move_tickets'],
			preferences: { shortcuts_enabled: true },
			userData: {
				privileged_workspaces: {
					manage_scenario_automation_rules: [8, 11, 9, 12, 23]
				}
			}
		});

		stubCurrentAccount({ features: ['workload_management'], temp_features: [], subscription: {} });

		this.nonFdTicket = await this.store.findRecord('ticket', 22);
		this.nonFdTicket.fromEmail = 'email@email.com';
		this.nonFdTicket.description = '';
		this.nonFdTicket.timerActiveAgents = [];
		this.noop = () => {}
		this.var = {};
		const router = this.owner.lookup('service:router');
		this.owner.setupRouter();
		router.set('replaceWith', ()=>{});

		// eslint-disable-next-line ember/no-classic-classes
		this.owner.register("service:socket-actions-rts", Service.extend({}));
		// eslint-disable-next-line ember/no-classic-classes
		this.owner.register("service:sockets.ticket-details-rts", Service.extend({
			initializeRTSConnection() {},
			closeRTSConnection() {}
		}));
		this.owner.register(
		  "service:sockets.ticket-details-agent-collision-rts",
		  MockSocketsTicketDetailsAgentCollisionRtsService
		);
		this.owner.register('service:moduleFields', MockFieldsService);
		this.owner.register('service:similar-tickets', StubSimilarTicketsService);

		this.propertyForm = this.owner.lookup('service:propertyForm');
		sinon.stub(this.propertyForm, 'resetDataAfterUpdateSuccess').returns(null);

		this.marketplaceAdapter = this.owner.lookup('service:marketplaceAdapter');
		sinon.stub(this.marketplaceAdapter, 'publishEvent').returns(null);
		this.marketplaceEventApi = this.owner.lookup('service:marketplaceEventApi');
		sinon.stub(this.marketplaceEventApi, 'prepareEventData').returns({});
		sinon.stub(this.marketplaceEventApi, 'preparePropertyUpdates').returns({});
		sinon.stub(this.marketplaceEventApi, 'prepareCustomMultiselectMap').returns({});
		sinon.stub(this.marketplaceEventApi, 'prepareDepartmentMap').returns({});
	});

	hooks.after(function () {
		this.owner?.destroy?.("service:current-user");
		this.owner?.destroy?.('service:moduleFields');
	});

	test('should not disassociate child tickets of an SR when type is changed to incident', async function(assert) {
		await this.store.pushPayload({ 'workspace': workspaceListData.workspaces });
		stubCurrentAccount({
			subscription: {},
		});

		stubCurrentUser({
			privileges: ['manage_tickets', 'edit_ticket_properties'],
			scoped_privileges: { 0: ['manage_tickets', 'edit_ticket_properties'] }
		});

		const ticketId = 181;

		overrideTabsServerData(this.server);

		const currentModel = await this.store.findRecord('ticket', ticketId);
		this.set('currentModel', currentModel);

		await render(hbs`
			<ModuleTickets::Details @model={{this.currentModel}}/>
		`);

		await PropertyForm.clickTypeField();
		await click('[data-option-index="0"]');
		await RelatedTickets.clickRelatedTicketsTab();

		assert.true(RelatedTickets.relatedTicketsExist, 'Related tickets exist');
		assert.equal(RelatedTickets.childTickets.length, 2, 'Has a child ticket');

		await PropertyForm.clickFormSubmit();
		await RelatedTickets.clickRelatedTicketsTab();

		assert.equal(RelatedTickets.childTickets.length, 2, 'Child ticket count is same as before');
	});

	test('Should call metrics API when Related Tickets tab is clicked and similar suggestions exist', async function (assert) {
		assert.expect(2);
		const ticketId = 181;
		const expectedPayload = {
			path: '/similar_incident_suggester/click',
			payload: {
				module_name: 'Ticket',
				module_id: String(ticketId),
				feature_name: 'similar_incident_suggester',
				event_type: 'click',
				metric_type: 'suggestion_shown'
			}
		};


		overrideTabsServerData(this.server);
		const currentModel = await this.store.findRecord('ticket', ticketId);
		this.set('currentModel', currentModel);

		await render(hbs`
			<ModuleTickets::Details @model={{this.currentModel}}/>
		`);

		// Spy on freddyAddons.logMetricsApi.perform
		const freddyAddonsService = this.owner.lookup('service:freddy/addon');
		const performSpy = this.sinon.spy(freddyAddonsService.logMetricsApi, 'perform');
		await RelatedTickets.clickRelatedTicketsTab();

		assert.ok(performSpy.calledOnce, 'Metrics API was called once when Related Tickets tab was clicked');
		assert.deepEqual(performSpy.firstCall.args[0], expectedPayload, 'Metrics API called with correct payload');
	});


	test('Should delete task and undo via shortcut', async function(assert) {
		this.nonFdTicket.workspaceId = 8;
		this.nonFdTicket.workspace = await this.store.peekRecord('workspace', 8);
		await render(hbs`<ModuleTickets::Details @model={{this.nonFdTicket}}/>`);

		this.server.createList('task', 30, { status: 1 });

		let successFlash = spyFlashMessage("success");
		await TaskPage.goToTaskTab();
		await waitFor('.task-list');
		await TaskPage.openTaskActions();
		await TaskPage.deleteTask();
		await TaskPage.confirmDelete();
		await triggerKeyDown('z');
		assert.ok(successFlash.called);
	});

	skip('Should create task and add it to google calendar', async function(assert) {
		this.server.get('/api/_/ticket_task_fields', (schema) => {
			let fields = A(schema.db.ticketTaskFields);
			let fieldNames = ['description', 'group_id', 'planned_effort'];

			fields.forEach(field => {
				if(fieldNames.includes(field.name)) {
					field.field_options.required_for_closure = 'true';
				}
			});

			return {
				ticket_task_fields: fields
			};
		});

		await render(hbs`<ModuleTickets::Details @model={{this.nonFdTicket}}/>`);

		this.server.createList('task', 1, { status: 1 });

		let successFlash = spyFlashMessage("success");
		await TaskPage.goToTaskTab();
		await waitFor('.task-list');
		await TaskPage.addTask();
		assert.ok(TaskPage.modalExists);
		const moment = this.owner.lookup('service:moment');
		const nextDay = moment.moment(new Date()).add(1, "days").format("YYYY-MM-DD");
		await Tasks.newForm.fillTitle(MOCK_DATA.newTask.title);
		await Tasks.newForm.fillDescription(MOCK_DATA.newTask.description);
		await Tasks.newForm.fillNote(MOCK_DATA.newTask.description);
		await FormFields.selectSingle("groupId", MOCK_DATA.newTask.groupId);
		await FormFields.selectSingle("ownerId", MOCK_DATA.newTask.ownerId);
		await FormFields.selectSingle("status", MOCK_DATA.newTask.status);
		await FormFields.selectSingle("notifyBefore", MOCK_DATA.newTask.notifyBefore);
		await FormFields.calendarSelectSingleDate("dueDate", nextDay);
		await Tasks.newForm.addToGoogle();
		await Tasks.newForm.save();
		assert.ok(successFlash.called);
	});

	skip('Should render note in conversation editor on press n', async function(assert) {
		await render(hbs`<ModuleTickets::Details @model={{this.nonFdTicket}}/>`);

		const ticktShowPage = document.querySelector('.ticket-show-page');
		await keyDown(COMMON_SHORTCUTS.NOTE, ticktShowPage);

		assert.ok(Conversation.conversationActions.addNoteEditorExists, "Note editor is visible")

		await keyDown(TICKET_VIEW.ESCAPE, ticktShowPage);

		assert.notOk(Conversation.conversationActions.replyEditorExists, "Reply editor is removed")
		assert.notOk(Conversation.conversationActions.addNoteEditorExists, "Note editor is removed")
		assert.notOk(Conversation.conversationActions.forwardEditorExists, "Forward editor is removed")
	});

	skip('Should render reply in conversation editor on press r', async function(assert) {
		await render(hbs`<ModuleTickets::Details @model={{this.nonFdTicket}}/>`);
		const ticktShowPage = document.querySelector('.ticket-show-page');

		await keyDown(TICKET_LIST.REPLY, ticktShowPage);

		assert.ok(Conversation.conversationActions.replyEditorExists, "Reply editor is visible")

		await keyDown(TICKET_VIEW.ESCAPE, ticktShowPage);

        assert.notOk(Conversation.conversationActions.replyEditorExists, "Reply editor is removed")
        assert.notOk(Conversation.conversationActions.addNoteEditorExists, "Note editor is removed")
		assert.notOk(Conversation.conversationActions.forwardEditorExists, "Forward editor is removed")
	});

	skip('Should render forward in conversation editor on press f', async function(assert) {
		await render(hbs`<ModuleTickets::Details @model={{this.nonFdTicket}} />`);
		const ticktShowPage = document.querySelector('.ticket-show-page');

		await keyDown(TICKET_LIST.FORWARD, ticktShowPage);

		assert.ok(Conversation.conversationActions.forwardEditorExists, "Forward editor is visible")

		await keyDown(TICKET_VIEW.ESCAPE, ticktShowPage);

        assert.notOk(Conversation.conversationActions.replyEditorExists, "Reply editor is removed")
        assert.notOk(Conversation.conversationActions.addNoteEditorExists, "Note editor is removed")
		assert.notOk(Conversation.conversationActions.forwardEditorExists, "Forward editor is removed")
	});

	test('Should expand conversations on press "]"', async function(assert) {
		await render(hbs`<ModuleTickets::Details::Conversations
		@ticketModel				= {{this.nonFdTicket}}
		@conversationsCallback		= {{this.noop}}
		@recentlyCreatedConversation= {{this.noop}}
		@sourceLocation 			= "ticketDetailsConversationList"/>`);

        assert.ok(Conversation.loadMoreConversations, "load more conversations button is visible");

        await keyDown(TICKET_VIEW.EXPAND, document.querySelector('.ticket-show-page'));
        assert.notOk(Conversation.loadMoreConversations, "load more conversations button is removed");
		assert.equal(Conversation.conversationsCount, 9, "all conversations is visible")
	});

	test('Should focus on properties on press "p"', async function(assert) {
		this.moduleConfig = {
			module: MODULE_CONFIG.module,
			excludedFields: TICKET_EXCLUDED_FIELDS,
			fieldsMap: TICKET_DETAILS_FIELDS_MAP,
			fieldConfig: TICKET_DETAILS_FIELD_CONFIG,
			editable: true
		};
		await render(hbs`<AppComponents::TcprCommon::PropertyForm
			@config = {{this.moduleConfig}}
			@model = {{this.nonFdTicket}}
			@isAlert = {{false}}
			@hidePropertyForm = {{false}}
			@hasChildTickets = {{false}}
			@page = "ticket"
			@afterFieldsFetchedCallback = {{this.noop}}
			@afterPropertyUpdated = {{this.noop}} />`);

    await keyDown(TICKET_VIEW.PROPERTIES, document.querySelector('.ticket-show-page'));
		await settled();
		const text = document.activeElement?.innerText?.replace('\n', ' ')?.trim();
		assert.equal(text, Conversation.propertiesDropdown?.trim(), "properties first dropdown is focused");
		assert.ok(Conversation.propertiesDropdownExpanded, "properties first dropdown is opened");
	});

	test('Should open scenarios model on press "s"', async function(assert) {
		this.parentTicketDetails = await this.nonFdTicket.parentTicket()


		await render(hbs`<ModuleTickets::Details::QuickActions
			@model = {{this.nonFdTicket}}
			@parentModel = {{this.parentTicketDetails}}
			@reRouteModel = {{this.noop}}
			@refreshModel = {{this.noop}}
			@setChildReference = {{this.noop}}
			@awsNotificationStatus = {{false}}
			@updateAwsNotificationStatusCallback = {{this.noop}}/>`);

		assert.notOk(Conversation.isScenarioButtonVisible, "scenario model not visible initially");

        await keyDown(TICKET_VIEW.SCENARIOS, document.querySelector('.ticket-show-page'));

        assert.ok(Conversation.isScenarioButtonVisible, "scenario model visible after keyboard shortcut visible");
	});

	test('MSP_ENV: Should not open scenarios model on press "s"', async function(assert) {
		this.parentTicketDetails = await this.nonFdTicket.parentTicket()

		await render(hbs`<ModuleTickets::Details::QuickActions
			@model = {{this.nonFdTicket}}
			@parentModel = {{this.parentTicketDetails}}
			@reRouteModel = {{this.noop}}
			@refreshModel = {{this.noop}}
			@setChildReference = {{this.noop}}
			@awsNotificationStatus = {{false}}
			@updateAwsNotificationStatusCallback = {{this.noop}}/>`);

		assert.notOk(Conversation.isScenarioButtonVisible, "scenario model not visible initially");
		await keyDown(TICKET_VIEW.SCENARIOS, document.querySelector('.ticket-show-page'));
		assert.notOk(Conversation.isScenarioButtonVisible, "scenario model not visible after keyboard shortcut");
	});

	test('Should toggle watcher on press "w"', async function(assert) {
		this.parentTicketDetails = await this.nonFdTicket.parentTicket()

		await render(hbs`<ModuleTickets::Details::QuickActions
			@model = {{this.nonFdTicket}}
			@parentModel = {{this.parentTicketDetails}}
			@reRouteModel = {{this.noop}}
			@refreshModel = {{this.noop}}
			@setChildReference = {{this.noop}}
			@awsNotificationStatus = {{false}}
			@updateAwsNotificationStatusCallback = {{this.noop}}/>`);

        assert.notOk(Conversation.watchingSection, "watcher button is not selected");

        await keyDown(TICKET_VIEW.TOGGLE_WATCHER, document.querySelector('.tkt-quick-action'));

        assert.ok(Conversation.watchingSection, "watcher button is selected");

		await keyDown(TICKET_VIEW.TOGGLE_WATCHER, document.querySelector('.tkt-quick-action'));

        assert.notOk(Conversation.watchingSection, "watcher button is not selected");
	});

	test('Should validate conversation email failure scenario', async function(assert) {
		this.server.loadFixtures('outgoing-email-failures');
		await render(hbs`<ModuleTickets::Details::Conversations
		@ticketModel				= {{this.nonFdTicket}}
		@conversationsCallback		= {{this.noop}}
		@recentlyCreatedConversation= {{this.noop}}
		@sourceLocation 			= "ticketDetailsConversationList"/>`);
		assert.ok(Conversation.conversationFailureTriggerExists.length, 'Review email failure trigger exists');
		await Conversation.openEmailFailuresList[0].click();
		assert.equal(Conversation.emailFailureCards.length, 3, 'Email failure cards rendered');
		await Conversation.dismissEmailDeliveryFailure[0].click();
		assert.equal(Conversation.emailFailureCards.length, 2, 'Email failure cards rendered with one reduced after dismiss');
	});

	test('Should validate email failure dismiss 500 case', async function(assert) {
		this.server.loadFixtures('outgoing-email-failures');
		this.emailFailureCaseTicket = await this.store.findRecord('ticket', 13);
		this.emailFailureCaseTicket.fromEmail = 'email@email.com';
		this.emailFailureCaseTicket.description = '';
		this.emailFailureCaseTicket.timerActiveAgents = [];
		await render(hbs`<ModuleTickets::Details::Conversations
		@ticketModel				= {{this.emailFailureCaseTicket}}
		@conversationsCallback		= {{this.noop}}
		@recentlyCreatedConversation= {{this.noop}}
		@sourceLocation 			= "ticketDetailsConversationList"/>`);
		assert.ok(Conversation.conversationFailureTriggerExists.length, 'Review email failure trigger exists');
		await Conversation.openEmailFailuresList[1].click();
		assert.equal(Conversation.emailFailureCards.length, 3, 'Email failure cards rendered');
		await Conversation.dismissEmailDeliveryFailure[0].click();
		assert.equal(Conversation.emailFailureCards.length, 3, 'Email failure cards rendered with the same number due to dismiss failure');
	});

	test('Should prevent dismiss for users with no edit privilege', async function(assert) {
		this.server.loadFixtures('outgoing-email-failures');
		await render(hbs`<ModuleTickets::Details::Conversations
		@ticketModel				= {{this.nonFdTicket}}
		@conversationsCallback		= {{this.noop}}
		@recentlyCreatedConversation= {{this.noop}}
		@sourceLocation 			= "ticketDetailsConversationList"/>`);
		assert.ok(Conversation.conversationFailureTriggerExists.length, 'Review email failure trigger exists');
		this.nonFdTicket.isEditable = false;
		await Conversation.openEmailFailuresList[0].click();
		assert.equal(Conversation.dismissEmailDeliveryFailure[0].isDisabled, 'disabled', 'Dismiss button disabled when user has no edit privilege');
		this.nonFdTicket.isEditable = true;
	});

	skip('Should select watcher on press "shift+w"', async function(assert) {
		this.parentTicketDetails = await this.nonFdTicket.parentTicket()

		await render(hbs`<ModuleTickets::Details::QuickActions
			@model = {{this.nonFdTicket}}
			@parentModel = {{this.parentTicketDetails}}
			@reRouteModel = {{this.noop}}
			@refreshModel = {{this.noop}}
			@awsNotificationStatus = {{false}}
			@updateAwsNotificationStatusCallback = {{this.noop}}/> />`);

        assert.notOk(Conversation.watcherSectionVisible, "watcher section is not visible");

        await keyDown(`${MODIFIER_KEYS.SHIFT}+${TICKET_VIEW.TOGGLE_WATCHER}`, document.querySelector('.tkt-quick-action'));

        assert.ok(Conversation.watcherSectionVisible, "watcher section is visible");
	});

	skip('Should call "transitionTo" when press alt+left/alt+right', async function(assert) {
		this.parentTicketDetails = await this.nonFdTicket.parentTicket()

		await render(hbs`<ModuleTickets::Details::QuickActions
			@model = {{this.nonFdTicket}}
			@parentModel = {{this.parentTicketDetails}}
			@reRouteModel = {{this.noop}}
			@refreshModel = {{this.noop}}
			@awsNotificationStatus = {{false}}
			@updateAwsNotificationStatusCallback = {{this.noop}}/>`);

		let context = getContext();
		let { owner } = context;
		const spy = sinon.spy();
		// eslint-disable-next-line ember/no-classic-classes
		const router = Service.extend({
			transitionTo: spy
		});
		owner.register("router:main", router);
        await keyDown(`${MODIFIER_KEYS.ALT}+${TABLE_SHORTCUTS.ARROW_LEFT}`, document.querySelector('.ticket-show-page'));

		assert.ok(spy.calledWith('tickets.show.index', 23), 'router is called with next route args');

        await keyDown(`${MODIFIER_KEYS.ALT}+${TABLE_SHORTCUTS.ARROW_RIGHT}`, document.querySelector('.ticket-show-page'));

		assert.ok(spy.calledWith('tickets.show.index', 21), 'router is called with prev route args');
	});

	skip('Should open add time model on press "m"', async function(assert) {
		await render(hbs`<AppComponents::TcprCommon::TimeEntries
			@model = {{this.nonFdTicket}}
			@module = "ticket"
			@page = "ticket"
		/>`);

		assert.notOk(Conversation.addTimeModelVisible, 'Add time Not Visible');

        await keyDown(TICKET_VIEW.ADD_TIME, document.querySelector('.ticket-show-page'));

		assert.ok(Conversation.addTimeModelVisible, 'Add time Visible');
	});

	skip('Should render email notification failure error icon', async function(assert) {
		this.nonFdTicket.emailFailure = true;
		await render(hbs`<ModuleTickets::Details @model={{this.nonFdTicket}}/>`);
        assert.ok(TicketDetails.emailNotificationFailureIconExists);
	});

	test('should render the delete dialog when shortcut pressed', async function(assert) {
		assert.expect(6, 'Only 6 assertion is expected');
		this.owner.lookup('service:router').reopen({
			transitionTo() {}
		});
		stubCurrentUser({
			privileges: ['manage_tickets', 'edit_ticket_properties', 'delete_ticket'],
			scoped_privileges: { 0: ['manage_tickets', 'edit_ticket_properties', 'delete_ticket'] },
			preferences: { shortcuts_enabled: true },
			isMultiWorkspaceMode: true,
			incidentEnabledWorkspaces: [],
		});
		const ticketId = 181;
		overrideTabsServerData(this.server);
		const currentModel = await this.store.findRecord('ticket', ticketId);
		this.set('currentModel', currentModel);

		await render(hbs`<ModuleTickets::Details @model={{this.currentModel}}/>`);

		await keyDown(COMMON_SHORTCUTS.DELETE);

		this.server.delete(`api/_/tickets/:id`, (schema, request) => {
			const { isExcludeChildIncidents } = request.queryParams;
			assert.equal(isExcludeChildIncidents, 'true', 'isExcludeChildIncidents is true');
		});

		assert.equal(TicketDetails.modals.objectAt(0).title, this.intl.t('fs.tickets.details.quick_actions.delete_sr_with_child_inc_title'), 'Delete dialog title is shown');
		assert.equal(TicketDetails.modals.objectAt(0).confirmMsg, this.intl.t('fs.tickets.details.quick_actions.parent_sr_delete_with_child_incident'), 'Delete dialog content is shown');
		assert.true(TicketDetails.modals.objectAt(0).checkboxContainerExists, 'Delete dialog checkbox container is shown');
		assert.false(TicketDetails.modals.objectAt(0).isCheckboxChecked, 'exclude children checkbox is not checked');
		await TicketDetails.modals.objectAt(0).checkboxClick();
		assert.true(TicketDetails.modals.objectAt(0).isCheckboxChecked, 'exclude children checkbox is checked');
		await TicketDetails.modals.objectAt(0).submit();
	});

	test('selecting workspace in child form should not update the parent form', async function(assert) {
		// check resetChildAddModal in related-tickets component
		stubCurrentAccount({
			features: ['service_catalog'],
			subscription: {},
			isMultiWorkspaceMode: true,
			incidentEnabledWorkspaces: [],
		});

		stubCurrentUser({
			privileges: ['manage_tickets', 'edit_ticket_properties', 'delete_ticket'],
			scoped_privileges: { 0: ['manage_tickets', 'edit_ticket_properties', 'delete_ticket'] },
			preferences: { shortcuts_enabled: true },
			userData:{
				privileged_workspaces:{
					manage_tickets: [8]
				}
			}
		});
		const ticketId = 181;
		overrideTabsServerData(this.server);
		const currentModel = await this.store.findRecord('ticket', ticketId);
		this.set('currentModel', currentModel);

		await render(hbs`<ModuleTickets::Details @model={{this.currentModel}}/>`);

		await RelatedTickets.clickRelatedTicketsTab();
		await RelatedTickets.openAddOrAssociateChildTicketsModal();
		await RelatedTickets.createChildForm();
		await selectChoose('[data-test-field-name="workspaceId"]', '.ember-power-select-option', '1');
		await FormFields.autocompleteSelectMultiple('requesterId', 'Test', 0);
		await NewTicket.fillSubject('Test');
		await NewTicket.fillDescription('Test');
		await RelatedTickets.clickNewTicketSubmitForm();
		assert.true(Summary.statusSummaryExists, 'status summary is visible');
		assert.equal(Summary.statusSummaryWsName, 'Sample IT workspace', 'status summary workspace name is Sample IT workspace');
	});

	test('MSP_ENV: Opening and Closing child form should not update srWorkspaceFilter on parent form', async function(assert) {
		// check resetChildAddModal in related-tickets component
		stubCurrentAccount({
			features: ['service_catalog'],
			subscription: {},
			isMultiWorkspaceMode: true,
			incidentEnabledWorkspaces: [],
		});

		stubCurrentUser({
			privileges: ['manage_tickets', 'edit_ticket_properties', 'delete_ticket'],
			scoped_privileges: { 0: ['manage_tickets', 'edit_ticket_properties', 'delete_ticket'] },
			preferences: { shortcuts_enabled: true },
			userData:{
				privileged_workspaces:{
					manage_tickets: [8]
				}
			}
		});
		const ticketId = 181;
		overrideTabsServerData(this.server);
		const currentModel = await this.store.findRecord('ticket', ticketId);
		this.set('currentModel', currentModel);

		await render(hbs`<ModuleTickets::Details @model={{this.currentModel}}/>`);

		let childFormCall = null;

		// Mock API endpoints for MSP functionality
		this.server.get('/api/_/catalog/service-items', (schema, request) => {
			const { workspace_id, applicable_to_workspace_id, aurora_search } = request.queryParams;

			// Track the API call parameters for assertions
			childFormCall = {
				workspace_id,
				applicable_to_workspace_id,
				aurora_search
			};

			// Return appropriate items based on filters
			let items = schema.serviceItems.all().models;

			return {
				service_items: items,
				meta: { total_count: items.length }
			};
		});

		// Open child form
		await RelatedTickets.clickRelatedTicketsTab();
		await RelatedTickets.openAddOrAssociateChildTicketsModal();

		assert.equal(childFormCall.applicable_to_workspace_id, currentModel.workspaceId, 'Child form API call is made with the correct applicable_to_workspace_id');
		assert.equal(childFormCall.aurora_search, "true", 'Child form API call is made with the correct aurora_search');

		// Close child form
		await RelatedTickets.clickNewTicketCloseButton();

		// Open child form again to validate srWorkspaceFilter
		await RelatedTickets.openAddOrAssociateChildTicketsModal();

		assert.equal(childFormCall.applicable_to_workspace_id, currentModel.workspaceId, 'After close and reopen, Child form API call is made with the correct applicable_to_workspace_id');

	});

	test('it renders zoom collab widget', async function (assert) {
		stubCurrentAccount({
			temp_features: ['zoom_integration'],
			installedApps: {
				zoom: true,
			},
			subscription: {},
		});
		const ticketId = 341;
		const ticketModel = await this.store.findRecord('ticket', ticketId);
		this.set('ticketModel', ticketModel);
		this.server.create('communication', 'withZoom');
		await render(hbs`
			<ModuleTickets::Details @model={{this.ticketModel}}/>
		`);
		assert.ok(meetingsListWidget.isVisible, 'Zoom list rendered');
	});

	test('Should render Status Page tab when feature and privileges are enabled', async function(assert) {
		stubCurrentAccount({
			features: ['status_page'],
		});

		stubCurrentUser({
			privileges: ['manage_tickets', 'manage_status_page_incidents'],
			scoped_privileges: { 0: ['manage_tickets'] },
		});

		const ticket = await this.store.findRecord('ticket', 22);
		const workspace = await this.store.peekRecord('workspace', 23);

		ticket.set('workspace', workspace);
		ticket.set('type', 'Major Incident');

		this.set('ticketWithStatusPage', ticket);

		await render(hbs`<ModuleTickets::Details @model={{this.ticketWithStatusPage}} />`);

		assert.ok(statusPageTab.isPresent, 'Status Page tab is present');
	});

	test('should render the shared with me badge', async function(assert) {
		// get ticket details with is_shared:true
		this.server.get('/api/_/tickets/:ticket_display_id', (schema, request) => {
			const { ticket_display_id } = request.params;
			const ticket = A(schema.db.tickets).findBy('display_id', +ticket_display_id);
			return { ticket: Object.assign({}, ticket, { is_shared: true }) };
		});
		// mock user without ticket access
		stubCurrentUser({ scoped_privileges: { 0: ['manage_tickets', 'manage_problems', 'manage_changes'] } });
		this.sharedTicket = await this.store.findRecord('ticket', 22);
		this.sharedTicket.workspaceId = 8;
		this.sharedTicket.workspace = await this.store.peekRecord('workspace', 8);
		await render(hbs`<ModuleTickets::Details @model={{this.sharedTicket}}/>`);
		assert.ok(TicketDetails.sharedTicket.sharedWithBadge.isVisible, 'should show the share with me badge');
		assert.notOk(TicketDetails.sharedTicket.sharedWithBadge.infoIcon, 'should not show shared restriction info icon as user has ticket access');
	});

	test('should show the ticket list breadcrumb, on user does have manage_tickets access', async function(assert) {
		// get ticket details with is_shared:true
		this.server.get('/api/_/tickets/:ticket_display_id', (schema, request) => {
			const { ticket_display_id } = request.params;
			const ticket = A(schema.db.tickets).findBy('display_id', +ticket_display_id);
			return { ticket: Object.assign({}, ticket, { is_shared: true }) };
		});
		// mock user with manage_ticket access
		stubCurrentUser({ privileges: ['manage_tickets'], scoped_privileges: { 0: ['manage_tickets', 'manage_problems', 'manage_changes'] } });
		this.sharedTicket = await this.store.findRecord('ticket', 22);
		this.sharedTicket.workspaceId = 8;
		this.sharedTicket.workspace = await this.store.peekRecord('workspace', 8);
		await render(hbs`<ModuleTickets::Details @model={{this.sharedTicket}}/>`);
		assert.ok(TicketDetails.sharedTicket.breadcrumb.listLinkVisible, 'should show list link breadcrumb');
	});

	test('MSP_ENV: Should show Merge button even in msp mode', async function(assert) {
		stubCurrentAccount({
			msp: true
		});
		stubCurrentUser({
			scoped_privileges: { 0: ['merge_or_split_ticket'] }
		});
		this.nonFdTicket.workspaceId = 8;
		this.nonFdTicket.workspace = await this.store.peekRecord('workspace', 8);
		await render(hbs`<ModuleTickets::Details @model={{this.nonFdTicket}}/>`);

		await TicketDetails.clickMore();

		await TicketDetails.clickMergeTickets();

		assert.ok(TicketDetails.mergeTicketVisible, 'Merge button is visible for msp mode');
	});

	test('share ticket details view, on user does not have manage_tickets', async function(assert) {
		// get ticket details with is_shared:true
		let ticketOverridenProps = {
			is_shared: true,
			state: 'overdue',
			email_failure: true
		};

		this.server.get('/api/_/tickets/:ticket_display_id', (schema, request) => {
			const { ticket_display_id } = request.params;
			const ticket = A(schema.db.tickets).findBy('display_id', +ticket_display_id);
			return { ticket: Object.assign({}, ticket, ticketOverridenProps) };
		});
		// mock user without ticket access
		stubCurrentUser({ scoped_privileges: { 0: ['manage_problems', 'manage_changes'] } });
		this.sharedTicket = await this.store.findRecord('ticket', 22);
		this.sharedTicket.workspaceId = 8;
		this.sharedTicket.workspace = await this.store.peekRecord('workspace', 8);
		await render(hbs`<ModuleTickets::Details @model={{this.sharedTicket}}/>`);

		/* -- 1 - should not show ticket list breadcrumb -- */
		assert.notOk(TicketDetails.sharedTicket.breadcrumb.listLinkVisible, 'should not show list link breadcrumb');

		/* -- 2 - should not show ticket state -- */
		assert.notOk(TicketDetails.sharedTicket.state.isVisible, 'should not show ticket state');

		/* -- 3 - should not show ticket email failure indicator  -- */
		assert.notOk(TicketDetails.sharedTicket.emailFailure.isVisible, 'should not show email failure indicator');

		/* -- 4 - should show share-with-me badge with, restricted info icon  -- */
		assert.ok(TicketDetails.sharedTicket.sharedWithBadge.isVisible, 'should show the share with me badge');
		assert.ok(TicketDetails.sharedTicket.sharedWithBadge.infoIcon, 'should show shared restriction info icon as user has ticket access');

		/* -- 5 - should not render the sidebar widget icons -- */
		assert.notOk(TicketDetails.sharedTicket.sidebar.widgetIconIsVisible, 'should not show the sidebar widget icons');
	});

	test('Should able to insert summary into conversation editor', async function (assert) {
		this.server.post('/api/_/tickets/:id/generate-ticket-summary', () => ({
			ticket: {
				summary: '<div>Sample summary from API</div>',
				summary_meta: { outdated: false },
				summary_lang: null
			},
			errors: {}
		}));

		freddyAccountRTSSetup.call(this);

		this.nonFdTicket.workspaceId = 8;
		this.nonFdTicket.workspace = await this.store.peekRecord('workspace', 8);
		await render(hbs`<ModuleTickets::Details @model={{this.nonFdTicket}}/>`);

		this.freddyRTSService.fromCache = true;
		await freddySummary.generateSummary();
		assert.ok(freddySummary.freddySummaryCardVisible, 'Freddy Summary is generated');

		assert.notOk(TicketDetails.noteEditorVisible, 'Note editor is not visible');
		await freddySummary.addToNoteButtonClick();
		assert.ok(TicketDetails.noteEditorVisible, 'Note editor is visible');
	});

	test('Should add title attribute to the long trucated label', async function(assert) {
		this.server.get('/api/_/ws/:id/ticket_form_fields', () => {
			let fields = [...multiWorkspaceFormFields, {
				"id": 21000408645,
				"label": "Cust Cust 1Cust 1Cust 1Cust 1Cust 1 Cust 1 Cust 1 Cust 1 Cust 1",
				"description": "",
				"field_type": "custom_text",
				"created_at": "2023-02-01T12:16:14-05:00",
				"updated_at": "2023-02-01T12:16:14-05:00",
				"position": 13,
				"required_for_closure": false,
				"name": "cust_1",
				"default_field": false,
				"required_for_agents": false,
				"customers_can_edit": true,
				"label_for_customers": "Cust 1",
				"required_for_customers": false,
				"displayed_to_customers": true,
				"belongs_to_section": false,
				"choices": [],
				"nested_fields": [],
				"sections": [],
				"workspace_id": 8,
				"export_label": "Cust 1",
				"content": null,
				"displayed_to_agents": true,
				"lookup_config": null,
				"deleted": false
			}];

			return {
				meta: {
					visible_type_field: 'true'
				},
				ticket_fields: fields
			}
		});
		this.nonFdTicket.workspaceId = 8;
		this.nonFdTicket.workspace = await this.store.peekRecord('workspace', 8);
		await render(hbs`<ModuleTickets::Details @model={{this.nonFdTicket}}/>`);
		let categoryField = document.querySelector('[data-test-field-name="category"] label');
		let LongLabelCustomField = document.querySelector('[data-test-field-name="customFields.cust_1"] label');

		assert.notOk(categoryField.hasAttribute('title'), 'No browser tooltip will be shown for small form label');
		assert.ok(LongLabelCustomField.hasAttribute('title'), 'Browser tooltip will be shown for long label');
	});

	test('Should show/hide resolution notes based on BR Condition', async function (assert) {
		this.server.create('business-rule', 'forEditForm', 'asReversible', {
			workspace_id: 8,
			condition_data: {
				all: [{ name: 'priority', value: '3', operator: 'is', evaluate_on: 'change' }]
			},
			action_data: {
				action: [
					{ name: ['resolution_notes_data'], property: 'hide' }
				]
			}
		});

		resolutionSummaryBRSetup.call(this);

		this.nonFdTicket.workspaceId = 8;
		this.nonFdTicket.workspace = await this.store.peekRecord('workspace', 8);
		await render(hbs`<ModuleTickets::Details @model={{this.nonFdTicket}}/>`);

		await resolutionSummary.goToResolutionTab();
		await waitFor('.resolution-summary-container');

		assert.ok(resolutionSummary.addResolutionNoteBtnVisible, 'Add resolution note button is visible');

		await FormFields.selectSingle('priority', '2');
		await PropertyForm.clickFormSubmit();

		assert.notOk(resolutionSummary.addResolutionNoteBtnVisible, 'Add resolution note button is hidden');
	});

	test('Should enable/disable resolution notes based on BR Condition', async function (assert) {
		this.server.create('business-rule', 'forEditForm', 'asReversible', {
			workspace_id: 8,
			condition_data: {
				all: [{ name: 'priority', value: '3', operator: 'is', evaluate_on: 'change' }]
			},
			action_data: {
				action: [
					{ name: ['resolution_notes_data'], property: 'disable' }
				]
			}
		});

		resolutionSummaryBRSetup.call(this);

		this.nonFdTicket.workspaceId = 8;
		this.nonFdTicket.workspace = await this.store.peekRecord('workspace', 8);
		await render(hbs`<ModuleTickets::Details @model={{this.nonFdTicket}}/>`);


		await resolutionSummary.goToResolutionTab();
		await waitFor('.resolution-summary-container');

		assert.notOk(resolutionSummary.isResolutionNoteDisabled, 'Add resolution note button is enabled');

		await FormFields.selectSingle('priority', '2');
		await PropertyForm.clickFormSubmit();

		assert.ok(resolutionSummary.isResolutionNoteDisabled, 'Add resolution note button is disabled');
	});

	test('Should mandate/non-mandate resolution notes based on BR Condition', async function (assert) {
		this.server.create('business-rule', 'forEditForm', 'asReversible', {
			workspace_id: 8,
			condition_data: {
				all: [{ name: 'priority', value: '3', operator: 'is', evaluate_on: 'change' }]
			},
			action_data: {
				action: [
					{ name: ['resolution_notes_data'], property: 'mandate' }
				]
			}
		});

		resolutionSummaryBRSetup.call(this);

		this.nonFdTicket.workspaceId = 8;
		this.nonFdTicket.workspace = await this.store.peekRecord('workspace', 8);
		await render(hbs`<ModuleTickets::Details @model={{this.nonFdTicket}}/>`);


		await resolutionSummary.goToResolutionTab();
		await waitFor('.resolution-summary-container');

		assert.notOk(resolutionSummary.isResolutionNoteMandated, 'Add resolution note button not mandated');

		await FormFields.selectSingle('priority', '2');
		await PropertyForm.clickFormSubmit();

		assert.ok(resolutionSummary.isResolutionNoteMandated, 'Add resolution note button mandated');
	});

	test('Should throw resolution note is mandated error from reply editor send and set as component based on BR Condition', async function (assert) {
		this.server.create('business-rule', 'forEditForm', 'asReversible', {
			workspace_id: 8,
			condition_data: {
				all: [{ name: 'status', value: '4', operator: 'is', evaluate_on: 'ticket' }]
			},
			action_data: {
				action: [
					{ name: ['resolution_notes_data'], property: 'mandate' }
				]
			}
		});

		resolutionSummaryBRSetup.call(this);

		this.nonFdTicket.workspaceId = 8;
		this.nonFdTicket.workspace = await this.store.peekRecord('workspace', 8);
		await render(hbs`<ModuleTickets::Details @model={{this.nonFdTicket}}/>`);

		await resolutionSummary.goToResolutionTab();
		await waitFor('.resolution-summary-container');

		assert.notOk(resolutionSummary.isResolutionNoteMandated, 'Add resolution note button not mandated');

		await DetailsTab.goToDetailsTab();
		await Conversation.conversationActions.openReplyEditor();
		await Conversation.editorFields.replyEditorFill('Content edited');
		await Conversation.editorFields.sendAndSetStatusBtn();
		await Conversation.editorFields.sendAndSetAsResolved();

		assert.ok(resolutionSummary.isResolutionNoteMandated, 'Add resolution note button is mandated to be filled before marking the ticket as resolved via send and set as');
	});

	/**
	 * Test: Should send custom fields payload in API from reply editor send and set as component based on BR Condition
	 *
	 * This test verifies that:
	 * 1. When the BR mandates and shows the custom field (after status change), the field is required and its value is sent in the reply API.
	 * 2. The router transitions after a successful reply.
	 */
	test('Should send custom fields payload in API from reply editor send and set as component based on BR Condition', async function (assert) {
		assert.expect(3);
		const BR_TEST_ACCOUNT = {
			features: ['business_rules'],
			temp_features: [],
			subscription: {}
		};
		stubCurrentAccount(BR_TEST_ACCOUNT);

		// Create business rules for hiding and mandating a custom field based on ticket status
		this.server.create('business-rule', 'forEditForm', 'asReversible', {
			workspace_id: 8,
			condition_data: { all: [{ name: 'status', value: ['4', '5'], operator: 'does_not_include', evaluate_on: 'ticket' }] },
			action_data: { action: [ { name: ['customFields.cust_1'], property: 'hide' } ] }
		});
		this.server.create('business-rule', 'forEditForm', 'asReversible', {
			workspace_id: 8,
			condition_data: { all: [{ name: 'status', value: ['4', '5'], operator: 'includes', evaluate_on: 'ticket' }] },
			action_data: { action: [ { name: ['customFields.cust_1'], property: 'mandate' } ] }
		});

		// Stub business rules API to return created rules
		this.server.get('/api/_/ws/:id/business_rules', () => ({ business_rules: [...this.server.db.businessRules] }));

		// Setup router and spies for transition and reply API
		this.router= this.owner.lookup('service:router');
		this.sinon = getSinonContext();
		this.sinon.stub(this.router, 'transitionTo');
		const replySaveSpy = sinon.spy();

		// Spy on the reply API to capture payload
		this.server.post('/api/_/tickets/:id/reply', (schema, request) => {
			replySaveSpy(JSON.parse(request.requestBody));
			return { conversation: { id: 9 } };
		});

		// Set up ticket in workspace 8 and apply BR hidden fields
		this.nonFdTicket.workspaceId = 8;
		this.nonFdTicket.workspace = await this.store.peekRecord('workspace', 8);

		// Mock the scenario as if the ticket is newly created with default status and the custom field is hidden
		this.nonFdTicket.br_hidden_fields = ['customFields.cust_1']; // BR condition hides custom field
		await render(hbs`<ModuleTickets::Details @model={{this.nonFdTicket}}/>`);

		// Open reply editor and attempt to send reply with resolved status (custom field is hidden)
		await Conversation.conversationActions.openReplyEditor();
		await Conversation.editorFields.replyEditorFill('Content edited');
		await Conversation.editorFields.sendAndSetStatusBtn();
		await Conversation.editorFields.sendAndSetAsResolved();

		await settled();

		// After status change, custom field is mandated by BR, check if field is required
		const customTextField = await FormFields.getDataForField('customFields.cust_1', true, null, true);
		assert.ok(customTextField.properties.required, 'Text field mandatory check');

		// Fill the custom field value and send reply again
		await PropertyForm.fillCustomText1FieldValue('test1234');
		await Conversation.editorFields.sendAndSetStatusBtn();
		await Conversation.editorFields.sendAndSetAsResolved();

		// Assert router transition and custom field value in reply API payload
		assert.ok(this.router.transitionTo.calledOnce);
		assert.ok(replySaveSpy.calledWithMatch({ helpdesk_ticket: { custom_fields: { cust_1: 'test1234'} } }), 'Custom Text field value sent in reply API');
	});

	/**
	 * Test: Should send custom fields payload in API from note editor send and set as component based on BR Condition
	 *
	 * This test verifies that:
	 * 1. When the BR mandates and shows the custom field (after status change), the field is required and its value is sent in the note API.
	 * 2. The router transitions after a successful note.
	 */
	test('Should send custom fields payload in API from note editor send and set as component based on BR Condition', async function (assert) {
		assert.expect(3);
		const BR_TEST_ACCOUNT = {
			features: ['business_rules'],
			temp_features: [],
			subscription: {}
		};
		stubCurrentAccount(BR_TEST_ACCOUNT);

		// Create business rules for hiding and mandating a custom field based on ticket status
		this.server.create('business-rule', 'forEditForm', 'asReversible', {
			workspace_id: 8,
			condition_data: { all: [{ name: 'status', value: ['4', '5'], operator: 'does_not_include', evaluate_on: 'ticket' }] },
			action_data: { action: [ { name: ['customFields.cust_1'], property: 'hide' } ] }
		});
		this.server.create('business-rule', 'forEditForm', 'asReversible', {
			workspace_id: 8,
			condition_data: { all: [{ name: 'status', value: ['4', '5'], operator: 'includes', evaluate_on: 'ticket' }] },
			action_data: { action: [ { name: ['customFields.cust_1'], property: 'mandate' } ] }
		});

		// Stub business rules API to return created rules
		this.server.get('/api/_/ws/:id/business_rules', () => ({ business_rules: [...this.server.db.businessRules] }));

		// Setup router and spies for transition and note API
		this.router= this.owner.lookup('service:router');
		this.sinon = getSinonContext();
		this.sinon.stub(this.router, 'transitionTo');
		const noteSaveSpy = sinon.spy();

		// Spy on the notes API to capture payload
		this.server.post('/api/_/tickets/:id/notes', (schema, request) => {
			noteSaveSpy(JSON.parse(request.requestBody));
			return { conversation: { id: 9 } };
		});

		// Set up ticket in workspace 8 and apply BR hidden fields
		this.nonFdTicket.workspaceId = 8;
		this.nonFdTicket.workspace = await this.store.peekRecord('workspace', 8);

		// Mock the scenario as if the ticket is newly created with default status and the custom field is hidden
		this.nonFdTicket.br_hidden_fields = ['customFields.cust_1']; // BR condition hides custom field
		await render(hbs`<ModuleTickets::Details @model={{this.nonFdTicket}}/>`);

		// Open note editor and attempt to send note with resolved status (custom field is hidden)
		await Conversation.conversationActions.openAddNoteEditor();
		await Conversation.editorFields.noteEditorFill('Content edited');
		await Conversation.editorFields.sendAndSetStatusBtn();
		await Conversation.editorFields.sendAndSetAsResolved();

		await settled();

		// After status change, custom field is mandated by BR, check if field is required
		const customTextField = await FormFields.getDataForField('customFields.cust_1', true, null, true);
		assert.ok(customTextField.properties.required, 'Text field mandatory check');

		// Fill the custom field value and send note again
		await PropertyForm.fillCustomText1FieldValue('test1234');
		await Conversation.editorFields.sendAndSetStatusBtn();
		await Conversation.editorFields.sendAndSetAsResolved();

		// Assert router transition and custom field value in note API payload
		assert.ok(this.router.transitionTo.calledOnce);
		assert.ok(noteSaveSpy.calledWithMatch({ helpdesk_ticket: { custom_fields: { cust_1: 'test1234'} } }), 'Custom Text field value sent in note API');
	});

	test('Should throw resolution note is mandated error from note editor send and set as component based on BR Condition', async function (assert) {
		this.server.create('business-rule', 'forEditForm', 'asReversible', {
			workspace_id: 8,
			condition_data: {
				all: [{ name: 'status', value: '4', operator: 'is', evaluate_on: 'ticket' }]
			},
			action_data: {
				action: [
					{ name: ['resolution_notes_data'], property: 'mandate' }
				]
			}
		});

		resolutionSummaryBRSetup.call(this);

		this.nonFdTicket.workspaceId = 8;
		this.nonFdTicket.workspace = await this.store.peekRecord('workspace', 8);
		await render(hbs`<ModuleTickets::Details @model={{this.nonFdTicket}}/>`);

		await resolutionSummary.goToResolutionTab();
		await waitFor('.resolution-summary-container');

		assert.notOk(resolutionSummary.isResolutionNoteMandated, 'Add resolution note button not mandated');

		await DetailsTab.goToDetailsTab();
		await Conversation.conversationActions.openAddNoteEditor();
		await Conversation.editorFields.noteEditorFill('Content edited');
		await Conversation.editorFields.sendAndSetStatusBtn();
		await Conversation.editorFields.sendAndSetAsResolved();

		assert.ok(resolutionSummary.isResolutionNoteMandated, 'Add resolution note button is mandated to be filled before marking the ticket as resolved via send and set as');
	});

	test('Should throw resolution note is mandated error from close button component based on BR Condition', async function (assert) {
		this.server.create('business-rule', 'forEditForm', 'asReversible', {
			workspace_id: 8,
			condition_data: {
				all: [{ name: 'status', value: '5', operator: 'is', evaluate_on: 'ticket' }]
			},
			action_data: {
				action: [
					{ name: ['resolution_notes_data'], property: 'mandate' }
				]
			}
		});

		resolutionSummaryBRSetup.call(this);

		this.nonFdTicket.workspaceId = 8;
		this.nonFdTicket.workspace = await this.store.peekRecord('workspace', 8);
		await render(hbs`<ModuleTickets::Details @model={{this.nonFdTicket}}/>`);

		await resolutionSummary.goToResolutionTab();
		await waitFor('.resolution-summary-container');

		assert.notOk(resolutionSummary.isResolutionNoteMandated, 'Add resolution note button not mandated');

		await DetailsTab.goToDetailsTab();

		await TicketDetails.ticketCloseButton();

		assert.ok(resolutionSummary.isResolutionNoteMandated, 'Add resolution note button is mandated to be filled before marking the ticket as resolved via send and set as');
	});

	test('Should show/hide Tasks tab via business rule', async function (assert) {
		assert.expect(2);

		// Create BR to show tasks tab when priority is Low
		this.server.create('business-rule', 'forEditForm', 'asReversible', {
			workspace_id: 8,
			condition_data: {
				all: [{ name: 'priority', value: '2', operator: 'is', evaluate_on: 'ticket' }]
			},
			action_data: {
				action: [
					{ name: ['tasks'], property: 'show' }
				]
			}
		});

		this.server.get('/api/_/ws/:id/business_rules', (schema, request) => {
			let wsId = parseInt(request.params.id);
			const { form_type } = request.queryParams;

			return {
				business_rules: schema.db.businessRules?.where({ workspace_id: wsId, form_type }),
				user: { ...user, 'workspace_ids': [wsId] }
			};
		});

		stubCurrentAccount({
			features: ['business_rules'],
			temp_features: ['itsm_task_business_rule'],
			subscription: {}
		});

		this.nonFdTicket.workspaceId = 8;
		this.nonFdTicket.workspace = await this.store.peekRecord('workspace', 8);
		await render(hbs`<ModuleTickets::Details @model={{this.nonFdTicket}}/>`);

		assert.ok(TicketDetails.isTasksTabVisible, 'Tasks tab is initially visible');

		// Set priority to High (value '3') to trigger BR - this should hide the tasks tab
		await FormFields.selectSingle('priority', '3');
		await PropertyForm.clickFormSubmit();
		await settled();

		// Assert that tasks tab is now hidden due to BR 'hide' action (reversal of show)
		assert.notOk(TicketDetails.isTasksTabVisible, 'Tasks tab is hidden when priority is set to High (BR hide action)');
	});

	test('Should able to insert solution article in conversation editor', async function(assert) {
		this.nonFdTicket.workspaceId = 8;
		this.nonFdTicket.workspace = await this.store.peekRecord('workspace', 8);
		await render(hbs`<ModuleTickets::Details @model={{this.nonFdTicket}}/>`);

		await Conversation.conversationActions.openAddNoteEditor();
		assert.ok(Conversation.editorFields.noteEditorSendDisabled, 'Note Submit button disabled');

		await Conversation.editorFields.addSolutionArticle();
		assert.dom('.ember-modal-dialog.insert-solution-modal').exists('Side Modal for inserting Permanent solution is open');

		await Conversation.editorFields.insertSolutionContent();

		assert.notOk(Conversation.editorFields.noteEditorSendDisabled, 'Solution article inserted');
	});

	test('MSP_ENV: Should not show Change client button in quick actions dropdown if the ticket is not in default client in msp mode', async function(assert) {
		stubCurrentAccount({
			...FREDDY_TEST_ACCOUNT,
			msp: true
		});

		this.nonFdTicket.workspaceId = 8;
		this.nonFdTicket.workspace = await this.store.peekRecord('workspace', 8);
		await render(hbs`<ModuleTickets::Details @model={{this.nonFdTicket}}/>`);

		await TicketDetails.clickMore();

		assert.notOk(TicketDetails.isMoveVisible, 'Move button is not visible as ticket is not in default client in msp mode');
	});

	test('Should show move button if the user has move_tickets privilege', async function(assert) {
		assert.expect(1);
		stubCurrentUser({
			privileges: ['manage_tickets', 'move_tickets', 'merge_or_split_ticket'],
			scoped_privileges: { 0: ['manage_tickets', 'move_tickets', 'merge_or_split_ticket'] }
		});

		stubCurrentAccount({
			isMultiWorkspaceMode: true
		});

		this.nonFdTicket.workspaceId = 8;
		this.nonFdTicket.workspace = await this.store.peekRecord('workspace', 8);
		await render(hbs`<ModuleTickets::Details @model={{this.nonFdTicket}}/>`);
		await TicketDetails.clickMore();

		assert.notOk(TicketDetails.isMoveDisabled, 'Move button is shown');
	});

	test('Should disable move button if the user doesnt have move_tickets privilege', async function(assert) {
		assert.expect(1);
		stubCurrentUser({
			privileges: ['manage_tickets', 'merge_or_split_ticket'],
			scoped_privileges: { 0: ['manage_tickets', 'merge_or_split_ticket'] }
		});

		stubCurrentAccount({
			isMultiWorkspaceMode: true
		});

		this.nonFdTicket.workspaceId = 8;
		this.nonFdTicket.workspace = await this.store.peekRecord('workspace', 8);
		await render(hbs`<ModuleTickets::Details @model={{this.nonFdTicket}}/>`);
		await TicketDetails.clickMore();

		assert.ok(TicketDetails.isMoveDisabled, 'Move button is not shown');
	});

	test('MSP_ENV: Should disable move when user lacks scoped privilege OR BR marks move_entity_ws as non-editable', async function(assert) {
		assert.expect(3);
		stubCurrentAccount({
			msp: true,
			temp_features: ['msp_client_acl'],
			subscription: {},
			isMultiWorkspaceMode: true,
		});

		await this.store.pushPayload({
			workspace: [
				{ ...workspaceListData.workspaces[0], id: 2, name: 'Default Client', primary: true, state: 'active' }
			]
		});
		this.nonFdTicket.workspaceId = 2;
		this.nonFdTicket.workspace = await this.store.peekRecord('workspace', 2);

		stubCurrentUser({
			privileges: ['manage_tickets', 'edit_ticket_properties'],
			scoped_privileges: { 0: ['manage_tickets', 'edit_ticket_properties'] },
			preferences: { shortcuts_enabled: true },
		});
		this.nonFdTicket.brFieldStates = {};
		await render(hbs`<ModuleTickets::Details::QuickActions
			@model = {{this.nonFdTicket}}
			@parentModel = {{null}}
			@reRouteModel = {{this.noop}}
			@refreshModel = {{this.noop}}
			@setChildReference = {{this.noop}}
			@awsNotificationStatus = {{false}}
			@updateAwsNotificationStatusCallback = {{this.noop}}/>`);
		await TicketDetails.clickMore();
		assert.ok(TicketDetails.isMoveVisible, 'Move button is visible for MSP default client ticket');
		assert.ok(TicketDetails.isMoveDisabled, 'Move button is disabled when scoped move_tickets is missing and msp_client_acl is enabled');

		stubCurrentUser({
			privileges: ['manage_tickets', 'edit_ticket_properties', 'move_tickets'],
			scoped_privileges: { 0: ['manage_tickets', 'edit_ticket_properties', 'move_tickets'] },
			preferences: { shortcuts_enabled: true },
		});
		this.nonFdTicket.brFieldStates = { move_entity_ws: { editable: false, hidden: false } };
		await render(hbs`<ModuleTickets::Details::QuickActions
			@model = {{this.nonFdTicket}}
			@parentModel = {{null}}
			@reRouteModel = {{this.noop}}
			@refreshModel = {{this.noop}}
			@setChildReference = {{this.noop}}
			@awsNotificationStatus = {{false}}
			@updateAwsNotificationStatusCallback = {{this.noop}}/>`);
		await TicketDetails.clickMore();
		assert.ok(TicketDetails.isMoveDisabled, 'Move button is disabled when BR sets move_entity_ws.editable=false');
	});

	test('Should publish moveWorkspaceButton click event when user clicks on the move button', async function (assert) {
		assert.expect(1);
		const sortedIds = this.server.db.workspaces.map(ws => ws.id);
		stubCurrentUser({
			privileges: ['manage_tickets', 'move_tickets', 'merge_or_split_ticket'],
			scoped_privileges: { 0: ['manage_tickets', 'move_tickets', 'merge_or_split_ticket'] },
			userData: {
				privileged_workspaces: {
					manage_tickets: [8, 11, 9, 12, 23],
					move_tickets: [8, 11, 9, 12, 23]
				}
			}
		});
		stubCurrentAccount({
			...FREDDY_TEST_ACCOUNT,
			isMultiWorkspaceMode: true,
			workspaceOrderedIds: sortedIds
		})

		this.nonFdTicket.workspaceId = 8;
		this.nonFdTicket.workspace = await this.store.peekRecord('workspace', 8);
		await render(hbs`<ModuleTickets::Details @model={{this.nonFdTicket}}/>`);

		this.marketplaceAdapter.publishEvent = () => {
			assert.ok('Publish event called for move workspace button click');
		}

		await TicketDetails.clickMore();

		await TicketDetails.moveWorkspaceClick();

	});

	module('Freddy Translations', function(translationModuleHooks) {

		async function renderTranslateTicket(_thisContext, ticketId, metricsSpy = () => {}) {
			await _thisContext.store.peekRecord('ticket', ticketId);
			const currentModel = await _thisContext.store.findRecord('ticket', ticketId);
			_thisContext.set('currentModel', currentModel);

			_thisContext.server.post('/api/_/metrics/translator/click', (schema, request) => metricsSpy(request.requestBody));

			await render(hbs`
				<ModuleTickets::Details @model={{this.currentModel}}/>
			`);
		}

		translationModuleHooks.beforeEach(async function() {
			this.owner.register('service:freddy.translations', FreddyTranslationService.extend({
				initRTS() {},
				translate(arrText, id, callback) {
					setTimeout(() => {
						callback(arrText.map(text => `${text} - Translated`));
					}, 500);
				},
				detect(content, callback) {
					setTimeout(() => callback('es'), 1000);
				},
				destroyRTS() {}
			}));
			stubCurrentAccount({
				temp_features: ['freddy_translations'],
				features: ['freddy_transations'],
				subscription: {},
				isFreddyCopilotEnabled: true,
				hasFreddyConfig: () => true
			});

			stubCurrentUser({
				privileges: ['manage_tickets', 'edit_ticket_properties', 'freddy_co_pilot'],
				scoped_privileges: { 0: ['manage_tickets', 'edit_ticket_properties'] },
				preferences: { shortcuts_enabled: true }
			});
			// eslint-disable-next-line ember/no-private-routing-service
			this.router = this.owner.lookup('router:main');
			this.router.currentRouteName = 'tickets.view.show';
			this.router.setupRouter();

		})

		test('Should Translate the subject if elligible for Freddy Translation', async function(assert) {
			renderTranslateTicket(this, 164);

			await waitFor(TRANSLATE_SELECTORS.BADGE);
			assert.ok(FreddyTranslatorObj.isBadgeIconVisible, 'Translate Badge Icon should be visible in the Ticket Header Left Pane');
			assert.ok(FreddyTranslatorObj.isHeaderBtnVisible, 'Should display the translate button in the quick action bar');

			await FreddyTranslatorObj.clickHeaderBtn();

			await waitFor(TRANSLATE_SELECTORS.BTN_TICKET_HEADER);
			assert.equal(TicketDetails.subjectText, `${this.currentModel.subject} - Translated`, 'Should display the translated subject in the UI');
			assert.equal(FreddyTranslatorObj.headerBtnText, this.intl.t('fs.freddy_translate.show_original'), 'Should display the Show Original button');

			await FreddyTranslatorObj.clickHeaderBtn();
			assert.equal(TicketDetails.subjectText, this.currentModel.subject, 'Should display the original subject text');
			assert.equal(FreddyTranslatorObj.headerBtnText, this.intl.t('fs.freddy_translate.translate'), 'Should display the Translate button');

			// Toggling back should happen immediately without awaiting for loader time
			await FreddyTranslatorObj.clickHeaderBtn();
			assert.equal(TicketDetails.subjectText, `${this.currentModel.subject} - Translated`, 'Should display the translated subject immediately without API call');
		})

		skip('Should trigger the metrics API once user clicks the full page translator', async function(assert) {
			const configSaveSpy = sinon.spy();
			renderTranslateTicket(this, 164, configSaveSpy);

			await waitFor(TRANSLATE_SELECTORS.BADGE);
			await FreddyTranslatorObj.clickHeaderBtn();

			await waitFor(TRANSLATE_SELECTORS.BTN_TICKET_HEADER);

			await FreddyTranslatorObj.clickHeaderBtn();
			assert.ok(configSaveSpy.calledWith(), 'Should trigger the metrics API');
		})

		skip('Should detect the language of the ticket if not available in the model', async function(assert) {
			renderTranslateTicket(this, 181);

			assert.notOk(FreddyTranslatorObj.isBadgeIconVisible, 'Should not display the translate icon');
			assert.notOk(FreddyTranslatorObj.isHeaderBtnVisible, 'Should not display the translate button');

			await waitFor(TRANSLATE_SELECTORS.BADGE);
			assert.ok(FreddyTranslatorObj.isBadgeIconVisible, 'Should display the Translate Badge icon in the header once detected');
			assert.ok(FreddyTranslatorObj.isHeaderBtnVisible, 'Should display the Translate button in the quick action bar once detected');
		})

		test('Should show indication message for replies that were translated', async function (assert) {
			await render(hbs`<ModuleTickets::Details::Conversations
				@ticketModel				= {{this.nonFdTicket}}
				@conversationsCallback		= {{this.noop}}
				@recentlyCreatedConversation= {{this.noop}}
				@sourceLocation 			= "ticketDetailsConversationList"/>`);

			// load all conversations
			await keyDown(TICKET_VIEW.EXPAND, document.querySelector('.ticket-show-page'));
			assert.equal(Conversation.conversationTranslatedMessage[0].text, this.intl.t('fs.tickets.conversations.reply_translated_indictor', { language: 'Chinese' }),
				'Reply translated indicated shown');
		});

		test('Display Retry button on failure and click it', async function(assert) {
			stubCurrentAccount({
				temp_features: ['freddy_translations', 'mee_auto_translate'],
				features: ['freddy_transations'],
				subscription: {},
				isFreddyCopilotEnabled: true,
				hasFreddyConfig: () => true
			});
			this.owner.register('service:freddy.translations', FreddyTranslationService.extend({
				translate(arrText, id, callback) {
					setTimeout(() => {
						callback("",["TRANSLATE_API_ERROR"]);
					}, 500);
				}
			}));
			renderTranslateTicket(this, 164);
			this.server.put(`api/_/agents/1/preferences`, {}, 200);
			await waitFor(TRANSLATE_SELECTORS.BADGE);
			await FreddyTranslatorObj.clickHeaderBtn();
			await waitFor(TRANSLATE_SELECTORS.ERROR_CONTAINER);
			assert.ok(FreddyTranslatorObj.isFullPageRetryVisible, 'Should display the retry button');
			await FreddyTranslatorObj.clickSettingsButton();
			await FreddyTranslatorObj.clickManualTranslateRadio();
			await FreddyTranslatorObj.clickSaveButton();
			await FreddyTranslatorObj.clickFullPageRetryButton();
		});
		test('Should call metrics API with correct payloads when mee_auto_translate is enabled and auto_translate_disabled is false', async function (assert) {
			stubCurrentAccount({
				temp_features: ['freddy_translations', 'mee_auto_translate'],
				features: ['freddy_transations'],
				subscription: {},
				isFreddyCopilotEnabled: true,
				hasFreddyConfig: () => true,
			});
			stubCurrentUser({
				privileges: [
					'manage_tickets',
					'edit_ticket_properties',
					'freddy_co_pilot',
				],
				preferences: { auto_translate_disabled: false },
			});

			const ticketId = 164;
			const expectedPayloads = {
				path: '/translator/click',
				payload: {
					module_name: 'Ticket',
					module_id: String(ticketId),
					feature_name: 'translator',
					event_type: 'click',
					metric_type: 'auto_translated',
				},
			};
			this.owner.register('service:freddy.translations', FreddyTranslationService);
			const freddyAddonsService = this.owner.lookup('service:freddy/addon');
			const performSpy = this.sinon.spy(
				freddyAddonsService.logMetricsApi,
				'perform'
			);

			renderTranslateTicket(this, ticketId);
			await waitFor(TRANSLATE_SELECTORS.BADGE);
			await FreddyTranslatorObj.clickHeaderBtn();
			assert.deepEqual(
				performSpy.lastCall.args[0],
				expectedPayloads,
				'Metrics call payload is correct and metric_type is auto_translated when mee_auto_translate is enabled and auto_translate_disabled is false'
			);
		});

		test('Should call metrics API with correct payloads when mee_auto_translate is enabled and auto_translate_disabled is undefined', async function (assert) {
			stubCurrentAccount({
				temp_features: ['freddy_translations', 'mee_auto_translate'],
				features: ['freddy_transations'],
				subscription: {},
				isFreddyCopilotEnabled: true,
				hasFreddyConfig: () => true,
			});
			stubCurrentUser({
				privileges: [
					'manage_tickets',
					'edit_ticket_properties',
					'freddy_co_pilot',
				],
				preferences: { shortcuts_enabled: true },
			});

			const ticketId = 164;
			const expectedPayloads = {
				path: '/translator/click',
				payload: {
					module_name: 'Ticket',
					module_id: String(ticketId),
					feature_name: 'translator',
					event_type: 'click',
					metric_type: 'auto_translated',
				},
			};
			this.owner.register('service:freddy.translations', FreddyTranslationService);
			const freddyAddonsService = this.owner.lookup('service:freddy/addon');
			const performSpy = this.sinon.spy(
				freddyAddonsService.logMetricsApi,
				'perform'
			);

			renderTranslateTicket(this, ticketId);
			await waitFor(TRANSLATE_SELECTORS.BADGE);
			await FreddyTranslatorObj.clickHeaderBtn();
			assert.deepEqual(
				performSpy.lastCall.args[0],
				expectedPayloads,
				'Metrics call payload is correct and metric_type is auto_translated when mee_auto_translate is enabled and auto_translate_disabled is undefined'
			);
		});

		test('Should call metrics API with auto_translated payload even when mee_auto_translate feature flag is not available', async function (assert) {
			stubCurrentAccount({
				temp_features: ['freddy_translations'],
				features: ['freddy_transations'],
				subscription: {},
				isFreddyCopilotEnabled: true,
				hasFreddyConfig: () => true,
			});
			stubCurrentUser({
				privileges: [
					'manage_tickets',
					'edit_ticket_properties',
					'freddy_co_pilot',
				],
				preferences: { auto_translate_disabled: false },
			});

			const ticketId = 164;
			const expectedPayloads = {
				path: '/translator/click',
				payload: {
					module_name: 'Ticket',
					module_id: String(ticketId),
					feature_name: 'translator',
					event_type: 'click',
					metric_type: 'auto_translated',
				},
			};
			this.owner.register('service:freddy.translations', FreddyTranslationService);
			const freddyAddonsService = this.owner.lookup('service:freddy/addon');
			const performSpy = this.sinon.spy(
				freddyAddonsService.logMetricsApi,
				'perform'
			);

			renderTranslateTicket(this, ticketId);
			await waitFor(TRANSLATE_SELECTORS.BADGE);
			await FreddyTranslatorObj.clickHeaderBtn();
			assert.deepEqual(
				performSpy.lastCall.args[0],
				expectedPayloads,
				'Removing the mee_auto_translate temp-feature gate means auto-translate now relies solely on the user preference; metric_type stays auto_translated'
			);
		});
		test('Should call metrics API with correct payloads when auto_translate_disabled is true', async function (assert) {
			stubCurrentAccount({
				temp_features: ['freddy_translations', 'mee_auto_translate'],
				features: ['freddy_transations'],
				subscription: {},
				isFreddyCopilotEnabled: true,
				hasFreddyConfig: () => true,
			});
			stubCurrentUser({
				privileges: [
					'manage_tickets',
					'edit_ticket_properties',
					'freddy_co_pilot',
				],
				preferences: { auto_translate_disabled: true },
			});

			const ticketId = 164;
			const expectedPayloads = {
				path: '/translator/click',
				payload: {
					module_name: 'Ticket',
					module_id: String(ticketId),
					feature_name: 'translator',
					event_type: 'click',
					metric_type: 'manual_translated',
				},
			};
			this.owner.register('service:freddy.translations', FreddyTranslationService);
			const freddyAddonsService = this.owner.lookup('service:freddy/addon');
			const performSpy = this.sinon.spy(
				freddyAddonsService.logMetricsApi,
				'perform'
			);

			renderTranslateTicket(this, ticketId);
			await waitFor(TRANSLATE_SELECTORS.BADGE);
			await FreddyTranslatorObj.clickHeaderBtn();
			assert.deepEqual(
				performSpy.lastCall.args[0],
				expectedPayloads,
				'Metrics call payload is correct and metric_type is manual_translated'
			);
		});

		test('changing from language in preferences shows loading via beginTranslationLoading', async function(assert) {
			this.owner.register('service:freddy.translations', FreddyTranslationService.extend({
				initRTS() {},
				translate() {},
				detect(content, callback) {
					callback('es');
				},
				destroyRTS() {}
			}));

			stubCurrentAccount({
				temp_features: ['freddy_translations'],
				features: ['freddy_transations'],
				subscription: {},
				isFreddyCopilotEnabled: true,
				hasFreddyConfig: () => true,
				isTranslationImprovedUXEnabled: true
			});
			stubCurrentUser({
				language: 'en',
				privileges: ['manage_tickets', 'edit_ticket_properties', 'freddy_co_pilot'],
				preferences: { auto_translate_disabled: true }
			});

			this.server.put('/api/_/tickets/:id/detected-language', () => ({}));

			await renderTranslateTicket(this, 164);
			await waitFor(TRANSLATE_SELECTORS.TRANSLATION_TOOLBAR);

			await FreddyTranslatorObj.clickEditTranslationLang();
			await settled();
			await FreddyTranslatorObj.clickChangeTranslationLang();
			await settled();

			const french = LANGUAGES.find((l) => l.code === 'fr');
			const menuItem = findAll('[role="menuitem"]').find((el) => el.textContent.trim().includes(french.name));
			await click(menuItem);

			await waitFor(TRANSLATE_SELECTORS.TRANSLATION_TOOLBAR_LOADING);
			assert.ok(
				FreddyTranslatorObj.isToolbarLoadingVisible,
				'beginTranslationLoading on ticket details drives the toolbar loading state'
			);
		});

	});

	module('Attachments Widget section', function(hooks) {
		const TICKET_ID = 16;
		const WORKSPACE_ID = 8;

		function attachmentWidgetBRSetup() {
			this.server.get('/api/_/ws/:id/business_rules', (schema, request) => {
				let wsId = parseInt(request.params.id);
				const { form_type } = request.queryParams;
				return {
					business_rules: schema.db.businessRules?.where({ workspace_id: wsId, form_type }),
					user: {...user, 'workspace_ids': [wsId]}
				};
			});
		}

		function srApiSetup() {
			this.server.get('/api/_/tickets/:srId/requested_items/:id', async (schema, request) => {
				let srId = request.params.srId;
				const requestedItems = A(schema.db.requestedItems).filterBy('service_request_id', +srId);
				const reqItem = requestedItems.find(({ id }) => id === request.params.id);
				reqItem.attachments = schema.db.attachments.map(attachment => ({...attachment, id: +attachment.id}));
				reqItem.cloud_files = schema.db.cloudFiles.map(cloudFile => ({...cloudFile, id: +cloudFile.id}));
				if (request.queryParams?.view == 'more_info') {
					return { requested_item: reqItem, business_rules: { hidden_req_item_fields: { [request.params.id]: [] }} };
				}
			});

			const editItemAPIResponse = (schema, request, withSrId = false) => {
				let reqItem;
				if (withSrId) {
					const srId = request.params.srId;
					const reqItems = A(schema.db.requestedItems).filterBy('service_request_id', +srId);
					reqItem = reqItems.find(({ id }) => id === request.params.id);
				} else {
					let id = request.params.id;
					reqItem = A(schema.db.requestedItems).find(id)
				}
				reqItem.attachments = schema.db.attachments.map(attachment => ({...attachment, id: +attachment.id}));
				return { requested_item: reqItem, service_request_id: reqItem.service_request_id };
			}

			this.server.get('/api/_/tickets/:srId/requested_items/:id/edit', async (schema, request) => {
				return editItemAPIResponse(schema, request, true);
			});

			this.server.get('/api/_/requested_items/:id/edit', async (schema, request) => {
				return editItemAPIResponse(schema, request);
			});

			this.server.get("/api/_/catalog/service-items/:id", () => {
				return { service_item: {
						delivery_time: null,
						display_id: 74,
						category_id: 1,
						product_id: null,
						quantity: null,
						deleted: false,
						icon_name: "service-catalog-adobe-indesign",
						group_visibility: 2,
						agent_group_visibility: 1,
						item_type: 1,
						ci_type_id: null,
						visibility: 2,
						cost_visibility: false,
						delivery_time_visibility: false,
						botified: false,
						allow_attachments: true,
						allow_quantity: false,
						is_bundle: false,
						create_child: false,
						configs: {
							attachment_mandatory: false,
							subject: "Request for {{requested_for}} : {{item.name}}"
						},
						description: "With InDesign CC, you can design",
						custom_fields: [],
				}};
			});

		}

		async function setAttachmentsForTickets(ticket) {
			let attachments =  this.server.createList('attachment', 2, { parent_id: ticket.id, attachable_type: 'Helpdesk::Ticket' });
			await this.store.pushPayload({ attachments: attachments });
			const filteredAttachments = this.store.peekAll('attachment').filter(att => att.parentId == ticket.id);
			ticket.attachments = filteredAttachments;
		}

		function conversationAttachmentsSetup () {
			stubCurrentUser({
				...PLAY_GOD_USER,
				scoped_privileges: {
					...PLAY_GOD_USER.scoped_privileges, '0': PLAY_GOD_USER.scoped_privileges[0].concat('edit_note', 'reply_ticket', 'edit_conversation', 'forward_ticket'),
				},
				privileged_workspaces: {
					...PLAY_GOD_USER.privileged_workspaces, edit_note: PLAY_GOD_USER.privileged_workspaces.edit_note.concat([WORKSPACE_ID]),
				},
			});
			const conversations = this.server.db.conversations.slice(0, 1).map(c => ({ ...c, ticket_id: TICKET_ID }));
			let conversationAttachments = this.server.createList('attachment', 2, { parent_id: conversations[0].id, attachable_type: 'Helpdesk::Note', content_type: 'image/jpeg' });
			conversationAttachments = conversationAttachments.map(a => a.toJSON());
			this.server.get('/api/_/tickets/:id/conversations', () => {
				conversations[0].attachments = conversationAttachments;
				conversations[0].user = { ...conversations[0].user, is_agent: true };
				return { conversations: conversations, "meta": { "count": conversations.length } };
			});
		}

		hooks.beforeEach(async function() {
			this.store.unloadAll('attachment');
			this.server.db.attachments.remove();
			this.server.loadFixtures('requestedItems');
			this.server.loadFixtures('service-categories');
			this.server.loadFixtures('service-items');
			stubCurrentAccount({ features: ['service_catalog', 'business_rules'], temp_features: ['itsm_sr_item_attachment'], subscription: {}, isMultiWorkspaceMode: true });
			await this.store.pushPayload({ 'workspace': workspaceListData.workspaces });
			const ws = await this.store.peekRecord('workspace', WORKSPACE_ID);
			const ticket = await this.store.findRecord('ticket', TICKET_ID);
			this.set('currentModel', this.store.peekRecord('ticket', ticket.id));
			this.currentModel.workspace = ws;
			this.currentModel.workspaceId = ws.id;
		});

		hooks.afterEach(function() {
			this.store.unloadAll('attachment');
			this.server.db.attachments.remove();
		});

		test('Refresh Attachment list when modifying attachments in ticket', async function (assert) {
			const ticket = this.store.peekRecord('ticket', TICKET_ID);
			await setAttachmentsForTickets.call(this, ticket);
			let attachment = [new File(['sample 1'], 'sample1.png', { type: 'image/png' })];
			const allAttachments = this.server.schema.attachments.all();
			await render(hbs`<ModuleTickets::Details @model={{this.currentModel}}/>`);
			assert.equal(AttachmentsWidget.miniAttachmentTableRowsCount, allAttachments.length, 'Mini attachment table has 2 attachments');
			await editTicketForm.triggerEdit();
			await triggerEvent('[data-test-id="tickets-edit-form-container"] input#attach_file', 'change', { files: attachment });
			// Simulate the file upload
			// Wait until Model has the new attachment with the expected file name
			await waitUntil(() => this.server.schema.attachments.all().models.some(a => a.content_file_name === 'sample1.png'), { timeout: 2000 });
			let uploadedAttachment = this.server.schema.attachments.all().models.find(a => a.content_file_name == 'sample1.png');
			this.server.db.attachments.update(uploadedAttachment.id, { parent_id: TICKET_ID, attachable_type: 'Helpdesk::Ticket', content_type: 'image/png', name: 'sample1' });
			await editTicketForm.fillDescription('Updated description');
			await editTicketForm.update();
			await settled();
			assert.equal(AttachmentsWidget.miniAttachmentTableRowsCount, allAttachments.length + 1, 'Mini attachment table has 3 attachments');
			assert.equal(AttachmentsWidget.miniAttachmentTableRows.objectAt(2).attachmentName, 'sample1', 'Table refreshed with new attachment');

			// add another attachment and remove one attachment
			attachment = [new File(['sample 2'], 'sample2.png', { type: 'image/png' })];
			await editTicketForm.triggerEdit();
			await triggerEvent('[data-test-id="tickets-edit-form-container"] input#attach_file', 'change', { files: attachment });
			// Simulate the file upload
			// Wait until Model has the new attachment with the expected file name
			await waitUntil(() => this.server.schema.attachments.all().models.some(a => a.content_file_name === 'sample2.png'), { timeout: 2000 });
			uploadedAttachment = this.server.schema.attachments.all().models.find(a => a.content_file_name == 'sample2.png');
			this.server.db.attachments.update(uploadedAttachment.id, { parent_id: TICKET_ID, attachable_type: 'Helpdesk::Ticket', content_type: 'image/png', name: 'sample2' });
			// delete an existing attachment
			await editTicketForm.removeAttachment.objectAt(2).deleteFile();
			await editTicketForm.update();
			await settled();
			assert.equal(AttachmentsWidget.miniAttachmentTableRowsCount, allAttachments.length + 1, 'Mini attachment table has 3 attachments');
			assert.equal(AttachmentsWidget.miniAttachmentTableRows.objectAt(2).attachmentName, 'sample2', 'Table refreshed with new attachment');
		});

		test('Refresh Attachment list when ticket attachment was hidden by BR', async function (assert) {
			const ticket = this.store.peekRecord('ticket', TICKET_ID);
			await setAttachmentsForTickets.call(this, ticket);
			const ws = await this.store.peekRecord('workspace', WORKSPACE_ID);
			await this.server.create('business-rule', 'forEditForm', 'asReversible', {
				workspace_id: ws.id,
				condition_data: {
					all: [{ name: 'priority', value: '4', operator: 'is', evaluate_on: 'ticket' }]
				},
				action_data: {
					action: [
						{ name: ['attachment_ids'], property: 'hide' }
					]
				}
			});
			attachmentWidgetBRSetup.call(this);
			const allAttachments = this.server.schema.attachments.all();
			await render(hbs`<ModuleTickets::Details @model={{this.currentModel}}/>`);
			assert.equal(AttachmentsWidget.miniAttachmentTableRowsCount, allAttachments.length, 'Mini attachment table has 2 attachments');
			await FormFields.selectSingle('priority', '3'); // Urgent option selected
			assert.ok(AttachmentsWidget.noAttachmentsInfoVisible, 'No attachments info is visible');
		});

		test('Refresh Attachment list when ticket attachment was deleted', async function (assert) {
			const ticket = this.store.peekRecord('ticket', TICKET_ID);
			await setAttachmentsForTickets.call(this, ticket);
			const allAttachments = this.server.schema.attachments.all();
			await render(hbs`<ModuleTickets::Details @model={{this.currentModel}}/>`);
			assert.equal(AttachmentsWidget.miniAttachmentTableRowsCount, allAttachments.length, 'Mini attachment table has 2 attachments');
			await TicketDetails.removeAttachment.objectAt(0).deleteFile();
			await TicketDetails.modals.objectAt(0).submit();
			assert.equal(AttachmentsWidget.miniAttachmentTableRowsCount, allAttachments.length - 1, 'Mini attachment table has 1 attachment');
		});

		test('Refresh Attachment list when conversation attachment was deleted', async function (assert) {
			conversationAttachmentsSetup.call(this);
			const allAttachments = this.server.schema.attachments.all();
			await render(hbs`<ModuleTickets::Details @model={{this.currentModel}}/>`);
			assert.equal(AttachmentsWidget.miniAttachmentTableRowsCount, allAttachments.length, `Mini attachment table has ${allAttachments.length} attachments`);
			await Conversation.attachments.conversationAttachments.objectAt(0).delete();
			await Conversation.editorFields.confirmDeleteTranslation();
			assert.equal(AttachmentsWidget.miniAttachmentTableRowsCount, allAttachments.length - 1, `Mini attachment table has ${allAttachments.length - 1} attachments`);
		});

		test('Refresh Attachment list when modifying attachments in note', async function (assert) {
			conversationAttachmentsSetup.call(this);
			const allAttachments = this.server.schema.attachments.all();
			await render(hbs`<ModuleTickets::Details @model={{this.currentModel}}/>`);
			assert.equal(AttachmentsWidget.miniAttachmentTableRowsCount, allAttachments.length, `Mini attachment table has ${allAttachments.length} attachments`);
			await Conversation.conversationActions.moreConvoActionsButtons.objectAt(0).click();
			await Conversation.conversationActions.openEditNoteEditor();
			await Conversation.attachments.conversationAttachments.objectAt(0).hover();
			await Conversation.attachments.conversationAttachments.objectAt(0).delete();
			this.server.put('/api/_/conversations/:id', (schema, request) => {
				const conversation = schema.conversations.all().models.find(c => c.id == request.params.id).toJSON();
				const conversationAttachments = schema.attachments.all().models.filter(a => a.parent_id == conversation.id);
				return { conversation: { ...conversation, attachments: conversationAttachments.map(a => a.toJSON()) } };
			});
			await Conversation.editorFields.noteEditorSend();
			assert.equal(AttachmentsWidget.miniAttachmentTableRowsCount, allAttachments.length - 1, `Mini attachment table has ${allAttachments.length - 1} attachments`);
		});

		test('Refresh Attachment list when deleting conversation with attachments', async function (assert) {
			conversationAttachmentsSetup.call(this);
			const allAttachments = this.server.schema.attachments.all();
			await render(hbs`<ModuleTickets::Details @model={{this.currentModel}}/>`);
			assert.equal(AttachmentsWidget.miniAttachmentTableRowsCount, allAttachments.length, `Mini attachment table has ${allAttachments.length} attachments`);
			await Conversation.conversationActions.moreConvoActionsButtons.objectAt(0).click();
			await Conversation.conversationActions.deleteNoteConversation();
			this.server.delete('/api/_/conversations/:id', () => {
				return {};
			});
			this.server.db.attachments.remove();
			await Conversation.editorFields.confirmDeleteTranslation();
			assert.ok(AttachmentsWidget.noAttachmentsInfoVisible, 'No attachments info is visible');
		});

		test('Refresh Attachment list when SR item has attachment when it was updated ', async function (assert) {
			this.server.get('/api/_/tickets/:id/eval-sr-rule', () => { return {requested_item_ids: ['12']} });
			let ws = await this.store.peekRecord('workspace', 8);
			const ticket = await this.store.findRecord('ticket', 343);
			let reqItem = await this.store.findRecord('requested-item', 12);
			await this.server.createList('attachment', 2, { parent_id: reqItem.id, attachable_type: 'Catalog::RequestedItem'});

			srApiSetup.call(this);

			this.server.put("/api/_/tickets/:srId/requested_items/:id", {}, 200);

			this.set('currentModel', this.store.peekRecord('ticket', ticket.id));
			this.currentModel.workspace = ws;
			this.currentModel.workspaceId = ws.id;
			await render(hbs`<ModuleTickets::Details @model={{this.currentModel}}/>`);
			assert.equal(AttachmentsWidget.miniAttachmentTableRowsCount, 2, 'Mini attachment table has 2 attachments');
			await FormFields.selectBasicDropdown(`req-item-${reqItem.id}-options`, this.intl.t('fs.common.edit'));
			await requestedItem.removeAttachment.objectAt(0).deleteFile();
			await requestedItem.placeAddItemRequestBtnClick();
			assert.equal(AttachmentsWidget.miniAttachmentTableRowsCount, 1, 'Mini attachment table has 1 attachments');
		});

		test('Attachments of SR item should not be hidden if hide attachment is clicked without "app_sr_hide_attachments" feature', async function (assert) {
			this.marketplaceAdapter.triggerAction('ticket', 'hide', { field: 'attachments' });
			await settled();
			this.server.get('/api/_/tickets/:id/eval-sr-rule', () => { return {requested_item_ids: ['12']} });
			const ticket = await this.store.findRecord('ticket', 343);
			let reqItem = await this.store.findRecord('requested-item', 12);
			await this.server.createList('attachment', 2, { parent_id: reqItem.id, attachable_type: 'Catalog::RequestedItem'});
			srApiSetup.call(this);
			this.server.put("/api/_/tickets/:srId/requested_items/:id", {}, 200);
			await settled();
			this.set('currentModel', this.store.peekRecord('ticket', ticket.id));
			this.set('canShowMkpTicketAttachment', false);
			await settled();
			await render(hbs`<ModuleTickets::Details @model={{this.currentModel}}/>`);
			assert.equal(AttachmentsWidget.miniAttachmentTableRowsCount, 2, 'Mini attachment table has 2 attachments');
		});

		test('Attachments of SR item should be hidden if hide attachment is clicked with "app_sr_hide_attachments" feature', async function (assert) {
			stubCurrentAccount({ features: ['service_catalog', 'business_rules'], temp_features: ['itsm_sr_item_attachment', 'app_sr_hide_attachments'], subscription: {}, isMultiWorkspaceMode: true });
			this.marketplaceAdapter.triggerAction('ticket', 'hide', { field: 'attachments' });
			await settled();
			this.server.get('/api/_/tickets/:id/eval-sr-rule', () => { return {requested_item_ids: ['12']} });
			const ticket = await this.store.findRecord('ticket', 343);
			let reqItem = await this.store.findRecord('requested-item', 12);
			await this.server.createList('attachment', 2, { parent_id: reqItem.id, attachable_type: 'Catalog::RequestedItem'});
			srApiSetup.call(this);
			this.server.put("/api/_/tickets/:srId/requested_items/:id", {}, 200);
			await settled();
			this.set('currentModel', this.store.peekRecord('ticket', ticket.id));
			this.set('canShowMkpTicketAttachment', false);
			await settled();
			await render(hbs`<ModuleTickets::Details @model={{this.currentModel}}/>`);
			assert.equal(AttachmentsWidget.miniAttachmentTableRowsCount, 0, 'Mini attachment table has 0 attachments when we hide attachments with flag');
		});

		test('Refresh Attachment list when SR item has attachments while added and deleted', async function (assert) {
			this.server.get('/api/_/tickets/:id/eval-sr-rule', () => { return {requested_item_ids: ['12', '100']} });
			let ws = await this.store.peekRecord('workspace', 8);
			const ticket = await this.store.findRecord('ticket', 343);
			let reqItem = await this.store.findRecord('requested-item', 12);
			await this.server.createList('attachment', 1, { parent_id: reqItem.id, attachable_type: 'Catalog::RequestedItem'});

			srApiSetup.call(this);

			this.set('currentModel', this.store.peekRecord('ticket', ticket.id));
			this.currentModel.workspace = ws;
			this.currentModel.workspaceId = ws.id;
			await render(hbs`<ModuleTickets::Details @model={{this.currentModel}}/>`);

			assert.equal(AttachmentsWidget.miniAttachmentTableRowsCount, 1, 'Mini attachment table has 1 attachments');
			await requestedItem.clickAddReqItemBtn();
			await requestedItem.adobeCardClickable();
			const attachment = [new File(['sample'], 'sample.png', { type: 'image/png' })];
			await triggerEvent('.add-req-item-modal input#attach_file', 'change', { files: attachment });
			// Simulate the file upload
			// Wait until Model has the new attachment with the expected file name
			await waitUntil(() => this.server.schema.attachments.all().models.some(a => a.content_file_name === 'sample.png'), { timeout: 2000 });
			let uploadedAttachment = this.server.schema.attachments.all().models.find(a => a.content_file_name == 'sample.png');
			this.server.db.attachments.update(uploadedAttachment.id, { parent_id: '100', attachable_type: 'Catalog::RequestedItem', content_type: 'image/png', name: 'sample' });
			await requestedItem.placeAddItemRequestBtnClick();
			assert.equal(AttachmentsWidget.miniAttachmentTableRowsCount, 2, 'Mini attachment table has 2 attachments');
			await FormFields.selectBasicDropdown('req-item-100-options', this.intl.t('fs.common.delete'));
			// Simulate the file delete
			this.server.db.attachments.remove(2);
			await requestedItem.modalSubmit();

			assert.equal(AttachmentsWidget.miniAttachmentTableRowsCount, 1, 'Mini attachment table has 1 attachments');
		});

		test('Hide attachment list when SR limit for displaying attachments is exceeded', async function (assert) {
			SR_LIMITS.MAX_SERVICE_ITEM = 0;
			const LOCALE = 'en';
			const LOCALE_TRANSLATIONS = {
				fs: {
					tickets: {
						attachments: {
							more_attachments_to_load: "Too many requested items are linked to this ticket to load attachments up front. Check the full list <button {attrs}>here</button>.",
						}
					},
				},
			};
			this.intl.addTranslations(LOCALE, LOCALE_TRANSLATIONS);
			this.server.get('/api/_/tickets/:id/eval-sr-rule', () => { return {requested_item_ids: ['12', '100']} });
			let ws = await this.store.peekRecord('workspace', 8);
			const ticket = await this.store.findRecord('ticket', 343);
			let reqItem = await this.store.findRecord('requested-item', 12);
			await this.server.createList('attachment', 1, { parent_id: reqItem.id, attachable_type: 'Catalog::RequestedItem'});

			srApiSetup.call(this);

			this.set('currentModel', this.store.peekRecord('ticket', ticket.id));
			this.currentModel.workspace = ws;
			this.currentModel.workspaceId = ws.id;
			await render(hbs`<ModuleTickets::Details @model={{this.currentModel}}/>`);
			await AttachmentsWidget.triggerHiddenInfoClickHereBtn();
			assert.equal(AttachmentsWidget.mainAttachmentTableRows.length, 1, 'Main attachment table has 1 attachment');
		});
	})

	// Time entry widget testcases starts here

	test('MSP_ENV: Should render react time entry widget in ticket details if both account mode is MSP and temp feature is enabled', async function (assert) {
		stubCurrentUser({
			privileges: ['manage_tickets', 'edit_ticket_properties', 'delete_ticket', 'view_time_entries',],
			scoped_privileges: { 0: ['manage_tickets', 'edit_ticket_properties', 'delete_ticket', 'view_time_entries'] },
			isMultiWorkspaceMode: true,
			incidentEnabledWorkspaces: [],
		});

		stubCurrentAccount({
			msp: true,
			hasTimeTrackingFeature: true,
			subscription: {},
		})

		const currentModel = await this.store.findRecord('ticket', 181);
		this.set('currentModel', currentModel);

		await render(hbs`
			<ModuleTickets::Details @model={{this.currentModel}}/>
		`);

		assert.notOk(Page.isAccordionVisible, 'Ember time entry widget is not visible');
		assert.ok(Page.isReactWidgetVisible, 'React time entry widget is visible');

		assert.ok(TicketDetails.quickAppsNavigation.timeEntriesIcon, 'Time entry icon is visible');

		// Get the position of time entries icon among all widget icons
		const widgetButtons = document.querySelectorAll('.tcpr-widgets-icon button');
		const timeEntryButton = document.querySelector('.tcpr-widgets-icon button.ticket-time-entries-icon');

		// Convert NodeList to Array to use indexOf
		const buttonsArray = Array.from(widgetButtons);
		const position = buttonsArray.indexOf(timeEntryButton);

		// Assert the position (adjust the expected position based on your requirements)
		assert.equal(position, 1, 'Time entries icon should be in the second position');
	});

	async function handleAssertsForEmberTimeEntryWidget(assert) {
		stubCurrentUser({
			privileges: ['manage_tickets', 'edit_ticket_properties', 'delete_ticket', 'view_time_entries',],
			scoped_privileges: { 0: ['manage_tickets', 'edit_ticket_properties', 'delete_ticket', 'view_time_entries'] },
			isMultiWorkspaceMode: true,
			incidentEnabledWorkspaces: [],
		});

		const currentModel = await this.store.findRecord('ticket', 181);
		this.set('currentModel', currentModel);

		await render(hbs`
			<ModuleTickets::Details @model={{this.currentModel}}/>
		`);

		assert.ok(Page.isAccordionVisible, 'Ember time entry widget is visible');
		assert.notOk(Page.isReactWidgetVisible, 'React time entry widget is not visible');

		assert.ok(TicketDetails.quickAppsNavigation.timeEntriesIcon, 'Time entry icon is visible');

		// Get the position of time entries icon among all widget icons
		const widgetButtons = document.querySelectorAll('.tcpr-widgets-icon button');
		const timeEntryButton = document.querySelector('.tcpr-widgets-icon button.ticket-time-entries-icon');

		// Convert NodeList to Array to use indexOf
		const buttonsArray = Array.from(widgetButtons);
		const position = buttonsArray.indexOf(timeEntryButton);

		// Assert the position (adjust the expected position based on your requirements)
		assert.equal(position, 3, 'Time entries icon should be in the fourth position');
	}

	async function setupMSPAdvancedTimeEntryEnv(extraTempFeatures = [], accountMode = 'msp') {
		stubCurrentUser({
			privileges: ['manage_tickets', 'edit_ticket_properties', 'delete_ticket', 'view_time_entries'],
			scoped_privileges: { 0: ['manage_tickets', 'edit_ticket_properties', 'delete_ticket', 'view_time_entries'] },
			isMultiWorkspaceMode: true,
			incidentEnabledWorkspaces: [],
		});

		stubCurrentAccount({
			temp_features: [...extraTempFeatures],
			msp: accountMode === 'msp' ? true : false,
			features: ['timesheets'],
			hasTimeTrackingFeature: true,
			subscription: {},
		});

		// Mock the inViewport service
		//eslint-disable-next-line
		this.owner.register('service:inViewport', Service.extend({
			watchElement() {
				return { onEnter() {}, onExit() {} };
			},
			stopWatching() {},
			unobserveIntersectionObserver() {},
		}));

		this.sinon = getSinonContext();
		// Stub eval to resolve remoteEntry and reactRefresh
		this.evalStub = this.sinon.stub(window, 'eval');
		this.reactRefreshStub = { default: { injectIntoGlobalHook: this.sinon.stub() } };
		this.remoteEntryStub = {
			get: this.sinon.stub().resolves(() => ({ default: () => {} })),
			init: this.sinon.stub().resolves()
		};
		this.evalStub.callsFake((args) => {
			if (args.includes('remoteEntry')) { return this.remoteEntryStub; }
			if (args.includes('@react-refresh')) { return Promise.resolve(this.reactRefreshStub); }
		});

		const currentModel = await this.store.findRecord('ticket', 181);
		this.set('currentModel', currentModel);

		await render(hbs`<ModuleTickets::Details @model={{this.currentModel}}/>`);

		const selectorId = REACT_COMPONENTS_MAP['time_entries_widget'].selectorId;
		const channel = new MessageChannel();
		const postMessageSpy = this.sinon.spy(channel.port2, 'postMessage');
		const event = new MessageEvent('message', {
			data: { type: 'fs-react-mfe-host-main-init', domElementSelectorId: `#${selectorId}` },
			ports: [channel.port2]
		});
		await window.dispatchEvent(event);

		return {
			selectorId,
			channel,
			postMessageSpy,
			teardown: () => {
				this.evalStub.restore();
				this.owner?.destroy?.('service:inViewport');
			}
		};
	}

	test('Should render ember time entry widget in ticket details if account mode is ITSM', async function (assert) {
		stubCurrentAccount({
			msp: false,
			hasTimeTrackingFeature: true,
			subscription: {},
		})

		assert.expect(4);
		handleAssertsForEmberTimeEntryWidget.bind(this)(assert);
	});

	test('Should render ember time entry widget in ticket details if account mode is ITSM and no time entry widget', async function (assert) {
		stubCurrentAccount({
			hasTimeTrackingFeature: true,
			subscription: {},
		})

		assert.expect(4);
		handleAssertsForEmberTimeEntryWidget.bind(this)(assert);
	});

	test('MSP_ENV: Clicking on Add time should open Advanced time entry', async function (assert) {
		const { selectorId, channel, teardown } = await setupMSPAdvancedTimeEntryEnv.bind(this)([], 'msp');

		await channel.port1.postMessage({ action: 'componentMounted', payload: { domElementSelectorId: `#${selectorId}` } });
		await settled();

		// Click more button to open the quick actions
		await TicketDetails.quickActions.moreBtn();
		assert.ok(TicketDetails.quickActions.isAddTimeBtnVisible, 'Add time button is visible');


		// Final assets to verify ember time entry is not visible
		await TicketDetails.quickActions.addTimeBtn();
		assert.notOk(TicketDetails.quickActions.isTimeEntryFormVisible, 'Ember Time entry form is not visible');

		// restore eval and destroy the service
		this.evalStub.restore();
		this.owner?.destroy?.('service:inViewport');

		teardown();
	});

	test('Clicking on Add time should open Ember time entry', async function (assert) {
		stubCurrentUser({
			privileges: ['manage_tickets', 'edit_ticket_properties', 'delete_ticket', 'view_time_entries',],
			scoped_privileges: { 0: ['manage_tickets', 'edit_ticket_properties', 'delete_ticket', 'view_time_entries'] },
			isMultiWorkspaceMode: true,
			incidentEnabledWorkspaces: [],
		});

		stubCurrentAccount({
			features: ['timesheets'],
			hasTimeTrackingFeature: true,
			subscription: {},
		});

		this.server.get('api/_/application/ticket_details/list_apps', () => {
			return [];
		});

		const currentModel = await this.store.findRecord('ticket', 181);
		this.set('currentModel', currentModel);

		await render(hbs`
			<ModuleTickets::Details @model={{this.currentModel}}/>
		`);

		await TicketDetails.quickActions.moreBtn();
		assert.ok(TicketDetails.quickActions.isAddTimeBtnVisible, 'Add time button is visible');

		await TicketDetails.quickActions.addTimeBtn();
		assert.ok(TicketDetails.quickActions.isTimeEntryFormVisible, 'Ember Time entry form is visible');
	});

	test('MSP_ENV: afterSubmitCallback triggers syncWorkableStatus and syncAutoStartTimerState postMessages to advanced widget', async function (assert) {
		const { selectorId, channel, postMessageSpy, teardown } = await setupMSPAdvancedTimeEntryEnv.bind(this)([]);

		await channel.port1.postMessage({ action: 'componentMounted', payload: { domElementSelectorId: `#${selectorId}` } });
		await settled();

		await TicketDetails.clickMore();
		await FormFields.selectSingle('priority', '2');
		await PropertyForm.clickFormSubmit();
		await settled();

		assert.ok(postMessageSpy.calledWithMatch({ action: 'syncWorkableStatus' }), 'Posted syncWorkableStatus to advanced widget');
		assert.ok(postMessageSpy.calledWithMatch({ action: 'syncAutoStartTimerState' }), 'Posted syncAutoStartTimerState to advanced widget');

		teardown();
	});

	test('afterSubmitCallback should not trigger syncWorkableStatus and syncAutoStartTimerState postMessages to advanced widget for ITSM account mode', async function (assert) {
		const { selectorId, channel, postMessageSpy, teardown } = await setupMSPAdvancedTimeEntryEnv.bind(this)([], 'itsm');

		await channel.port1.postMessage({ action: 'componentMounted', payload: { domElementSelectorId: `#${selectorId}` } });
		await settled();

		await TicketDetails.clickMore();
		await FormFields.selectSingle('priority', '2');
		await PropertyForm.clickFormSubmit();
		await settled();

		assert.notOk(postMessageSpy.calledWithMatch({ action: 'syncWorkableStatus' }), 'Should not post syncWorkableStatus to advanced widget in ITSM mode');
		assert.notOk(postMessageSpy.calledWithMatch({ action: 'syncAutoStartTimerState' }), 'Should not post syncAutoStartTimerState to advanced widget in ITSM mode');

		teardown();
	});
	// Time entry widget testcases ends here

	test('Should insert the summary independently into both note and forward editors when their respective buttons are clicked', async function (assert) {
		this.server.post('/api/_/tickets/:id/generate-ticket-summary', () => {
			return {
				ticket:
				{
					summary: "-The customer is experiencing issues with their VPN connection.",
					summary_meta: { "outdated": false },
					summary_lang: null
				},
				errors: {}
			};
		});

		freddyAccountRTSSetup.call(this);
		this.nonFdTicket.workspaceId = 8;
		this.nonFdTicket.workspace = await this.store.peekRecord('workspace', 8);

		await render(hbs`<ModuleTickets::Details @model={{this.nonFdTicket}}/>`);


		this.freddyRTSService.fromCache = true;
		await waitFor('.freddy-animation-summary-btn');
		await freddySummary.generateSummary();
		assert.ok(freddySummary.freddySummaryCardVisible, 'freddy summary card is visible');
		assert.ok(freddySummary.freddyTicketFooterVisible, 'freddy ticket footer is visible');
		assert.ok(freddySummary.addToNoteButtonVisible, 'Add as Note button is visible');

		await freddySummary.addToNoteButtonClick();

		assert.ok(TicketDetails.noteEditorVisible, 'Note editor is visible');
		await freddySummary.quickAccessMenuClickable();
		let forwardSummaryOption = findAll('.convo-actions-content .freddy-summary-card-conv-btn')[1];
		await click(forwardSummaryOption);
		assert.ok(Conversation.conversationActions.forwardEditorExists, 'Forward editor is visible');
	});

	test('Execute scenario action is available in normal mode in ESM', async function(assert) {
		this.parentTicketDetails = await this.nonFdTicket.parentTicket()

		await render(hbs`<ModuleTickets::Details::QuickActions
			@model = {{this.nonFdTicket}}
			@parentModel = {{this.parentTicketDetails}}
			@reRouteModel = {{this.noop}}
			@refreshModel = {{this.noop}}
			@setChildReference = {{this.noop}}
			@awsNotificationStatus = {{false}}
			@updateAwsNotificationStatusCallback = {{this.noop}}/>`);

		await TicketDetails.clickMore();
		assert.ok(TicketDetails.quickActions.isExecuteScenarioVisible, 'Execute scenario button should be visible in ESM');
	});

	test('MSP_ENV: Should hide execute scenario in MPS mode', async function(assert) {
		this.parentTicketDetails = await this.nonFdTicket.parentTicket()

		await render(hbs`<ModuleTickets::Details::QuickActions
			@model = {{this.nonFdTicket}}
			@parentModel = {{this.parentTicketDetails}}
			@reRouteModel = {{this.noop}}
			@refreshModel = {{this.noop}}
			@setChildReference = {{this.noop}}
			@awsNotificationStatus = {{false}}
			@updateAwsNotificationStatusCallback = {{this.noop}}/>`);

		await TicketDetails.clickMore();
		assert.notOk(TicketDetails.quickActions.isExecuteScenarioVisible, 'Execute scenario button should not be visible in MSP mode');
	});

	test('MSP_ENV: selecting template in child form should not reset the workspace autocomplete field', async function(assert) {

		this.server.get('/api/_/ticket-templates', () => ({
			"ticket_templates": [
				{
					"name": "Access Revocation Request",
					"id": 17,
					"type": "shared",
					"workspace_id": 8 // just simulating if other workspace is selected in template, the parent workspace should be set in the form
				}
			]
		}));

		this.server.get('/api/_/ticket_form_fields', () => {
			return {
				ticket_fields: [...multiWorkspaceFormFields ]
			};
		});

		// Template carries GLOBAL workspace id (1)
		this.server.get('/api/_/ticket-templates/:id', () => {
			return {
				ticket_template: {
					id: 17,
					name: 'Access Revocation Request',
					template_data: {
						workspace_id: '8', // just simulating if other workspace is selected in template, the parent workspace should be set in the form
						urgency: 1,
						custom_fields: {
							cust_1: 'test'
						}
					}
				}
			};
		});

		stubCurrentAccount({
			features: ['form_templates'],
			subscription: {},
			isMultiWorkspaceMode: true,
			incidentEnabledWorkspaces: [],
		});

		stubCurrentUser({
			userId: 17,
			privileges: ['manage_tickets', 'edit_ticket_properties', 'delete_ticket'],
			scoped_privileges: { 0: ['manage_tickets', 'edit_ticket_properties', 'delete_ticket'] },
			preferences: { shortcuts_enabled: true },
			userData:{
				privileged_workspaces:{
					manage_tickets: ['8']
				}
			}
		});
		const ticketId = 344;
		overrideTabsServerData(this.server);
		const currentModel = await this.store.findRecord('ticket', ticketId);
		this.set('currentModel', currentModel);

		await render(hbs`<ModuleTickets::Details @model={{this.currentModel}}/>`);

		await RelatedTickets.clickRelatedTicketsTab();
		await RelatedTickets.openAddOrAssociateChildTicketsModal();
		await settled();

		await FormFields.selectSingle('template', '0');
		await settled();

		assert.equal(AutoCompleteField.control.selectedItemText, 'Test workspace');
	});

	test('When ticket_top_navigation app count is one then top nav icon is shown', async function(assert) {
		this.parentTicketDetails = await this.nonFdTicket.parentTicket();
		const shareableEntityService = this.owner.lookup('service:shareable-entity');
		this.sinon.stub(shareableEntityService, 'isSharedWithoutModuleAccess').returns(false);
		this.server.createList('marketplace-app', 1, {
			appInstance: { workspaceId: this.nonFdTicket.workspaceId }
		});
		this.marketplaceAdapter.ticketTopNavAppList = this.server.db.marketplaceApps.map((app) => ({
			...app,
			appInstance: { workspaceId: this.nonFdTicket.workspaceId }
		}));

		await render(hbs`<ModuleTickets::Details::QuickActions
			@model = {{this.nonFdTicket}}
			@parentModel = {{this.parentTicketDetails}}
			@reRouteModel = {{this.noop}}
			@refreshModel = {{this.noop}}
			@setChildReference = {{this.noop}}
			@awsNotificationStatus = {{false}}
			@updateAwsNotificationStatusCallback = {{this.noop}}/>`);

		assert.dom('.mkp-app-quick-nav-bar').exists('Top nav bar with marketplace apps is rendered when showMkpAppsInTopNav is true');
	});

	test('When ticket_top_navigation app count is more than one then top nav icon is not shown and rendered in dropdown', async function(assert) {
		window.CONNECTOR_APPS_IDS = [];
		this.parentTicketDetails = await this.nonFdTicket.parentTicket();
		const shareableEntityService = this.owner.lookup('service:shareable-entity');
		this.sinon.stub(shareableEntityService, 'isSharedWithoutModuleAccess').returns(false);
		this.server.createList('marketplace-app', 2, {
			appInstance: { workspaceId: this.nonFdTicket.workspaceId }
		});
		const appList = this.server.db.marketplaceApps.map((app) => ({
			...app,
			appInstance: { workspaceId: this.nonFdTicket.workspaceId }
		}));
		this.marketplaceAdapter.ticketTopNavAppList = appList;
		this.marketplaceAdapter.isMarketplaceScriptInitialized = true;
		this.sinon.stub(this.marketplaceAdapter, 'getApps').resolves(appList);

		await render(hbs`<ModuleTickets::Details::QuickActions
			@model = {{this.nonFdTicket}}
			@parentModel = {{this.parentTicketDetails}}
			@reRouteModel = {{this.noop}}
			@refreshModel = {{this.noop}}
			@setChildReference = {{this.noop}}
			@awsNotificationStatus = {{false}}
			@updateAwsNotificationStatusCallback = {{this.noop}}/>`);

		await click('[data-test-id=drop-down-btn-more-dots] .bulk-action-btn');
		assert.dom('.mkp-apps-quick-nav-more-dd').exists('marketplace apps container is rendered in dropdown');
		assert.dom('[data-test-id=icon-app-button]').exists('marketplace app button is rendered in dropdown');
	});

	module('Experience score card', (hooks) => {
		const XLA_FIXTURE_TICKET_ID = 181;
		const stubAccountForXlaModule = (extra = {}) =>
			stubCurrentAccount({
				features: ['workload_management'],
				msp: false,
				subscription: { subscription_plan: 'Enterprise' },
				...extra,
			});
		const attachWorkspaceIfMissing = (store, ticket) => {
			const wsId = ticket.workspaceId;
			if (wsId && !ticket.workspace) {
				ticket.set('workspace', store.peekRecord('workspace', wsId));
			}
		};

		hooks.beforeEach(function () {
			this.server.db.tickets.update(XLA_FIXTURE_TICKET_ID, { xla_policy_id: null });
			this.store.peekRecord('ticket', XLA_FIXTURE_TICKET_ID)?.unloadRecord();
		});

		test('[test-id: 61812399] shows Experience Score Card widget when itsm_ticket_xla_policy is enabled and ticket has xlaPolicyId', async function (assert) {
			stubAccountForXlaModule({ temp_features: ['itsm_ticket_xla_policy'] });
			overrideTabsServerData(this.server);
			this.server.db.tickets.update(XLA_FIXTURE_TICKET_ID, { xla_policy_id: 42 });
			const currentModel = await this.store.findRecord('ticket', XLA_FIXTURE_TICKET_ID);
			attachWorkspaceIfMissing(this.store, currentModel);
			this.set('currentModel', currentModel);

			await render(hbs`<ModuleTickets::Details @model={{this.currentModel}}/>`);

			assert.ok(
				experienceScoreCardPage.isVisible,
				'Experience Score Card widget is rendered when itsm_ticket_xla_policy temp flag and xlaPolicyId are both present'
			);
		});

		test('hides Experience Score Card widget when itsm_ticket_xla_policy is not enabled', async function (assert) {
			stubAccountForXlaModule({ temp_features: [] });
			overrideTabsServerData(this.server);
			const currentModel = await this.store.findRecord('ticket', XLA_FIXTURE_TICKET_ID);
			attachWorkspaceIfMissing(this.store, currentModel);
			this.set('currentModel', currentModel);

			await render(hbs`<ModuleTickets::Details @model={{this.currentModel}}/>`);

			assert.notOk(
				experienceScoreCardPage.isVisible,
				'Experience Score Card widget is hidden when XLA is disabled'
			);
		});

		test('hides Experience Score Card widget when itsm_ticket_xla_policy is enabled but ticket has no xlaPolicyId', async function (assert) {
			stubAccountForXlaModule({ temp_features: ['itsm_ticket_xla_policy'] });
			overrideTabsServerData(this.server);
			const currentModel = await this.store.findRecord('ticket', XLA_FIXTURE_TICKET_ID);
			attachWorkspaceIfMissing(this.store, currentModel);
			currentModel.set('xlaPolicyId', null);
			this.set('currentModel', currentModel);

			await render(hbs`<ModuleTickets::Details @model={{this.currentModel}}/>`);

			assert.notOk(
				experienceScoreCardPage.isVisible,
				'Experience Score Card widget is hidden when xlaPolicyId is missing'
			);
		});
	});

	module('FirehydrantWidget', function (fhHooks) {
		fhHooks.beforeEach(function () {
			this._fhOriginalSource = this.nonFdTicket.get('source');
			stubCurrentAccount({ features: ['connector_apps', 'workload_management'], temp_features: [], subscription: {} });
			window.CONNECTOR_APPS_IDS = [448911];
			this.nonFdTicket.workspaceId = 8;
			this.nonFdTicket.workspace = this.store.peekRecord('workspace', 8);
			const shareableEntityService = this.owner.lookup('service:shareable-entity');
			this.sinon.stub(shareableEntityService, 'isSharedWithoutModuleAccess').returns(false);
			this.marketplaceAdapter = this.owner.lookup('service:marketplace-adapter');
			this.marketplaceAdapter.isMarketplaceScriptInitialized = true;
		});

		fhHooks.afterEach(function () {
			set(this.nonFdTicket, 'source', this._fhOriginalSource);
		});

		test('shows widget and sidebar icon when source is FireHydrant and marketplace returns the FH app', async function (assert) {
			set(this.nonFdTicket, 'source', FIREHYDRANT_SOURCE_ID);
			this.sinon.stub(this.marketplaceAdapter, 'getApps').callsFake(() =>
				resolveMarketplaceSidebarAppsListForStub({ includeFireHydrantApp: true, includeOther: true })
			);

			await render(hbs`<ModuleTickets::Details @model={{this.nonFdTicket}}/>`);
			await waitUntil(() => find(FIREHYDRANT_WIDGET_SIDEBAR_ICON_SELECTOR), { timeout: 3000 });

			assert.dom('.firehydrant-widget-section').exists();
			assert.dom(FIREHYDRANT_WIDGET_SIDEBAR_ICON_SELECTOR).exists();
		});

		test('shows widget and sidebar icon when only the FireHydrant app is returned for the sidebar', async function (assert) {
			set(this.nonFdTicket, 'source', FIREHYDRANT_SOURCE_ID);
			this.sinon.stub(this.marketplaceAdapter, 'getApps').callsFake(() =>
				resolveMarketplaceSidebarAppsListForStub({ includeFireHydrantApp: true, includeOther: false })
			);

			await render(hbs`<ModuleTickets::Details @model={{this.nonFdTicket}}/>`);
			await waitUntil(() => find(FIREHYDRANT_WIDGET_SIDEBAR_ICON_SELECTOR), { timeout: 3000 });

			assert.dom('.firehydrant-widget-section').exists();
			assert.dom(FIREHYDRANT_WIDGET_SIDEBAR_ICON_SELECTOR).exists();
		});

		test('hides widget and sidebar icon when source is FireHydrant but marketplace does not return the FH app', async function (assert) {
			set(this.nonFdTicket, 'source', FIREHYDRANT_SOURCE_ID);
			this.sinon.stub(this.marketplaceAdapter, 'getApps').callsFake(() =>
				resolveMarketplaceSidebarAppsListForStub({ includeFireHydrantApp: false, includeOther: true })
			);

			await render(hbs`<ModuleTickets::Details @model={{this.nonFdTicket}}/>`);
			await waitUntil(() => this.marketplaceAdapter.getApps.called, { timeout: 3000 });

			assert.dom('.firehydrant-widget-section').doesNotExist();
			assert.dom(FIREHYDRANT_WIDGET_SIDEBAR_ICON_SELECTOR).doesNotExist();
		});

		test('hides widget and sidebar icon when source is FireHydrant but returned app is not the FireHydrant marketplace app', async function (assert) {
			set(this.nonFdTicket, 'source', FIREHYDRANT_SOURCE_ID);
			this.sinon.stub(this.marketplaceAdapter, 'getApps').callsFake(() =>
				resolveMarketplaceSidebarAppsListForStub({ includeFireHydrantApp: 'wrong-display-name', includeOther: true })
			);

			await render(hbs`<ModuleTickets::Details @model={{this.nonFdTicket}}/>`);
			await waitUntil(() => this.marketplaceAdapter.getApps.called, { timeout: 3000 });

			assert.dom('.firehydrant-widget-section').doesNotExist();
			assert.dom(FIREHYDRANT_WIDGET_SIDEBAR_ICON_SELECTOR).doesNotExist();
		});

		test('hides widget and sidebar icon when marketplace returns FH app but ticket source is not FireHydrant', async function (assert) {
			set(this.nonFdTicket, 'source', 3);
			this.sinon.stub(this.marketplaceAdapter, 'getApps').callsFake(() =>
				resolveMarketplaceSidebarAppsListForStub({ includeFireHydrantApp: true, includeOther: true })
			);

			await render(hbs`<ModuleTickets::Details @model={{this.nonFdTicket}}/>`);
			await waitUntil(() => this.marketplaceAdapter.getApps.called, { timeout: 3000 });

			assert.dom('.firehydrant-widget-section').doesNotExist();
			assert.dom(FIREHYDRANT_WIDGET_SIDEBAR_ICON_SELECTOR).doesNotExist();
		});

		test('clears stuck FireHydrant loading when sidebar getApps never resolves (fallback timer)', async function (assert) {
			set(this.nonFdTicket, 'source', FIREHYDRANT_SOURCE_ID);
			this.sinon.stub(this.marketplaceAdapter, 'getApps').callsFake((filter) => {
				if (filter?.location === 'ticket_sidebar') {
					return new Promise(() => {});
				}
				return Promise.resolve([]);
			});

			await render(hbs`<ModuleTickets::Details @model={{this.nonFdTicket}}/>`);

			await waitUntil(() => !find('.firehydrant-widget-section'), {
				timeout: FIREHYDRANT_APP_LOADING_FALLBACK_MS + 2000,
			});

			assert.dom('.firehydrant-widget-section').doesNotExist();
			assert.dom(FIREHYDRANT_WIDGET_SIDEBAR_ICON_SELECTOR).doesNotExist();
		});

		module('ticketDetailsSidebar', function() {
			test('constructor invokes expandTicketDetailsSidebarIfCollapsed on details-pane-manager service', async function(assert) {
				this.sinon.stub(this.marketplaceAdapter, 'getApps').resolves([]);

				stubCurrentAccount({
					features: ['connector_apps', 'workload_management'],
					temp_features: ['ai_copilot_sts_geo_slider'],
					subscription: {},
					isFreddyCopilotEnabled: true,
					// Stub account is Service.extend (not CurrentAccountService); set explicitly so ticket details init runs copilot pane setup.
					isCopilotSidebarEnabled: true,
				});

				const ticketDetailsSidebar = this.owner.lookup('service:ticket-details-sidebar');
				const spy = this.sinon.spy(ticketDetailsSidebar, 'expandSidebarIfCollapsed');
				const currentUser = this.owner.lookup('service:current-user');
				this.sinon.stub(currentUser, 'isCopilotSidebarEnabled').returns(true);

				this.nonFdTicket.workspaceId = 8;
				this.nonFdTicket.workspace = this.store.peekRecord('workspace', 8);

				await render(hbs`<ModuleTickets::Details @model={{this.nonFdTicket}}/>`);

				assert.ok(
					spy.calledOnce,
					'details-pane-manager#setInitialPaneStates calls expandSidebarIfCollapsed on ticket-details-sidebar'
				);
			});

			test('destroy resets details panes when copilot sidebar is enabled', async function(assert) {
				this.sinon.stub(this.marketplaceAdapter, 'getApps').resolves([]);
				const detailsPaneManager = this.owner.lookup('service:details-pane-manager');
				const currentUser = this.owner.lookup('service:current-user');
				this.sinon.stub(currentUser, 'isCopilotSidebarEnabled').returns(true);

				await render(hbs`<ModuleTickets::Details @model={{this.nonFdTicket}}/>`);
				assert.strictEqual(detailsPaneManager.moduleName, 'ticket', 'pane manager is initialized for ticket module');

				await render(hbs`<div data-test-id="after-destroy"></div>`);
				assert.strictEqual(detailsPaneManager.moduleName, null, 'destroy path resets pane manager state');
			});
		});

		module('copilot coordinated rails', function(hooks) {
			hooks.beforeEach(function() {
				this.sinon.stub(this.marketplaceAdapter, 'getApps').resolves([]);
				stubCurrentAccount({
					features: ['connector_apps', 'workload_management'],
					temp_features: ['ai_copilot_sts_geo_slider'],
					subscription: {},
					isFreddyCopilotEnabled: true,
					isCopilotSidebarEnabled: true,
				});
				this.ticketDetailsSidebar = this.owner.lookup('service:ticket-details-sidebar');
				this.copilotSidebar = this.owner.lookup('service:copilot-sidebar');
				this.detailsPaneManager = this.owner.lookup('service:details-pane-manager');
				this.sinon.stub(this.owner.lookup('service:current-user'), 'isCopilotSidebarEnabled').returns(true);
				// details-pane-manager uses window.innerWidth >= 1600; test viewport is often narrower, so stub wide by default.
				// Narrow tests change `_copilotRailsInnerWidth` — Sinon allows only one replaceGetter(window.innerWidth) per sandbox.
				this._copilotRailsInnerWidth = 1700;
				this.sinon.replaceGetter(window, 'innerWidth', () => this._copilotRailsInnerWidth);
			});

			test('properties collapse button toggles copilot and properties rail via ticket-details-sidebar', async function(assert) {
				this._copilotRailsInnerWidth = 1200;
				this.sinon.replaceGetter(this.detailsPaneManager, 'isWideLayout', () => false);

				await render(hbs`<ModuleTickets::Details @model={{this.nonFdTicket}}/>`);

				assert.true(this.ticketDetailsSidebar.showSidebar);
				assert.false(this.copilotSidebar.isOpen);

				this.detailsPaneManager.toggleTicketDetailsSidebar();
				assert.false(this.ticketDetailsSidebar.showSidebar);
				assert.true(this.copilotSidebar.isOpen);

				this.detailsPaneManager.toggleTicketDetailsSidebar();
				assert.true(this.ticketDetailsSidebar.showSidebar);
				assert.false(this.copilotSidebar.isOpen);
			});

			test('[TC-61826771] Verify Freddy pane visibility when summoned on small screens', async function(assert) {
				this._copilotRailsInnerWidth = 1200;
				this.sinon.replaceGetter(this.detailsPaneManager, 'isWideLayout', () => false);

				await render(hbs`<ModuleTickets::Details @model={{this.nonFdTicket}}/>`);

				assert.true(this.ticketDetailsSidebar.showSidebar);
				assert.false(this.copilotSidebar.isOpen);

				this.detailsPaneManager.toggleCopilotSidebar();
				assert.false(this.ticketDetailsSidebar.showSidebar);
				assert.true(this.copilotSidebar.isOpen);

				this.detailsPaneManager.toggleCopilotSidebar();
				assert.true(this.ticketDetailsSidebar.showSidebar);
				assert.false(this.copilotSidebar.isOpen);
			});

			test('[TC-61826973] narrow layout, copilot close handler closes slider and shows properties', async function(assert) {
				this._copilotRailsInnerWidth = 1200;
				this.sinon.replaceGetter(this.detailsPaneManager, 'isWideLayout', () => false);

				await render(hbs`<ModuleTickets::Details @model={{this.nonFdTicket}}/>`);

				this.detailsPaneManager.toggleCopilotSidebar();
				assert.true(this.copilotSidebar.isOpen);
				assert.false(this.ticketDetailsSidebar.showSidebar);

				this.detailsPaneManager.handleCopilotSidebarClose();
				await settled();

				assert.false(this.copilotSidebar.isOpen);
				assert.true(this.ticketDetailsSidebar.showSidebar);
			});

			test('[TC-61826972] copilot close handler closes slider', async function(assert) {
				assert.expect(3);

				try {
					await render(hbs`<ModuleTickets::Details @model={{this.nonFdTicket}}/>`);

					// Wide layout opens copilot by default when LS is empty / default; the first toggle would then close it.
					// Force a deterministic closed → open sequence before asserting the close handler.
					this.detailsPaneManager.copilotSidebar.toggleSidebar(false);
					this.detailsPaneManager.ticketDetailsSidebar.toggleSidebar(true);

					this.detailsPaneManager.toggleCopilotSidebar();
					assert.true(this.copilotSidebar.isOpen);

					this.detailsPaneManager.handleCopilotSidebarClose();
					await settled();

					await waitUntil(
						() => {
							const page = find('.ticket-show-page');
							return Boolean(page && !page.classList.contains('sidebar-collapsed'));
						},
						{ timeout: 3000 }
					);

					assert.false(this.copilotSidebar.isOpen);
					assert.dom('.ticket-show-page').doesNotHaveClass('sidebar-collapsed');
				} finally {
					window.localStorage.removeItem(COPILOT_SIDEBAR_OPEN_LS);
				}
			});

			test('[TC-61826969] copilot stays open when switching ticket', async function(assert) {
				assert.expect(2);
				window.localStorage.removeItem(COPILOT_SIDEBAR_OPEN_LS);

				const otherTicket = await this.store.findRecord('ticket', 341);
				set(otherTicket, 'workspaceId', 8);
				set(otherTicket, 'workspace', this.store.peekRecord('workspace', 8));
				this.set('otherTicket', otherTicket);

				await render(hbs`<ModuleTickets::Details @model={{this.nonFdTicket}}/>`);
				assert.true(this.copilotSidebar.isOpen);

				await clearRender();

				await render(hbs`<ModuleTickets::Details @model={{this.otherTicket}}/>`);

				assert.true(this.copilotSidebar.isOpen);
				window.localStorage.removeItem(COPILOT_SIDEBAR_OPEN_LS);
			});

			test('[TC-61826963] copilot toggle button stays in DOM with slider open', async function(assert) {
				assert.expect(2);

				await render(hbs`<ModuleTickets::Details @model={{this.nonFdTicket}}/>`);

				this.detailsPaneManager.copilotSidebar.toggleSidebar(false);
				this.detailsPaneManager.toggleCopilotSidebar();
				assert.true(this.copilotSidebar.isOpen);

				assert.dom('[data-test-id="toggle-copilot-sidebar"]').exists();
			});

			test('[TC-61826959] copilot slider is open by default in big screens', async function(assert) {
				assert.expect(1);
				window.localStorage.removeItem(COPILOT_SIDEBAR_OPEN_LS);

				await render(hbs`<ModuleTickets::Details @model={{this.nonFdTicket}}/>`);

				assert.true(this.copilotSidebar.isOpen, 'wide layout defaults to open per getOpenStateFromLS');
			});

			test('restores wide-layout copilot open state from localStorage on page load', async function(assert) {
				assert.expect(1);
				await clearRender();
				windowMock.localStorage.removeItem(COPILOT_SIDEBAR_OPEN_LS);
				windowMock.localStorage.setItem(
					COPILOT_SIDEBAR_OPEN_LS,
					JSON.stringify({ ticket: 'false' })
				);

				try {
					await render(hbs`<ModuleTickets::Details @model={{this.nonFdTicket}}/>`);

					assert.false(
						this.copilotSidebar.isOpen,
						'wide layout respects persisted closed state from localStorage on load'
					);
				} finally {
					windowMock.localStorage.removeItem(COPILOT_SIDEBAR_OPEN_LS);
				}
			});
		});
	});
	
	module('pick up ticket (details quick actions)', function (pickupHooks) {
		setupTranslations(pickupHooks);

		pickupHooks.beforeEach(function () {
			this.moduleConfig = { module: 'ticket' };
			this.setQuickActionsRef = this.sinon.stub();
			this.quickActionsRef = null;

			// Mirrors post-BR form field from details `afterBRExecute` (model.brExecutor.formFields responder row)
			this.setResponderFieldState = ({ hidden, editable }) => {
				this.nonFdTicket.brExecutor = {
					formFields: A([{ name: 'responder_id', hidden, editable }]),
				};
			};
			this.setResponderFieldState({ hidden: false, editable: true });
			this.nonFdTicket.isBRExecuted = true;
		});

		const quickActionsTemplate = hbs`
			<div class="ticket-show-page tkt-quick-action">
				<ModuleTickets::Details::QuickActions
					@moduleConfig = {{this.moduleConfig}}
					@model = {{this.nonFdTicket}}
					@parentModel = {{this.parentTicketDetails}}
					@reRouteModel = {{this.noop}}
					@refreshModel = {{this.refreshModelSpy}}
					@setChildReference = {{this.noop}}
					@setReferenceToParent = {{fn this.setQuickActionsRef "quickActions"}}
					@awsNotificationStatus = {{false}}
					@updateAwsNotificationStatusCallback = {{this.noop}} />
			</div>
		`;

		async function renderAndSyncPickupAllowed(_this) {
			await render(quickActionsTemplate);
			_this.quickActionsRef = _this.setQuickActionsRef.lastCall?.args?.[1];
			_this.quickActionsRef?.setAgentFieldState?.();
			await settled();
		}

		test('[test-id: 61815401, 61815402, 61815403, 61815409, 61815427][FCT] shows pick up control when user has edit_ticket_properties ability', async function (assert) {
			assert.expect(6);
			this.parentTicketDetails = await this.nonFdTicket.parentTicket();
			this.refreshModelSpy = this.sinon.spy();
			assert.equal(this.nonFdTicket.responderId, null);
			await renderAndSyncPickupAllowed(this);
			assert.ok(this.setQuickActionsRef.calledOnce, 'setReferenceToParent is invoked from quick actions constructor');
			assert.dom('[data-test-id="pick-up"]').exists('pick up action is visible for unassigned ticket');
			assert.dom('[data-test-id="pick-up"]').hasAttribute(
				'aria-label',
				this.intl.t('fs.tickets.details.quick_actions.aria_labels.pick_up'),
				'pick up button has translated aria-label',
			);
			this.nonFdTicket.responderId = 1;
			await renderAndSyncPickupAllowed(this);
			assert.dom('[data-test-id="pick-up"]').doesNotExist('pick up action is hidden for current user if the ticket is already assigned to them');
			this.nonFdTicket.responderId = 2;
			await renderAndSyncPickupAllowed(this);
			assert.dom('[data-test-id="pick-up"]').exists('pick up action is visible for other user if the ticket is not assigned to them');
		});

		test('[test-id: 61815421, 61815422][FCT] hides pick up when user lacks edit_ticket_properties privilege', async function (assert) {
			assert.expect(1);
			stubCurrentUser({
				privileges: ['manage_tickets'],
				scoped_privileges: { 0: ['manage_tickets', 'edit_ticket_properties'] },
				preferences: { shortcuts_enabled: true },
			});
			this.parentTicketDetails = await this.nonFdTicket.parentTicket();
			this.refreshModelSpy = this.sinon.spy();
			await renderAndSyncPickupAllowed(this);
			assert.dom('[data-test-id="pick-up"]').doesNotExist();
		});

		test('hides pick up when responder field is hidden by business rules', async function (assert) {
			this.parentTicketDetails = await this.nonFdTicket.parentTicket();
			this.refreshModelSpy = this.sinon.spy();
			this.setResponderFieldState({ hidden: true, editable: true });
			await renderAndSyncPickupAllowed(this);
			assert.dom('[data-test-id="pick-up"]').doesNotExist();
		});

		test('hides pick up when responder field is not editable', async function (assert) {
			this.parentTicketDetails = await this.nonFdTicket.parentTicket();
			this.refreshModelSpy = this.sinon.spy();
			this.setResponderFieldState({ hidden: false, editable: false });
			await renderAndSyncPickupAllowed(this);
			assert.dom('[data-test-id="pick-up"]').doesNotExist();
		});

		test('hides pick up when BR is not configured and not executed', async function (assert) {
			this.parentTicketDetails = await this.nonFdTicket.parentTicket();
			this.refreshModelSpy = this.sinon.spy();
			this.nonFdTicket.brExecutor = null;
			this.nonFdTicket.isBRExecuted = false;
			await renderAndSyncPickupAllowed(this);
			assert.dom('[data-test-id="pick-up"]').doesNotExist();
		});

		test('[test-id: 61815423][FCT] clicking pick up sends PUT tickets/:id with responder_id and flashes danger on rejected ticket update', async function (assert) {
			assert.expect(7);
			const currentUser = this.owner.lookup('service:current-user');
			let dangerFlash = spyFlashMessage("danger");
			this.server.put('/api/_/tickets/:id', (schema, request) => {
				assert.step('request');
				assert.equal(request.params.id, String(this.nonFdTicket.id));
				assert.deepEqual(JSON.parse(request.requestBody || '{}'), { responder_id: currentUser.userId });
				return new Response(422, {}, { errors: [{ code: 'access_denied' }] });
			});
			this.parentTicketDetails = await this.nonFdTicket.parentTicket();
			this.refreshModelSpy = this.sinon.spy();
			await renderAndSyncPickupAllowed(this);
			await click('[data-test-id="pick-up"]');
			await waitUntil(() => dangerFlash.called);
			assert.verifySteps(['request']);
			assert.notOk(this.refreshModelSpy.called, 'refresh runs only on successful pick up');
			assert.ok(dangerFlash.calledOnce, 'flash danger when ticket update rejects');
			assert.ok(
				dangerFlash.calledWith(this.intl.t('fs.errors.something_went_wrong')),
				'unknown API error code maps to generic message',
			);
		});

		test('[test-id: 61815408, 61815424][FCT] clicking pick up sends PUT tickets/:id and shows success when ticket update succeeds', async function (assert) {
			assert.expect(7);
			const currentUser = this.owner.lookup('service:current-user');
			let successFlash = spyFlashMessage("success");
			let dangerFlash = spyFlashMessage("danger");
			let putCount = 0;
			this.server.put('/api/_/tickets/:id', (schema, request) => {
				putCount++;
				assert.equal(request.params.id, String(this.nonFdTicket.id));
				assert.deepEqual(JSON.parse(request.requestBody || '{}'), { responder_id: currentUser.userId });
				return {};
			});
			this.parentTicketDetails = await this.nonFdTicket.parentTicket();
			this.refreshModelSpy = this.sinon.spy();
			await renderAndSyncPickupAllowed(this);
			click('[data-test-id="pick-up"]');
			click('[data-test-id="pick-up"]');
			await settled();
			assert.equal(putCount, 1, 'PUT tickets/:id invoked only once when pick up is clicked twice (drop task)');
			assert.notOk(dangerFlash.called);
			assert.ok(successFlash.calledOnce, 'api call triggered only once if clicked twice');
			assert.ok(
				successFlash.calledWith(this.intl.t('fs.tickets.details.quick_actions.agent_assignment_success')),
			);
			assert.ok(this.refreshModelSpy.called);
		});

		test('[test-id: 61815440][FCT] pick up maps violated_business_rules error from ticket update rejection', async function (assert) {
			assert.expect(3);
			let dangerFlash = spyFlashMessage("danger");
			this.server.put('/api/_/tickets/:id', () =>
				new Response(422, {}, { errors: [{ code: 'violated_business_rules' }] }),
			);
			this.parentTicketDetails = await this.nonFdTicket.parentTicket();
			this.refreshModelSpy = this.sinon.spy();
			let oldResponderId = this.nonFdTicket.responderId;
			await renderAndSyncPickupAllowed(this);
			await click('[data-test-id="pick-up"]');
			await waitUntil(() => dangerFlash.called);
			assert.ok(
				dangerFlash.calledWith(this.intl.t('fs.bulk_actions.error_heading.violated_business_rules')),
			);
			assert.equal(this.nonFdTicket.responderId, oldResponderId, 'responder id is not changed when ticket update rejects');
			assert.notOk(this.refreshModelSpy.called, 'refresh model is not called when ticket update rejects');
		});

		test('pick up maps invalid_value agent_group_id error from ticket update rejection', async function (assert) {
			assert.expect(1);
			let dangerFlash = spyFlashMessage("danger");
			this.server.put('/api/_/tickets/:id', () =>
				new Response(400, {}, { errors: [{ code: 'invalid_value', field: 'agent_group_id' }] }),
			);
			this.parentTicketDetails = await this.nonFdTicket.parentTicket();
			this.refreshModelSpy = this.sinon.spy();
			await renderAndSyncPickupAllowed(this);
			await click('[data-test-id="pick-up"]');
			await waitUntil(() => dangerFlash.called);
			assert.ok(
				dangerFlash.calledWith(this.intl.t('fs.bulk_actions.error_heading.violated_agent_groups_items')),
			);
		});

		test('pick up shows something_went_wrong when rejection has unmapped error code', async function (assert) {
			assert.expect(1);
			let dangerFlash = spyFlashMessage("danger");
			this.server.put('/api/_/tickets/:id', () =>
				new Response(400, {}, { errors: [{ code: 'invalid_value', field: 'responder_id' }] }),
			);
			this.parentTicketDetails = await this.nonFdTicket.parentTicket();
			this.refreshModelSpy = this.sinon.spy();
			await renderAndSyncPickupAllowed(this);
			await click('[data-test-id="pick-up"]');
			await waitUntil(() => dangerFlash.called);
			assert.ok(dangerFlash.calledWith(this.intl.t('fs.errors.something_went_wrong')));
		});

		test('pick up shows generic error flash when request fails without errors payload', async function (assert) {
			assert.expect(1);
			let dangerFlash = spyFlashMessage("danger");
			this.server.put('/api/_/tickets/:id', () => new Response(500, {}, {}));
			this.parentTicketDetails = await this.nonFdTicket.parentTicket();
			this.refreshModelSpy = this.sinon.spy();
			await renderAndSyncPickupAllowed(this);
			await click('[data-test-id="pick-up"]');
			await waitUntil(() => dangerFlash.called);
			assert.ok(
				dangerFlash.calledWith(this.intl.t('fs.errors.something_went_wrong')),
				'catch handler flashes something_went_wrong',
			);
		});

		test('keyboard shortcut @ triggers ticket pick-up update request', async function (assert) {
			assert.expect(3);
			const currentUser = this.owner.lookup('service:current-user');
			this.server.put('/api/_/tickets/:id', (schema, request) => {
				assert.equal(request.params.id, String(this.nonFdTicket.id));
				assert.deepEqual(JSON.parse(request.requestBody || '{}'), { responder_id: currentUser.userId });
				return {};
			});
			this.parentTicketDetails = await this.nonFdTicket.parentTicket();
			this.refreshModelSpy = this.sinon.spy();
			await renderAndSyncPickupAllowed(this);
			await keyDown(COMMON_SHORTCUTS.PICKUP, document.querySelector('.ticket-show-page'));
			await settled();
			assert.ok(this.refreshModelSpy.called, 'keyboard shortcut completes successful pick-up and refreshes');
		});

		test('Details passes setReferenceToParent for quick actions and sets reference', async function (assert) {
			assert.expect(2);
			this.parentTicketDetails = await this.nonFdTicket.parentTicket();
			this.refreshModelSpy = this.sinon.spy();
			await renderAndSyncPickupAllowed(this);
			assert.ok(this.setQuickActionsRef.calledOnce, 'reference callback is invoked');
			assert.ok(this.setQuickActionsRef.lastCall.args[1], 'quick actions instance is passed to parent');
		});
	});
});
