import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
import { action } from '@ember/object';
import { later } from '@ember/runloop';

const FEEDBACK_SUBJECT = '[OnCall Management]: ';
const FEEDBACK_MAIL_TYPE = 'OnCall Management Feedback';

export default class FeedbackWidgetComponent extends Component {
	@tracked showFeedbackWidget = false;
	@tracked feedbackSubmitted = false;

	@service fetch;
	@service flashMessages;
	@service intl;

	get right() {
		return this.args.right !== undefined ? this.args.right : '360';
	}

	get top() {
		return this.args.top !== undefined ? this.args.top : '60';
	}

	get msgMaxLength() {
		return this.args.msgMaxLength !== undefined ? this.args.msgMaxLength : '2000';
	}

	@task(function* (feedbackMsg) {
		const options = {
			method: 'POST',
			body: {
				feedback_msg: feedbackMsg,
				feedback_subject: FEEDBACK_SUBJECT,
				feedback_mail_type: FEEDBACK_MAIL_TYPE
			}
		};
		const url = '/feedback', isPublicUrl = true;

		try {
			yield this.fetch.request(url, options, isPublicUrl);
			this.feedbackSubmitted = true;
			later(() => {
				this.feedbackSubmitted = false;
				this.showFeedbackWidget = false;
			}, 2000);
		}
		catch {
			const errorMsg = this.intl.t('fs.errors.something_went_wrong');
			this.flashMessages.danger(errorMsg);
		}
	}).drop()
	submitFeedback;

	@action
	toggleFeedback(isOpen) {
		this.showFeedbackWidget = isOpen;
	}
}
