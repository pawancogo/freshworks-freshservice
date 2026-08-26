import Component from '@glimmer/component';
import { inject as service } from '@ember/service';

export default class AdminAssignmentPoliciesPreviewRuleExecutorRulesBaseComponent extends Component {
    @service intl;

    get ruleConfig() {
        return this.args.ruleConfig;
    }

    get executionResult() {
        return this.args.executionResult;
    }

    get agentsMapById() {
        return this.executionResult?.meta?.agents.reduce((acc, agent) => {
            acc[agent.id] = agent;
            return acc;
        }, {}) || {} ;
    }

    get availableAgents() {
        return this.agentIds.map((agentId) => this.agentsMapById[agentId]);
    }

    get loadingStateConfig() {
        return {
            ...this.ruleConfig.loading,
            title: this.intl.t(this.ruleConfig.loading.messageKey)
        };
    }

    get noMatchFoundConfig() {
        return {
            ...this.ruleConfig.no_match_found,
            title: this.intl.t(this.ruleConfig.no_match_found.messageKey)
        };
    }

    get availableCountConfig() {
        return {
            ...this.ruleConfig.available_count,
            title: this.intl.t(this.ruleConfig.available_count.messageKey, {
                count: this.agentsCount
            })
        };
    }

    get headerConfig() {
        if (this.args.isLoading) {
           return this.loadingStateConfig
        }
        else if(this.agentsCount) {
           return this.availableCountConfig
        } else {
           return this.noMatchFoundConfig
        }
    }
}
