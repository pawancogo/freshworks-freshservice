import Component from '@glimmer/component';

import { inject as service } from '@ember/service';
import { action, computed } from '@ember/object';
import { isEmpty } from '@ember/utils';
import { tracked } from '@glimmer/tracking';

export default class ModuleKanbanBoardAutoRefreshComponent extends Component {
	@service intl;
	@service router;
	@service('sockets.board-auto-refresh-rts') boardAutoRefresh;

	@tracked selectedBoard = null;

	@computed('boardAutoRefresh.{createdEntities.length,updatedEntities.length}')
	get showAutoRefreshNotification() {
		return !isEmpty(this.boardAutoRefresh.createdEntities)
			|| !isEmpty(this.boardAutoRefresh.updatedEntities);
	}

	@computed('boardAutoRefresh.{createdEntities.length,updatedEntities.length}')
	get notifications() {
		let notifications = [
			{ count: this.boardAutoRefresh.createdEntities.length, label: this.createdEntityLabel },
			{ count: this.boardAutoRefresh.updatedEntities.length, label: this.updatedEntityLabel },
		];
		return notifications;
	}

	get createdEntityLabel() {
		let key = this.cardinality(this.boardAutoRefresh.createdEntities.length);
		return this.intl.t(`fs.tickets.auto_refresh.created.${key}`);
	}

	get updatedEntityLabel() {
		let key = this.cardinality(this.boardAutoRefresh.updatedEntities.length);
		return this.intl.t(`fs.tickets.auto_refresh.updated.${key}`);
	}

	cardinality(count) {
		return count > 1 ? 'plural' : 'singular';
	}

	initRTS() {
		/* eslint-disable no-console */
		console.log(`initializing RTS for board, id:${this.selectedBoard} - name: ${this.args.selectedBoard.name}`);

		this.boardAutoRefresh.updateFilters(this.args.selectedBoard);
		this.boardAutoRefresh.initializeRTSConnection();
		this.router.on('routeWillChange', this.boardAutoRefresh.resetEntityArrays);
	}

	destroyRTS() {
		/* eslint-disable no-console */
		console.log(`destroying RTS for board, id:${this.selectedBoard}`);

		this.boardAutoRefresh.closeRTSConnection();
		this.router.off('routeWillChange', this.boardAutoRefresh.resetEntityArrays);
	}

	constructor() {
		super(...arguments);
		this.selectedBoard = this.args.selectedBoard.id;
		this.initRTS();
	}

	@action
	onBoardChange() {
		if(this.selectedBoard !== this.args.selectedBoard.id) {
			this.selectedBoard = this.args.selectedBoard.id;
			this.boardAutoRefresh.updateFilters(this.args.selectedBoard);
		}
	}

	@action
	refreshBoardEntities() {
		this.args.onAutoRefreshReload();
		this.boardAutoRefresh.resetEntityArrays();
	}

	willDestroy() {
		super.willDestroy(...arguments);
		this.destroyRTS();
	}
}
