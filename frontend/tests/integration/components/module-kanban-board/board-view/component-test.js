import { module, test, skip } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';
import { render, click, settled, waitFor, fillIn, findAll } from '@ember/test-helpers';
import { selectChoose } from 'ember-power-select/test-support/helpers';
import { drag }  from 'ember-drag-drop-sort/test-support/drag';
import { set } from '@ember/object';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { setupMirage } from "ember-cli-mirage/test-support";

import boardView from 'freshservice/tests/pages/components/module-kanban-board/board';
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import multiWorkspaceFormFields from 'freshservice/mirage/fixtures/multi-workspace-ticket-form-fields';
import { A } from "@ember/array";

module("integration | component | module-kanban-board | board-view", function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(async function () {
		let curUser = {
			scoped_privileges: { 0: ['edit_ticket_properties', 'manage_agents', 'reply_ticket', 'forward_ticket'], 1: [], 2: [], 3: [] },
			privileges: ['edit_ticket_properties', 'manage_agents', 'reply_ticket', 'forward_ticket']
		};

		stubCurrentUser(curUser);
		stubCurrentAccount();

		set(this, 'store', this.owner.lookup('service:store'));
		this.server.loadFixtures('boards');
		this.server.loadFixtures('requesters');
		this.server.loadFixtures('tickets');
		await this.store.findAll('workspace');
	});

	async function renderComponent() {
		await render(hbs`
			<div id="header-page-title-container"></div>
			<ModuleKanbanBoard::BoardView
				@model={{this.model}}/>`);
	}

	test('Should render a board with its main properties', async function(assert){
		//Arrange
		let board = await this.store.findRecord('board', 2);
		this.set('model', board);

		// Act
		await renderComponent();

		//Assert
		assert.equal(boardView.visibilityType, this.intl.t('fs.kanban_board.board_props.public_visibility'));
		assert.equal(boardView.boardName, board.name);
	});

	test('Should be able to edit basic board properties', async function(assert){
		//Arrange
		let board = await this.store.findRecord('board', 2);
		this.set('model', board);

		// Act
		await renderComponent();

		//Assert
		assert.equal(boardView.visibilityType, this.intl.t('fs.kanban_board.board_props.public_visibility'));
		assert.equal(boardView.boardName, board.name);

		await FormFields.selectBasicDropdown('board-options', this.intl.t('fs.common.edit'));
		await waitFor('.edit-board-modal');

		assert.ok(boardView.editBoardModalExists);

		await fillIn('.board-name input', 'My Board 2.1');
		await boardView.clickMyselfVisibilityRadio();
		await click('.board-modal-submit');

		assert.equal(boardView.boardName, 'My Board 2.1');
		assert.equal(boardView.visibilityType, this.intl.t('fs.kanban_board.board_props.only_me_visibility'));
	});

	test('Renders boards list sidebar with all the boards', async function(assert) {
		const selectedBoard = await this.store.findRecord('board', 2);
		this.set('model', selectedBoard);

		// Act
		await renderComponent();
		await click(document.querySelector('.menu-trigger'));

		assert.dom('[data-test-id="board-item"]').exists({ count: 4 });
	});

	test('New board click renders new-board modal', async function(assert) {
		const selectedBoard = await this.store.findRecord('board', 2);
		this.set('model', selectedBoard);

		// Act
		await renderComponent();

		await click(document.querySelector('.menu-trigger'));
		await boardView.newBoardBtn();
		await waitFor('.new-board-modal');

		assert.ok(boardView.newBoardModalExists);

		await boardView.modalCancel();
		assert.notOk(boardView.newBoardModalExists);
	});

	test('Update wip limit for a column', async function(assert){
		const selectedBoard = await this.store.findRecord('board', 2);
		this.set('model', selectedBoard);

		//Create wip limit
		// Act
		await renderComponent();
		await FormFields.selectBasicDropdownByClassName('kanban-board--column[column-id="3"] .kanban-column-options', this.intl.t('fs.kanban_board.col_limit.title'));
		await waitFor('.kanban-board-column-limit-modal');

		assert.ok(boardView.columnLimitModalExists);

		await fillIn('.kanban-board-column-limit--input', 200);
		assert.ok(boardView.columnLimitErrorExists);
		await fillIn('.kanban-board-column-limit--input', -1);
		assert.ok(boardView.columnLimitErrorExists);
		await fillIn('.kanban-board-column-limit--input', 2);

		await boardView.modalSubmit();
		await settled();

		//Assert
		assert.equal(boardView.pendingColumnLimit.split(" / ")[1], "2");

		//Update wip limit
		//Act
		await FormFields.selectBasicDropdownByClassName('kanban-board--column[column-id="3"] .kanban-column-options', this.intl.t('fs.kanban_board.col_limit.title'));
		await waitFor('.kanban-board-column-limit-modal');

		assert.ok(boardView.columnLimitModalExists);

		await fillIn('.kanban-board-column-limit--input', 3);

		await boardView.modalSubmit();
		await settled();

		//Assert
		assert.equal(boardView.pendingColumnLimit.split(" / ")[1], "3");
	});

	test('Remove wip limit for a column', async function(assert){
		const selectedBoard = await this.store.findRecord('board', 2);
		this.set('model', selectedBoard);

		// Act
		await renderComponent();
		await FormFields.selectBasicDropdownByClassName('kanban-board--column[column-id="3"] .kanban-column-options', this.intl.t('fs.kanban_board.col_limit.title'));
		await waitFor('.kanban-board-column-limit-modal');

		assert.ok(boardView.columnLimitModalExists);

		await fillIn('.kanban-board-column-limit--input', '');
		await boardView.modalSubmit();

		//Assert
		assert.notOk(boardView.pendingColumnLimit.split(" / ")[1]);
	});

	test('Update column position of a column(pending)', async function(assert){
		const selectedBoard = await this.store.findRecord('board', 2);
		this.set('model', selectedBoard);

		// Act
		await renderComponent();

		await FormFields.selectBasicDropdownByClassName('kanban-board--column[column-id="3"] .kanban-column-options', this.intl.t('fs.kanban_board.col_position.list_title'));
		await boardView.columnPosDropDownOpen();

		await selectChoose('.kanban-board--column-props-pos-input', '1');
		await boardView.columnPosSubmit();
		assert.ok(true);

		await FormFields.selectBasicDropdownByClassName('kanban-board--column[column-id="3"] .kanban-column-options', this.intl.t('fs.kanban_board.col_position.list_title'));

		//Assert
		assert.equal(boardView.columnPosDropDownChoiceSelectedText, '1');
		await boardView.columnPosCancel();
	});

	skip('Moving card from one column to another', async function(assert) {
		const selectedBoard = await this.store.findRecord('board', 2);
		this.set('model', selectedBoard);

		// Act
		await renderComponent();

		//Open column
		await waitFor('.kanban-board--column[column-id="2"] [entity-id="11"]');

		let openColumnCountBeforeDrag = +boardView.openColumnCount.split(" / ")[0];
		let pendingColumnCountBeforeDrag  = +boardView.pendingColumnCount.split(" / ")[0];

		await drag(
			'mouse',
			'.kanban-board--column[column-id="2"] [entity-id="11"]',
			() => ({ dy: -250, dx: 80 }),
			{
				beforedragend: () => {

				//   assert.ok(boardView.cardIsBeingDragged)// 'card cloned and being dragged'
				//   assert.ok(boardView.pendingColumnIsBeingHovered)// 'hover class being applied properly'
				}
			}
		);
		assert.equal(+boardView.openColumnCount.split(" / ")[0], openColumnCountBeforeDrag-1);
		assert.equal(+boardView.pendingColumnCount.split(" / ")[0], pendingColumnCountBeforeDrag+1);
	});

	test('Change status of a ticket through card dropdown', async function(assert) {
		const selectedBoard = await this.store.findRecord('board', 2);
		this.set('model', selectedBoard);

		// Act
		await renderComponent();

		//Open column
		await waitFor('.kanban-board--column[column-id="2"] [entity-id="11"]');

		assert.ok(boardView.ticketCardStatusDDExists);

		let openColumnCountBeforeDrag = +boardView.openColumnCount.split(" / ")[0];

		await FormFields.selectBasicDropdownByClassName('kanban-board--column[column-id="2"] [entity-id="11"] .ticket-card--footer .status-list-wrapper .ember-basic-dropdown', 'Pending');

		assert.equal(+boardView.openColumnCount.split(" / ")[0], openColumnCountBeforeDrag-1);
		assert.equal(boardView.ticketCardStatus, 'Pending', 'Card has new stauts in the new column');
	});

	test('Change priority of a ticket through card dropdown', async function(assert) {
		const selectedBoard = await this.store.findRecord('board', 2);
		this.set('model', selectedBoard);

		// Act
		await renderComponent();

		//Open column
		await waitFor('.kanban-board--column[column-id="2"] [entity-id="11"]');

		assert.ok(boardView.ticketCardPriorityDDExists);
		assert.equal(boardView.ticketCardPriority, "Medium");

		await FormFields.selectBasicDropdownByClassName('kanban-board--column[column-id="2"] [entity-id="11"] .ticket-card--footer .priority-list-wrapper .ember-basic-dropdown', 'Urgent');

		assert.equal(boardView.ticketCardPriority, "Urgent");
	});

	test('Should be able to apply filters and discard them', async function(assert){
		//Arrange
		let board = await this.store.findRecord('board', 2);
		this.set('model', board);

		// Act
		await renderComponent();

		//Assert
		assert.notOk(boardView.discardBtnExists);

		await boardView.queryForm.overdueCheckbox();
		await boardView.queryForm.applyFilter();

		assert.ok(boardView.discardBtnExists);

		await boardView.discardBoardChanges();
		assert.notOk(boardView.discardBtnExists);
	});

	test('Should be able to apply filters and edit the board', async function(assert){
		//Arrange
		stubCurrentAccount({
			temp_features: ['msp_ws_multi_select']
		});
		let board = await this.store.findRecord('board', 2);
		this.set('model', board);

		// Act
		await renderComponent();

		//Assert
		assert.notOk(boardView.saveBtnExists);

		await boardView.queryForm.overdueCheckbox();
		await boardView.queryForm.applyFilter();

		assert.ok(boardView.saveBtnExists);

		await boardView.saveBoard();
		assert.notOk(boardView.saveBtnExists);
	});

	skip('Should be able to scroll and load more tickets in a column', async function(assert){
		this.server.createList('ticket', 100, { status: 2, source: 2, priority: 2 });

		//Arrange
		let board = await this.store.findRecord('board', 2);
		this.set('model', board);

		// Act
		await renderComponent();

		//Assert
		let renderedEntityList = findAll('.kanban-board--column[column-id="2"] .kanban-board--column-card');
		assert.equal(renderedEntityList.length, 30);

		renderedEntityList[renderedEntityList.length - 1].scrollIntoView();
		await waitFor('.kanban-board--column-load-more');
		await settled();

		renderedEntityList = findAll('.kanban-board--column[column-id="2"] .kanban-board--column-card');
		assert.equal(renderedEntityList.length, 60, 'new items loaded');
	});

	test('Changing sort order back to date created at', async function(assert){
		//Arrange
		let board = await this.store.findRecord('board', 4);
		this.set('model', board);

		// Act
		await renderComponent();

		//Assert
		assert.equal(boardView.boardSortOrderVal, this.intl.t('fs.kanban_board.sort_options.custom_sort'));

		await FormFields.selectBasicDropdown('board-sort-order', this.intl.t('fs.kanban_board.sort_options.date_created'));

		assert.equal(boardView.boardSortOrderVal, this.intl.t('fs.kanban_board.sort_options.date_created'));
	});

	test('Should be able toggle and close the filter sidebar', async function(assert){
		//Arrange
		let board = await this.store.findRecord('board', 2);
		this.set('model', board);

		// Act
		await renderComponent();

		//Assert
		assert.ok(boardView.boardFilterCompExists);

		await boardView.boardFilterToggle();
		await settled();

		assert.notOk(boardView.boardFilterCompExists);

		await boardView.boardFilterToggle();
		await settled();

		assert.ok(boardView.boardFilterCompExists);
	});

	test('ESM workspace assertion', async function(assert) {
		const statusResponse = {
			"statuses": [
				{
					"id": 2,
					"value": "Open",
					"stop_sla_timer": false
				},
				{
					"id": 5,
					"value": "Closed",
					"stop_sla_timer": true
				},
				{
					"id": 6,
					"value": "HR Status 1",
					"stop_sla_timer": true
				}
			],
			"meta": {
				"ws_choice_mapping": {
					"8": [2,5,6]
				}
			}
		};

		set(this, 'moduleFields', this.owner.lookup('service:module-fields'));
		this.moduleFields.allStatusChoices = statusResponse;

		this.server.get('/api/_/tickets/fetch_all_ws_status', () => {
			return statusResponse;
		});
		
		this.server.get('/api/_/ws/:id/ticket_form_fields', () => {
			let wsTicketField = A(multiWorkspaceFormFields).findBy('field_type', 'default_workspace');
			let hrWorkspace = A(wsTicketField.choices).findBy('id', 3);
			if(hrWorkspace) hrWorkspace['id'] = 8;

			return {
				meta: {
					visible_type_field: 'true'
				},
				ticket_fields: multiWorkspaceFormFields
			}
		});

		const TEST_ESM_ACCOUNT = {
			isMultiWorkspaceMode: true
		};

		this.wsList = await this.store.findAll('workspace');
		let hrWorkspace = this.wsList.findBy('id', '8');
		set(hrWorkspace, 'workspaceLogo', null);
		set(hrWorkspace, 'workspace_logo', null);

		let tickets = await this.store.findAll('ticket');
		tickets.forEach(ticket => {
			ticket.set('workspaceId', 8);
			ticket.set('workspace', hrWorkspace);
		});

		stubCurrentAccount(TEST_ESM_ACCOUNT);
		stubCurrentUser({ userData: { privileged_workspaces: { manage_tickets: [8, 11, 9, 12, 23] } } });
		
		let board = await this.store.findRecord('board', 2);
		board.queryHash.push({
			'condition': 'workspace_id',
			'operator': 'is',
			'value': '2',
			'type': 'default'
		});

		let columnMappings =  [
			{
				id: 2,
				name: "Open"
			},
			{
				id: 5,
				name: "Closed"
			},
			{
				id: 6,
				name: "HR Status 1"
			}
		];
		set(board, 'column_order', [2, 5, 6]);
		set(board, 'columnMappings', columnMappings);
		set(board, 'meta', {})
		
		set(board, 'meta.column_mappings', columnMappings);
		this.set('model', board);

		await renderComponent();

		assert.dom('.kanban-board--column:nth-child(1) .kanban-board--column-name').containsText('Open', 'Column displayed based on column order and workspace association');
		assert.dom('.kanban-board--column:nth-child(2) .kanban-board--column-name').containsText('Closed', 'Column displayed based on column order and workspace association')
		assert.dom('.kanban-board--column:nth-child(3) .kanban-board--column-name').containsText('HR Status 1', 'Column displayed based on column order and workspace association');
		assert.dom('.kanban-board--column:nth-child(1) .kanban-board-column-body .kanban-board--column-card:nth-child(1) .logo-name').containsText('HR', 'The card header has the workspace name prefix');
	});

	test('Should render email notification failure error icon', async function (assert) {
		const selectedBoard = await this.store.findRecord('board', 2);
		this.set('model', selectedBoard);

		// Act
		await renderComponent();

		//Open column
		await waitFor('.kanban-board--column[column-id="2"] [entity-id="9"]');
		
		assert.ok(boardView.ticketCardExists);
		assert.ok(boardView.ticketCardEmailFailedIconExists);
	});

	test('Should not render client details in board view card', async function(assert){
		//Arrange
		let board = await this.store.findRecord('board', 2);
		this.set('model', board);

		// Act
		await renderComponent();
		await waitFor('.kanban-board--column[column-id="2"] [entity-id="11"]');

		//Assert
		assert.equal(boardView.visibilityType, this.intl.t('fs.kanban_board.board_props.public_visibility'));
		assert.equal(boardView.boardName, board.name);
		assert.notOk(boardView.workspaceHeaderExists, 'Client name is not displayed in the card header');
	});

	test('MSP_ENV: Should render a board with client details in card', async function(assert){
		//Arrange
		let board = await this.store.findRecord('board', 2);
		this.set('model', board);
		this.boardTicket = await this.store.findRecord('ticket', 13);

		this.boardTicket.workspaceId = 8;
		this.boardTicket.workspace = await this.store.peekRecord('workspace', 8);

		// Act
		await renderComponent();
		await waitFor('.kanban-board--column[column-id="2"] [entity-id="13"]');

		//Assert
		assert.equal(boardView.visibilityType, this.intl.t('fs.kanban_board.board_props.public_visibility'));
		assert.equal(boardView.boardName, board.name);
		assert.ok(boardView.workspaceHeaderExists, 'Client name is displayed in the card header');
		assert.equal(boardView.workspaceHeader, 't:fs.common.workspace:(): HR Admin', 'Expected client name is displayed in the card header');
	});
});
