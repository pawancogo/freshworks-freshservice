import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';
import { getOwner } from '@ember/application';

export default class TicketsTicketRoute extends Route {
	@service('sockets.ticket-details-rts') ticketDetailsRts;
	@service store;
	@service currentAccount;


	beforeModel(transition) {
		let ticketId = transition.to?.parent?.params['ticket_id'];
		this.subscribeChannelsIfPending(ticketId);
	}
	
	resetController(controller, isExiting) {
		if (isExiting) {
			// as queryParams is sticky in ember, on leave route resetting queryParams
			controller.set('editor', null);
			controller.set('current_tab', null);
			controller.set('highlight', null);
			controller.set('scroll_to_section', null);
			controller.set('focus_conversation', null);
			controller.set('open_feedback', null);
			controller.set('source_page', null);
			controller.set('similar_tickets_tab', null);
		}
	}

	refresh() {
		getOwner(this).lookup("route:tickets.show").refresh();
	}

	/* Prep RTS subscription for details page (reuse instance if already inited from new ticket page) */
	subscribeChannelsIfPending(ticketId) {
		if(this.ticketDetailsRts._socketActionsRts) {
			let { isIniting, areChannelsSubscribed } = this.ticketDetailsRts._socketActionsRts;
			
			// Instance existing, but is subscription pending ? else return.
			if(isIniting && !areChannelsSubscribed) {
				let { channelOptions } = this.ticketDetailsRts.prepareChannelOptions(ticketId);
				this.ticketDetailsRts.subscribeChannels(channelOptions);
			}
		}
	}

	deactivate() {
		let systemUser = this.store.peekRecord('agent', this.currentAccount.systemUser?.id);
		if(this.currentAccount.systemUser?.id && systemUser) {
			this.store.peekRecord('agent', this.currentAccount.systemUser?.id)?.unloadRecord();
		}
	}
}
