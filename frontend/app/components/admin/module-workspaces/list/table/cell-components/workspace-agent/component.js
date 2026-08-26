import Component from '@glimmer/component';
import { inject as service } from '@ember/service';

export default class WorkspaceAgentComponent extends Component {
  @service currentUser;
  @service store;
  @service currentAccount;

  get agentCount() {
    let agentCount = this.args.value;
    return agentCount - (this.args.row.managers?.length || 0);
  }
  
  get shouldShowAgentCount() {
		  return this.currentUser.hasAbility('view_agents', this.args.row.id) && !(this.args.row.restricted && !this.args.row.agentIds.some(wsAgent => wsAgent.id === this.currentUser.userId));
    }
}