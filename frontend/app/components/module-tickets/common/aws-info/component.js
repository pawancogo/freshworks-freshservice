import Component from '@glimmer/component';
import { action } from '@ember/object';
import { task } from 'ember-concurrency';
import { inject as service } from '@ember/service';
import {
	DROP_STATUS,
	RESUME_STATUS,
	ALERT_SVG_BY_ID,
	ALERT_TOOLTIP_BY_ID } from 'freshservice/constants/tickets/summary-constants';
import { TOOLTIP_DELAY } from 'freshservice/constants/common/approvals';

export default class ModuleTicketsCommonAwsInfoComponent extends Component {
	@service intl;
	@service fetch;
	@service flashMessages;

	tooltipDelay = TOOLTIP_DELAY;

	get model() {
		return this.args.model;
	}

	get slaSummary() {
		return this.args.renderingLocation === "summary";
	}

	get awsNotificationStatus() {
		return parseInt(this.args.awsNotificationStatus);
	}

	get svgIcon() {
		return ALERT_SVG_BY_ID[this.awsNotificationStatus];
	}

	get tooltipText() {
		return ALERT_TOOLTIP_BY_ID[this.awsNotificationStatus];
	}

	get isDropStatus() {
		return this.awsNotificationStatus === DROP_STATUS;
	}

	get isResumeStatus() {
		return this.awsNotificationStatus === RESUME_STATUS;
	}

	@task(function* () {
		yield this.model.recordNotifications().then(() => {
			this.args.updateAwsNotificationStatusCallback(DROP_STATUS);
		}).catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		});
	}).drop()
	recordNotificationsTask;

	@task(function* () {
		yield this.model.dropNotifications().then(() => {
			this.args.updateAwsNotificationStatusCallback(RESUME_STATUS);
		}).catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		});
	}).drop()
	dropNotificationsTask;

	@action
	swapNotification() {
		if(this.awsNotificationStatus === DROP_STATUS) {
			this.dropNotificationsTask.perform();
		} else if(this.awsNotificationStatus === RESUME_STATUS) {
			this.recordNotificationsTask.perform();
		}
	}
}
