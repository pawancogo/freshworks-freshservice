import BaseRuleComponent from '../base/component';

import { inject as service } from '@ember/service';
export default class AdminAssignmentPoliciesPreviewRuleExecutorRulesWorkspaceAgentsComponent extends BaseRuleComponent {
    @service intl;

    get agentsCount() {
        return this.args.executionResult?.filters?.available?.count;
    }

    get currentWorkspace() {
        return this.args.currentWorkspace;
    }

    get loadingStateConfig() {
        return {
            ...this.ruleConfig.loading,
            title: this.intl.t(this.ruleConfig.loading.messageKey, {
                workspaceName: this.currentWorkspace.name
            })
        };
    }

    get availableCountConfig() {
        return {
            ...this.ruleConfig.available_count,
            title: this.intl.t(this.ruleConfig.available_count.messageKey, {
                count: this.agentsCount,
                workspaceName: this.currentWorkspace.name
            })
        };
    }

    get noMatchFoundConfig() {
        return {
            ...this.ruleConfig.no_match_found,
            title: this.intl.t(this.ruleConfig.no_match_found.messageKey, {
                workspaceName: this.currentWorkspace.name
            })
        };
    }

    constructor(){
        super(...arguments);
    }
}
