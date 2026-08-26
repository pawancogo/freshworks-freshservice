import moment from 'moment';

const UTC_DATETIME_FORMAT = 'YYYY-MM-DDTHH:mm:00[Z]';
const LOCAL_DATETIME_FORMAT = 'YYYY-MM-DDTHH:mm:00.000';

const  setDefaultOffset = (date, timezone) => {
	let stdOffset = getOffset(timezone);
	return moment(date).locale('en').utcOffset(stdOffset, true).format();
}

const getOffset = (timezone) => {
	let janOffset = moment({M:0, d:1}).tz(timezone).utcOffset();
	let julOffset = moment({M:6, d:1}).tz(timezone).utcOffset();
	return Math.min(janOffset, julOffset);
}

// Method to convert any date time to UTC date time format
const convertTimeToUtc = (date, timezone) => {
	const stdOffset = getOffset(timezone);
	let prevDate, nextDate, dateinUTC;

	//If standard offset > 0, subtract standard offset to the passed date to get the date in passed timezone
	if(stdOffset > 0){
		prevDate = moment(date).subtract(1, 'days').subtract(stdOffset, 'minutes');
		nextDate = moment(date).add(1, 'days').subtract(stdOffset, 'minutes');

		dateinUTC = moment(date).subtract(stdOffset, 'minutes');
	//If standard offset < 0, add standard offset to the passed date to get the date in passed timezone.
	} else{
		prevDate = moment(date).subtract(1, 'days').add(-stdOffset, 'minutes');
		nextDate = moment(date).add(1, 'days').add(-stdOffset, 'minutes');

		dateinUTC = moment(date).add(-stdOffset, 'minutes');
	}
	//On day of DST change, even if you add/subtract the offset in the above condition for dateinUTC, it will still consider DST,
	//So to find out the exact day when dst change happens, the prev and next day are calculated and accordingly an extra hour is added
	// or subtracted from dateinUTC
	if(prevDate.format('HH:mm:ss') === nextDate.format('HH:mm:ss') && dateinUTC.format('HH:mm:ss') !== prevDate.format('HH:mm:ss')) {
		dateinUTC = stdOffset > 0 ? dateinUTC.subtract(60, 'minutes') : dateinUTC.add(60, 'minutes');
	}
	//locale en is added since , for arabic, hebrew lang moment returns date in arabic/hebrew, hence converting it to english
	return dateinUTC.locale('en').format(UTC_DATETIME_FORMAT);
}

//Method to convert UTC date time to passed timezone date time format
const convertUtcToLocalTime = (date, timezone) => {
	const stdOffset = getOffset(timezone);
	//locale en is added since , for arabic, hebrew lang moment returns date in arabic/hebrew, hence converting it to english
	return stdOffset > 0 ? moment(date).utc().add(stdOffset, 'minutes').locale('en').format(LOCAL_DATETIME_FORMAT) : moment(date).utc().subtract(-stdOffset, 'minutes').locale('en').format(LOCAL_DATETIME_FORMAT);
}

export { setDefaultOffset, getOffset, convertTimeToUtc, convertUtcToLocalTime, UTC_DATETIME_FORMAT }
