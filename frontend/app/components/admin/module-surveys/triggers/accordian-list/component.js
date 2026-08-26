import Component from '@glimmer/component';

import { action } from '@ember/object';
import { task, timeout } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { jsonStringify, isObjectEmpty } from 'freshservice/utils/common';
import {
	TRIGGERS_PAGE_LIMIT, DEBOUNCE_TIMEOUT, SEARCH_TERM_MIN_LENGTH,
	NO_TRIGGER_CONFIGURED_EMPTY_STATE_SVG, NO_TRIGGER_FOUND_EMPTY_STATE_SVG
} from 'freshservice/constants/triggers/form';
import { GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';
import { htmlSafe } from '@ember/template';

export default class ModuleTriggersAccordianListComponent extends Component {
	@service intl;
	@service store;
	@service workspaces;
	@service currentUser;
	@service flashMessages;
	@service currentAccount;

	perPage = TRIGGERS_PAGE_LIMIT;
	hasEditTriggerPriv = this.currentUser.hasAbility('edit_triggers', this.workspaceId);
	hasCreateTriggerPriv = this.currentUser.hasAbility('create_triggers', this.workspaceId);
	
	@tracked page = 1;
	@tracked wsTriggers = [];
	@tracked paginationCount = 0;
	@tracked isInitialDataLoading = true;

	constructor() {
		super(...arguments);

		this.fetchWsSurveyTriggersTask.perform(true);
	}

	get workspaceId() {
		return this.args.workspaceId;
	}

	get isSearchMostRecentAction() {
		return this.args.isSearchMostRecentAction;
	}

	get workspace() {
		return this.workspaces.getWorkspaceObjectById(this.workspaceId);
	}

	get dataLoading() {
		return this.fetchWsSurveyTriggersTask.isRunning;
	}

	get isCurrentWorkspace() {
		return this.currentAccount.currentWorkspaceId === this.workspaceId;
	}

	get showReorderBtn() {
		return this.isCurrentWorkspace && this.hasActiveTransactionalTriggers.length > 1 && this.hasEditTriggerPriv;
	}

	get isGlobalWorkspace() {
		return this.workspaceId === GLOBAL_WORKSPACE_DISPLAY_ID;
	}

	get queryParams() {
		let queryParams = { page: this.page, per_page: this.perPage, adapterOptions: { workspaceId: this.workspaceId } }; 

		let filterSearchQueryHash = [];

		//Filter Query
		if (!isObjectEmpty(this.args.queryHash)) {
			filterSearchQueryHash = [...this.args.queryHash];
		}

		//Search Query
		if (this.args.searchTerm) {
			filterSearchQueryHash.push({
				condition: 'name',
				operator: 'contains',
				value: this.args.searchTerm
			});
		}

		if(filterSearchQueryHash.length) {
			queryParams['query_hash'] = jsonStringify(filterSearchQueryHash);
		}

		return queryParams;
	}

	get isFilterOrSearchTermPresent() {
		return this.args.searchTerm || !isObjectEmpty(this.args.queryHash);
	}

	get emptyStateImgUrl() {
		return this.isFilterOrSearchTermPresent ? NO_TRIGGER_FOUND_EMPTY_STATE_SVG : NO_TRIGGER_CONFIGURED_EMPTY_STATE_SVG;
	}

	get emptyStateMessage() {
		return this.isGlobalWorkspace ? this.intl.t('fs.surveys.empty_states.no_trigger_found_globally') : this.intl.t('fs.surveys.empty_states.no_trigger_configured');
	}

	get emptyStateHintText() {
		if (this.isFilterOrSearchTermPresent) {
			return this.isSearchMostRecentAction ? this.intl.t('fs.surveys.empty_states.search_not_found_hint_text')
				: this.intl.t('fs.surveys.empty_states.filter_not_found_hint_text');
		}

		// show go to global setting link only for global accordians inside other workspaces, not on global setting workspace
		if (this.isGlobalWorkspace && !this.isCurrentWorkspace ) {
			return this.hasCreateTriggerPriv ? htmlSafe(this.intl.t('fs.surveys.empty_states.admin_add_triggers_hint_text')) : this.intl.t('fs.surveys.empty_states.non_admin__add_triggers_hint_text');
		}

		if (this.isGlobalWorkspace && this.isCurrentWorkspace) return this.intl.t('fs.surveys.empty_states.no_global_triger_hint_text');
	
		return false;
	}

	get showCreateEmptyStateBtn() {
		return !this.isFilterOrSearchTermPresent;
	}

	get showCreateTriggerBtnAtTop() {
		return this.store.peekAll('survey-trigger').filterBy('workspaceId', this.workspaceId.toString()).length > 0 && this.hasCreateTriggerPriv;
	}

	get hasActiveTransactionalTriggers() {
		return this.store.peekAll('survey-trigger').filter(trigger =>
			trigger.active &&
			+trigger.workspaceId === this.workspaceId &&
			trigger.triggerType === 1
		);
	}

	@(task(function* (isInit) {
		try {
			this.wsTriggers = yield this.store.query('survey-trigger', this.queryParams)
				.then((data) => {
					this.paginationCount = data.meta.count;
					return data;
				})
		} catch {
			this.flashMessages.clearMessages();
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
		if (isInit) this.isInitialDataLoading = false;
	}).drop()) fetchWsSurveyTriggersTask;

	@(task(function* () {
		yield this.fetchWsSurveyTriggersTask.perform();

		if (this.paginationCount > 0 && this.wsTriggers.length === 0) {
			const actualPageCount = Math.floor(this.paginationCount / this.perPage);
			this.setPageNav(actualPageCount);
		}

		this.args.setAccordianWisePageCount(this.workspaceId, this.paginationCount);
	}).restartable()) refreshListViewTask;

	@(task(function* (searchTerm) {
		yield timeout(DEBOUNCE_TIMEOUT);

		if(searchTerm.length && searchTerm.length < SEARCH_TERM_MIN_LENGTH) {
			return;
		}

		if (searchTerm.length) { //its not applicable when user clearing the search
			this.args.setIsSearchMostRecentAction(true);
		}

		yield this.refreshListViewTask.perform();
	}).restartable()) searchListViewTask;

	@action
	setPageNav(page) {
		this.page = page;
		this.refreshListViewTask.perform();
	}

	@action
	filterListItems() {
		this.page = 1;
		this.args.setIsSearchMostRecentAction(false);
		this.refreshListViewTask.perform();
	}

	@action
	searchListItems(searchTerm) {
		this.page = 1;
		this.searchListViewTask.perform(searchTerm);
	}
}
