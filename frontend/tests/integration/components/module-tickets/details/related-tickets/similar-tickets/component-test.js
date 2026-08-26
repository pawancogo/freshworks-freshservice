import { module, test } from 'qunit';
import { render, settled, clearRender } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import Service from '@ember/service';
import { A } from '@ember/array';
import sinon from 'sinon';

import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { setupFroalaEditor } from 'freshservice/tests/lib/test-helpers/setup-froala-editor';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import similarTickets from 'freshservice/tests/pages/components/module-tickets/similar-tickets';
import ticketFormFields from 'freshservice/mirage/fixtures/ticket-form-fields';
import similarIncidents from 'freshservice/mirage/fixtures/related-tickets/similar_incidents';
import relatedTickets from 'freshservice/tests/pages/components/module-tickets/related-tickets';
import { StubReactComponent } from 'freshservice/tests/lib/react-mfe-test-utils';
import openCopilotSidebarCardPage from 'freshservice/tests/pages/components/module-tickets/details/related-tickets/open-copilot-sidebar-card';

const SAMPLE_SUGGESTION_TEXT = 'sample generated text';

class MockModuleFieldsService extends Service {
	ticketFormFields = A([...ticketFormFields]);
	allStatusChoicesFetched = true;
	ticketSourceFieldValuesMap = new Map([[1, 'Email'],[2, 'Portal'], [3, 'Phone'],[4, 'Chat'], [5, 'Feedback Widget']]);;
	ticketFormFieldHash = Object.freeze({
		status: {
			choices: [
				{ id: 2, value: 'Open' },
				{ id: 3, value: 'Pending' },
				{ id: 4, value: 'Resolved' },
				{ id: 5, value: 'Closed' }
			]
		},
		priority: {
			choices: [
				{ id: 1, value: 'Low' },
				{ id: 2, value: 'Medium' },
				{ id: 3, value: 'High' }
			]
		}
	});
	getModuleFieldLabel(fieldName, module) {
		let field = this[`${module}FormFields`].find((ele) => {
			return ele.name === fieldName;
		})
		return field.label;
	}
}

module('Integration | Component | module-tickets/details/related-tickets/similar-tickets', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);
	setupFroalaEditor(hooks);

	const CURRENT_USER = {
		privileges: ['edit_ticket_properties'],
		scoped_privileges: { 0: ['edit_ticket_properties', 'ticket_summary_generator'], 1: [], 2: [], 3: [] },
		language: 'en'
	};

	const STUB_ACCOUNT = {
		features: ['predictive_intelligence', 'user_feedback'],
		isFreddyCopilotEnabled: true,
		isTicketSummaryEnabled: true
	};

	hooks.beforeEach(async function (assert) {
		this.store = this.owner.lookup('service:store');
		this.store.unloadAll('ticket');
		this.server.loadFixtures('tickets');
		this.owner.register('service:module-fields', MockModuleFieldsService);

		this.currentTab = {
			child_tickets_count: this.model?.isParentTicket ? 1 : 0,
			archived_child_tickets_count: 0
		};

		this.mockFunc = sinon.stub();
		stubCurrentAccount(STUB_ACCOUNT);
		stubCurrentUser(CURRENT_USER);

		class MockSocketsTicketDetailsFreddyRtsService extends Service {
			fromCache = false;
			subscribeFreddyChannel(successCallback, messageHandler) {
				if (this.fromCache == 'Subscribed successfully') {
					successCallback();
				} else if (this.fromCache == 'Matching summary received') {
					messageHandler({msg: JSON.stringify({ 'generated_text': SAMPLE_SUGGESTION_TEXT }) });
				} else if (this.fromCache == 'Summary generation Error') {
					messageHandler({msg: JSON.stringify({ 'errors': { failed: true } }) });
				}
			}
			unSubscribeFreddyChannel(callback) {
				assert.ok('Unsubscribe channel was called')
				callback?.();
			}
		}

		this.owner.register( 'service:sockets.ticket-details-freddy-rts', MockSocketsTicketDetailsFreddyRtsService);
		this.freddyRTSService = this.owner.lookup('service:sockets.ticket-details-freddy-rts');
	});

	hooks.after(function() {
		this.owner.unregister('service:module-fields');
		this.owner.destroy('service:module-fields');
		this.owner.unregister('service:sockets.ticket-details-modal-rts');
		this.owner.destroy('service:sockets.ticket-details-modal-rts');
		this.owner.destroy('service:store');
	});

	test('Should show Ticket Summary in Ticket Summary Modal', async function(assert) {
		const ws = this.server.create('workspace', 'asPrimaryWs', 'asNonDeletable', { agents: [] });
		const mockTicket = await this.store.findRecord('ticket', 44);
		mockTicket.workspaceId = ws.id;
		mockTicket.workspace = ws;
		this.model = mockTicket;
		const similarTicketIds = similarIncidents[this.model.id];
		this.similarTicketSuggestions = {
		  resolved: similarTicketIds.similar_ticket_suggestions?.resolved,
		  unresolved: similarTicketIds.similar_ticket_suggestions?.unresolved
		};
		await render(hbs`<ModuleTickets::Details::RelatedTickets::SimilarTickets
		      @ticketModel = {{this.model}}
		      @currentTab={{this.currentTab}}
		      @similarTicketSuggestions={{this.similarTicketSuggestions}}
		      @openLinkedAssociations = {{this.mockFunc}}
		    />`);

		await similarTickets.similarTicketsList.objectAt(0).select();
		assert.ok(similarTickets.isTicketSummaryModalVisible, 'Ticket Summary Modal is visible');
		assert.ok(similarTickets.isTicketSummaryVisible, 'Ticket Summary Card is shown')
	});

	test('Should show resolution note if the ticket has resolution note and ticket should be either resolved/ close in Ticket Summary Modal', async function(assert) {
		const ws = this.server.create('workspace', 'asPrimaryWs', 'asNonDeletable', { agents: [] });
		const mockTicket = await this.store.findRecord('ticket', 46);
		mockTicket.workspaceId = ws.id;
		mockTicket.workspace = ws;
		this.model = mockTicket;
		const similarTicketIds = similarIncidents[this.model.id];
		this.similarTicketSuggestions = {
		  resolved: similarTicketIds.similar_ticket_suggestions?.resolved,
		  unresolved: similarTicketIds.similar_ticket_suggestions?.unresolved
		};
		await render(hbs`<ModuleTickets::Details::RelatedTickets::SimilarTickets
		      @ticketModel = {{this.model}}
		      @currentTab={{this.currentTab}}
		      @similarTicketSuggestions={{this.similarTicketSuggestions}}
		      @openLinkedAssociations = {{this.mockFunc}}
		    />`);

		await similarTickets.similarTicketsList.objectAt(0).select();
		assert.ok(similarTickets.isResolutionNoteVisible, 'Resolution Note Card is shown')
	});

	test('Should unsubscribe freddy channel when RTS gives error response', async function(assert) {
		this.freddyRTSService.fromCache = 'Summary generation Error';
		const mockTicket = await this.store.findRecord('ticket', 33);
		this.model = mockTicket;
		const similarTicketIds = similarIncidents[this.model.id];
		this.similarTicketSuggestions = {
		  resolved: similarTicketIds.similar_ticket_suggestions?.resolved,
		  unresolved: similarTicketIds.similar_ticket_suggestions?.unresolved
		};
		const failureToastrSpy = spyFlashMessage('danger');
		await render(hbs`<ModuleTickets::Details::RelatedTickets::SimilarTickets
		      @ticketModel = {{this.model}}
		      @currentTab={{this.currentTab}}
		      @similarTicketSuggestions={{this.similarTicketSuggestions}}
		      @openLinkedAssociations = {{this.mockFunc}}
		    />`);

		await similarTickets.similarTicketsList.objectAt(0).select();
		await similarTickets.clickGenerateTicketSummaryButton();
		await settled();
		assert.ok(failureToastrSpy.calledWith(this.intl.t('fs.tickets.details.summary_error')), 'Error message is shown  when RTS gives error response');
	});

	test('Should unsubscribe freddy channel when ticket generation api fails', async function(assert) {
		this.freddyRTSService.fromCache = 'Subscribed successfully';
		this.server.post('api/_/tickets/:id/generate-ticket-summary', {}, 500)
		const mockTicket = await this.store.findRecord('ticket', 33);
		this.model = mockTicket;
		const similarTicketIds = similarIncidents[this.model.id];
		this.similarTicketSuggestions = {
		  resolved: similarTicketIds.similar_ticket_suggestions?.resolved,
		  unresolved: similarTicketIds.similar_ticket_suggestions?.unresolved
		};
		const failureToastrSpy = spyFlashMessage('danger');
		await render(hbs`<ModuleTickets::Details::RelatedTickets::SimilarTickets
		      @ticketModel = {{this.model}}
		      @currentTab = {{this.currentTab}}
		      @similarTicketSuggestions={{this.similarTicketSuggestions}}
		      @openLinkedAssociations = {{this.mockFunc}}
		    />`);

		await similarTickets.similarTicketsList.objectAt(0).select();
		await similarTickets.clickGenerateTicketSummaryButton();
		await settled();
		assert.ok(failureToastrSpy.calledWith(this.intl.t('fs.tickets.details.summary_error')), 'Error message is shown  when ticket summary generation api fails');
	});

	test('Should show error toaster message if similar ticket details API fails', async function(assert) {
		this.server.get('/api/_/tickets/:id/similar-ticket-details', { }, 500);
		let failureToastrSpy = spyFlashMessage("danger");
		const mockTicket = await this.store.findRecord('ticket', 44);
		this.model = mockTicket;
		const similarTicketIds = similarIncidents[this.model.id];
		this.similarTicketSuggestions = {
		  resolved: similarTicketIds.similar_ticket_suggestions?.resolved,
		  unresolved: similarTicketIds.similar_ticket_suggestions?.unresolved
		};
		await render(hbs`<ModuleTickets::Details::RelatedTickets::SimilarTickets
		      @ticketModel = {{this.model}}
		      @currentTab={{this.currentTab}}
		      @similarTicketSuggestions={{this.similarTicketSuggestions}}
		      @openLinkedAssociations = {{this.mockFunc}}
		    />`);

		assert.ok(await failureToastrSpy.calledWith(this.intl.t("fs.errors.something_went_wrong")), "Expected failure toastr is shown");
	});

	test('Should disable Add to Child action if the business rule for add to child is not editable', async function(assert) {
		const mockTicket = await this.store.findRecord('ticket', 22);
		this.model = mockTicket;
		const similarTicketIds = similarIncidents[this.model.id];
		this.similarTicketSuggestions = {
		  resolved: similarTicketIds.similar_ticket_suggestions?.resolved,
		  unresolved: similarTicketIds.similar_ticket_suggestions?.unresolved
		};
		this.brAddChildTicket = { editable: false }
		await render(hbs`<ModuleTickets::Details::RelatedTickets::SimilarTickets
		      @ticketModel = {{this.model}}
		      @currentTab={{this.currentTab}}
		      @similarTicketSuggestions={{this.similarTicketSuggestions}}
		      @brAddChildTicket = {{this.brAddChildTicket}}
		      @showAddChildTktBtn = {{true}}
		      @openLinkedAssociations = {{this.mockFunc}}
		    />`);

		await relatedTickets.associateCheckBoxes.objectAt(0).select();
		assert.ok(similarTickets.isAddToChildActionDisabled, 'Add to Child action is disabled');
	});

	test('[test-id: 61804256] Should disable "Add as Parent" button when more than one similar ticket is selected', async function(assert) {
		stubCurrentAccount({ ...STUB_ACCOUNT, temp_features: ['itsm_parent_association'] });
		const mockTicket = await this.store.findRecord('ticket', 22);
		this.model = mockTicket;
		const similarTicketIds = similarIncidents[this.model.id];
		this.similarTicketSuggestions = {
		  resolved: similarTicketIds.similar_ticket_suggestions?.resolved,
		  unresolved: similarTicketIds.similar_ticket_suggestions?.unresolved
		};
		this.associateSimilarTickets = sinon.stub();
		await render(hbs`<ModuleTickets::Details::RelatedTickets::SimilarTickets
		      @ticketModel = {{this.model}}
		      @currentTab={{this.currentTab}}
		      @similarTicketSuggestions={{this.similarTicketSuggestions}}
		      @isParentTicketAssociationEnabled = {{true}}
		      @associateSimilarTickets = {{this.associateSimilarTickets}}
		      @openLinkedAssociations = {{this.mockFunc}}
		      @showAddParentTktBtn = {{true}}
		    />`);

		// Select one ticket - "Add as Parent" should be enabled
		await relatedTickets.associateCheckBoxes.objectAt(1).select();
		assert.notOk(similarTickets.isAddAsParentActionDisabled, 'Add as Parent button is enabled when one ticket is selected');

		// Select second ticket - "Add as Parent" should be disabled
		await relatedTickets.associateCheckBoxes.objectAt(2).select();
		assert.ok(similarTickets.isAddAsParentActionDisabled, 'Add as Parent button is disabled when more than one ticket is selected');

		// Assert tooltip is present with correct content when button is disabled
		await similarTickets.addAsParentTooltipWrapper.hover();
		await settled();
		assert.ok(similarTickets.addAsParentTooltipContent, 'Tooltip is present when Add as Parent is disabled');
		const expectedTooltipText = this.intl.t('fs.tickets.similar_tickets.multiple_parent_tickets_disabled');
		assert.equal(similarTickets.addAsParentTooltipContent, expectedTooltipText, 'Tooltip shows the correct message for multiple parent tickets disabled');
	});

	test('MSP_ENV: Should show Ticket Summary in Ticket Summary Modal for msp mode', async function(assert) {
		await this.store.findAll('workspace');
    const ws = this.server.create('workspace', 'asPrimaryWs', 'asNonDeletable', { agents: [] });
		const mockTicket = await this.store.findRecord('ticket', 44);
		mockTicket.workspaceId = ws.id;
		mockTicket.workspace = ws;
		this.model = mockTicket;
		const similarTicketIds = similarIncidents[this.model.id];
		this.similarTicketSuggestions = {
		  resolved: similarTicketIds.similar_ticket_suggestions?.resolved,
		  unresolved: similarTicketIds.similar_ticket_suggestions?.unresolved
		};
		stubCurrentAccount({
			...STUB_ACCOUNT,
			msp: true
		});
		await render(hbs`<ModuleTickets::Details::RelatedTickets::SimilarTickets
		      @ticketModel = {{this.model}}
		      @currentTab={{this.currentTab}}
		      @similarTicketSuggestions={{this.similarTicketSuggestions}}
		      @openLinkedAssociations = {{this.mockFunc}}
		    />`);

		await similarTickets.similarTicketsList.objectAt(0).select();
		assert.ok(similarTickets.isTicketSummaryModalVisible, 'Ticket Summary Modal is visible');
		assert.ok(similarTickets.isTicketSummaryVisible, 'Ticket Summary Card is shown')
	});

	test('with similar_tickets_tab=resolved in the route query, after similar tickets load the resolved tab is active (not unresolved)', async function (assert) {
		assert.expect(2);
		const routerFactory = this.owner.factoryFor('service:router');
		class SimilarTicketsTabQueryRouterStub extends Service {
			currentRoute = { queryParams: { similar_tickets_tab: 'resolved' } };
			replaceWith = sinon.stub();
			transitionTo = sinon.stub();
		}
		this.owner.unregister('service:router');
		this.owner.register('service:router', SimilarTicketsTabQueryRouterStub);

		try {
			const mockTicket = await this.store.findRecord('ticket', 22);
			this.model = mockTicket;
			const similarTicketIds = similarIncidents[this.model.id];
			this.similarTicketSuggestions = {
				resolved: similarTicketIds.similar_ticket_suggestions?.resolved,
				unresolved: similarTicketIds.similar_ticket_suggestions?.unresolved
			};

			await render(hbs`<ModuleTickets::Details::RelatedTickets::SimilarTickets
					@ticketModel = {{this.model}}
					@currentTab={{this.currentTab}}
					@similarTicketSuggestions={{this.similarTicketSuggestions}}
					@openLinkedAssociations = {{this.mockFunc}}
				/>`);

			assert.dom('[data-test-id="resolved"].multitab-navitem.active').exists('resolved tab is active');
			assert.dom('[data-test-id="unresolved"].multitab-navitem.active').doesNotExist('unresolved tab is not active');
		} finally {
			this.owner.unregister('service:router');
			this.owner.register('service:router', routerFactory.class);
		}
	});

	module('Integration | Component | module-tickets/details/related-tickets/similar-tickets/open-copilot-sidebar-card', function () {
		test('Open Copilot Sidebar card: shown when copilot flag is on and resolved tab has incidents; hidden when flag is off', async function (assert) {
			assert.expect(2);
			const reactStub = new StubReactComponent();
			const currentUser = this.owner.lookup('service:current-user');
			const copilotStub = getSinonContext().stub(currentUser, 'isCopilotSidebarEnabled');

			try {
				stubCurrentAccount(STUB_ACCOUNT);
				copilotStub.returns(true);
				const mockTicket = await this.store.findRecord('ticket', 44);
				this.model = mockTicket;
				this.similarTicketSuggestions = { resolved: [11], unresolved: [] };

				await render(hbs`<ModuleTickets::Details::RelatedTickets::SimilarTickets
						@ticketModel = {{this.model}}
						@currentTab={{this.currentTab}}
						@similarTicketSuggestions={{this.similarTicketSuggestions}}
						@openLinkedAssociations = {{this.mockFunc}}
					/>`);
				assert.ok(openCopilotSidebarCardPage.isVisible, 'OpenCopilotSidebarCard is visible when copilot sidebar is enabled on resolved tab');

				await clearRender();
				copilotStub.returns(false);
				await render(hbs`<ModuleTickets::Details::RelatedTickets::SimilarTickets
						@ticketModel = {{this.model}}
						@currentTab={{this.currentTab}}
						@similarTicketSuggestions={{this.similarTicketSuggestions}}
						@openLinkedAssociations = {{this.mockFunc}}
					/>`);
				assert.notOk(openCopilotSidebarCardPage.isVisible, 'OpenCopilotSidebarCard is hidden when copilot sidebar is disabled');
			} finally {
				reactStub.restore();
				stubCurrentAccount(STUB_ACCOUNT);
			}
		});

		test('Open Copilot Sidebar card is not shown on the unresolved tab when copilot is enabled', async function (assert) {
			assert.expect(1);
			const reactStub = new StubReactComponent();
			try {
				stubCurrentAccount(STUB_ACCOUNT);
				getSinonContext().stub(this.owner.lookup('service:current-user'), 'isCopilotSidebarEnabled').returns(true);
				const mockTicket = await this.store.findRecord('ticket', 22);
				this.model = mockTicket;
				const similarTicketIds = similarIncidents[this.model.id];
				this.similarTicketSuggestions = {
					resolved: similarTicketIds.similar_ticket_suggestions?.resolved,
					unresolved: similarTicketIds.similar_ticket_suggestions?.unresolved
				};

				await render(hbs`<ModuleTickets::Details::RelatedTickets::SimilarTickets
						@ticketModel = {{this.model}}
						@currentTab={{this.currentTab}}
						@similarTicketSuggestions={{this.similarTicketSuggestions}}
						@openLinkedAssociations = {{this.mockFunc}}
					/>`);
				assert.notOk(openCopilotSidebarCardPage.isVisible, 'card is not shown on default unresolved tab');
			} finally {
				reactStub.restore();
				stubCurrentAccount(STUB_ACCOUNT);
			}
		});

		test('Open Copilot Sidebar card is not shown on resolved tab with zero resolved similar tickets when copilot is enabled', async function (assert) {
			assert.expect(1);
			const reactStub = new StubReactComponent();
			const routerFactory = this.owner.factoryFor('service:router');
			class SimilarTicketsTabQueryRouterStub extends Service {
				currentRoute = { queryParams: { similar_tickets_tab: 'resolved' } };
				replaceWith = sinon.stub();
				transitionTo = sinon.stub();
			}
			this.owner.unregister('service:router');
			this.owner.register('service:router', SimilarTicketsTabQueryRouterStub);

			try {
				stubCurrentAccount(STUB_ACCOUNT);
				getSinonContext().stub(this.owner.lookup('service:current-user'), 'isCopilotSidebarEnabled').returns(true);
				const mockTicket = await this.store.findRecord('ticket', 44);
				this.model = mockTicket;
				const similarTicketIds = similarIncidents[this.model.id];
				this.similarTicketSuggestions = {
					resolved: similarTicketIds.similar_ticket_suggestions?.resolved,
					unresolved: similarTicketIds.similar_ticket_suggestions?.unresolved
				};

				await render(hbs`<ModuleTickets::Details::RelatedTickets::SimilarTickets
						@ticketModel = {{this.model}}
						@currentTab={{this.currentTab}}
						@similarTicketSuggestions={{this.similarTicketSuggestions}}
						@openLinkedAssociations = {{this.mockFunc}}
					/>`);
				assert.notOk(openCopilotSidebarCardPage.isVisible, 'card is not shown when resolved similar list is empty');
			} finally {
				reactStub.restore();
				stubCurrentAccount(STUB_ACCOUNT);
				this.owner.unregister('service:router');
				this.owner.register('service:router', routerFactory.class);
			}
		});
	});

	test('isCopilotSidebarEnabled delegates to current-user with ticketModel', async function (assert) {
		const ws = this.server.create('workspace', 'asPrimaryWs', 'asNonDeletable', { agents: [] });
		const mockTicket = await this.store.findRecord('ticket', 44);
		mockTicket.workspaceId = ws.id;
		mockTicket.workspace = ws;
		this.model = mockTicket;
		const similarTicketIds = similarIncidents[this.model.id];
		this.similarTicketSuggestions = {
			resolved: similarTicketIds.similar_ticket_suggestions?.resolved,
			unresolved: similarTicketIds.similar_ticket_suggestions?.unresolved
		};
		const currentUser = this.owner.lookup('service:current-user');
		const stub = getSinonContext().stub(currentUser, 'isCopilotSidebarEnabled').returns(false);
		await render(hbs`<ModuleTickets::Details::RelatedTickets::SimilarTickets
				@ticketModel = {{this.model}}
				@currentTab={{this.currentTab}}
				@similarTicketSuggestions={{this.similarTicketSuggestions}}
				@openLinkedAssociations = {{this.mockFunc}}
			/>`);
		assert.ok(stub.calledWith(this.model), 'current-user receives the similar-tickets ticket model');
	});
});
