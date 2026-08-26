import BaseRuleComponent from '../base/component';

export default class AdminAssignmentPoliciesPreviewRuleExecutorRulesLoadComponent extends BaseRuleComponent {
    get agentIds() {
        return this.args.executionResult?.filters?.load?.ids
    }

    get agentsCount() {
        return this.agentIds?.length;
    }

    get canViewAgentsLoadDetails() {
        return !this.args.isLoading && this.agentsCount;
    }

    constructor() {
        super(...arguments);
    }
}
