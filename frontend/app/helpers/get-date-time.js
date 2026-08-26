import Helper from '@ember/component/helper';
import { inject as service } from '@ember/service';
import TimeUtil from 'freshservice/utils/time-util';
import { helpdeskDateFormats } from 'freshservice/constants/date-time';
import moment from 'moment';

const ALLOWED_FORMATS = ['fullDateTimeAt', 'dateTimeWithoutYearAt', 'dateTimeAtWithoutSecsAt', 'dateWithoutDay', 'fullDateWithoutTime', 'dateTimeAtWithoutDayFormatted', 'dateTimeWithoutSecsAt'];
const FORMATS_WITH_YEAR = ['fullDateWithoutTime', 'dateTimeAtWithoutDayFormatted', 'dateWithoutDay', 'dateTimeWithoutSecsAt'];

export default class GetDateTime extends Helper {
	@service moment;
	@service currentAccount;
	@service dateTimeFormats;

	compute(params) {
		let format;
		let formatDate = (params[2] === 'dateOnlyWithoutZone') ? TimeUtil.formatDateOnly : TimeUtil.formatDate;

		if (params[1] === 'accountDateFormat') {
			format = this.currentAccount.dateFormat;
			return formatDate(params[0], helpdeskDateFormats[format], this.moment);
		}

		if (params[1] === 'dateFormatWithoutOffset') {
			format = helpdeskDateFormats[this.currentAccount.dateFormat];
			return moment(params[0], params[2]).format(format);
		}

		if(params[1] === 'dateFromNow') {
			return TimeUtil.getRelativeDateFromNow(params[0], this.moment, (params[2] === 'noSuffix'));
		}

		// get passed format
		format = ALLOWED_FORMATS.includes(params[1]) ? params[1] : ALLOWED_FORMATS[1];
		format = this.dateTimeFormats.getFormat[format];

		// remove year from format if current year
		if(!FORMATS_WITH_YEAR.includes(params[1]))
			format = TimeUtil.isCurrentYear(params[0], this.moment) ? format.replace(' YYYY', '') : format;
		return formatDate(params[0], format, this.moment);
	}
}
