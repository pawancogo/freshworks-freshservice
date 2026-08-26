import Component from '@glimmer/component';

import { action } from '@ember/object';
import { task } from 'ember-concurrency';
import { computed } from '@ember/object';
import { capitalize } from '@ember/string';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';

import translatePaths from 'freshservice/utils/translate-path-value';
import { BOARD_MODAL_PROPERTIES, GENERIC_ERROR } from 'freshservice/constants/board/common';
import { NEW_BOARD_FORM_SCHEMA } from 'freshservice/constants/board/form-schemas';
import { HTTP_STATUS_CODES } from 'freshservice/constants/http-status-codes';
import { workspaceViewOptions, sendWorkspaceDataInView } from 'freshservice/utils/module-view';

export default class ModuleKanbanBoardBoardsListComponent extends Component {
	@service intl;
	@service store;
	@service currentUser;
	@service flashMessages;
	@service currentAccount;
	@service('agents-groups') agentsGroupsService;
	@service('module-fields') moduleFieldsService;
	
	config = this.args.config;
	boardRoute = this.args.config.boardRoute;
	defaultBoardProperties;

	@tracked createBoardModal = false; // To create new board
	@tracked boardsList = []; // loaded boards from API
	@tracked selectedBoard = this.args.selectedBoard || {}; // passed from parent
	@tracked newBoard = this.store.createRecord(this.config.moduleViewModel, {}); // board model schema

	@computed('selectedBoard.queryHash')
	get isBoardModified() {
		return this.selectedBoard.hasDirtyAttributes;
	}

	get workspaceId(){
		return +this.args.workspaceId;
	}

	get isMultiWorkspaceMode(){
		return this.currentAccount.isMultiWorkspaceMode;
	}

	get moduleName() {
		return this.currentAccount.customTranslations?.module_names?.[
			capitalize(this.config.modulePlural)
		] + ' ' + this.intl.t('fs.kanban_board.title');
	}
  
	get formSchema() {
		let options = { 
			workspaceId: this.workspaceId, 
			isMultiWorkspaceMode: this.isMultiWorkspaceMode,
			moduleFieldsService: this.moduleFieldsService, 
			intl: this.intl, 
			selectedBoard: this.selectedBoard, 
			currentAccount: this.currentAccount, 
			module: this.config.moduleViewModel 
		};
		let workspaceData = workspaceViewOptions(options);
		return translatePaths(NEW_BOARD_FORM_SCHEMA(this.agentsGroupsService, this.currentUser, this.moduleFieldsService, workspaceData), this.intl);
	}

	constructor() {
		super(...arguments);
		this.fetchBoardsList.perform();
		this.defaultBoardProperties = this.newBoard.getProperties(...BOARD_MODAL_PROPERTIES);
	}

	@(task(function* () {
		yield this.store.query(this.config.moduleViewModel, {})
		.then((boardsList) => {
			this.boardsList = boardsList;
		})
		.catch(this.handleError.bind(this));

	}).drop())
	fetchBoardsList;

	@(task(function* () {
		let { validations } = yield this.newBoard.validate();

		if(validations.isValid && this.newBoard.hasDirtyAttributes) {
			sendWorkspaceDataInView(this.newBoard, this.currentAccount, this.workspaceId, null, this.config.moduleViewModel);

			yield this.newBoard.save({ adapterOptions: { createNew: true } })
			.then((board) => {
				this.selectedBoard.rollbackAttributes();
				this.newBoard = this.store.createRecord(this.config.moduleViewModel, {}); //resetting with a new instance for future new boards

				// update to include the new board
				this.updateBoardsList();

				this.createBoardModal = false;

				let hasAccessForBoard = board.groupId === null || (this.currentUser?.groups.includes(+board.groupId));
				this.args.callback('new', board, hasAccessForBoard);

				this.flashMessages.success(this.intl.t('fs.kanban_board.create_board_success'));
			})
			.catch(this.handleError.bind(this));
		}
	}).drop())
	createBoard;

	@action
	updateBoardsList() {
		this.boardsList = this.store.peekAll(this.config.moduleViewModel);
	}

	@action
	createBoardModalHidden() {
		this.createBoardModal = false;
		this.newBoard.setProperties(this.defaultBoardProperties);
	}

	@action
	onBoardChange(boardId) {
		this.selectedBoard = this.store.peekRecord(this.config.moduleViewModel, boardId);
	}

	@action
	reloadBoard(closeMenu) {//rollback unsaved query filter changes
		if(this.selectedBoard.hasDirtyAttributes) {
			this.selectedBoard.rollbackAttributes();
			closeMenu(true);
		}
	}

	handleError(e) {
		if(e.code === HTTP_STATUS_CODES.Forbidden || e.code === HTTP_STATUS_CODES.NotFound) {
			this.flashMessages.danger(this.intl.t('fs.errors.generic_error'));
		} else {
			this.flashMessages.danger(this.intl.t(GENERIC_ERROR));
		}
	}

	willDestroy() {
		super.willDestroy(...arguments);
		if (this.newBoard.isNew && !this.newBoard.isDestroying) {
			this.newBoard.destroyRecord();
		}
	}
}
