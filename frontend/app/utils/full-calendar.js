import moment from 'moment';
import TimeUtil from 'freshservice/utils/time-util';
/**
 * Class is to create a namedTimeZonedImpl
 * similar to https://github.com/fullcalendar/fullcalendar/tree/master/packages/moment-timezone
 * since app already uses the timezone, will use app moment and timezone to plot the events correctly
 */
class FullCalendarMomentTimezone {
	constructor(timeZoneName) {
		this.timeZoneName = timeZoneName;
	}
	offsetForArray(a) {
    return moment.tz(a, this.timeZoneName).utcOffset()
  }

  timestampToArray(ms){
    return moment.tz(ms, this.timeZoneName).toArray()
  }
}

const FULL_DAY_EVENT_HOUR = 24;
/**
 * Method to create the plugin of namedTimezone for moment
 * @param { Object } commonModule dynamic loaded lib for @fullcalendar/common
 * @returns { Object } created plugins to use in the fullcalendar
 */
const createNamedTimeZonePlugin = (commonModule) => {
	return commonModule.createPlugin({
		namedTimeZonedImpl: FullCalendarMomentTimezone
	});
}

/**
 * method to compare if hours are equal for two moment dates
 * @param {Moment} date1
 * @param {Moment} date2
 * @returns { Boolean }
 */
const isHourEqual = (date1, date2) => {
	return date1.get('hour') === date2.get('hour')
}

/**
 * method to compare if minutes are equal for two moment dates
 * @param {Moment} date1
 * @param {Moment} date2
 * @returns { Boolean }
 */
const isMinuteEqual = (date1, date2) => {
	return date1.get('minute') === date2.get('minute')
}

/**
 * method to check if date is start of the day.
 * Eg: 03-06-2022T00:00:00
 * @param {Object | Moment } date
 * @returns { Boolean }
 */
const isEventStartOfTheDay = (date) => {
	if(date) {
		date = moment.isMoment(date) ? date : moment(date);
		let clonedDate = date.clone().startOf('day');
		return isHourEqual(date, clonedDate) && isMinuteEqual(date, clonedDate);
	}
	return false;
}

/**
 * method to check if date is end of the .
 * Eg: 03-06-2022T23:59:00
 * @param {Object | Moment } date
 * @returns { Boolean }
 */
const isEventEndOfTheDay = (date) => {
	if(date) {
		date = moment.isMoment(date) ? date : moment(date);
		let clonedDate = date.clone().endOf('day');
		return isHourEqual(date, clonedDate) && isMinuteEqual(date, clonedDate);
	}
	return false;
}

/**
 * Method to check if duration of start and end date is greater or equal 24hr
 * @param {date} startDate
 * @param {date} endDate
 * @returns { Boolean}
 */
const isEventDurationMoreThan24hr = (startDate, endDate) => {
	if (startDate && endDate) {
		let timeDiff = moment(endDate).diff(moment(startDate));
		return TimeUtil.getHoursFromTimeString(timeDiff) >= FULL_DAY_EVENT_HOUR;
	}
	return false;
}

/**
 * Method to return the array of multiday part events.
 * eg:
 **---------------------*---------------------*---------------------------------------------------------*
  | start               *    end              *  events with start and end date                         *
  | --------------------*---------------------*---------------------------------------------------------*
  | 03-06-2022 00:00AM  | 07-06-2022 11:59PM  | 1. 03-06-2022 00:00AM - 07-06-2022 11:59PM allDay: true |
  |-----------------------------------------------------------------------------------------------------|
  | 03-06-2022 00:00AM  | 07-06-2022 10:00AM  | 1. 03-06-2022 00:00AM - 06-06-2022 11:59PM allDay: true |
	|																						| 2. 07-06-2022 00:00AM - 07-06-2022 10:00AM allDay: false|
  |-----------------------------------------------------------------------------------------------------|
  | 03-06-2022 09:00AM  | 07-06-2022 11:59PM  | 1. 03-06-2022 09:00AM - 03-06-2022 11:59PM allDay: false|
	|																						| 2. 04-06-2022 00:00AM - 07-06-2022 11:59PM allDay: true	|
	|-----------------------------------------------------------------------------------------------------|
  | 03-06-2022 09:00AM  | 07-06-2022 10:00AM  | 1. 03-06-2022 09:00AM - 03-06-2022 11:59PM allDay: false|
	|																						| 2. 04-06-2022 00:00AM - 06-06-2022 11:59PM allDay: true	|
	|																			      | 3. 07-06-2022 00:00AM - 07-06-2022 10:00AM allDay: false|
  |-----------------------------------------------------------------------------------------------------

 * @param {Moment} start date of the event
 * @param {Moment} end  date of the event
 * @returns { Array } of multiday part events
 */
const createMulitdayEvents = (start, end) => {
	// for all day event, end date are exclusive
	// for that adding one day, when end date time is end of the day (12: 59 PM), to plot the event
	// https://fullcalendar.io/docs/event-object

	if(isEventStartOfTheDay(start)) {
		if(isEventEndOfTheDay(end)) {
			// when events are start on beginning of the day and end on end of the day.
			return [{ start: start.toISOString(), end: end.startOf('day').add(1, 'days').toISOString(), allDay: true }];
		} else {
			// start on beginning of the day, and end on any time in end date
			return [
				{ start: start.toISOString(), end: end.clone().startOf('day').toISOString(), allDay: true },
				{ start: end.clone().startOf('day').toISOString(), end: end.toISOString(), allDay: false }
			];
		}
	} else if (isEventEndOfTheDay(end)) {
		// end on end of the day, start on any time of start date.
		return [
			{ start: start.toISOString(), end: start.clone().endOf('day').toISOString(), allDay: false},
			{ start: start.clone().startOf('day').add(1, 'days').toISOString(), end: end.add(1, 'days').toISOString(), allDay: true}
		];
	} else {
		// start on any time of the start date and end on any time in end date.
		let distrubuteEvents = [
			{ start: start.toISOString(), end: start.clone().endOf('day').toISOString(), allDay: false },
			{ start: end.clone().startOf('day').toISOString(), end: end.toISOString(), allDay: false},
		];
		// if event start on day and and duration of the event is more than 24 hr
		if (isEventDurationMoreThan24hr(start.clone().startOf('day').add(1, 'days').toISOString(), end.toISOString())) {
			distrubuteEvents.push({ start: start.clone().startOf('day').add(1, 'days').toISOString(), end: end.clone().startOf('day').toISOString(), allDay: true });
		}
		return distrubuteEvents;
	}
}


export {
	createNamedTimeZonePlugin,
	isEventStartOfTheDay,
	isEventEndOfTheDay,
	createMulitdayEvents,
	isEventDurationMoreThan24hr
}
