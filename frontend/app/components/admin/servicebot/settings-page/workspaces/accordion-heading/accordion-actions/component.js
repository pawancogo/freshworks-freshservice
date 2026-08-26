import { action } from '@ember/object';
import Component from '@glimmer/component';

export default class VAWorkspacesAccordionActions extends Component {
	/** Translations  */
	tKeyBase = 'fs.servicebot.workspaces';
	tKeys = {
		moreOptions: 'fs.common.aria.more_options',
		manageNotifications: 'fs.servicebot.manage_notifications',
		deleteWorkspace: `${this.tKeyBase}.remove_workspace`,
		deleteTooltip: `${this.tKeyBase}.delete_disabled_tooltip`,
	};

	@action
	stopPropagation(event) {
		event.stopPropagation();
	}

	openCustomizeAppLink(url) {
		window.open(url, '_blank', 'noopener,noreferrer');
	}

}
