import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { htmlSafe } from '@ember/template';

const BULK_ACTION_ERROR_MAP = {
	'invalid_status': 'fs.employee_journeys.invalid_status_change',
	'access_denied': 'fs.employee_journeys.access_denied'
};

export default class OnbOfbRequestBulkActions extends Component {

	@service store;
	@service fetch;
	@service flashMessages;
	@service intl;
	@tracked showBulkFailureModel = false;
	@tracked failedRequestErrors = [];

	/**
	 * This method is used to format the error messages for the failed requests
	 * to get the corresponding error title and mapped with the failed error models
	 */
	formatErrorMessages(errors) {
		errors.forEach((error) => {
			error.title = this.intl.t(BULK_ACTION_ERROR_MAP[error.code]);
			error.failedRequests = error.ids.map((id) => {
				return this.store.peekRecord(this.args.module, id);
			});
			error.message = htmlSafe(error.message);
		});

		return errors;
	}

	/**
	 * 	This method is used to close or cancel multiple requests via bulk actions
	 *  On error we show a toast with error count to open the failed requests modal
	 */
	@action
	closeOrCancelRequest(requestType) {
		let isCloseRequest = requestType === "close";
		let url = '';
		let urlPrefix = this.args.module === 'onboarding-request' ? 'onboarding_requests' : 'offboarding_requests';

		if (isCloseRequest) {
			url = `${urlPrefix}/close_multiple`;
		} else {
			url = `${urlPrefix}/cancel_multiple`;
		}

		this.fetch.request(url, {
			method: 'POST',
			body: {
				ids: this.args.selectedRows.mapBy('id')
			}
		}).then(async (response) => {
			if (response?.errors?.length) {
				let messagesList = [];
				this.failedRequestErrors = this.formatErrorMessages(response?.errors || []);

				let errorKey = isCloseRequest ? 'close_request_error_msg' : 'cancel_request_error_msg';
				messagesList = [
					{
						link: {
							text: this.intl.t('fs.employee_journeys.failed_count', { count: response?.failed_count }),
							action: () =>  {
								this.showBulkFailureModel = true;
							},
						},
					},
					{
						text: this.intl.t(`fs.employee_journeys.${errorKey}`)
					},
				];

				this.flashMessages.clearMessages();
				this.flashMessages.danger(null, { messages: messagesList, sticky: true });
			} else {
				this.flashMessages.success(this.intl.t("fs.employee_journeys.request_status_update"));
			}
			await this.args.fetchModelContent.perform();
			this.args.resetSelectionCallback();
			this.args.closeConfirmation();
		}).catch(() => {
			this.flashMessages.danger(this.intl.t("fs.errors.something_went_wrong"));
			this.args.closeConfirmation();
		});
	}

}
