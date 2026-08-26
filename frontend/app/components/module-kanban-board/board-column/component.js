import Component from '@glimmer/component';
import InfinityModel from 'ember-infinity/lib/infinity-model';
import RSVP from 'rsvp';

import { task } from 'ember-concurrency';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { bind } from '@ember/runloop';
import { inject as service } from '@ember/service';
import { A } from '@ember/array';

import { HTTP_STATUS_CODES } from 'freshservice/constants/http-status-codes';
import { BOARD_PERPAGE, BOARD_STARTINGPAGE, CUSTOM_SORT_LIMIT, GENERIC_ERROR } from 'freshservice/constants/board/common';
import constructBusinessRuleErrorMessage from 'freshservice/utils/handle-business-rule-errors';

const ExtendedInfinityModel = InfinityModel.extend({
	canLoadMore: true,
	afterInfinityModel() {
		this.set('canLoadMore', true);
	}
});

export default class ModuleKanbanBoardBoardColumnComponent extends Component {
	@service sortManager;
	@service infinity;
	@service emberInfinityCustomStore;
	@service inViewport;
	@service flashMessages;
	@service intl;
	@service store;

	currentPage = 1;
	
	@tracked columnDataItems = A([]);
	@tracked columnCount = '..';
	@tracked hasMoreRecordsToLoad = false;
	@tracked selectedBoard = this.args.boardData;

	get columnLimit() {
		let wipLimitObj = this.args.boardData.wipLimit || [];

		return wipLimitObj.find(item => item.column_id === this.args.column.id);
	}

	get hasColumnLimitExceeded() {
		return parseInt(this.columnCount) > parseInt(this.columnLimit?.limit)
	}

	get publicAPI() {
		return {
			manualDrop: bind(this, this._manualDrop),
			reloadColumn: bind(this, this._reloadColumn),
			removeEntityFromColumn: bind(this, this._removeEntityFromColumn)
		}
	}

	_reloadColumn() {
		if (this.columnEnteredViewPort) {
			this.loadColumnDataTask.perform();
		}
	}

	_manualDrop(entityId) {
		let prevColumnId = document.querySelector(`[entity-id='${entityId}']`).getAttribute('column-id');

		this._reloadColumn(); //reloading the new column to get updated data
		this.sortManager.columnPublicAPIs[prevColumnId].removeEntityFromColumn(entityId, false); //remove entry from old column
	}

	_removeEntityFromColumn(entityId, isChangeFromDragDrop) {
		if (this.columnEnteredViewPort) {
			this.columnCount--;

			let cardEntity = this.emberInfinityCustomStore.getRecord(`kanban-column-${this.args.column.id}`, entityId);
			this.emberInfinityCustomStore.removeRecord(`kanban-column-${this.args.column.id}`, entityId);

			if(isChangeFromDragDrop){
				return cardEntity;
			}else{
				this.columnDataItems.removeObject(cardEntity);
			}
		}
	}

	constructor() {
		super(...arguments);
		this.sortManager.columnPublicAPIs[this.args.column.id] = this.publicAPI;
	}

	didEnterViewport() {
		this.columnEnteredViewPort = true;
		this.loadColumnDataTask.perform();
		
		this.inViewport.stopWatching(this.element);
	}

	updateOldAndNewColumns(entityId, prevColumnId){
		this.columnCount++;

		let cardEntity =  this.sortManager.columnPublicAPIs[prevColumnId].removeEntityFromColumn(entityId, true);
		this.emberInfinityCustomStore.push(`kanban-column-${this.args.column.id}`, cardEntity); //push card to the new column infinity store
	}

	@(task(function*() {
		let count = yield this.args.fetchColumnCountTask.perform(this.args.column);
		this.columnCount = count || 0;
	})) loadColumnCount

	@(task(function*() {
		this.currentPage = 1;
		let ticketsData = yield this.args.fetchColumnDataTask.perform({
			column: this.args.column,
			currentPage: this.currentPage
		});
		this.hasMoreRecordsToLoad = ticketsData.meta?.has_next;

		this.emberInfinityCustomStore.flushRecords(`kanban-column-${this.args.column.id}`);
		this.emberInfinityCustomStore.pushRecords(`kanban-column-${this.args.column.id}`, ticketsData);

		let recordsList = yield this.infinity.model(`kanban-column-${this.args.column.id}`, {
			perPage: BOARD_PERPAGE,
			startingPage: BOARD_STARTINGPAGE,
			store: this.emberInfinityCustomStore
		}, ExtendedInfinityModel.extend());

		this.columnDataItems = recordsList;

		//Make count call only if next_page is true
		if(this.hasMoreRecordsToLoad){
			this.loadColumnCount.perform();
		}else{
			this.columnCount = this.columnDataItems.length || 0;
		}
	}).restartable()) loadColumnDataTask

	@action
	async loadMoreColumnDataTask(columnData) {
		this.currentPage = this.currentPage + 1;
		let ticketsData = await this.args.fetchColumnDataTask.perform({
			column: this.args.column,
			currentPage: this.currentPage
		});

		this.hasMoreRecordsToLoad = ticketsData.meta?.has_next;
		this.emberInfinityCustomStore.pushRecords(`kanban-column-${this.args.column.id}`, ticketsData);
		this.infinity.infinityLoad(columnData);
	}

	@action
	handleCardDropFailureResponse(errorResponse) {
		this.flashMessages.clearMessages();
		if (errorResponse.errors[0].detail.code === 'violated_business_rules') {
			let errorMsg = constructBusinessRuleErrorMessage(errorResponse.errors[0].detail, this.intl);
			this.flashMessages.danger(errorMsg);
		} else if (
			errorResponse.errors[0].detail.code === 'violated_closure_rules'
		) {
			let errorMsg = this.intl.t('fs.bulk_actions.error_heading.violated_closure_rules');
			let errorKeys = Object.keys(errorResponse.errors[0].detail.description);
			if(errorKeys.length === 1) {
				errorMsg = `${errorMsg} - ${this.intl.t(
					`fs.tickets.errors.ticket_closure_code.${errorKeys[0]}`
				)}`;
				this.flashMessages.danger(errorMsg);
			} else {
				errorMsg = this.intl.t('fs.tickets.errors.violated_closure_multiple_rules');
				errorMsg += `<ul>`;
				errorKeys.forEach(errorKey => {
					errorMsg += `<li>${this.intl.t(
						`fs.tickets.errors.ticket_closure_code.${errorKey}`
					)}</li>`;
				})
				errorMsg += `</ul>`;
				this.flashMessages.danger(errorMsg, { htmlSafe: true });
			}
		} else if (
			errorResponse.errors[0].status === HTTP_STATUS_CODES.Forbidden.toString()
		) {
			this.flashMessages.danger(
				this.intl.t('fs.tickets.errors.invalid_privilege')
			);
		} else {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}

	@action
	onCardDrop(entity) {//card drop
		let deferred = RSVP.defer(); //deferred promise sent back to dragdrop addon based on success of the action
		let entityId = entity.id;
		let currentTicket = this.store.peekRecord('ticket', entityId);
		let prevColumnId = currentTicket.status;

		if (this.args.column.id !== prevColumnId) {
				let cardDropPromise = currentTicket.updateProperties({
					id: +entityId,
					assign: 'status',
					value: this.args.column.id,
				})

				cardDropPromise.then(() => {
					currentTicket.status = this.args.column.id;
					this.updateOldAndNewColumns(entityId, prevColumnId);
					this.saveColumnSortOrder.perform();
				}, (errors) => {
					this.handleCardDropFailureResponse(errors);
        });

				deferred.resolve(cardDropPromise);//resolving with o/p of card Save task
		}else{//Same column sort order change
			this.saveColumnSortOrder.perform();
		}

		return deferred.promise;
	}

	@(task(function*() {
		let columnEntityIdArray = this.columnDataItems.content.map(entity => +entity.id);
		columnEntityIdArray.splice(CUSTOM_SORT_LIMIT);
		yield this.selectedBoard
		.updateColumnProperties({
			column_id: this.args.column.id,
			last_loaded_entity: +this.columnDataItems.lastObject.id,
			card_order: columnEntityIdArray
		}).then((res) => {
			if(res.success){
				this.selectedBoard.customSort = true;
			}
		})
		.catch((/*e*/) => {
			this.flashMessages.danger(this.intl.t(GENERIC_ERROR));
		});
	})) saveColumnSortOrder

	@action
	registerListener(element) {
		this.element = element;
		this.columnId = this.args.column.id;

		// Registering Events
		element.addEventListener('dragEnter', this._onDragenter);
		element.addEventListener('dragLeave', this._onDragleave);
		
		this.inViewport.watchElement(element, {
			viewportTolerance: { bottom: 300},
		}, this.didEnterViewport.bind(this));
	}
	
	@action
	unregisterListener(element) {
		// Teardown Events
		element.removeEventListener('dragEnter', this._onDragenter);
		element.removeEventListener('dragLeave', this._onDragleave);

		this.emberInfinityCustomStore.flushRecords(`kanban-column-${this.args.column.id}`);
		this.sortManager.reset();
	}
}
