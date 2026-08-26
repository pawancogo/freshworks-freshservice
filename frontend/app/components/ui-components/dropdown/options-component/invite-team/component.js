import PowerSelectOptions from 'ember-power-select/components/power-select/options';
import { inject as service } from '@ember/service';
import { pluralize } from 'ember-inflector';
import { action } from '@ember/object';

export default class InviteTeamOptionsComponent extends PowerSelectOptions {
  @service fetch;
  @service intl;
  @service flashMessages;

  @action
  async assignAgent(e) {
    const modelObj = this.extra?.model;
    if(!modelObj) return;
    try {
      const res = await this.fetch.request(`${pluralize(this.extra?.model?.moduleName)}/${this.extra?.model.entityId}/suggest-agent`);
      if (res.suggestion_state === 'suggestion_applied') {
        const selectedAgent = this.options.find(opt => +opt.id === res.agent_id);
        if(selectedAgent) {
          this.select.actions.choose(selectedAgent, e);
        }
        this.flashMessages.success(
          this.intl.t('fs.assignment_policies.suggest_agent_success_msg')
        );
        return;
      }
      const warningMessages = {
        no_matching_policy: 'fs.assignment_policies.no_policy_enabled_msg',
        sync_in_progress: 'fs.assignment_policies.policy_sync_in_progress_msg',
        no_active_policy_present: 'fs.assignment_policies.no_active_policy_present',
        suggestion_not_received: 'fs.assignment_policies.suggestion_not_received',
				no_response: 'fs.assignment_policies.suggestion_not_received',
      };
      const warningMsgKey = warningMessages[res.suggestion_state];
      this.flashMessages.danger(this.intl.t(warningMsgKey));
    } catch {
      this.flashMessages.danger(
        this.intl.t('fs.errors.something_went_wrong')
      );
    }
  }
}
