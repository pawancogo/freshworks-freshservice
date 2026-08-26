import Service from '@ember/service';
import { inject as service } from '@ember/service';
import { computed } from '@ember/object';
import { dateFormats, dateFormatTypes } from 'freshservice/constants/date-time';

export default class DateTimeFormatsService extends Service {
	@service intl;
	@service currentUser;
	@service currentAccount;

	/**
	 * getFormat
	 *
	 * @public
	 * @description Returns an object containing the date time format strings
	 * based on the current account's date and time format.
	 * @returns dateTimeFormats
	 */
	@computed('currentAccount.{dateFormat,timeFormat}', 'currentUser.timeFormat')
	get getFormat() {
		let accountDateFormat = this.currentAccount.dateFormat || "1";      												// default: non_us
		let timeFormat = this.currentUser.timeFormat || this.currentAccount.timeFormat || "12h";    // default: 12h

		let formats = dateFormatTypes[dateFormats[accountDateFormat]];
		let collectStrings = (acc, format) => {
			let atFormatString = formats[format][timeFormat];
			acc[format] = atFormatString;
			return acc;
		};

		let dateTimeFormats = Object.keys(formats).reduce(collectStrings, {});

		return dateTimeFormats;
	}
}
