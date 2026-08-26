import Component from '@glimmer/component';

import { tracked } from '@glimmer/tracking';
import { task } from 'ember-concurrency';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { A } from '@ember/array';
import { storageFor } from 'ember-local-storage';

import { jsonStringify } from 'freshservice/utils/common';
import { isEmpty } from '@ember/utils';
import FieldUtils from 'freshservice/utils/field-utils';
import { ARRAY_UTILS, deepCloneNestedObject } from 'freshservice/utils/common';
import { getCustomDateFields, getProcessedWorkspaceId, modifyOutgoingPayload, isWorkspaceMultiSelect } from 'freshservice/utils/module-view';

import { MODULE_CONFIG } from 'freshservice/constants/board/module-config';
import { GENERIC_ERROR } from 'freshservice/constants/board/common';
import { GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';

/*
Todos if time permits
1. Can we combine the list modal save and the boardeditsave task here ?
2. Update all the modals with the new ally modal component from dynamites branch.
3. Better error handling with respective error msgs - need to discuss with BE and get list of errors
*/
export default class ModuleKanbanBoardBoardViewComponent extends Component {
	module = MODULE_CONFIG.module;
	moduleConfig = MODULE_CONFIG;

	moduleFieldsTaskInstance = null;

	@service moment;
	@service router;
	@service flashMessages;
	@service intl;
	@service store;
	@service sortManager;
	@service infinity;
	@service currentAccount;
	@service currentUser;
	@service('module-fields') moduleFieldsService;
	@service('boards') boardsService;
	@service('agents-groups') agentsGroupsService;
	@service('sockets.board-auto-refresh-rts') boardAutoRefresh;

	@storageFor('module-view/interface') moduleViewStorage;

	@tracked isColumnLimitModalVisible = false;
	@tracked isTicketSummaryModalVisible = false;
	@tracked selectedTicket;
	@tracked selectedColumn;
	@tracked showSidebarFilter = this.boardsService.boardQueryFormPref ?? true;
	@tracked selectedBoard = this.args.model;
	@tracked selectedWorkspaceID; // used to filter workspace specific columns

	get workspaceId(){
		return this.selectedWorkspaceID;
	}

	get isMultiWorkspaceMode(){
		return this.currentAccount.isMultiWorkspaceMode;
	}

	get columnOrder() {
		let groupMappingIds = this.selectedBoard.columnMappings.map(col => col.id) || [];
		let boardSavedColOrder = this.selectedBoard.columnOrder || [];

		return ARRAY_UTILS.union(boardSavedColOrder, groupMappingIds);
	}

	get boardColumns() { //Gives the array of column objects with id & name fed to the drag drop addon
		let groupMappings = this.selectedBoard.columnMappings || [];
		let allColumnsIds = groupMappings.map(col => col.id);
		//Intersection to make sure board data doesn't have any deleted column ids
		//Union is to add any newly created column ids that wasn't present in the board's data
		let boardColOrderIds = ARRAY_UTILS.union(ARRAY_UTILS.intersection(this.selectedBoard.columnOrder, allColumnsIds), allColumnsIds);

		let orderedMappings = boardColOrderIds.map(id => groupMappings.find(colMapping => colMapping.id === id));
		return A(orderedMappings);
	}

	get isBoardViewOnly() {
		return !this.selectedBoard.editable;
	}

	get isAgentsGroupsFetchPending() {
		return this.agentsGroupsService.isRunning;
	}

	get isModuleFieldFirstTaskRunning() {
		return this.moduleFieldsTaskInstance?.isRunning;
	}

	boardWorkspaceID(filterQuery){
		const workspaceId = (filterQuery || this.selectedBoard.queryHash)?.find(obj => obj['condition'] === 'workspace_id')?.value;
		return getProcessedWorkspaceId(workspaceId, this.currentAccount, MODULE_CONFIG.module);
	}

	constructor() {
		super(...arguments);
		// Prefill moduleFields service

		if (this.isMultiWorkspaceMode) {
			// fetch workspace specific fields based on filter data
			this.selectedWorkspaceID = this.boardWorkspaceID() || GLOBAL_WORKSPACE_DISPLAY_ID;
			this.moduleFieldsTaskInstance = this.moduleFieldsService.fetchModuleFields.perform(MODULE_CONFIG.module, null, this.selectedWorkspaceID);

			// to filter agents and groups in formCallback
			if(+this.selectedWorkspaceID === GLOBAL_WORKSPACE_DISPLAY_ID) // all workspaces is selected
				this.agentsGroupsService.selectedWorkspaceId = this.currentUser.userData.privileged_workspaces['manage_tickets'];
			else
				this.agentsGroupsService.selectedWorkspaceId = +this.selectedWorkspaceID;
		}
		else{
			this.moduleFieldsTaskInstance = this.moduleFieldsService.fetchModuleFields.perform(MODULE_CONFIG.module);
		}

		let queryHashFromStorage = this.moduleViewStorage.get(MODULE_CONFIG.queryHashKey);
		if(!isEmpty(queryHashFromStorage)){
			let queryHash = [];
			try {
				queryHash = JSON.parse(queryHashFromStorage);
			} catch(e) {
				queryHash =[]
			}
			this.selectedBoard.queryHash = queryHash
		}

		this.sortManager.columnPublicAPIs = {};
		window.addEventListener('scroll', this.handleBoardHeaderScroll);
	}

	@(task(function*(column) {
		let tempQuery = {
			only: 'count'
		}
		let response = yield this.store
			.query(this.module, {...this.constructQueryParams(column), ...tempQuery })
			.catch((/*e*/) => {
				this.flashMessages.danger(this.intl.t(GENERIC_ERROR));
			});
		return response.meta.count;
	})) fetchColumnCountTask

	@(task(function*({ column, currentPage}) {
		let tempQuery = {
			page: currentPage
		}
		let response = yield this.store
			.query(this.module, {...this.constructQueryParams(column), ...tempQuery })
			.catch((/*e*/) => {
				this.flashMessages.danger(this.intl.t(GENERIC_ERROR));
			});
		return response;
	})) fetchColumnDataTask

	@action
	columnLimitUpdate(newLimit, column) {
		this.isColumnLimitModalVisible = false;
		let wipLimit = this.selectedBoard.wipLimit || [];

		if (newLimit) {
			let mappingAlreadyPresent = false;

			wipLimit.forEach((item) => {
				if (item.column_id === column.id) {
					item.limit = parseInt(newLimit)
					mappingAlreadyPresent = true
				}
			});

			if (!mappingAlreadyPresent) {
				wipLimit.createFragment({
					'column_id': column.id,
					'limit': parseInt(newLimit)
				})
			}
		} else {//Case when they empty the field
			wipLimit = wipLimit.filter(item => item.column_id !== column.id);
		}
		this.selectedBoard.wipLimit = wipLimit;
		this.boardEditSaveTask.perform(this.selectedBoard);
	}

	@(task(function*(boardData) {
		let hasDirtyQueryHash = 'queryHash' in boardData.changedAttributes();
		if(hasDirtyQueryHash){
			var currentDirtyQueryHasH = boardData.queryHash; //backing up the unsaved board while exclusively saving limit or col position
		}
		yield boardData.save({ adapterOptions : {colLimitOrPosUpdate : true} })
		.then((board) => {
			if(hasDirtyQueryHash){
				board.queryHash = currentDirtyQueryHasH;
			}
			this.flashMessages.success(this.intl.t('fs.kanban_board.update_board_success'));
		})
		.catch((/*e*/) => {
			this.flashMessages.danger(this.intl.t(GENERIC_ERROR));
		});
	})) boardEditSaveTask //Updates column order & column wip limit

	@action
	boardColumnPositionUpdate(newOrder) { //from manual position change
		this.selectedBoard['columnOrder'] = newOrder;
		this.boardEditSaveTask.perform(this.selectedBoard);
	}

	@action
	async boardlistCallback(type, board, hasBoardAccess) {//Called for new, saveAs, discard & delete
		this.moduleViewStorage.removeItem(MODULE_CONFIG.queryHashKey);

		if (type === 'cancel'){
			//the below code is a workaround to fix the formserv issue
			//formserve issue => while checking checkboxes in the filter form, it gets bound to the queryHash object(selectedBoard.queryHash)
			//and modifies the ember store's data.
			//due to this, though there is a dirty attribute in the queryHash, there is no actual difference in the old and new object
			//and rollbackattribute doesnt roll back to the initial state of the queryHash. (this happens only for checkbox)
			//Once this is fixed(Vishwas) we can remove this below line and avoid additional api call.
			this.selectedBoard = await this.store.findRecord('board', this.selectedBoard.id, {reload: true});
			this.reloadBoard();
			this.boardAutoRefresh.updateFilters(this.selectedBoard);
		}
		else {
			if (type === 'new'){
				if(this.selectedBoard.id == 'my_board' && !hasBoardAccess){
					this.selectedBoard = await this.store.findRecord('board', MODULE_CONFIG.defaultBoard, {reload: true});
					this.unloadBoardRecord(board.id);
				}else{
					this.selectedBoard = board;
				}
			}
			else if (type === 'delete'){
				this.selectedBoard = await this.store.findRecord('board', MODULE_CONFIG.defaultBoard, {reload: true});//Need findrecord to load the columnType mapping details
			} else if (type === 'edit' && !hasBoardAccess){
				this.selectedBoard = await this.store.findRecord('board', MODULE_CONFIG.defaultBoard, {reload: true});
				this.unloadBoardRecord(board.id);
			}
			this.moduleViewStorage.set(`${MODULE_CONFIG.selectedViewIdKey}`, jsonStringify({ board: this.selectedBoard.id }));
			this.updateBoard(this.selectedBoard);
		}
	}

	@action
	async statusUpdateCallback(response){
		let currentTicket = this.store.peekRecord(
			"ticket",
			response.ticket.id
		);
		this.sortManager.columnPublicAPIs[currentTicket.status].manualDrop(currentTicket.id);
	}

	@action
	reloadBoard() {
		let columnId;
		for (columnId in this.sortManager.columnPublicAPIs) {
			this.sortManager.columnPublicAPIs[columnId].reloadColumn();
		}
	}

	@action
	updateBoard(board) {
		this.router.transitionTo(MODULE_CONFIG.boardRoute, board.id);
		this.boardAutoRefresh.updateFilters(this.selectedBoard);
	}

	@action
	viewQueryFormCallback(queryHash){
		if (this.isMultiWorkspaceMode) {
			let workspaceId = this.boardWorkspaceID(queryHash);
			if(this.selectedWorkspaceID !== workspaceId){
				this.selectedWorkspaceID = workspaceId;
				this.workspaceChanged = true; // used to re-render workspace specific status columns
			}
		}
		this.moduleViewStorage.set(MODULE_CONFIG.queryHashKey, jsonStringify(queryHash));
		this.reloadBoard();
		this.boardAutoRefresh.updateFilters(this.selectedBoard);
	}

	@action // did-update hook callback - will be called when a board is changed from list
	async onBoardChange() {
		if(this.selectedBoard?.id != this.args.model.id){
			this.selectedBoard = this.args.model;
			if (this.isMultiWorkspaceMode) {
				this.selectedWorkspaceID = this.boardWorkspaceID();
			}
		}
	}

	@action
	showColumnLimitModal(column) {
		this.isColumnLimitModalVisible = true;
		this.selectedColumn = column;
	}

	@action
	openTicketSummaryModal(ticketData) {
		this.isTicketSummaryModalVisible = true;
		this.selectedTicket = ticketData;

		return false;
	}

	@action
	toggleSidebar() {
		this.showSidebarFilter = !this.showSidebarFilter;
		this.boardsService.boardQueryFormPref = this.showSidebarFilter;
	}

	@action
	isCardQuickActionClick(event){
		const target = event.target;

		//case 1: any quick action from the ticket card
		const isDDQuickActionClicked = !!target.closest('.kanban-assign-to-dropdown')
			|| !!target.closest('.kanban-status-dropdown-div')
			|| !!target.closest('.kanban-priority-dropdown-div')

		// case 2: group-agent nested dropdown clicked ?
		const isGroupAgentClicked = !!target.closest('.nested-agent-group-content')
			|| !!target.closest('.heading-section')
			|| !!target.closest('.agent-group-content-body');

		if (isDDQuickActionClicked || isGroupAgentClicked) {
			return true
		}
		return false;
	}

	constructQueryParams(column) {
		let tempQueryHash = [{ 'condition': 'status', 'operator': 'is_in', 'type': 'default', 'value': [String(column.id)] }]; //Including the columnID
		if(this.selectedBoard?.hasDirtyAttributes && this.moduleViewStorage.get(MODULE_CONFIG.queryHashKey)){
			//This dirty attribute right now corresponds only to the queryForm changes. In future phases it could correspond to order_by or order_type. need to modify this func then.
			tempQueryHash = [...tempQueryHash, ...JSON.parse(this.moduleViewStorage.get(MODULE_CONFIG.queryHashKey))];
		}else{//When filter changes are discarded or on initial load
			const queryHash = deepCloneNestedObject(this.selectedBoard.queryHash);
			tempQueryHash = [...tempQueryHash, ...queryHash];
		}
		if (isWorkspaceMultiSelect(this.currentAccount, MODULE_CONFIG.module)) {
			modifyOutgoingPayload(tempQueryHash, this.currentAccount, MODULE_CONFIG.module);
		}

		let params = {
			include: 'responder,group,requester,ticket_status,stats',
			query_hash: FieldUtils.processQueryHashForAPI(jsonStringify(tempQueryHash), this.moment, getCustomDateFields(this.moduleFieldsService.ticketFormFields)), // remove cf_ for count & index api
			board_view: true
		};

		if (this.isMultiWorkspaceMode){
			params.include += ',workspace';
			params.workspace_id = this.selectedWorkspaceID;
		}

		if(this.selectedBoard.customSort){
			params.board_id = this.selectedBoard.id;
			params.column_id = column.id;
		}

		return params;
	}

	unloadBoardRecord(boardId) {//No permission board created/updated
		this.flashMessages.danger(this.intl.t('fs.errors.generic_error'));

		const unKnownRecord = this.store.peekRecord('board', boardId);
		if(unKnownRecord) this.store.unloadRecord(unKnownRecord);
	}

	handleBoardHeaderScroll() {
		let topPx = document.querySelector('#wrap .header')?.offsetTop - window.pageYOffset;
		if(Math.floor(topPx) <= 1) {
			document.querySelector('#wrap')?.classList.add('is_board_header_stuck');
		} else {
			document.querySelector('#wrap')?.classList.remove('is_board_header_stuck');
		}
	}

	willDestroy() {
		this.sortManager.columnPublicAPIs = null;
		this.infinity.infinityModels.clear();
		window.removeEventListener('scroll', this.handleBoardHeaderScroll);
		document.querySelector('#wrap')?.classList.remove('is_board_header_stuck');
	}
}
