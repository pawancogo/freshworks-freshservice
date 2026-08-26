import Model, { attr, belongsTo } from '@ember-data/model';
import { getStatusType } from 'freshservice/constants/employees/common';
import { memberAction } from 'ember-api-actions';
import { loc } from '@ember/string';
import TimeUtil from 'freshservice/utils/time-util';
import OnboardingModuleConfig from 'freshservice/constants/employees/onboarding/module-config';

export default class OnboardingRequestModel extends Model {

	@attr('string') subject;
	@attr('number') status;
	@attr('string') statusName;
	@attr('date') createdAt;

	@attr('raw', {
		defaultValue() {
			return {}
		}
	}) customFields;

	@attr('raw', {
		defaultValue() {
			[]
		}
	}) stakeholdersInfo;

	@attr('raw', {
		defaultValue() {
			return {}
		}
	}) parentTicket;

	@belongsTo('user', { async: false }) initiator;

	get statusType() {
		return getStatusType(this.status);
	}

	get sinceDays() {
		return TimeUtil.getDiffFromNowAsDays(this.createdAt);
	}

	get showPageUrl() {
		if (this.parentTicket && this.parentTicket.display_id) {
			return `a/tickets/${this.parentTicket.display_id}`;
		}

		return this.supportPageLink;
	}

	get supportPageLink() {
		return loc(OnboardingModuleConfig.MODULE_CONFIG.showPageUrl, [this.id]);
	}

	sendReminder = memberAction({
		path: 'send_reminder',
		type: 'post'
	})

	cancelRequest = memberAction({
		path: 'cancel',
		type: 'put'
	});

	closeRequest = memberAction({
		path: 'close',
		type: 'put'
	});

}
