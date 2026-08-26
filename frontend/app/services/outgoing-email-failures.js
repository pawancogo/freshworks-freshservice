import Service from '@ember/service';
import { inject as service } from '@ember/service';
import { URLS } from 'freshservice/constants/ticket';
export default class OutgoingEmailsFailedService extends Service {

	@service intl;
	@service fetch;

	/**
	 * Makes a request to fetch the email failures
	 * @param {*} { moduleId, noteId }
	 * moduleId - Id should be provided for the module [ticket, change, release, problem].
	 * noteId - Conversation Id when conversation failure needs to be fetched.
	 * @return {Array} Array of failures from API response
	*/
	async getEmailFailures({ moduleId, noteId }) {
		let endpoint = this.intl.formatMessage(URLS.TICKET_EMAIL_FAILURES, { moduleId });
		if (noteId) {
			endpoint += `?note_id=${noteId}`;
		}
		let response = await this.fetch.request(endpoint);
		return response.email_failure_details;
	}

	/**
	 * Makes a request to fetch to dismiss email failures
	 * @param {*} { moduleId, failureIdList, noteId }
	 * moduleId - Id should be provided for the module [ticket, change, release, problem].
	 * noteId - Conversation Id when conversation failure needs to be fetched.
	 * failureIdList - List of failure Ids that will be dismissed.
	*/
	async dismissFailures({ moduleId, failureIdList, noteId }) {
		let endpoint = this.intl.formatMessage(URLS.DISMISS_TICKET_EMAIL_FAILURES, { moduleId });
		let failurePayload = {
			ids: failureIdList
		}
		if (noteId) {
			failurePayload['note_id'] = noteId;
		}
		await this.fetch.request(endpoint, {
			method: 'PUT',
			body: failurePayload
		});
	}

}
