import Route from '@ember/routing/route';

import { inject as service } from '@ember/service';
import { storageFor } from 'ember-local-storage';
import { run } from '@ember/runloop';
import { openUrl, jsonStringify } from 'freshservice/utils/common';

import { MODULE_CONFIG } from 'freshservice/constants/board/module-config';
import { HTTP_STATUS_CODES } from 'freshservice/constants/http-status-codes';

export default class TicketsBoardShowRoute extends Route {
	@service store;
	@service flashMessages;
	@service currentAccount;
	@service currentUser;

	@storageFor('module-view/interface') moduleViewStorage;

	beforeModel(transition){
		if(!this.currentUser.hasAbility('manage_tickets')){
			this.flashMessages.danger(this.intl.t('fs.errors.generic_error'));
			transition.abort();
			run.later(() => openUrl('dashboard'), 1000);
			return;
		}
	}

	model({ board_id: boardId }) {
		return this.store.findRecord('board', boardId, {reload: true}).catch((e)=> {
			this.flashMessages.danger(this.intl.t('fs.errors.generic_error'));
			this.transitionTo(MODULE_CONFIG.boardRoute, MODULE_CONFIG.defaultBoard);
				// handle 404 & no permission errors
				if(+e?.errors[0]?.status === HTTP_STATUS_CODES.NotFound || +e?.errors[0]?.status === HTTP_STATUS_CODES.Forbidden) {
					const unKnownRecord = this.store.peekRecord('board', boardId);
					if(unKnownRecord) this.store.unloadRecord(unKnownRecord);
				}
		});
	}

  afterModel(board) {
		let previouslySelectedBoardId = '';
		let localStorageBoard = this.moduleViewStorage.get(MODULE_CONFIG.selectedViewIdKey);

		if(localStorageBoard){
			previouslySelectedBoardId = JSON.parse(localStorageBoard)[MODULE_CONFIG.viewIdKey]
		}
		if(previouslySelectedBoardId !== board.id) {
			this.moduleViewStorage.removeItem(MODULE_CONFIG.queryHashKey);
			this.moduleViewStorage.set(`${MODULE_CONFIG.selectedViewIdKey}`, jsonStringify({ [MODULE_CONFIG.viewIdKey]: board.id }));
		}
  }
}
