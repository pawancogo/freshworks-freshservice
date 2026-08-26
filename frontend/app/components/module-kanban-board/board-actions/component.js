import Component from '@glimmer/component';

import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { computed } from '@ember/object';
import { task } from 'ember-concurrency';
import { storageFor } from 'ember-local-storage';

import translatePaths from 'freshservice/utils/translate-path-value';
import { HTTP_STATUS_CODES } from 'freshservice/constants/http-status-codes';
import { MODULE_VIEW_VISIBILITY } from 'freshservice/constants/module-view';
import { BOARD_MODAL_PROPERTIES } from 'freshservice/constants/board/common';
import { NEW_BOARD_FORM_SCHEMA } from 'freshservice/constants/board/form-schemas';
import { workspaceViewOptions, sendWorkspaceDataInView, isWorkspaceMultiSelect, canUpdateView } from 'freshservice/utils/module-view';

export default class ModuleKanbanBoardBoardActionsComponent extends Component {

	@service intl;
	@service store;
	@service currentUser;
	@service flashMessages;
	@service currentAccount;
	@service('agents-groups') agentsGroupsService;
	@service('module-fields') moduleFieldsService;
	@storageFor('module-view/interface') moduleViewStorage;

	config = this.args.config;

	// modal states
	@tracked deleteBoardModal = false;
	@tracked saveAsBoardModal = false;
	@tracked updateBoardModal = false;
	// passed from parent
	@tracked selectedBoard = this.args.selectedBoard || {};
	//To keep track of board details when saveAs new board is overwriting content
	@tracked selectedBoardProperties = {};

	get workspaceId(){
		return +this.args.workspaceId;
	}
	get isMultiWorkspaceMode(){
		return this.currentAccount.isMultiWorkspaceMode;
	}

	/* eslint-disable ember/require-computed-property-dependencies */
	@computed('agentsGroupsService.agentsGroupsUpdated', 'selectedBoard.queryHash')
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

	@computed('selectedBoard.queryHash')
	get isBoardModified() {
		return this.selectedBoard.hasDirtyAttributes;
	}

	get deleteModalDescription(){
		if(this.selectedBoard.visibility == MODULE_VIEW_VISIBILITY.ONLY_ME){
			return this.config.boardAction.boardDeleteModal.descriptionPathForMyVisibility;
		}
		return this.config.boardAction.boardDeleteModal.descriptionPathForGroupVisibility;
	}

	@action
	showSaveBtn() {
		// show "save" tick icon only for same workspace_id
		if(this.isMultiWorkspaceMode && this.isBoardModified) {
			const updatedWorkspaceId = this.selectedBoard.queryHash?.find(obj => obj.condition === 'workspace_id')?.value;
			if(isWorkspaceMultiSelect(this.currentAccount, this.config.moduleViewModel)) {
				return canUpdateView(this.selectedBoard, updatedWorkspaceId, false);
			}
			return !this.selectedBoard.default && this.selectedBoard.workspaceId === +updatedWorkspaceId;
		}
		return !this.selectedBoard.default;
	}

	@(task(function* () {
		let { validations } = yield this.selectedBoard.validate();
		if(validations.isValid) {
			let copiedBoard = yield this.selectedBoard.copy(true);

			sendWorkspaceDataInView(copiedBoard, this.currentAccount, this.workspaceId, null, this.config.moduleViewModel);

			yield copiedBoard.save({ adapterOptions: { createNew: true, saveAsBoardId: this.selectedBoard.id } })
				.then((board) => {
					this.saveAsBoardModal = false;
					this.selectedBoard.rollbackAttributes();
					this.flashMessages.success(this.intl.t('fs.kanban_board.create_board_success'));

					// To include the new board in the list
					this.args.updateBoardsList();

					let hasAccessForBoard = board.groupId === null || (this.currentUser?.groups.includes(+board.groupId));
					this.args.callback('new', board, hasAccessForBoard);

				})
				.catch(this.handleError.bind(this));
		}
	}).drop())
	saveAsBoard;

	@(task(function* (type) {
		let { validations } = yield this.selectedBoard.validate();

		if(validations.isValid) {
			sendWorkspaceDataInView(this.selectedBoard, this.currentAccount, this.workspaceId, null, this.config.moduleViewModel);

			yield this.selectedBoard.save({ adapterOptions : {[type] : true} })
				.then((board) => {
					this.flashMessages.success(this.intl.t('fs.kanban_board.update_board_success'));

					if(type === 'propertiesUpdate') {
						this.updateBoardModal = false;

						let hasAccessForBoard = board.groupId === null || (this.currentUser?.groups.includes(+board.groupId));
						if(!hasAccessForBoard){
							this.args.callback('edit', board, hasAccessForBoard);
						}
					} else {
						this.moduleViewStorage.removeItem(this.config.queryHashKey);
					}

				})
				.catch(this.handleError.bind(this));
		}

	}).drop())
	updateBoard;

	@(task(function* () {
		yield this.selectedBoard.destroyRecord()
		.then(() => {
			this.args.callback('delete');
			this.deleteBoardModal = false;
			this.flashMessages.success(this.intl.t('fs.kanban_board.delete_board_success'));
		})
		.catch(this.handleError.bind(this));
	}).drop())
	deleteBoard;

	@action
	boardModalShown(type) {
		this.selectedBoardProperties = this.selectedBoard.getProperties(...BOARD_MODAL_PROPERTIES);
		if(type === 'saveAs') {
			this.selectedBoard.name = `${this.intl.t('fs.common.copy_of')} ${this.selectedBoard.name}`;
		}
	}

	@action
	boardModalHidden() {
		// do not perform rollbackAttributes, as queryHash will also be removed
		this.selectedBoard.setProperties(this.selectedBoardProperties);
		this.selectedBoardProperties = {};
	}

	@action
	discardBoardChanges() {
		this.selectedBoard.rollbackAttributes();
		this.args.callback('cancel');
	}

	@action
	onBoardChange(boardId) {
		this.selectedBoard = this.store.peekRecord(this.config.moduleViewModel, boardId);
	}

	@action
	openModal(modalValue, e) {
		e.preventDefault();
		this[modalValue] = true;
	}

	handleError(e) {
		if(e.code === HTTP_STATUS_CODES.Forbidden || e.code === HTTP_STATUS_CODES.NotFound) {
			this.flashMessages.danger(this.intl.t('fs.errors.generic_error'));
		} else {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}
}
