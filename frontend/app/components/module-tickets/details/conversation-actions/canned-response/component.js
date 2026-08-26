import Component from '@glimmer/component';
import { tracked } from "@glimmer/tracking";
import { inject as service } from '@ember/service';
import { action } from '@ember/object';

export default class ConversationActionsCannedResponseComponent extends Component {
	@service currentAccount;

    @tracked canShowNewLink = true;
    @tracked canReloadcannedResponse = true;

	get workspaceId() {
		return (this.currentAccount.isMultiWorkspaceMode && this.args.ticketModel?.workspaceId)
	}

	@action
	toggleNewLink(value) {
		this.canShowNewLink = value;
	}

	@action
	toggleCannedResponseReload() {
		this.canReloadcannedResponse = false;
	}

	@action
	updateEditorContent(dataHash) {
		let params = {
			parentType: "canned_response",
			dataHash: dataHash
		}
		this.args.updateEditorContent(params);
	}
}
