import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { reads } from 'macro-decorators';

export default class AdminPortalsListPortalWorkspaces extends Component {
	@reads('args.portal') portal;
	@reads('portal.workspaces.0.name') workspaceName;

	@tracked canShowClientListModal;

	get canShowWorkspacesMore() {
		return this.portal.workspacesCount > 1;
	}

	get workspacesCount() {
		return this.portal.workspacesCount - 1;
	}

	@action
	onSubmit() {
		this.canShowClientListModal = false;
	}

	@action
	onError() {
		this.canShowClientListModal = false;
	}

	@action
	onWorkspacesListOpen() {
		this.canShowClientListModal = true;
	}
}