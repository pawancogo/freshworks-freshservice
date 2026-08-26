import Component from '@glimmer/component';
import { action } from '@ember/object';
import { openUrl } from 'freshservice/utils/common';

export default class AdminServicebotSettingsPageWorkspacesHeaderComponent extends Component {
	WORKSPACE_LIMIT = 10;

	get authorizeUrl() {
		let url = this.args.authUrl;
		const params = new URLSearchParams({
			features: 'virtual_agent',
			create_channel: 'true'
		});

		url += `?${params.toString()}`;

		return url;
	}

	get isAddWorkspaceDisabled() {
		return this.args.addedWorkspacesCount >= this.WORKSPACE_LIMIT;
	}

	@action
	onAddNewWorkspaceClick() {
		openUrl(this.authorizeUrl);
	}
}
