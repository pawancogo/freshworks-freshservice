import Component from '@glimmer/component';

import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';

import { VISIBILITY_INTL_MAPPING, GENERIC_ERROR } from 'freshservice/constants/board/common';

export default class ModuleKanbanBoardBoardPropertiesComponent extends Component {
	@service intl;
	@service flashMessages;
	@service currentUser;

	get boardVisibilityType() {
		return this.intl.t(VISIBILITY_INTL_MAPPING[this.args.selectedBoard.visibility || 1]); // used 1 as fallback option to refer first key
	}

	get sortOrderValue() {
		const key = this.args.selectedBoard.customSort ? 'custom_sort' : 'date_created';
		return this.intl.t(`fs.kanban_board.sort_options.${key}`);
	}

	//show sort by dropdown only to revert from custom sort to date created at - phase 1
	get sortOrderEditable() {
		const isCurrentUser = this.currentUser.userId == this.args.selectedBoard.userId;
		const isCustomSort = this.args.selectedBoard.customSort ;
		const canChangeSortOrder = this.currentUser.hasAbility('manage_agents');
		const isDefaultBoard = this.args.selectedBoard.default;
		
		//A user can have only one default board(my_board) and he should be able to edit the sort order
		// or have manage_agents priv or be the author of the board
		return isCustomSort && (isDefaultBoard || canChangeSortOrder || isCurrentUser);
	}

	@(task(function*() {
		this.args.selectedBoard.customSort = false;
		let hasDirtyQueryHash = 'queryHash' in this.args.selectedBoard.changedAttributes();
		if(hasDirtyQueryHash){
			var currentDirtyQueryHasH = this.args.selectedBoard.queryHash; //backing up the unsaved board while exclusively saving sort order
		}
		yield this.args.selectedBoard.save({ adapterOptions : {removeCustomSort : true} })
		.then(() => {
			if(hasDirtyQueryHash){
				this.args.selectedBoard.queryHash = currentDirtyQueryHasH;
			}
			this.flashMessages.success(this.intl.t('fs.kanban_board.update_board_success'));
			this.args.reloadBoard();
		})
		.catch((/*e*/) => {
			this.flashMessages.danger(this.intl.t(GENERIC_ERROR));
		});
	})) boardSortOrderUpdate //Updates board sort order
}
