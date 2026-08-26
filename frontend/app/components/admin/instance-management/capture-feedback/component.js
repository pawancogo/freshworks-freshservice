import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { task } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';
import { later } from '@ember/runloop';

const FEEDBACK_SUCCESS_SHOW_DURATION = 2000;

export default class InstanceManagementCaptureFeedbackComponent extends Component {
	@service flashMessages;
	@service intl;
	@service fetch;

	@tracked showFeedbackWidget;
	@tracked feedbackSubmitted = false;

	constructor() {
		super(...arguments);
		if (localStorage.getItem('sandbox-feedback-widget-open') && !localStorage.getItem('sandbox-feedback-widget-shown')) {
			this.toggleFeedback(true);
			localStorage.setItem('sandbox-feedback-widget-shown', true)
		}
	}

	@action
	toggleFeedback(isOpen) {
		this.showFeedbackWidget = isOpen;
	}

	@task(function* (feedbackMsg) {
		const payload = {
			feedback: { feedback_msg: feedbackMsg },
			module: 'Sandbox'
		};

		const options = {
			method: 'POST',
			body: payload
		};
		const url = '/capture-feedback';
		const isPublicUrl = true;

		try {
			yield this.fetch.request(url, options, isPublicUrl);
			this.feedbackSubmitted  = true;
			later(() => {
				this.feedbackSubmitted  = false;
				this.showFeedbackWidget = false
			}, FEEDBACK_SUCCESS_SHOW_DURATION);
		}
		catch {
			const errorMsg = this.intl.t('fs.errors.something_went_wrong');
			this.flashMessages.danger(errorMsg);
		}
	}).drop()
	submitFeedback
}
