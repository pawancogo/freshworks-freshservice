import { module, test } from 'qunit';
import { currentURL, waitFor, click, fillIn } from '@ember/test-helpers';
import { setupApplicationTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { setupTranslations } from "freshservice/tests/lib/intl";

import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';

import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import boardView from 'freshservice/tests/pages/components/module-kanban-board/board';

module('Acceptance | Component | module-kanban-board | board-view', function(hooks) {
	setupApplicationTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(function() {
		this.server.loadFixtures('tickets');
		this.server.loadFixtures('boards');

		stubCurrentAccount({
			isSingleWsMode: true,
			isMultiWorkspaceMode: false,
		});
	});

	test('Should create a new board and redirect to it', async function(assert) {
		const successFlash = spyFlashMessage('success');

		stubCurrentUser({ privileges: ['manage_tickets', 'edit_ticket_properties'] });

		let boardId = this.server.db.boards[1].id;
		await boardView.visitBoard({ id: boardId });

		assert.equal(currentURL(), boardView.boardShowPage(2));

		assert.equal(boardView.visibilityType, this.intl.t('fs.kanban_board.board_props.public_visibility'));
		assert.equal(boardView.boardName, 'Unassigned Ticket Filter');

		await click(document.querySelector('.menu-trigger'));

		await boardView.newBoardBtn();
		await waitFor('.new-board-modal');
		assert.ok(boardView.newBoardModalExists);

		assert.ok(boardView.boardNameInputExists);

		await fillIn('.board-name input', 'New board');
		assert.ok(boardView.newBoardSubmitExists);
		await click('.new-board-submit');

		assert.ok(successFlash.calledOnce);

		// goes to created board show page
		assert.equal(currentURL(), boardView.boardShowPage(1), 'go to board show page after creating board');
	});

	test('Create wip limit for a column', async function(assert){
		stubCurrentUser({ privileges: ['manage_tickets', 'edit_ticket_properties'] });

		let boardId = this.server.db.boards[1].id;
		await boardView.visitBoard({ id: boardId });

		assert.equal(currentURL(), boardView.boardShowPage(2));

		let set_column_limit = this.intl.t('fs.kanban_board.col_limit.title')

		// Act
		await FormFields.selectBasicDropdownByClassName('kanban-board--column[column-id="3"] .kanban-column-options', set_column_limit);
		await waitFor('.kanban-board-column-limit-modal');

		assert.ok(boardView.columnLimitModalExists);

		await fillIn('.kanban-board-column-limit--input', 2);
		await boardView.modalSubmit();

		//Assert
		assert.equal(boardView.pendingColumnLimit.split(" / ")[1], "2");
	});

	test('Should be able to apply filters and save as a board', async function(assert){
		//Arrange
		const successFlash = spyFlashMessage('success');

		stubCurrentUser({ privileges: ['manage_tickets', 'edit_ticket_properties'] });

		let boardId = this.server.db.boards[1].id;
		await boardView.visitBoard({ id: boardId });

		assert.equal(currentURL(), boardView.boardShowPage(2));

		assert.equal(boardView.visibilityType, this.intl.t('fs.kanban_board.board_props.public_visibility'));
		assert.equal(boardView.boardName, 'Unassigned Ticket Filter');

		await boardView.queryForm.overdueCheckbox();
		await boardView.queryForm.applyFilter();

		assert.ok(boardView.saveAsBtnExists);

		await boardView.saveAsBoard();

		await waitFor('.save-as-board-modal');
		assert.ok(boardView.saveAsBoardModalExists);
		await boardView.modalCancel();

		await boardView.saveAsBoard();

		await waitFor('.save-as-board-modal');
		assert.ok(boardView.saveAsBoardModalExists);

		//Assert
		assert.equal(boardView.boardName, `${this.intl.t('fs.common.copy_of')} Unassigned Ticket Filter`);
		assert.ok(boardView.saveAsBoardSubmitExists);
		await click('.save-as-board-submit');

		assert.ok(successFlash.calledOnce);

		// goes to created board show page
		assert.equal(currentURL(), boardView.boardShowPage(1), 'go to board show page after creating board');
	});

	test('Should be able to delete a board', async function(assert){
		const successFlash = spyFlashMessage('success');

		stubCurrentUser({ privileges: ['manage_tickets', 'edit_ticket_properties'] });

		let boardId = this.server.db.boards[2].id;
		await boardView.visitBoard({ id: boardId });

		assert.equal(currentURL(), boardView.boardShowPage(3));

		await FormFields.selectBasicDropdown('board-options', this.intl.t('fs.common.delete'));
		await waitFor('.delete-board-modal');

		assert.ok(boardView.deleteBoardModalExists);

		assert.equal(boardView.boardDeleteWarning, this.intl.t("fs.kanban_board.delete_board_desc_for_me"));

		await boardView.modalSubmit();

		assert.ok(successFlash.calledOnce);
		//Assert
		assert.equal(currentURL(), boardView.boardShowPage("my_board"), 'Redirected to default board after delete');
	});

	test('Should be able to delete a board with "All agents" visibility', async function(assert){
		const successFlash = spyFlashMessage('success');

		stubCurrentUser({ privileges: ['manage_tickets'] });

		let boardId = this.server.db.boards[1].id;
		await boardView.visitBoard({ id: boardId });

		assert.equal(currentURL(), boardView.boardShowPage(2));

		await FormFields.selectBasicDropdown('board-options', this.intl.t('fs.common.delete'));
		await waitFor('.delete-board-modal');

		assert.ok(boardView.deleteBoardModalExists);

		assert.equal(boardView.boardDeleteWarning, this.intl.t("fs.kanban_board.delete_board_desc_for_group"));

		await boardView.modalSubmit();

		assert.ok(successFlash.calledOnce);
		assert.equal(currentURL(), boardView.boardShowPage("my_board"), 'Redirected to default board after delete');
	});

	test('Should navigate to a board via the list component', async function(assert) {
		stubCurrentUser({ privileges: ['manage_tickets', 'edit_ticket_properties'] });

		let boardId = this.server.db.boards[1].id;
		await boardView.visitBoard({ id: boardId });

		assert.equal(currentURL(), boardView.boardShowPage(2));

		await click(document.querySelector('.menu-trigger'));
		await boardView.boardListItems.objectAt(1).click();

		assert.equal(currentURL(), boardView.boardShowPage("my_board"), 'go to my board show page via list component');
	});

	test('Should add class is_board_header_stuck when a banner scrolls', async function(assert) {
		assert.expect(1);

		stubCurrentUser({ privileges: ['manage_tickets', 'edit_ticket_properties'] });
		let boardId = this.server.db.boards[1].id;
		await boardView.visitBoard({ id: boardId });
		const wrapElement = document.createElement('div');
		wrapElement.id = 'wrap';
		document.body.appendChild(wrapElement);
		const headerElement = document.createElement('div');
		headerElement.className = 'header';
		wrapElement.appendChild(headerElement);
		Object.defineProperty(headerElement, 'offsetTop', { value: 100, configurable: true });
		Object.defineProperty(window, 'pageYOffset', { value: 100, configurable: true });
		window.dispatchEvent(new Event('scroll'));
		const hasStuckClassAfterScroll = wrapElement.classList.contains('is_board_header_stuck');
		assert.ok(hasStuckClassAfterScroll, 'Should add is_board_header_stuck class when topPx <= 1');
		wrapElement.remove();
	});
});
