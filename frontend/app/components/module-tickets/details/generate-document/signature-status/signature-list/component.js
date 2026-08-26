import Component from '@glimmer/component';
import { reads } from 'macro-decorators';
import { inject as service } from '@ember/service';

import TimeUtil from 'freshservice/utils/time-util';
import { USERS_PAGE_URL } from 'freshservice/constants/admin/document-templates/generate-document';

export default class SignatureStatusListComponent extends Component {

	@service dateTimeFormats;
	@service moment;

	@reads('args.signatureMeta') signatureMeta;
	@reads('args.activeDocument') activeDocument;

	get isSignatureCancelledOrExpired() {
		return this.signatureMeta.signatureCancelled || this.signatureMeta.signatureExpired;
	}

	get showSignatureError() {
		return this.isSignatureCancelledOrExpired || this.signatureMeta.signatureDeclined;
	}

	get signatureExpiredAt() {
		const expiredAt = this.activeDocument.expired_at;
		return this.getFormattedDateTime(expiredAt);
	}

	get signatureCancelled() {
		const cancelledBy = this.activeDocument.cancelled_by;
		return {
			at: this.getFormattedDateTime(this.activeDocument.cancelled_at),
			by: cancelledBy.name,
			url: `${USERS_PAGE_URL}${cancelledBy.id}`
		};
	}

	getFormattedDateTime(dateTime) {
		const dateTimeValue = typeof dateTime === 'string' ? dateTime : (dateTime * 1000); // Convert date to milliseconds if it's in seconds
		return dateTimeValue ? TimeUtil.formatDate(dateTimeValue, this.dateTimeFormats.getFormat['dateTimeAtWithoutDayFormattedAt'], this.moment) : '';
	}

}
