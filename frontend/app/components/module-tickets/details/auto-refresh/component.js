import Component from '@glimmer/component';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';

export default class ModuleTicketsDetailsAutoRefreshComponent extends Component {
	@service intl;
	@service("sockets.ticket-details-auto-refresh-rts") _ticketDetailsAutoRefreshRts;
	@service('sockets.advanced-auto-refresh') _advancedAutoRefresh;

	get showAutoRefreshNotification() {
		return this._ticketDetailsAutoRefreshRts.visible && (this._ticketDetailsAutoRefreshRts.createdConversations > 0 ||
			this._ticketDetailsAutoRefreshRts.ticketUpdates > 0);
	}

	get notifications() {
		let notifications = [
			{
				count: this._ticketDetailsAutoRefreshRts.createdConversations,
				label: this.createdConversationsLabel
			},
			{
				count: this._ticketDetailsAutoRefreshRts.ticketUpdates,
				label: this.ticketUpdatesLabel
			},
		];
		return notifications;
	}

	get ticketUpdatesLabel() {
		return (this._ticketDetailsAutoRefreshRts.ticketUpdates > 0) ?
			this.intl.t('fs.tickets.details.auto_refresh.update', { count: this._ticketDetailsAutoRefreshRts.ticketUpdates }) : "";
	}

	get createdConversationsLabel() {
		return this._ticketDetailsAutoRefreshRts.createdConversations > 0 ?
			this.intl.t('fs.tickets.details.auto_refresh.conversation', { count: this._ticketDetailsAutoRefreshRts.createdConversations }) : "";
	}

	@action
	hideNotification() {
		this._ticketDetailsAutoRefreshRts.visible = false;
	}

	@action
	onAutoRefreshReload() {
		this.args?.onAutoRefreshReload();
		this._ticketDetailsAutoRefreshRts.resetUpdates();
		// clear AAR terminated flash message
		this._advancedAutoRefresh.terminatedFlashMessage?.destroyMessage();
	}
}
