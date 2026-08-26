import moment from 'moment';
import { timeZoneMap, localeMap, timeZone as TIMEZONE } from 'freshservice/constants/date-time';
import { invertObject, pad } from "freshservice/utils/common";
import { isPresent } from '@ember/utils';

// TODO: Unused methods to be removed later
let TimeUtil = {
	getDateOnly(date, momentService) {
		return momentService.moment(date).locale('en').format('YYYY-MM-DD');
	},

	getISOFormat({ date, momentService = null, timeZone, utc = false }) {
		if(typeof date === 'string' && date.length === 10) {
			let zoneValue = isPresent(timeZone) ? moment.tz(date, 'YYYY-MM-DD', timeZone) : momentService.moment(date, 'YYYY-MM-DD');
			date = `${date}T${zoneValue.startOf('day').format().split('T')[1]}`;
		}

		if(isPresent(timeZone)) {
			return utc ? moment.tz(date, timeZone).toISOString() : moment.tz(date, timeZone).format();
		}
		return utc ? momentService.moment(date).toISOString(): momentService.moment(date).format();
	},

	// getEndDate(dateType, momentService) {
	// 	// not being used anywhere
	// 	let momt = momentService ? momentService.moment() : moment();
	// 	switch (dateType) {
	// 		case 'today':
	// 			return momt.endOf('day').valueOf();
	// 		case 'tomorrow':
	// 			return momt.add(1, 'd').endOf('day').valueOf();
	// 		case 'week':
	// 			return momt.endOf('week').valueOf();
	// 		case 'nextweek':
	// 			return momt.add(1, 'w').endOf('week').valueOf();
	// 		case 'thismonth':
	// 			return momt.endOf('month').valueOf();
	// 		default:
	// 			return momt.valueOf();
	// 	}
	// },

	// serializeDateForCalendar(date, momentService) {
	// 	// not being used anywhere
	// 	if (!date) {
	// 		return date;
	// 	}
	// 	let mD = momentService.moment(date);
	// 	let tD = new Date(mD.year(), mD.month(), mD.date(), mD.hours(), mD.minutes(), mD.seconds(), mD.milliseconds());
	// 	return tD;
	// },

	// deSerializeDateFromCalendar(date, momentService) {
	// 	// not being used anywhere
	// 	if (!date) {
	// 		return date;
	// 	}
	// 	let mD = momentService.moment();
	// 	mD.year(date.getFullYear());
	// 	mD.month(date.getMonth());
	// 	mD.date(date.getDate());
	// 	mD.hours(date.getHours());
	// 	mD.minutes(date.getMinutes());
	// 	mD.seconds(date.getSeconds());
	// 	mD.milliseconds(date.getMilliseconds());
	// 	return mD.toDate();
	// },

	// getISOStringWithTime(selectedDate, selectedTime, momentService, timeZone) {
	// 	// not being used anywhere
	//   let date = selectedDate.toDate();
	//   let time = selectedTime.toDate();
	//   let mD = isPresent(timeZone) ? moment.tz(timeZone) : momentService.moment();
	//   // date data from date moment object
	//   mD.year(date.getFullYear());
	//   mD.month(date.getMonth());
	//   mD.date(date.getDate());
	//   // time data from time moment object
	//   mD.hours(time.getHours());
	//   mD.minutes(time.getMinutes());
	//   mD.seconds(time.getSeconds());
	//   mD.milliseconds(time.getMilliseconds());

	//   return mD.locale('en').toISOString();
	// },

	// toTwentyFourHrFormat(timeString) {
	// 	// not being used anywhere
	//   let time = moment(timeString, ['HH:mm', 'hh:mm A']);
	//   return compare(time.format('HH:mm'), 'Invalid date') === 0 ? moment() : time;
	// },

	isCurrentYear(date, momentService) {
		return momentService.moment(date).isSame(momentService.moment().toDate(), 'year');
	},

	getMappedTimeZone(timeZoneString) {
		let timeZoneMapped = timeZoneMap[timeZoneString];
		return timeZoneMapped || timeZoneString;
	},

	// Converts actual locale into moment specific locale
	// ex: 'cy-gb' --> 'cy'
	getMappedTimeLocales(localeStr) {
		let timeLocaleMapped = localeMap[localeStr];
		return timeLocaleMapped || localeStr;
	},

	// Converts moment specific locales into actual locales
	// ex: 'cy' --> 'cy-gb'
	getActualTimeLocales(_localeMap = invertObject(localeMap), mappedLocaleStr) {
		let actualTimeLocale = _localeMap[mappedLocaleStr];
		return actualTimeLocale || mappedLocaleStr;
	},

	formatDate(date, format, momentService) {
		return momentService.moment(date).format(format);
	},

	formatDateOnly(date, format, momentService) {
		return momentService.moment(new Date(date)).utcOffset(0, false).format(format);
	},

	daysFromNow(date, momentService) {
		let givenDate = momentService.moment(date).startOf('day');
		let today = momentService.moment().startOf('day');

		return Math.abs(givenDate.diff(today, 'days'));
	},

	// 'about 1 hour ago'
	getRelativeDateFromNow(date, momentService, noSuffix = false) {
		return momentService.moment(date).fromNow(noSuffix);
	},

	getRelativeCalenderDate(date, momentService) {
		return momentService.moment(date).calendar();
	},

	// 'in 12 days'
	getRelativeDateToNow(date, momentService, noPrefix = false) {
		return momentService.moment(date).fromNow(noPrefix);
	},

	isPastDate(date) {
		return moment(date).isBefore(moment(new Date()), 'day');
	},

	// Returns from and to year for the specified duration
	// { "startYear": 2015, "endYear": 2026 }
	// avoid using this util use minDate & maxDate
	getStartEndYear(before = 5, after = 5) {
		let currentYear = new Date().getFullYear();
		return {
			"startYear": currentYear - before,
			"endYear": currentYear + after
		}
	},

	// Returns padded hours and minutes of passed date string
	// dateTimeString -> "2021-03-31T04:45"
	// resp -> "04:45"
	// extractTimeUptoMins(dateTimeString) {
	// 	// not being used anywhere
	// 	dateTimeString = isBlank(dateTimeString) ? '' : dateTimeString.split('.')[0];
	// 	if (isBlank(dateTimeString))
	// 		return '';
	// 	let token = dateTimeString.split('T');
	// 	if (token.length !== 2)
	// 		return '';
	// 	let [hrs, mins,] = token[1].split(':');
	// 	return (isBlank(hrs) || isBlank(mins)) ? '' : `${pad(hrs)}:${pad(mins)}`;
	// },

	//Ex: For non_US : 'Sat, 29 May 4:14 PM' || 'Sat, 29 May 2012 4:14 PM'
	getAbsoluteDateTextWithoutSecs(date, momentService, dateTimeFormatService) {
		let sameYear = this.isCurrentYear(date, momentService);
		let formatName = sameYear ? 'dateTimeWithoutYearAndSecsAt' : 'dateTimeAtWithoutSecsAt';
		let format = dateTimeFormatService.getFormat[formatName];
		return this.formatDate(date, format, momentService);
	},
	convertStringToHours(input = '') {
		if (!input) return 0;
		let time = input.split(':').length > 0 ? input.split(':') : input.split('.');
		const [hours, minutes] = time;
		time = ((+hours) * 60 * 60 + (+minutes?minutes:0) * 60);
		time = ((time / 60) / 60);
		time = time.toFixed(2);
		return isNaN(time) ? 0 : parseFloat(time);
	},
	convertStringToMinutes(input = '') {
		if (!input) return 0;
		let time = input.split(':').length > 0 ? input.split(':') : input.split('.');
		const [hours, minutes] = time;
		time = ((+hours) * 60 * 60 + (+minutes?minutes:0) * 60);
		time = (time / 60);
		time = time.toFixed(2);
		return isNaN(time) ? 0 : parseFloat(time);
	},

	// checks 'selectedDate' is exactly 'valueNumber' days ago, returns {boolean}
	checkExactlyAgo(selectedDate, valueNumber) {
		const computedDate = moment().startOf('day').subtract(valueNumber, 'd');
		return computedDate.isSame(selectedDate.startOf('day'));
	},

	// checks 'selectedDate' is exactly 'valueNumber' days away, returns {boolean}
	checkExactlyAway(selectedDate, valueNumber) {
		const computedDate = moment().startOf('day').add(valueNumber, 'd');
		return computedDate.isSame(selectedDate.startOf('day'));
	},

	getSecondsFromTimeString(timeString) {
		return moment.duration(timeString).asSeconds();
	},

	getTimeStringFromSeconds(timeInSecs) {
		const momentObj = moment.duration(timeInSecs, 'seconds');

		const hours = Math.floor(momentObj.asHours()).toString();
		const mins = momentObj.minutes().toString();

		return `${pad(hours)}:${pad(mins)}`;
	},

	getDiffFromNowAsDays(date) {
		return moment(new Date()).diff(date, 'days');
	},

	// using moment package since we need to use duration api's
	getDiffFromNowAsSeconds(date) {
		return moment(new Date()).diff(date, 'seconds');
	},

	// using moment package since we need to use duration api's
	getSecsFromDecimalTime(decimalHours) {
		const momentObj = moment.duration(decimalHours, 'hours');

		return momentObj.asSeconds().toString();
	},

	// converts given time string to decimal value in hours
	getDecimalTimeFromTimeString(timeString) {
		const momentObj = moment.duration(timeString, 'hours');
		return momentObj?.asHours().toFixed(2);
	},

	// checks 'selectedDate' is atleast 'valueNumber' days ago, returns {boolean}
	checkAtleastAgo(selectedDate, valueNumber) {
		const computedDate = moment().startOf('day').subtract(valueNumber, 'd');
		return (
			computedDate.isSame(selectedDate.startOf('day')) ||
			selectedDate.isBefore(computedDate.startOf('day'))
		);
	},

	// checks 'selectedDate' is atleast 'valueNumber' days away, returns {boolean}
	checkAtleastAway(selectedDate, valueNumber) {
	    const computedDate = moment().startOf('day').add(valueNumber, 'd');
	    return (
	        computedDate.isSame(selectedDate.startOf('day')) ||
	            selectedDate.isAfter(computedDate.startOf('day'))
	    );
	},

	getHoursFromTimeString(timeString) {
		return moment.duration(timeString).asHours();
	},
	/*
	 It helps us to display time in shorthand format (days, hours into d,h etc..)
	 eg: 2 hours 56 minutes = 2h 56m
	 eg: 2 weeks 12 days = 2w 12d
	*/
	getShorthandTimeDiff(start, end) {
		let ms = end.diff(start);
		let duration = moment.duration(ms);
		let count = 1, result = '', key;

		let durationObj = {
			'y': duration.years(),
			'mon': duration.months(),
			'w': duration.weeks(),
			'd': duration.days() % 7, // Because duration shows days in range of 0 - 30, so mod 7 will update days in range of 0 - 7.
			'h': duration.hours(),
			'm': duration.minutes(),
			's': duration.seconds()
		}

		for (key in durationObj) {
			if (durationObj[key] && count <= 2) { // 2 ---> first n values in the duration object
				result += `${durationObj[key]}${key} `;
				count += 1;
			}
		}

		return result;
	},

	/**
	 * Whenever the date is available without time and timezone information,
	 * this function will be adding the starting time (00:00) and the time zone format
	*/
	getStandardDate({ date, momentService }) {
		return (typeof date === 'string' && date.length === 10) ? this.getISOFormat({ date, momentService }) : date;
	},

	/**
	 *
	 * @param {string} _timezone
	 * @returns {string}
	 */
	getTimeZoneDetails(_timezone) {
		return TIMEZONE.find((tz) => tz.value === _timezone)?.name;
	},

	generateAllDaysInMonth(momentService, month) {
		const daysInMonth = momentService.moment().month(month).daysInMonth();
		let allDaysInMonth = []

		for (let day = 1; day <= daysInMonth; day++) {
			allDaysInMonth.push({
				id: day.toString(),
				label:  momentService.moment().month(month).date(day).format('Do')
			});
		}

		return allDaysInMonth;
	},

	/**
	 * Format the relative time based on how long ago the given date was:
	 * 
	 * - < 5 minutes: "Just now"
	 * - < 60 minutes: "X min ago"
	 * - < 24 hours: "X hours ago"
	 * - < 48 hours: "Yesterday at <time>"
	 * - >= 48 hours: "<date> at <time>"
	 *
	 * @param {string|Date|number} dateTime - The date-time to format. Can be a string, Date object, or timestamp.
	 * @param {Object} momentService - A service providing moment.js functionality.
	 * @param {Object} dateTimeFormatService - A service providing date-time format configurations.
	 * @param {Object} intl - An internationalization service for translating strings.
	 * @returns {string} A formatted relative time string. Returns an empty string if the input dateTime is invalid.
	 *
	 * @example
	 * // Assuming current time is 2023-03-15T12:00:00Z
	 * formatRelativeTime('2023-03-15T11:59:00Z', momentService, dateTimeFormatService, intl);
	 * // Output: "Just now"
	 */
	formatRelativeTime(dateTime, momentService, dateTimeFormatService, intl) {
		const time = momentService.moment(dateTime);
		const now = momentService.moment();
		const diffInMinutes = now.diff(time, 'minutes');
		const diffInHours = now.diff(time, 'hours');
		const timeWithHourMinFormat = dateTimeFormatService.getFormat['timeWithHourMin'];
		const dateWithoutDayFormat = dateTimeFormatService.getFormat['dateWithoutDay'];

		if (diffInMinutes < 5) {
			return intl.t('fs.common.date.just_now');
		} else if (diffInMinutes < 60) {
			return intl.t('fs.common.date.minutes_ago', { minutes: diffInMinutes });
		} else if (diffInHours < 24) {
			return diffInHours === 1 ? intl.t('fs.common.date.hour_ago', { hour: diffInHours }) : intl.t('fs.common.date.hours_ago', { hours: diffInHours });
		} else if (diffInHours < 48) {
			return intl.t('fs.common.date.yesterday_at', { time: time.format(timeWithHourMinFormat) });
		} else {
			return intl.t('fs.common.date.date_at_time', { date: time.format(dateWithoutDayFormat), time: time.format(timeWithHourMinFormat) });
		}
	}

};

export default TimeUtil;
