import Component from '@glimmer/component';
import { inject as service } from '@ember/service';

export default class ModuleAmsMappedServicesCard extends Component {

  @service store;
	@service currentAccount;
	@service workspaces; // Used in template

  get groupName() {
    const group = this.args.service.groupId && this.store.peekRecord('group', this.args.service.groupId);
    return group?.name;
  }

  get agentName() {
    const agent = this.args.service.agentId && this.store.peekRecord('agent', this.args.service.agentId);
    return agent?.displayName;
  }

  get hasGroupAndAgent() {
    return this.groupName && this.agentName;
  }

  get hasGroupOrAgent() {
    return this.groupName || this.agentName;
  }

  get serviceUrl() {
    if (this.currentAccount.isD42Enabled) {
      return `/itam/core/businessservice/${this.args.service.id}/`;
    }
    return null;
  }
}