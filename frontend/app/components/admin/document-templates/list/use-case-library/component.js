import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { WORKSPACES } from 'freshservice/constants/admin/document-templates/use-case-library';

export default class AdminDocumentTemplatesListComponent extends Component {
	@service currentAccount;
	windowParams = new URLSearchParams(window.location.search);

	@tracked showVideoDialog = this.windowParams.get('video_dialog') || false;

	get workspaces() {
		if (!this.currentAccount.isEsmCloudType) return WORKSPACES;
		return WORKSPACES.filter(workspace => workspace.key !== 'it');
	}

	get isModernUI() {
		return window.mode === 'modern-ui';
	}

	@action
	openVideoDialog() {
		this.showVideoDialog = true;
	}
}
