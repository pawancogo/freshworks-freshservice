import { A } from '@ember/array';
import { module, test } from 'qunit';
import Service from "@ember/service";
import { hbs } from 'ember-cli-htmlbars';
import { setProperties } from '@ember/object';
import { triggerKeyDown } from 'ember-keyboard';
import { render, waitUntil, settled } from '@ember/test-helpers';
import spyFlashMessage from "freshservice/tests/lib/spy-flash-message";

// setups
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { setupFroalaEditor } from 'freshservice/tests/lib/test-helpers/setup-froala-editor';
import { t } from 'ember-intl/test-support';

// pages
import resolutionSummary from 'freshservice/tests/pages/components/module-tickets/resolution-summary';
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';

// constants
import { ERROR_TRANSLATIONS_FOR_LOOKUP  } from 'freshservice/tests/constants/freddy';

const FREDDY_TEST_ACCOUNT = {
	isFreddyCopilotEnabled: true,
	isTicketResolutionNotesEnabled: true
};

const MOCK_ITEMS = [{
	id: 22,
	display_id: 22,
	subject: 'Abandoned call from +15612993479',
	requester_id: 1,
	responder_id: null,
	human_display_id: 'INC-22',
	status: 2,
	source: 3,
	priority: 2,
	urgency: 1,
	impact: 1,
	type: 'Incident',
	created_at: '2021-08-29T19:51:39+05:30',
	updated_at: '2021-09-19T16:15:01+05:30',
	requester: {
		id: 1,
		name: 'req2 last',
	},
},
{
	id: 376,
	requester_id: 1,
	responder_id: 1,
	status: 5,
	source: 14,
	created_at: '2020-08-17T18:34:53+05:30',
	updated_at: '2020-08-17T18:34:53+05:30',
	subject: 'Sample Message 44',
	display_id: 376,
	human_display_id: 'INC-376',
	priority: 2,
	type: 'Incident',
	ticket_type: 'Incident',
	description: '<p>asdfsadf</p>',
	description_html: '<div>asdfsadf</div>',
	status_name: 'RESOLVED',
	priority_name: 'Medium',
	source_name: 'Alerts',
	requester_name: 'Support',
	responder_name: 'No Agent',
	requester: {
		id: 1,
		value: 'Aaron',
	},
	stats: {
		first_responded_at: null,
		closed_at: null,
		resolved_at: null,
		status_updated_at: '2021-11-25T21:41:17+05:30',
		updated_at: '2021-11-25T21:41:17+05:30',
		pending_since: '2021-11-25T21:54:57+05:30',
	}
}
];
class MockSocketsTicketDetailsFreddyRtsService extends Service {
	// dummy attr used to toggle whether the response should be received from cache or RTS
	fromCache = false;
	subscribeFreddyChannel(callback, messageHandler) {

		if (this.fromCache) {
			callback(); // cache
		} else {
			messageHandler(this.rtsResponse || { msg: `{"generated_text": "Sample Data from RTS", "prompt_io_trace_id": "1234"}` }); // RTS
		}
	}
	unSubscribeFreddyChannel(callback) {
		callback?.();
	}
}

module('Integration | Component | module-tickets/details/resolution-summary', function (hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks, ERROR_TRANSLATIONS_FOR_LOOKUP);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupFroalaEditor(hooks);

	function overideResolutionNoteUpdateEndpoint(showDeleteApiError = false)  {
		this.server.put('/api/_/tickets/:id', (schema, request) => {
			const { id } = request.params;
			const notes = JSON.parse(request.requestBody).resolution_notes
			const ticketIndex = MOCK_ITEMS.findIndex(item => item.id == id);

			// Make a deep copy of the ticket
			const ticket = JSON.parse(JSON.stringify(MOCK_ITEMS[ticketIndex]));
			const user = A(schema.db.agents).find(1);

			if (notes) {
				ticket.resolution_notes = {
					notes_html: notes,
					created_at: ticket.created_at,
					updated_at: ticket.updated_at,
					user
				}
			} else {
				if(showDeleteApiError) {
					return new Response(500, {}, {});
				}
				ticket.resolution_notes = null;
			}

			return { ticket };
		});
	}

	hooks.beforeEach(async function () {
		this.server.loadFixtures('agents');
		this.server.loadFixtures('agents_groups');
		this.store = this.owner.lookup('service:store');

		stubCurrentUser({
			scoped_privileges: { 0: ['manage_tickets', 'edit_ticket_properties', 'resolution_notes_generator'], 1: [], 2: [], 3: [] },
			privileges: ['manage_tickets', 'edit_ticket_properties'],
			preferences: { shortcuts_enabled: true }
		});

		this.store.pushPayload({ 'ticket': { ...MOCK_ITEMS[0] } });
		this.ticketModel = this.store.peekRecord('ticket', '22');
	});

	hooks.afterEach(async function () {
		this.owner?.destroy?.('service:store');
		this.ticketModel = undefined;
	});

	hooks.after(function () {
		this.owner?.destroy?.("service:current-user");
		this.owner?.destroy?.("service:current-account");
	});

	async function renderComponent() {
		await render(hbs`
			<ModuleTickets::Details::ResolutionSummary
				@model={{this.model}}
				@parentModel={{this.model}}
				@moduleName={{this.moduleName}}
				@permissions={{this.permissions}}
				@additionalOps={{this.additionalOps}}
				@currentTab={{this.currentTab}}
				@chatApiContext={{this.chatApiContext}}
				@updateTabCount={{this.updateTabCount}}
			/>`
		);
	}

	async function getComponentProps(config = {}) {
		let moduleName = config.moduleName || 'ticket';
		let model = config.model;

		return {
			model,
			moduleName,
			permissions: {},
			additionalOps: { resetEditorOpen: () => { } },
			currentTab: 'resolution_notes',
			chatApiContext: null,
			page: moduleName,
			updateTabCount: () => { },
			...config
		}
	}

	function freddyAccountRTSSetup() {
		this.server.create('conversation');
		stubCurrentAccount(FREDDY_TEST_ACCOUNT);
		//eslint-disable-next-line
		this.owner.register("service:socket-actions-rts", Service.extend({}));
		//eslint-disable-next-line
		this.owner.register("service:sockets.ticket-details-freddy-rts", MockSocketsTicketDetailsFreddyRtsService);
		this.freddyRTSService = this.owner.lookup('service:sockets.ticket-details-freddy-rts');
		// Mock freddy-feedback so downvote submit shows thank you banner
		this.server.post('/api/_/freddy-feedback', () => ({}));
	}

	test('Should be able to create, edit and delete resolution note in ticket', async function (assert) {
		const successFlash = spyFlashMessage('success');
		setProperties(this, await getComponentProps({ model: this.ticketModel }));
		overideResolutionNoteUpdateEndpoint.call(this);
		await renderComponent();

		assert.notOk(resolutionSummary.resolutionSummaryCardVisible, 'No Resolution cards visible');

		await resolutionSummary.addResolutionNote();
		await resolutionSummary.fillResolutionNote('Note Desc');
		await resolutionSummary.saveResolutionNote();
		assert.ok(successFlash.calledOnce, 'Create success message visible');
		assert.ok(resolutionSummary.resolutionSummaryCardVisible, 'Created Resolution note is visible');

		await resolutionSummary.editResolutionNote();
		await resolutionSummary.fillResolutionNote('Note Desc updated');
		await resolutionSummary.saveResolutionNote();
		assert.ok(successFlash.calledTwice, 'Edit success message visible');

		await resolutionSummary.deleteResolutionNote();
		await resolutionSummary.confirmResolutionDeleteNote();
		assert.notOk(resolutionSummary.resolutionSummaryCardVisible, 'Resolution card deleted successfully')
	});

	test('Should be able to show warning message when we try to generate resolution note from freddy with no conversations', async function (assert) {
		stubCurrentAccount(FREDDY_TEST_ACCOUNT);
		setProperties(this, await getComponentProps({ model: this.ticketModel }));
		overideResolutionNoteUpdateEndpoint.call(this);
		await renderComponent();

		assert.notOk(resolutionSummary.resolutionSummaryCardVisible, 'No Resolution cards visible');

		await resolutionSummary.addResolutionNote();
		assert.ok(resolutionSummary.freddyNotAvailableFlashMsgVisible, 'Freddy not available flash message shown');
	});

	test('Should be able to generate resolution note from freddy', async function (assert) {
		freddyAccountRTSSetup.call(this);

		setProperties(this, await getComponentProps({ model: this.ticketModel }));
		this.freddyRTSService.fromCache = true;
		overideResolutionNoteUpdateEndpoint.call(this);
		await renderComponent();

		assert.notOk(resolutionSummary.resolutionSummaryCardVisible, 'No Resolution cards visible');

		await resolutionSummary.addResolutionNote();
		await resolutionSummary.saveResolutionNote();
		assert.ok(resolutionSummary.resolutionSummaryCardVisible, 'Created Resolution note is visible');
	});

	test('Should be able to re-generate resolution note from freddy', async function (assert) {
		this.server.post('/api/_/tickets/:id/generate-resolution-notes', () => {
			return { success: true };
		});

		freddyAccountRTSSetup.call(this);

		setProperties(this, await getComponentProps({ model: this.ticketModel }));
		this.freddyRTSService.fromCache = false;
		overideResolutionNoteUpdateEndpoint.call(this);
		await renderComponent();
		await resolutionSummary.addResolutionNote();

		await FormFields.selectBasicDropdownByClassName('freddy-regenerate-trigger', 't:fs.tickets.resolution_summary.regenerate_summary:()');
		await resolutionSummary.saveResolutionNote();
		assert.ok(resolutionSummary.resolutionSummaryCardVisible, 'Created Resolution note is visible');
	});

	test('Should be able to show error message when generate resolution note api note fails', async function (assert) {
		this.server.post('/api/_/tickets/:id/generate-resolution-notes', () => {
			return {
				errors: {
					message: "Internal server error"
				}
			};
		}, 500);

		const dangerFlash = spyFlashMessage('danger');
		freddyAccountRTSSetup.call(this);

		setProperties(this, await getComponentProps({ model: this.ticketModel }));
		this.freddyRTSService.fromCache = true;
		overideResolutionNoteUpdateEndpoint.call(this);
		await renderComponent();
		await resolutionSummary.addResolutionNote();
		assert.ok(dangerFlash.calledOnce, 'Failure toaster message shown successfully');
	});

	test('Should be able to show error message when Freddy throws content policy violation', async function (assert) {
		const dangerFlash = spyFlashMessage('danger');
		freddyAccountRTSSetup.call(this);

		setProperties(this, await getComponentProps({ model: this.ticketModel }));
		this.freddyRTSService.rtsResponse = { msg: `{"generated_text": "", "errors": { "code" : "responsible_ai_policy_violation", "message": "policy violation" }}` }
		overideResolutionNoteUpdateEndpoint.call(this);
		await renderComponent();
		await resolutionSummary.addResolutionNote();
		assert.ok(dangerFlash.calledOnce, 'Should show failure toastr message');
		assert.ok(dangerFlash.calledWith(t(`freddy_ai_common.errors.responsible_ai_policy_violation`)), 'Should display content policy violation issue');
		this.freddyRTSService.rtsResponse = null;
	});

	test('Should be able to show error message when save resolution note api note fails', async function (assert) {
		this.server.put('/api/_/tickets/:id', {}, 500);

		const dangerFlash = spyFlashMessage('danger');
		setProperties(this, await getComponentProps({ model: this.ticketModel }));
		await renderComponent();

		await resolutionSummary.addResolutionNote();
		await resolutionSummary.fillResolutionNote('Note Desc');
		await resolutionSummary.saveResolutionNote();
		assert.ok(dangerFlash.calledOnce, 'Failure toaster message shown successfully');

		assert.ok(resolutionSummary.resolutionSummaryEditorVisible, 'Resolution summary editor is visible');
		await resolutionSummary.cancelResolutionNote();
		assert.notOk(resolutionSummary.resolutionSummaryEditorVisible, 'Resolution summary editor closed');
	});

	test('Should be able to show error message when delete resolution note api note fails', async function (assert) {
		const dangerFlash = spyFlashMessage('danger');
		setProperties(this, await getComponentProps({ model: this.ticketModel }));
		overideResolutionNoteUpdateEndpoint.call(this, true);
		await renderComponent();

		await resolutionSummary.addResolutionNote();
		await resolutionSummary.fillResolutionNote('Note Desc');
		await resolutionSummary.saveResolutionNote();
		assert.ok(resolutionSummary.resolutionSummaryCardVisible, 'Created Resolution note is visible');

		await resolutionSummary.deleteResolutionNote();
		await resolutionSummary.confirmResolutionDeleteNote();
		assert.ok(dangerFlash.calledOnce, 'Failure toaster message shown successfully');
	});

	test('Should be able to show error message when fetch conversation api fails', async function (assert) {
		this.server.get('/api/_/tickets/:id/conversations', {}, 500);

		const dangerFlash = spyFlashMessage('danger');
		stubCurrentAccount(FREDDY_TEST_ACCOUNT);
		setProperties(this, await getComponentProps( { model: this.ticketModel }));
		overideResolutionNoteUpdateEndpoint.call(this);
		await renderComponent();

		await resolutionSummary.addResolutionNote();
		assert.ok(dangerFlash.calledOnce, 'Failure toaster message shown successfully');
	});

	test('Should be able to close resolution summary editor via keyboard shortcut', async function (assert) {
		setProperties(this, await getComponentProps({ model: this.ticketModel }));
		overideResolutionNoteUpdateEndpoint.call(this);
		await renderComponent();

		await resolutionSummary.addResolutionNote();
		await triggerKeyDown('Escape');
		assert.notOk(resolutionSummary.resolutionSummaryEditorVisible, 'Resolution summary editor closed');
	});

	test('Should be able to show resolved date when the ticket is closed or resolved', async function (assert) {
		this.store.pushPayload({ 'ticket': { ...MOCK_ITEMS[1] } });

		this.ticketModel = this.store.peekRecord('ticket', '376');
		setProperties(this, await getComponentProps({
			model: this.ticketModel
		}));
		overideResolutionNoteUpdateEndpoint.call(this);
		await renderComponent();

		assert.ok(resolutionSummary.ticketResolvedDateVisible, 'Ticket Resolved Data is visible');
	});

	test('Should show feedback buttons after resolution is generated', async function (assert) {
		freddyAccountRTSSetup.call(this);

		setProperties(this, await getComponentProps({ model: this.ticketModel }));
		this.freddyRTSService.fromCache = true;
		overideResolutionNoteUpdateEndpoint.call(this);
		await renderComponent();

		assert.notOk(resolutionSummary.resolutionFeedbackBtnVisible, 'Feedback buttons not visible before generation');

		await resolutionSummary.addResolutionNote();

		assert.ok(resolutionSummary.resolutionFeedbackBtnVisible, 'Feedback buttons are visible after generating resolution');
	});

	test('Should hide feedback buttons after generated resolution is cleared', async function (assert) {
		freddyAccountRTSSetup.call(this);

		setProperties(this, await getComponentProps({ model: this.ticketModel }));
		this.freddyRTSService.fromCache = true;
		overideResolutionNoteUpdateEndpoint.call(this);
		await renderComponent();

		assert.notOk(resolutionSummary.resolutionFeedbackBtnVisible, 'Feedback buttons not visible before generation');
		await resolutionSummary.addResolutionNote();
		assert.ok(resolutionSummary.resolutionFeedbackBtnVisible, 'Feedback buttons are visible after generating resolution');
		await resolutionSummary.fillResolutionNote('');
		assert.notOk(resolutionSummary.resolutionFeedbackBtnVisible, 'Feedback buttons not visible after clearing');
	});

	test('Should show thank you banner on upvote and remove feedback buttons after 2 seconds', async function (assert) {
		freddyAccountRTSSetup.call(this);

		setProperties(this, await getComponentProps({ model: this.ticketModel }));
		this.freddyRTSService.fromCache = true;
		overideResolutionNoteUpdateEndpoint.call(this);
		await renderComponent();

		await resolutionSummary.addResolutionNote();

		assert.ok(resolutionSummary.resolutionFeedbackBtnVisible, 'Feedback buttons are visible after generating resolution');
		await resolutionSummary.clickUpvote();

		assert.ok(resolutionSummary.isThankYouBannerVisible, 'Thank you banner is shown');

		// Wait for feedback buttons to be hidden after thank you banner timeout
		await waitUntil(() => !resolutionSummary.resolutionFeedbackBtnVisible, { timeout: 1000 });

		assert.notOk(resolutionSummary.resolutionFeedbackBtnVisible, 'Feedback buttons are no longer visible');

	});

	test('Should show popover on downvote, submit reason, show thank-you banner, and remove feedback buttons', async function (assert) {
		freddyAccountRTSSetup.call(this);

		setProperties(this, await getComponentProps({ model: this.ticketModel }));
		this.freddyRTSService.fromCache = true;
		overideResolutionNoteUpdateEndpoint.call(this);

		await render(hbs`<div class="ticket-details-page-wrapper">
			<ModuleTickets::Details::ResolutionSummary
				@model={{this.model}}
				@parentModel={{this.model}}
				@moduleName={{this.moduleName}}
				@permissions={{this.permissions}}
				@additionalOps={{this.additionalOps}}
				@currentTab={{this.currentTab}}
				@chatApiContext={{this.chatApiContext}}
				@updateTabCount={{this.updateTabCount}}
			/>
		</div>`
		);

		await resolutionSummary.addResolutionNote();

		assert.ok(resolutionSummary.resolutionFeedbackBtnVisible, 'Feedback buttons are visible after generating resolution');

		await resolutionSummary.clickDownvote();

		assert.ok(resolutionSummary.isPopoverVisible, 'Popover is visible after clicking downvote');

		// Check first reason and submit
		await resolutionSummary.clickFeedbackOption();
		await resolutionSummary.clickFeedbackSubmit();


		assert.ok(resolutionSummary.isThankYouBannerVisible, 'Thank you banner is shown');

		// Wait for feedback buttons to be hidden after thank you banner timeout
		await waitUntil(() => !resolutionSummary.resolutionFeedbackBtnVisible, { timeout: 1000 });

		assert.notOk(resolutionSummary.resolutionFeedbackBtnVisible, 'Feedback buttons are no longer visible');
	});

	test('Should show popover on downvote and submit a custom reason', async function (assert) {
		freddyAccountRTSSetup.call(this);

		setProperties(this, await getComponentProps({ model: this.ticketModel }));
		this.freddyRTSService.fromCache = true;
		overideResolutionNoteUpdateEndpoint.call(this);

		await render(hbs`<div class="ticket-details-page-wrapper">
			<ModuleTickets::Details::ResolutionSummary
				@model={{this.model}}
				@parentModel={{this.model}}
				@moduleName={{this.moduleName}}
				@permissions={{this.permissions}}
				@additionalOps={{this.additionalOps}}
				@currentTab={{this.currentTab}}
				@chatApiContext={{this.chatApiContext}}
				@updateTabCount={{this.updateTabCount}}
			/>
		</div>`
		);

		await resolutionSummary.addResolutionNote();

		assert.ok(resolutionSummary.resolutionFeedbackBtnVisible, 'Feedback buttons are visible after generating resolution');

		await resolutionSummary.clickDownvote();

		assert.ok(resolutionSummary.isPopoverVisible, 'Popover is visible after clicking downvote');

		await resolutionSummary.clickCustomOption();
		await resolutionSummary.fillReason('some reason');
		await resolutionSummary.clickFeedbackSubmit();

		assert.ok(resolutionSummary.isThankYouBannerVisible, 'Thank you banner is shown');

		// Wait for feedback buttons to be hidden after thank you banner timeout
		await waitUntil(() => !resolutionSummary.resolutionFeedbackBtnVisible, { timeout: 1000 });

		assert.notOk(resolutionSummary.resolutionFeedbackBtnVisible, 'Feedback buttons are no longer visible');
	});

	test('Should remove feedback buttons when clicked outside the popover', async function (assert) {
		freddyAccountRTSSetup.call(this);

		setProperties(this, await getComponentProps({ model: this.ticketModel }));
		this.freddyRTSService.fromCache = true;
		overideResolutionNoteUpdateEndpoint.call(this);

		await render(hbs`<div class="ticket-details-page-wrapper">
			<ModuleTickets::Details::ResolutionSummary
				@model={{this.model}}
				@parentModel={{this.model}}
				@moduleName={{this.moduleName}}
				@permissions={{this.permissions}}
				@additionalOps={{this.additionalOps}}
				@currentTab={{this.currentTab}}
				@chatApiContext={{this.chatApiContext}}
				@updateTabCount={{this.updateTabCount}}
			/>
		</div>`
		);

		await resolutionSummary.addResolutionNote();

		assert.ok(resolutionSummary.resolutionFeedbackBtnVisible, 'Feedback buttons are visible after generating resolution');

		await resolutionSummary.clickDownvote();

		assert.ok(resolutionSummary.isPopoverVisible, 'Popover is visible after clicking downvote');

		await resolutionSummary.clickOutside();

		assert.notOk(resolutionSummary.isThankYouBannerVisible, 'Thank you banner is not visible');
		assert.notOk(resolutionSummary.resolutionFeedbackBtnVisible, 'Feedback buttons are no longer visible');
	});

	test('Should include response_suggested parameter and feedback buttons are displayed', async function (assert) {
		let requestBody = null;
		freddyAccountRTSSetup.call(this);
		// Re-stub after freddyAccountRTSSetup so mee_copilot_impact_roi_reports is enabled (freddyAccountRTSSetup overwrites with FREDDY_TEST_ACCOUNT only)
		stubCurrentAccount({
			...FREDDY_TEST_ACCOUNT,
		});
		setProperties(this, await getComponentProps({ model: this.ticketModel }));
		this.freddyRTSService.fromCache = false;

		// Mock the generate-resolution-notes endpoint to return data with generated_text
		// This ensures insertGeneratedResponseInSummaryEditor is called and featureType is set
		this.server.post('/api/_/tickets/:id/generate-resolution-notes', () => {
			return {
				generated_text: 'Sample generated resolution text',
				prompt_io_trace_id: 'test-trace-id-123'
			};
		});

		// Set RTS response to match the POST endpoint response
		this.freddyRTSService.rtsResponse = {
			msg: `{"generated_text": "Sample generated resolution text", "prompt_io_trace_id": "test-trace-id-123"}`
		};

		// Override the endpoint and capture requestBody
		this.server.put('/api/_/tickets/:id', (schema, request) => {
			requestBody = JSON.parse(request.requestBody);
			const { id } = request.params;
			const notes = requestBody.resolution_notes;
			const ticketIndex = MOCK_ITEMS.findIndex(item => item.id == id);

			// Make a deep copy of the ticket
			const ticket = JSON.parse(JSON.stringify(MOCK_ITEMS[ticketIndex]));
			const user = A(schema.db.agents).find(1);

			if (notes) {
				ticket.resolution_notes = {
					notes_html: notes,
					created_at: ticket.created_at,
					updated_at: ticket.updated_at,
					user
				}
			} else {
				ticket.resolution_notes = null;
			}

			return { ticket };
		});

		await renderComponent();

		// Generate resolution to show feedback buttons
		// This will call generateResolutionNotes which triggers insertGeneratedResponseInSummaryEditor
		// which sets featureType via setFeedbackValues
		await resolutionSummary.addResolutionNote();

		// Wait for RTS response to be processed and featureType to be set
		await waitUntil(() => {
			const freddyFeedbackService = this.owner.lookup('service:freddy/freddy-feedback');
			return freddyFeedbackService.featureType === 'resolution_notes_generator_feedback';
		}, { timeout: 5000 });

		await settled();

		// Verify feedback buttons are visible (this confirms displayFeedbackButtons getter returns true)
		// and that featureType was set by insertGeneratedResponseInSummaryEditor
		assert.true(resolutionSummary.resolutionFeedbackBtnVisible, 'Feedback buttons are visible');
		await settled(); // Wait for service update to propagate

		// 1. hasTempFeature('mee_copilot_impact_roi_reports') is true
		// 2. displayFeedbackButtons returns true (featureType is RESOLUTION_GENERATOR)
		await resolutionSummary.saveResolutionNote();
		await settled();

		// Verify response_suggested parameter is included
		assert.true(requestBody.response_suggested, 'response_suggested parameter is set to true and feedback buttons are displayed');
	});

});
