import Service, { inject as service } from '@ember/service';

/**
 * Service for tracking Post-Incident Report (PIR) metrics
 * Handles logging of PIR suggested response acceptance events
 */
export default class PostIncidentReportMetricsService extends Service {
	@service currentAccount;
	@service('freddy.addon') freddyAddons;

	/**
	 * Track PIR suggested response acceptance metrics
	 * Sends event when a Freddy-generated PIR is accepted/saved
	 * @param {string} ticketDisplayId - The display ID of the ticket
	 */
	trackPirSuggestedResponseAccepted(ticketDisplayId) {
		const payload = {
			ticket_id: ticketDisplayId,
			feature_name: 'freddy_pir',
			event_type: 'click',
			metric_type: 'suggested_response_accepted'
		};
		this.freddyAddons.logMetricsApi.perform({ path: '/freddy_pir/click', payload });
	}
}
