import Component from '@glimmer/component';

import { isEmpty } from '@ember/utils';
import { throttle } from '@ember/runloop';
import { tracked } from '@glimmer/tracking';
import { action, computed } from '@ember/object';
import { inject as service } from '@ember/service';
import { addListener, removeListener } from '@ember/object/events';

export default class ModuleTicketsListAutoRefreshComponent extends Component {
	@service intl;
	@service router;
	@service('sockets.ticket-list-auto-refresh-rts') ticketAutoRefresh;

	@tracked selectedView = null;
	@tracked visible = true;

	@computed('ticketAutoRefresh.{createdTickets.length,updatedTickets.length}')
	get showAutoRefreshNotification() {
		return !isEmpty(this.ticketAutoRefresh.createdTickets) || !isEmpty(this.ticketAutoRefresh.updatedTickets);
	}

	@computed('ticketAutoRefresh.{createdTickets.length,updatedTickets.length}')
	get notifications() {
		let notifications = [
			{ count: this.ticketAutoRefresh.createdTickets.length, label: this.createdTicketLabel },
			{ count: this.ticketAutoRefresh.updatedTickets.length, label: this.updatedTicketLabel },
		];
		return notifications;
	}

	get createdTicketLabel() {
		let key = this.cardinality(this.ticketAutoRefresh.createdTickets.length);
		return this.intl.t(`fs.tickets.auto_refresh.created.${key}`);
	}

	get updatedTicketLabel() {
		let key = this.cardinality(this.ticketAutoRefresh.updatedTickets.length);
		return this.intl.t(`fs.tickets.auto_refresh.updated.${key}`);
	}

	cardinality(count) {
		return count > 1 ? 'plural' : 'singular';
	}

	@action
	onTicketsUpdatedChange() {
		this.visible = true;
		if(this.ticketAutoRefresh.updatedTickets.length > 0){
			throttle(this, this.args.onTicketsUpdated, this.ticketAutoRefresh.updatedTickets, 1000, false);
		}
	}

	@action
	hideNotification() {
		this.visible = false;
	}

	initRTS() {
		/* eslint-disable no-console */
		console.log(`initializing RTS for view, id:${this.selectedView} - name: ${this.args.selectedView.name}`);

		this.ticketAutoRefresh.updateFilters(this.args.selectedView, this.args.applySortFilterEnhancementsForTheView);
		this.ticketAutoRefresh.initializeRTSConnection();
		this.router.on('routeWillChange', this.ticketAutoRefresh.resetTickets);
		addListener(this.ticketAutoRefresh, 'tickets::updated', this.onTicketsUpdatedChange);
	}

	destroyRTS() {
	/* eslint-disable no-console */
		console.log(`destroying RTS for view, id:${this.selectedView}`);

		this.ticketAutoRefresh.closeRTSConnection();
		this.router.off('routeWillChange', this.ticketAutoRefresh.resetTickets);
		removeListener(this.ticketAutoRefresh, 'tickets::updated', this.onTicketsUpdatedChange);
	}

	constructor() {
		super(...arguments);
		this.selectedView = this.args.selectedView.id;
		this.initRTS();
	}

	@action
	onViewChange() {

		// TODO: The `if` check is not necessary, as `did-update` itself will trigger only if the value is different from the previous one
		if(this.selectedView !== this.args.selectedView.id) {
			this.selectedView = this.args.selectedView.id;
			this.ticketAutoRefresh.updateFilters(this.args.selectedView, this.args.applySortFilterEnhancementsForTheView);
		}
	}

	@action
	refreshTicketList() {
		this.args.onAutoRefreshReload();
		this.ticketAutoRefresh.resetTickets();
	}

	willDestroy() {
		super.willDestroy(...arguments);
		this.destroyRTS();
	}
}
