import BaseRuleComponent from '../base/component';

export default class AdminAssignmentPoliciesPreviewRuleExecutorRulesWorkScheduleAgentsComponent extends BaseRuleComponent {
    get agentsCount() {
        return this.args.executionResult?.filters?.available?.count;
    }

    get availableCountConfig() {
        return {
            ...this.ruleConfig.available_count,
            title: this.intl.t(this.ruleConfig.available_count.messageKey, {
                count: this.agentsCount
            })
        };
    }

    constructor() {
        super(...arguments);
    }
}
