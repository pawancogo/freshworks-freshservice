import Route from '@ember/routing/route';

import { storageFor } from 'ember-local-storage';

import { MODULE_CONFIG } from 'freshservice/constants/board/module-config';

export default class TicketsBoardIndexRoute extends Route {
	@storageFor('module-view/interface') moduleViewStorage;

	beforeModel() {
		let localStorageBoard = this.moduleViewStorage.get(MODULE_CONFIG.selectedViewIdKey);
		let lastSavedBoardId = localStorageBoard ? JSON.parse(localStorageBoard)[MODULE_CONFIG.viewIdKey] : MODULE_CONFIG.defaultBoard;

		this.transitionTo(MODULE_CONFIG.boardRoute, lastSavedBoardId);
	}
}
