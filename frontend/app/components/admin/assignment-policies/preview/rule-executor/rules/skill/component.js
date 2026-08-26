import BaseRuleComponent from '../base/component';

export default class AdminAssignmentPoliciesPreviewRuleExecutorRulesSkillComponent extends BaseRuleComponent {
    get agentIds() {
        return this.args.executionResult?.filters?.skill?.ids
    }

    get agentsCount() {
        return this.agentIds?.length;
    }

    get canViewAgentsSkillDetails() {
        return !this.args.isLoading && this.agentsCount;
    }

    constructor() {
        super(...arguments);
    }
}
