import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';
import { HTTP_STATUS_CODES } from 'freshservice/constants/http-status-codes';
import { MODULE_URLS, openUrl } from 'freshservice/utils/common';

import { URLS, TICKET_SHOW_DEFAULT_INCLUDE_PARAM } from 'freshservice/constants/ticket';

export default class TicketsTicketRoute extends Route {
	@service store;
	@service currentUser;
	@service currentAccount;
	@service flashMessages;
	@service intl;
	@service router;
	@service marketplaceAdapter;
	@service('sockets.ticket-details-rts') ticketDetailsRts;
	@service('tickets') ticketsService;

	get ticketShowIncludeParams() {
		let includeParam = TICKET_SHOW_DEFAULT_INCLUDE_PARAM;
		if(this.currentAccount.isAgentSkillDataConfigured) {
			includeParam += ',skill';
		}
		return includeParam;
	}

	model(params) {
		return this.store.findRecord('ticket', params.ticket_id, { include: this.ticketShowIncludeParams, reload: true })
			.catch(e => {
				const errStatus = +e.errors?.[0]?.status;
				const redirectTo = e.errors?.[0]?.redirectTo;
				const errors = [HTTP_STATUS_CODES.Unauthorized, HTTP_STATUS_CODES.Forbidden];

				// Fallback cleanup if inited in new-ticket page
				this.ticketDetailsRts.closeRTSConnection(true);

				if (errStatus === HTTP_STATUS_CODES.InternalServerError) {
					this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
				} else if(errStatus === HTTP_STATUS_CODES.Forbidden && redirectTo) {
					let noTicketAccessMessage = this.intl.t('fs.errors.agent_portal_no_ticket_access');
					let support_ticket_link = `${URLS[redirectTo]}/${params.ticket_id}`;
					let viewTicketOnPortal = this.intl.t('fs.errors.view_ticket_on_portal', { support_ticket_link: support_ticket_link });

					this.flashMessages.success( `${noTicketAccessMessage}${viewTicketOnPortal}`, {htmlSafe: true} );
					this.router.replaceWith('tickets.view');
				} else if(errStatus === HTTP_STATUS_CODES.Forbidden && !this.currentUser.hasAbility('manage_tickets')) {
					// in case user doesn't have the access to ticket and not have manage_tickets ability, redirect to dashboard
					this.flashMessages.info(this.intl.t('fs.errors.generic_error'));
					openUrl(MODULE_URLS.dashboard);
					return;
				} else if(errors.includes(errStatus)) {
					this.flashMessages.danger(this.intl.t('fs.errors.not_allowed'));
					this.router.replaceWith('tickets.view');
				} else {
					this.flashMessages.danger(this.intl.t('fs.errors.generic_error'));
					this.router.replaceWith('tickets.view');
				}
			});
	}

	beforeModel() {
		// Clear old interfaceFormProperties hash whenever landing on a ticket details page
		// To avoid previously visited tickets API value to be set in current ticket
		this.marketplaceAdapter.clearMkpAdaterProperties();
	}
}
