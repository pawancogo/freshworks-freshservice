import Component from '@glimmer/component';

import { task } from 'ember-concurrency';
import { action } from '@ember/object';
import { reads } from 'macro-decorators';
import { isPresent } from '@ember/utils';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { isObjectEmpty } from 'freshservice/utils/common';
import { deepCloneNestedObject } from 'freshservice/utils/common';
import translatePaths from 'freshservice/utils/translate-path-value';
import { FILTER_TRIGGER_FORM_SCHEMA, SURVEY_TRIGGER_FILTER_CONFIG, SURVEY_TRIGGER_FILTER_TOP_CALC_INFO } from 'freshservice/constants/triggers/form';
import { GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';

class surveyFilterView {
	id = 1;
	@tracked queryHash = [];
	changedAttributes = () => { return {} }
}

export default class ModuleTriggersComponent extends Component {
	@service intl;
	@service fetch
	@service store;
	@service workspaces;
	@service currentUser;
	@service currentAccount;
	@service moment;
	@service('agents-groups') agentsGroupsService;
	@reads('agentsGroupsService.isRunning') isAgentsGroupsFetchPending;
	
	@tracked selectedView = new surveyFilterView();
	@tracked updatedQueryHash = {};
	@tracked searchTerm = '';
	@tracked showSideBar = false;
	@tracked isSearchMostRecentAction = false;
	@tracked accordianWisePageCount = {};
	
	agentSurveyToggleActive = this.currentAccount.hasTempFeature('agent_survey');
	moduleConfig = SURVEY_TRIGGER_FILTER_CONFIG;
	filterTopCalcInfo = SURVEY_TRIGGER_FILTER_TOP_CALC_INFO;
	privilegedWorkspaces = this.currentUser.userData?.privileged_workspaces?.['view_triggers']?.includes(GLOBAL_WORKSPACE_DISPLAY_ID)
		? this.workspaces.activeWorkspaces.map((ws) => +ws.id)
		: this.currentUser.userData?.privileged_workspaces?.['view_triggers'] || [];
	listWokspaceIds = this.currentAccount.isMultiWorkspaceMode
		? (this.currentWorkspaceId === GLOBAL_WORKSPACE_DISPLAY_ID
			? [this.currentWorkspaceId]
			: [this.currentWorkspaceId, GLOBAL_WORKSPACE_DISPLAY_ID])
		: [this.currentAccount.currentWorkspaceId];
    hasEditTriggerPriv = this.currentUser.hasAbility('edit_triggers', this.currentWorkspaceId);
	canShowAgentSurveyToggle = this.hasEditTriggerPriv && (!this.currentAccount.isMultiWorkspaceMode || this.isGlobalWorkspace);

	get currentWorkspaceId() {
		return this.currentAccount.currentWorkspaceId;
	}

	get isGlobalWorkspace() {
		return this.currentWorkspaceId === GLOBAL_WORKSPACE_DISPLAY_ID;
	}

	get formSchema() {
		let selectedWorkspaceId = this.currentWorkspaceId === GLOBAL_WORKSPACE_DISPLAY_ID ? this.privilegedWorkspaces : this.currentWorkspaceId;

		return translatePaths(FILTER_TRIGGER_FORM_SCHEMA(this.agentsGroupsService, this.currentUser, this.currentAccount, this.intl, selectedWorkspaceId), this.intl);
	}

	get filterFieldNames() {
		return this.formSchema.fields;
	}

	get isFilterOrSearchTermPresent() {
		return this.searchTerm || !isObjectEmpty(this.updatedQueryHash);
	}

	get showEmptyStatePageWise() {
		if (!this.isFilterOrSearchTermPresent) return false;

		return this.listWokspaceIds.every(wsId => this.accordianWisePageCount[wsId] === 0);
	}

	get emptyStateHintText() {
		return this.isSearchMostRecentAction ? this.intl.t('fs.surveys.empty_states.search_not_found_hint_text')
			: this.intl.t('fs.surveys.empty_states.filter_not_found_hint_text');
	}

	@(task(function* () {
		yield this.fetch.request(`ws/${this.currentWorkspaceId}/surveys/toggle-agent-survey`, {
			method: 'PATCH'
		}).catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		});
	}).drop()) togglerAgentSurveyFlag;

	@action
	toggleSidebar() {
		this.showSideBar = !this.showSideBar;
	}

	@action
	applyQueries(queryHash) {
		//clear the search when user applies the filter
		if (this.searchTerm.length) this.searchTerm = '';
		this.updatedQueryHash = this.transformQueryHash(queryHash);
	}

	@action
	discardCallback() {
		this.selectedView.queryHash = [];
		this.updatedQueryHash = undefined;
	}

	@action
	clearSearch(e) {
		e.preventDefault();
		e.stopPropagation();
		this.searchTerm = "";
		// Also clear the input field value
		const searchInput = document.querySelector('[data-test-id="trigger-search-bar"]');
		if (searchInput) {
			searchInput.value = '';
		}
	}

	@action
	transformQueryHash(queryHash) {
		const transformedQueryHash = deepCloneNestedObject(queryHash);

		transformedQueryHash.forEach((queryItem) => {
			if (queryItem.condition === 'survey_id') {
			// Transform the value array to contain only ids
				queryItem.value = queryItem.value.map(surveyItem => surveyItem.id);
			}

			if (queryItem.condition === 'created_at' && isPresent(queryItem.value?.from) && isPresent(queryItem.value?.to)) {
					queryItem.value.from = this.moment.moment(queryItem.value.from).locale('en').format();
          queryItem.value.to = this.moment.moment(queryItem.value.to).locale('en').format();
				}
		});

		return transformedQueryHash
	}

	@action
	setIsSearchMostRecentAction(isSearchAction) {
		this.isSearchMostRecentAction = isSearchAction;
	}

	@action
	setAccordianWisePageCount(wsId, count) {
		this.accordianWisePageCount = {
			...this.accordianWisePageCount,
			[wsId]: count
		};
	}

	willDestroy() {
		super.willDestroy(...arguments);

		this.store.unloadAll('survey-trigger');
		this.store.unloadAll('survey');
	}
}
