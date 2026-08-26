import Component from '@glimmer/component';

import { task } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { jsonStringify } from 'freshservice/utils/common';
import { addQueryToAllQueryHash } from 'freshservice/utils/module-view';
import { transformRuleEngineConditionToSearchQuery } from 'freshservice/utils/rule-search-query-transformer';

const BASE_QUERY_PARAMS = {
    page: 1,
    per_page: 10,
    order_by: 'created_at',
    order_type: 'desc'
};
export default class AdminAssignmentPoliciesPreviewComponent extends Component {
    @service intl;
    @service store;
    @service flashMessages;
    @service currentAccount;
    @service agentsGroups;

    @tracked selectedEntity;
    @tracked isSearchServiceDown;

    currentWorkspaceId = this.currentAccount.currentWorkspaceId;
    moduleType = this.args.previewConfig?.policyConfig?.module_type;

    get filterObject(){
        return this.args.previewConfig?.filterObject;
    }

    get workspaceQuery() {
        return { condition: 'workspace_id', operator: 'is', value: this.currentWorkspaceId, type: 'default' }
    }

    get unresolvedStatusQuery() {
        return { condition: 'status', operator: 'is_in', value: [0], type: 'default' };
    }

    get isAgentsGroupsFetchPending() {
        return this.agentsGroups.isRunning;
    }

    get showSkillInPreview() {
        return this.currentAccount.isAgentSkillDataConfigured;
    }

    constructor() {
        super(...arguments);
        this.queryListTask.perform();
    }


    prepareSearchQueryParams() {
        const queryHash = { [this.filterObject.conditionType] : transformRuleEngineConditionToSearchQuery({ ruleEngineQuery: this.filterObject, mainEntityName: this.moduleType, currentAccount: this.currentAccount }) }
        // add workspace query in all
        addQueryToAllQueryHash(queryHash, this.workspaceQuery);
        // add unresolved status query in all
        addQueryToAllQueryHash(queryHash, this.unresolvedStatusQuery);
        const queryParams = {
            ...BASE_QUERY_PARAMS,
            workspace_id: this.currentWorkspaceId,
            advanced_query_hash: jsonStringify(queryHash)
        };
        if (this.showSkillInPreview) {
            queryParams['include'] = 'skill';
            queryParams.per_page = 30;
        }
        return queryParams;
    }


    @task(function* () {
		try {
            const queryParams = this.prepareSearchQueryParams();
            const tickets = yield this.store.query(this.moduleType, queryParams);
            const filteredTickets = this.showSkillInPreview ? tickets?.filter(ticket => ticket.skillId).slice(0, 10) : tickets;
            
            return filteredTickets;
        } catch(e) {
            let error = e?.errors?.[0];
            if (error?.field === 'search_service' ) {
                this.isSearchServiceDown = true;
            } 
            else if (error?.status !== '403') {
                this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
            }
        }
	}).drop() queryListTask;

}
