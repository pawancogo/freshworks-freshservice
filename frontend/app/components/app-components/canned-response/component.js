import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';

export default class CannedResponse extends Component {

  @tracked showCannedResponse = false;
  @service currentAccount;

  get workspaceId() {
		return (this.currentAccount.isMultiWorkspaceMode && this.args.model?.workspaceId)
	}

  // Return true if null or undefined
  get parsePlaceholders() {
    return this.args.parseCannedResponsePlaceholders ?? true;
  }

  @action
  toggleShowCannedResponse() {
    this.showCannedResponse = !this.showCannedResponse;
  }

  @action
  onInsertCannedResponse(selectedCannedResponse) {
    this.args.onInsertCannedResponse(selectedCannedResponse);
    this.showCannedResponse = false;
  }

}