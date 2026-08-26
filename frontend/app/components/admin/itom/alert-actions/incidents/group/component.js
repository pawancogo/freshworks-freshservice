import Component from '@glimmer/component';
import { tracked } from "@glimmer/tracking";
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';

export default class AdminItomAlertActionsIncidentsGroupComponent extends Component {

  @service currentAccount;
  @service agentsGroups;

  @tracked selectedAgentGroup = null;

  get dropDownGroupChoices() {
    return this.currentAccount.isMultiWorkspaceMode 
      ? this.agentsGroups.getGroupObjectsByWorkspace(this.currentAccount.currentWorkspaceId)
      : this.agentsGroups.groups
  }

  constructor() {
    super(...arguments);
      this.loadAgentGroupInstance.perform()
  }

  @(task(function* () {
    yield this.agentsGroups.taskInstance
    this.selectedAgentGroup = this.dropDownGroupChoices.find(group => group.id == this.args.model.actions.group?.id);
  }).drop()) loadAgentGroupInstance;

  @action
  onUpdateGroup(newValue){
    this.selectedAgentGroup = newValue;
    if(newValue){
      this.args.model.actions.group =  {...newValue,id: +newValue.id};
    }else{
      //If we remove the Group, it will be null
      this.args.model.actions.group = newValue;
    }
  }
}
