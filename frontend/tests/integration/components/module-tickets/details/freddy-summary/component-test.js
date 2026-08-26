import { module, test } from 'qunit';
import Service from "@ember/service";
import { hbs } from 'ember-cli-htmlbars';
import { triggerKeyDown } from 'ember-keyboard';
import { setProperties } from '@ember/object';
import { render, findAll, click, settled } from '@ember/test-helpers';
import Response from 'ember-cli-mirage/response';

// setups
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import spyFlashMessage from "freshservice/tests/lib/spy-flash-message";
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupFroalaEditor } from 'freshservice/tests/lib/test-helpers/setup-froala-editor';

// pages
import freddySummary from 'freshservice/tests/pages/components/module-tickets/freddy-summary';
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';

const FREDDY_ONBOARDING_TEST_ACCOUNT = {
	isFreddyCopilotEnabled: true,
	isTicketResolutionNotesEnabled: true,
	subscription: {
		account_in_trail: true
	},
	accountData: {
		im_sandbox: false
	},
	temp_features: ['personalized_onboarding']
};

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
	// When true, only trigger API (callback); do not send fake RTS success. Use for testing API failure path.
	fromCache = false;

	subscribeFreddyChannel(callback, messageHandler) {
		// Invoke callback so generate-ticket-summary API is triggered (tests can mock it).
		callback();
		// When fromCache is true, skip RTS success so the test can assert on API response (e.g. 400) only.
		if (this.fromCache) {
			return;
		}
		// Simulate RTS response (sync). API response (when mocked) overwrites when it resolves.
		messageHandler({
			msg: `{"ticket":{"summary":"-The customer is experiencing issues with their VPN connection.","summary_meta":{"outdated":false},"summary_lang":null},"errors":{}}`
		});
	}
	unSubscribeFreddyChannel(callback) {
		callback?.();
	}
}

module('Integration | Component | module-tickets/details/freddy-summary', function (hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupFroalaEditor(hooks);


	function overideFreddySummaryUpdateEndpoint(showDeleteApiError = false)  {
		this.server.put('/api/_/tickets/:id', (schema, request) => {
			const { id } = request.params;
			const summary = JSON.parse(request.requestBody).summary
			const ticketIndex = MOCK_ITEMS.findIndex(item => item.id == id);

			// Make a deep copy of the ticket
			const ticket = JSON.parse(JSON.stringify(MOCK_ITEMS[ticketIndex]));

			if (summary) {
				ticket.summary = summary;
				ticket.summary_meta = {
					created_at: ticket.created_at,
					updated_at: ticket.updated_at,
				};
				ticket.summary_status = { id: ticket.status, name: '' }

			} else {
				if (showDeleteApiError) {
					return new Response(500, {}, {});
				}
				ticket.summary = null;
				ticket.summary_meta = null;
				ticket.summary_status = null;
			}

			return { ticket };
		});
	}

	hooks.beforeEach(async function () {
		// this.server.loadFixtures('agents');
		this.server.loadFixtures('agents_groups');
		this.store = this.owner.lookup('service:store');

		stubCurrentUser({
			scoped_privileges: { 0: ['manage_tickets', 'edit_ticket_properties'], 1: [], 2: [], 3: [] },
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
			<ModuleTickets::Details::FreddySummary
				@currentTab={{this.currentTab}}
				@ticketModel={{this.model}}
				@canEditSummary={{true}}
				@showConversationEditor={{this.showConversationEditor}}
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
			showConversationEditor: () => { },
			currentTab: 'details',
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
	}

	test('Should be able to generate ticket summary from freddy', async function (assert) {
		freddyAccountRTSSetup.call(this);

		setProperties(this, await getComponentProps({ model: this.ticketModel }));
		overideFreddySummaryUpdateEndpoint.call(this);

		await renderComponent();
		assert.notOk(freddySummary.freddySummaryCardVisible, 'No summary visible');

		await freddySummary.generateSummary();
		assert.ok(freddySummary.freddySummaryCardVisible, 'Ticket Summary is visible');
	});

	test('Should be able to generate ticket summary from freddy when onboarding Personalisation is enabled', async function (assert) {
		assert.expect(3)
		const response = { success: true }
		const expectedRequest = {
			recommended_features: {
				ticketing: {
					ai_incident_management: true
				}
			}
		}
		this.server.post('/api/_/getting-started/account/save-progress', (schema, request) => {
			assert.equal(request.requestBody, JSON.stringify(expectedRequest) , "All required request parameters are passed");
			return response
		})

		stubCurrentUser({
			scoped_privileges: { 0: ['manage_tickets', 'edit_ticket_properties'], 1: [], 2: [], 3: [] },
			privileges: ['manage_tickets', 'edit_ticket_properties'],
			preferences: { shortcuts_enabled: true },
			isSignupUser: true
		});
		freddyAccountRTSSetup.call(this);
		stubCurrentAccount(FREDDY_ONBOARDING_TEST_ACCOUNT);

		setProperties(this, await getComponentProps({ model: this.ticketModel }));
		overideFreddySummaryUpdateEndpoint.call(this);

		await renderComponent();
		assert.notOk(freddySummary.freddySummaryCardVisible, 'No summary visible');

		await freddySummary.generateSummary();
		assert.ok(freddySummary.freddySummaryCardVisible, 'Ticket Summary is visible');
	});

	test('Should be able to close freddy summary editor via keyboard shortcut', async function (assert) {
		freddyAccountRTSSetup.call(this);

		setProperties(this, await getComponentProps({ model: this.ticketModel }));
		overideFreddySummaryUpdateEndpoint.call(this);

		await renderComponent();

		await freddySummary.generateSummary();

		await freddySummary.quickAccessMenuClickable();
		let editSummaryOption = findAll('.convo-actions-content .freddy-summary-card-conv-btn')[1];
		await click(editSummaryOption);

		await triggerKeyDown('Escape');
		assert.notOk(freddySummary.freddySummaryEditorVisible, 'Resolution summary editor closed');
	});

	test('Should be able to show error message when delete resolution note api note fails', async function (assert) {
		freddyAccountRTSSetup.call(this);

		const dangerFlash = spyFlashMessage('danger');
		setProperties(this, await getComponentProps({ model: this.ticketModel }));
		overideFreddySummaryUpdateEndpoint.call(this, true);
		await renderComponent();

		await freddySummary.generateSummary();
		assert.ok(freddySummary.freddySummaryCardVisible, 'Freedy Summary card is visible');

		await freddySummary.quickAccessMenuClickable();
		let deleteSummaryOption = findAll('.convo-actions-content .freddy-summary-card-conv-btn')[2];
		await click(deleteSummaryOption);
		await freddySummary.confirmSummaryDelete();
		assert.ok(dangerFlash.calledOnce, 'Failure toaster message shown successfully');
	});

	test('Should be able to generate and autosave the cached summary when ticket summary enhancement flag is enabled', async function (assert) {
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
		stubCurrentAccount(FREDDY_TEST_ACCOUNT);

		setProperties(this, await getComponentProps({ model: this.ticketModel }));
		overideFreddySummaryUpdateEndpoint.call(this);

		await renderComponent();
		assert.notOk(freddySummary.freddySummaryCardVisible, 'No summary visible');

		await freddySummary.generateSummary();
		assert.ok(freddySummary.freddySummaryCardVisible, 'freddy summary card is visible');
		assert.ok(freddySummary.freddyTicketFooterVisible, 'freddy ticket footer is visible');
	});

	test('Should be able to generate and autosave the summary when ticket summary enhancement flag is enabled', async function (assert) {
		freddyAccountRTSSetup.call(this);
		stubCurrentAccount(FREDDY_TEST_ACCOUNT);

		setProperties(this, await getComponentProps({ model: this.ticketModel }));
		overideFreddySummaryUpdateEndpoint.call(this);

		await renderComponent();
		assert.notOk(freddySummary.freddySummaryCardVisible, 'No summary visible');

		await freddySummary.generateSummary();
		assert.ok(freddySummary.freddySummaryCardVisible, 'freddy summary card is visible');
		assert.ok(freddySummary.freddyTicketFooterVisible, 'freddy ticket footer is visible');
		assert.ok(freddySummary.addToNoteButtonVisible, 'Add as Note button is visible');
	});

	test('Should be able to show error message when generate ticket summary api fails', async function (assert) {
		this.server.post('/api/_/tickets/:id/generate-ticket-summary', function () {
			return new Response(400, {}, {
				errors: [{ detail: { message: 'insufficient_context' } }]
			});
		});

		freddyAccountRTSSetup.call(this);
		stubCurrentAccount(FREDDY_TEST_ACCOUNT);
		const dangerFlash = spyFlashMessage('danger');
		setProperties(this, await getComponentProps({ model: this.ticketModel }));
		this.freddyRTSService.fromCache = true;
		await renderComponent();

		await freddySummary.generateSummary();
		assert.ok(dangerFlash.calledOnce, 'Failure toaster message shown successfully');
		assert.notOk(freddySummary.freddySummaryCardVisible, 'No summary visible');
	});

	test('Should be able to edit, delete, regenerate the summary from quick access menu button', async function (assert) {
		freddyAccountRTSSetup.call(this);
		stubCurrentAccount(FREDDY_TEST_ACCOUNT);

		setProperties(this, await getComponentProps({ model: this.ticketModel }));
		overideFreddySummaryUpdateEndpoint.call(this);

		await renderComponent();
		assert.notOk(freddySummary.freddySummaryCardVisible, 'No summary visible');

		await freddySummary.generateSummary();
		assert.ok(freddySummary.freddySummaryCardVisible, 'freddy summary card is visible');
		assert.ok(freddySummary.quickAccessMenuVisible, 'Quick access menu is visible');

		await freddySummary.quickAccessMenuClickable();
		let regenerateSummaryOption = findAll('.convo-actions-content .freddy-summary-card-conv-btn')[0];
		
		await click(regenerateSummaryOption);
		assert.ok(freddySummary.freddySummaryCardVisible, 'freddy summary card is visible');

		await freddySummary.quickAccessMenuClickable();
		let editSummaryOption = findAll('.convo-actions-content .freddy-summary-card-conv-btn')[1];
		await click(editSummaryOption);
		assert.ok(freddySummary.freddySummaryEditorVisible, 'Freddy summary editor is visible');
		await freddySummary.fillSummary('Summary Updated');
		await freddySummary.saveSummary();
		assert.ok(freddySummary.freddySummaryCardVisible, 'freddy summary card is visible');
		assert.ok(freddySummary.freddySummaryCardContent.includes("Summary Updated"), 'Summary card edited successfully');

		await freddySummary.quickAccessMenuClickable();
		let deleteSummaryOption = findAll('.convo-actions-content .freddy-summary-card-conv-btn')[2];
		await click(deleteSummaryOption);
		await freddySummary.confirmSummaryDelete();
		assert.notOk(freddySummary.freddySummaryCardVisible, 'Summary card deleted successfully');

	});

	test('Should be able to access the quick access menu button and click on any of the available options', async function (assert) {
		freddyAccountRTSSetup.call(this);
		stubCurrentAccount(FREDDY_TEST_ACCOUNT);

		setProperties(this, await getComponentProps({ model: this.ticketModel }));
		overideFreddySummaryUpdateEndpoint.call(this);

		await renderComponent();
		await freddySummary.generateSummary();
		assert.ok(freddySummary.freddySummaryCardVisible, 'Freddy summary card is visible');

		await freddySummary.quickAccessMenuClickable();
		const regenerateBtn = findAll('.convo-actions-content .freddy-summary-card-conv-btn')[0];
		assert.ok(regenerateBtn, 'Quick access menu shows regenerate action');
	});

	test('Should be able to regenerate the outdated summary when "Show updated summary" is clicked', async function (assert) {
		this.server.post('/api/_/tickets/:id/generate-ticket-summary', () => {
			return {
				ticket:
				{
					summary: "-The customer is experiencing issues with their VPN connection.",
					summary_meta: { "outdated": true },
					summary_lang: null
				},
				errors: {}
			};
		});

		freddyAccountRTSSetup.call(this);
		stubCurrentAccount(FREDDY_TEST_ACCOUNT);

		setProperties(this, await getComponentProps({ model: this.ticketModel }));
		overideFreddySummaryUpdateEndpoint.call(this);

		await renderComponent();
		assert.notOk(freddySummary.freddySummaryCardVisible, 'No summary visible');

		await freddySummary.generateSummary();
		await settled();
		assert.ok(freddySummary.freddySummaryCardVisible, 'freddy summary card is visible');
		assert.ok(freddySummary.freddySummaryOutdatedVisible, 'freddy outdated summary button is visible');

		await freddySummary.freddySummaryOutdatedClickable();
		assert.ok(freddySummary.freddySummaryCardVisible, 'freddy summary card is visible');
	});

	test('Should hide View More toggle for large summary after generation and visible after refresh', async function (assert) {
		// Summary content that exceeds 60px height
		const bigSummaryContent = `
		<p>This is a very long summary that exceeds the maximum height of 60 pixels. 
		It contains multiple paragraphs and detailed information about the ticket.</p>
		<p>The summary should be fully visible without requiring a "View More" button click 
		when it is freshly generated. This ensures users can see the complete summary 
		immediately after generation.</p>
		<p>Additional paragraph to make the content even longer. This paragraph adds 
		more content to ensure the summary definitely exceeds the 60px max height limit.</p> 
		<p>The View More toggle should be hidden when showFullSummary is true.</p>
		<p>Yet another paragraph with more details. This comprehensive summary provides 
		all the necessary information about the ticket in a detailed format that requires 
		scrolling or expansion under normal circumstances.</p>
	`;

		this.server.post('/api/_/tickets/:id/generate-ticket-summary', () => {
			return {
				ticket: {
					summary: bigSummaryContent,
					summary_meta: { "outdated": false },
					summary_lang: null
				},
				errors: {}
			};
		});

		freddyAccountRTSSetup.call(this);
		stubCurrentAccount(FREDDY_TEST_ACCOUNT);

		setProperties(this, await getComponentProps({ model: this.ticketModel }));
		overideFreddySummaryUpdateEndpoint.call(this);

		await renderComponent();
		assert.notOk(freddySummary.freddySummaryCardVisible, 'No summary visible initially');

		await freddySummary.generateSummary();

		assert.ok(freddySummary.freddySummaryCardVisible, 'Freddy summary card is visible');
		assert.notOk(freddySummary.viewMoreToggleVisible, 'View More toggle should be hidden for newly generated big summary');

		await renderComponent();
		assert.ok(freddySummary.viewMoreToggleVisible, 'View More toggle should be visible after refresh');

	});
});
