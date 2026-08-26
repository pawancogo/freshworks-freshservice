import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';
import { render, settled, waitFor } from '@ember/test-helpers';
import { set } from '@ember/object';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { setupMirage } from "ember-cli-mirage/test-support";

import boardView from 'freshservice/tests/pages/components/module-kanban-board/board';
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';

module("integration | component | module-kanban-board | ticket-summary-modal", function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(async function () {
		let curUser = {
			scoped_privileges: { 0: ['edit_ticket_properties','reply_ticket', 'forward_ticket'], 1: [], 2: [], 3: [] },
			privileges: ['edit_ticket_properties', 'reply_ticket', 'forward_ticket']
		};

		set(this, 'store', this.owner.lookup('service:store'));
		this.server.loadFixtures('boards');
		this.server.loadFixtures('requesters');
		this.server.loadFixtures('tickets');
		await this.store.findAll('workspace');
		stubCurrentUser(curUser);
		stubCurrentAccount();
	});

	async function renderComponent() {
		await render(hbs`
			<div id="header-page-title-container"></div>
			<ModuleKanbanBoard::BoardView
				@model={{this.model}}/>`);
	}

	test('Click of ticket card opens summary modal', async function(assert) {
		this.server.loadFixtures('conversations');
		this.server.loadFixtures('attachments');
		const selectedBoard = await this.store.findRecord('board', 2);
		this.set('model', selectedBoard);

		// Act
		await renderComponent();

		//Open column
		await waitFor('.kanban-board--column[column-id="2"] [entity-id="11"]');
		await boardView.ticketCard();
		await settled();
		await waitFor('.ticket-summary-modal');

		assert.ok(boardView.ticketSummaryModalExists);
		assert.notOk(boardView.ticketSummaryModalWorkspaceDetailsExists);
	});

	test('Status update via summary modal works fine', async function(assert) {
		const selectedBoard = await this.store.findRecord('board', 2);
		this.set('model', selectedBoard);

		// Act
		await renderComponent();

		//Open column
		await waitFor('.kanban-board--column[column-id="2"] [entity-id="11"]');

		let openColumnCountBeforeDrag = +boardView.openColumnCount.split(" / ")[0];

		await boardView.srCard();
		await waitFor('.ticket-summary-modal');

		assert.ok(boardView.ticketSummaryModalExists);
		await FormFields.selectBasicDropdownByClassName('ticket-summary-modal .ticket-summary-modal-top-actions .status-list-wrapper .ember-basic-dropdown', 'Pending');
		await settled();

		assert.equal(+boardView.openColumnCount.split(" / ")[0], openColumnCountBeforeDrag-1);
		assert.equal(boardView.srCardStatus, 'Pending', 'Card has new stauts in the new column');
	});

	test('Conversations load more works properly in ticket summary modal', async function(assert) {
		this.server.loadFixtures('conversations');
		const selectedBoard = await this.store.findRecord('board', 2);
		this.set('model', selectedBoard);

		// Act
		await renderComponent();

		//Open column
		await waitFor('.kanban-board--column[column-id="2"] [entity-id="13"]');
		await boardView.convPhoneTicketCard();
		await waitFor('.ticket-summary-modal');

		assert.ok(boardView.loadMorConvBtnExists);
		assert.ok(boardView.noOfConversations, 3);

		await boardView.loadMoreConv();
		assert.ok(boardView.noOfConversations > 3 );
	});

	test('View quoted text works fine in ticket summary modal', async function(assert) {
		this.server.loadFixtures('conversations');
		const selectedBoard = await this.store.findRecord('board', 2);
		this.set('model', selectedBoard);

		// Act
		await renderComponent();

		//Open column
		await waitFor('.kanban-board--column[column-id="2"] [entity-id="13"]');
		await boardView.convPhoneTicketCard();
		await waitFor('.ticket-summary-modal');

		assert.ok(boardView.loadMorConvBtnExists);

		await boardView.loadMoreConv();

		assert.ok(boardView.quotedTextIsHidden);

		await boardView.viewQuotedText();
		assert.notOk(boardView.quotedTextIsHidden);
	});

	test('SR requested items are loaded', async function(assert) {
		this.server.loadFixtures('requestedItems');

		const reqItems = this.server.db.requestedItems.where({'service_request_id': 12});
		const noOfSRReqItems = reqItems.length;

		const selectedBoard = await this.store.findRecord('board', 2);
		this.set('model', selectedBoard);

		// Act
		await renderComponent();

		//Open column
		await waitFor('.kanban-board--column[column-id="2"] [entity-id="12"]');
		await boardView.srCard();
		await waitFor('.ticket-summary-modal');
		await waitFor('.ticket-summary-modal--requested-item');

		assert.dom('.ticket-summary-modal--requested-item').exists({ count: noOfSRReqItems });
	});

	test('ticket Summary modal redirection buttons check', async function(assert) {
		this.server.loadFixtures('conversations');
		const selectedBoard = await this.store.findRecord('board', 2);
		this.set('model', selectedBoard);

		// Act
		await renderComponent();

		//Open column
		await waitFor('.kanban-board--column[column-id="2"] [entity-id="13"]');
		await boardView.ticketCard();
		await waitFor('.ticket-summary-modal');

		assert.ok(boardView.ticketSummaryModalExists);

		//only triggering the clicks here to cover lines. need to revamp when view_feedback slider/ticket details are done in ember
		await boardView.viewFeedback();
		await boardView.ticketReplyBtn();
		await boardView.tickerForwardBtn();
		await boardView.tickerAddNoteBtn();
	});

	test('Email Delivery failed alert comes in case of SR', async function(assert) {
		const selectedBoard = await this.store.findRecord('board', 2);
		this.set('model', selectedBoard);

		// Act
		await renderComponent();

		//Open column
		await waitFor('.kanban-board--column[column-id="2"] [entity-id="12"]');
		await boardView.srCard();
		await waitFor('.ticket-summary-modal');

		assert.ok(boardView.summaryModalEmailFailedAlertExists);

	});

	test('MSP_ENV: Click of ticket card opens summary modal', async function(assert) {
		this.server.loadFixtures('conversations');
		this.server.loadFixtures('attachments');
		const selectedBoard = await this.store.findRecord('board', 2);
		this.set('model', selectedBoard);
		this.boardTicket = await this.store.findRecord('ticket', 13);

		this.boardTicket.workspaceId = 8;
		this.boardTicket.workspace = await this.store.peekRecord('workspace', 8);
		this.boardTicket.requester = await this.store.findRecord('requester', 1, { adapterOptions: { clientId: 8 } });

		// Act
		await renderComponent();

		//Open column
		await waitFor('.kanban-board--column[column-id="2"] [entity-id="11"]');
		await boardView.ticketCard();
		await settled();
		await waitFor('.ticket-summary-modal');
		assert.ok(boardView.ticketSummaryModalExists);
		assert.ok(boardView.ticketSummaryModalWorkspaceDetailsExists);
		assert.equal(boardView.ticketSummaryModalWorkspaceDetails, 'HR Admin', 'Workspace name is displayed in the ticket summary modal');
		assert.equal(boardView.ticketSummaryModalContactName, this.boardTicket.requester.name, 'Contact name is displayed in the ticket summary modal');
	});
});
