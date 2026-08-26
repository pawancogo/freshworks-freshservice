import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';
import { reads } from 'macro-decorators';

import TimeUtil from 'freshservice/utils/time-util';
import { handleException } from 'freshservice/utils/roles-utils'
import { SIGNED, AWAITING, DECLINED } from 'freshservice/constants/admin/document-templates/generate-document';

export default class SignatureStatusTableCellActivityComponent extends Component {
	@service intl;
	@service moment;
	@service dateTimeFormats;
	@service fetch;
	@service flashMessages;

	@reads('args.row') row;

	@tracked remainderSent;

	signed = SIGNED;
	declined = DECLINED;
	awaiting = AWAITING;

	get signedOn() {
		const signedAt = this.row.meta_info?.signed_at;
		return this.getDateTime(signedAt);
	}

	get rejectedOn() {
		const rejectedAt = this.row.meta_info?.declined_at;
		return this.getDateTime(rejectedAt);
	}

	get lastRemindedAt() {
		const lastRemindedAt = this.row.meta_info?.last_reminded_at;
		if(lastRemindedAt) {
			const dateValue = typeof lastRemindedAt === 'string' ? lastRemindedAt : (lastRemindedAt * 1000); // Convert date to milliseconds if it's in seconds
			return TimeUtil.formatRelativeTime(dateValue, this.moment, this.dateTimeFormats, this.intl);
		} else {
			return null;
		}
	}

	get disableSendReminder() {
		return this.row.disable_reminder || this.remainderSent;
	}

	constructor() {
		super(...arguments);
		this.remainderSent = false;
	}

	getDateTime(date) {
		const dateValue = typeof date === 'string' ? date : (date * 1000); // Convert date to milliseconds if it's in seconds
		const dateFormat = this.dateTimeFormats.getFormat["fullDateTimeAt"];
		return dateValue ? TimeUtil.formatDate(dateValue, dateFormat, this.moment) : '';
	}

	/**
	 * This action sends a reminder email to the signee
	 */
	@(task(function*(signee) {
		this.remainderSent = true;

		yield this.fetch.request(`catalog/requested_items/${this.args.context.id}/signature-requests/${signee.id}/remind`, {
			method: 'POST'
		}).then(() => {
			this.flashMessages.success(this.intl.t('fs.module_admin.document_templates.reminder_sent', { email: signee.email_id }));
		}).catch((e) => {
			handleException({
				errors: e.errors || [],
				fallbackLocaleKey: 'fs.errors.something_went_wrong',
				flashMessages: this.flashMessages,
				intl: this.intl
			});
			this.remainderSent = false;
		});
	}).drop()) sendReminder;
}
