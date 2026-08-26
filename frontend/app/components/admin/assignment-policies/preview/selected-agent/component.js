import moment from 'moment';
import Component from '@glimmer/component';

import { inject as service } from '@ember/service';
import { PREVIEW_RULE_CONFIGS } from 'freshservice/constants/admin/assignment-policies';

export default class AdminAssignmentPoliciesPreviewSelectedAgentComponent extends Component {
    @service intl;

    previewRuleConfigs = PREVIEW_RULE_CONFIGS;

    get selectedAgent() {
        return this.args.selectedAgent;
    }
    get activeRules() {
        return this.args.activeRules;
    }

    get orderedFields() {
        // filter out workspace all agents type from rule
        return this.activeRules
            ?.filter((rule) => this.previewRuleConfigs.workspace_all_agents.id !== rule.id)
            ?.map((rule) => rule.id)
    }

    get workSchedule(){
        return this.selectedAgent?.work_schedule ?? '--';
    }

    get currentDate() {
        return moment(new Date());
    }

    get dateFormatterString() {
        return `ddd, MMM D, YYYY [${this.intl.t('fs.common.at')}] LT`;
    }
}
