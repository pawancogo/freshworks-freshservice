import Component from '@glimmer/component';

import { action } from '@ember/object';
import { inject as service } from '@ember/service';

export default class TCPRCommonDetailsAutoRefreshComponent extends Component {
	@service intl;
	@service('sockets.tcpr-details-rts-handler') rtsHandler;

	get showAutoRefreshNotification() {
		return this.rtsHandler.visible && (this.rtsHandler.createdConversations > 0 || this.rtsHandler.entityUpdates > 0);
	}

	get notifications() {
		return [
			{
				count: this.rtsHandler.createdConversations,
				label: this.createdConversationsLabel
			},
			{
				count: this.rtsHandler.entityUpdates,
				label: this.entityUpdateLabel
			},
		];
	}

	get count() {
		return {
			updates: this.rtsHandler.entityUpdates,
			conversations: this.rtsHandler.createdConversations
		};
	}

	get entityUpdateLabel() {
		return (this.rtsHandler.entityUpdates > 0) ?
			this.intl.t('fs.tcpr_common.details.auto_refresh.update', { count: this.rtsHandler.entityUpdates }) : '';
	}

	get createdConversationsLabel() {
		return this.rtsHandler.createdConversations > 0 ?
			this.intl.t('fs.tcpr_common.details.auto_refresh.conversation', { count: this.rtsHandler.createdConversations }) : '';
	}

	@action
	hideNotification() {
		this.rtsHandler.visible = false;
	}

	@action
	onAutoRefreshReload() {
		this.args?.onAutoRefreshReload();
		this.rtsHandler.resetUpdates();
	}
}
