import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import moment from 'moment';
import TimeUtil from 'freshservice/utils/time-util';
import { setupTranslations } from 'freshservice/tests/lib/intl';

module('Unit | Utility | time-util', function(hooks) {
	setupTest(hooks);
	setupTranslations(hooks);

	let service, dateTimeFormatService;
	hooks.beforeEach(function() {
		service = this.owner.lookup('service:moment');
		dateTimeFormatService = this.owner.lookup('service:dateTimeFormats');
	})

	test('getDateOnly() returns the date only', function(assert) {
		const date = new Date(2024, 0, 1); // January 1, 2024
		const result = TimeUtil.getDateOnly(date, service);

		assert.strictEqual(result, '2024-01-01', 'Date only is extracted correctly');
	});

	test('getISOFormat() returns the ISO format with UTC time zone', function(assert) {
		const date = new Date();
		const expected = date.toISOString();

		const result = TimeUtil.getISOFormat({ date, utc: true, momentService: service });

		assert.strictEqual(result, expected, 'ISO format with UTC time zone is returned');
	});

	test('getISOFormat() returns the ISO format with custom time zone', function(assert) {
		const date = new Date();
		const timeZone = 'Asia/Kolkata';
		const expected = moment.tz(date, timeZone).format();

		const result = TimeUtil.getISOFormat({ date, timeZone, momentService: service });

		assert.strictEqual(result, expected, 'ISO format with custom time zone is returned');
	});

	test('getISOFormat() returns the ISO format with custom time zone and UTC', function(assert) {
		const date = new Date();
		const timeZone = 'Asia/Kolkata';
		const expected = moment.tz(date, timeZone).toISOString();

		const result = TimeUtil.getISOFormat({ date, timeZone, utc: true, momentService: service });

		assert.strictEqual(result, expected, 'ISO format with custom time zone and UTC is returned');
	});

	test('getISOFormat() returns the ISO format for date string', function(assert) {
		const date = new Date();
		const dateString = moment(date).format('YYYY-MM-DD');
		const expected = moment(dateString).format('YYYY-MM-DDTHH:mm:ssZ');

		const result = TimeUtil.getISOFormat({ date: dateString, momentService: service });

		assert.strictEqual(result, expected, 'ISO format for date string is returned');
	});

	test('getISOFormat() returns the ISO format for date string with custom time zone', function(assert) {
		const dateString = '2024-01-01';
		const timeZone = 'Asia/Kolkata';
		const expected = '2024-01-01T00:00:00+05:30'; // Kolkata time is 5 hours 30 minutes ahead of UTC

		const result = TimeUtil.getISOFormat({ date: dateString, timeZone, momentService: service });

		assert.strictEqual(result, expected, 'ISO format for date string with custom time zone is returned');
	});

	test('isCurrentYear() returns true if the date is in the current year', function(assert) {
		const currentDate = moment().startOf('year').toDate(); // January 1st of the current year
		const dateInCurrentYear = moment(currentDate).toDate();
		const result = TimeUtil.isCurrentYear(dateInCurrentYear, service);
		assert.ok(result, 'Returns true for date in the current year');
	});

	test('isCurrentYear() returns false if the date is not in the current year', function(assert) {
		const previousYearDate = moment().subtract(1, 'year').toDate();
		const result = TimeUtil.isCurrentYear(previousYearDate, service);
		assert.notOk(result, 'Returns false for date not in the current year');
	});

	test('formatDate() formats date correctly', function(assert) {
		const date = new Date(2024, 0, 1); // January 1, 2024
		const format = 'YYYY-MM-DD';

		const result = TimeUtil.formatDate(date, format, service);

		assert.strictEqual(result, '2024-01-01', 'Date is formatted using momentService');
	});

	test('formatDateOnly() formats date correctly', function(assert) {
		const date = new Date(2024, 0, 1); // January 1, 2024
		const format = 'YYYY-MM-DD';
		const expected = moment(new Date(2024, 0, 1)).utc().format("YYYY-MM-DD");
		const result = TimeUtil.formatDateOnly(date, format, service);

		assert.strictEqual(result, expected, 'Date is formatted using momentService');
	});

	test('daysFromNow() calculates the number of days from the given date to today', function(assert) {
		const date = moment().subtract(5, 'days').toDate(); // Create a date 5 days ago
		const result = TimeUtil.daysFromNow(date, service);
		assert.strictEqual(result, 5, 'Correct number of days calculated');
	});

	test('daysFromNow() returns 0 if the given date is today', function(assert) {
		const date = moment().toDate();
		const result = TimeUtil.daysFromNow(date, service);
		assert.strictEqual(result, 0, 'Returns 0 for today\'s date');
	});

	test('daysFromNow() returns the correct number of days if the given date is in the future', function(assert) {
		// Create a date 3 days from now
		const date = moment().add(3, 'days').toDate();
		const result = TimeUtil.daysFromNow(date, service);
		assert.strictEqual(result, 3, 'Correct number of days calculated for future date');
	});

	test('getRelativeDateFromNow() returns correct relative date', function(assert) {
		const date = moment().subtract(1, 'hour').toDate(); // 1 hour ago
		const expected = 'an hour ago';
		const result = TimeUtil.getRelativeDateFromNow(date, service);
		assert.strictEqual(result, expected, 'Correct relative date is returned');
	});

	test('getRelativeCalenderDate() returns correct relative calendar date', function(assert) {
		const date = moment().add(1, 'day'); // Tomorrow
		const expected = date.calendar();
		const result = TimeUtil.getRelativeCalenderDate(date.toDate(), service);
		assert.strictEqual(result, expected, 'Correct relative calendar date is returned');
	});

	test('getRelativeDateToNow() returns correct relative date', function(assert) {
		const date = moment().add(3, 'days').toDate();
		const expected = 'in 3 days';
		const result = TimeUtil.getRelativeDateToNow(date, service);
		assert.strictEqual(result, expected, 'Correct relative date is returned');
	});

	test('isPastDate() returns true for past date', function(assert) {
		const pastDate = moment().subtract(1, 'day').toDate();
		const result = TimeUtil.isPastDate(pastDate);
		assert.true(result, 'True is returned for past date');
	});

	test('isPastDate() returns false for future date', function(assert) {
		const pastDate = moment().add(1, 'day').toDate();
		const result = TimeUtil.isPastDate(pastDate);
		assert.false(result, 'True is returned for past date');
	});

	test('convertStringToHours() returns correct value', function(assert) {
		const input = '2:30';
		const expected = 2.5;
		const result = TimeUtil.convertStringToHours(input);
		assert.strictEqual(result, expected, 'Correct hours value is returned');
	});

	test('convertStringToMinutes() returns correct value', function(assert) {
		const input = '2:30';
		const expected = 150;
		const result = TimeUtil.convertStringToMinutes(input);
		assert.strictEqual(result, expected, 'Correct minutes value is returned');
	});

	test('checkExactlyAgo() returns true for exactly n days ago', function(assert) {
		const selectedDate = moment().startOf('day').subtract(2, 'days');
		const valueNumber = 2;
		const result = TimeUtil.checkExactlyAgo(selectedDate, valueNumber);
		assert.true(result, 'Returns true for exactly 2 days ago');
	});

	test('checkExactlyAway() returns true for exactly n days away', function(assert) {
		const selectedDate = moment().startOf('day').add(3, 'days');
		const valueNumber = 3;
		const result = TimeUtil.checkExactlyAway(selectedDate, valueNumber);
		assert.true(result, 'Returns true for exactly 3 days away');
	});

	test('getSecondsFromTimeString() returns correct value', function(assert) {
		const timeString = '01:30:00';
		const expected = 5400;
		const result = TimeUtil.getSecondsFromTimeString(timeString);
		assert.strictEqual(result, expected, 'Returns correct number of seconds');
	});

	test('getTimeStringFromSeconds() returns correct time string', function(assert) {
		const timeInSecs = 5400;
		const expected = '01:30';
		const result = TimeUtil.getTimeStringFromSeconds(timeInSecs);
		assert.strictEqual(result, expected, 'Returns correct time string');
	});

	test('getDiffFromNowAsDays() returns correct number of days', function(assert) {
		const date = moment().subtract(5, 'days').toDate();
		const expected = 5;
		const result = TimeUtil.getDiffFromNowAsDays(date);
		assert.strictEqual(result, expected, 'Returns correct number of days');
	});

	test('getDiffFromNowAsSeconds() returns correct number of seconds', function(assert) {
		const date = moment().subtract(5, 'seconds').toDate();
		const expected = 5;
		const result = TimeUtil.getDiffFromNowAsSeconds(date);
		assert.strictEqual(result, expected, 'Returns correct number of seconds');
	});

	test('getSecsFromDecimalTime() returns correct number of seconds', function(assert) {
		const decimalHours = 2.5;
		const expected = '9000';
		const result = TimeUtil.getSecsFromDecimalTime(decimalHours);
		assert.strictEqual(result, expected, 'Returns correct number of seconds');
	});

	test('getDecimalTimeFromTimeString() returns correct decimal time', function(assert) {
		const timeString = '01:30:00';
		const expected = "1.50";
		const result = TimeUtil.getDecimalTimeFromTimeString(timeString);
		assert.strictEqual(result, expected, 'Returns correct decimal time');
	});

	test('checkAtleastAgo() returns true for at least n days ago', function(assert) {
		const selectedDate = moment().startOf('day').subtract(2, 'days');
		const valueNumber = 2;
		const result = TimeUtil.checkAtleastAgo(selectedDate, valueNumber);
		assert.true(result, 'Returns true for at least 2 days ago');
	});

	test('checkAtleastAway() returns true for at least n days away', function(assert) {
		const selectedDate = moment().startOf('day').add(3, 'days');
		const valueNumber = 3;
		const result = TimeUtil.checkAtleastAway(selectedDate, valueNumber);
		assert.true(result, 'Returns true for at least 3 days away');
	});

	test('getHoursFromTimeString() returns correct number of hours', function(assert) {
		const timeString = '01:30:00';
		const expected = 1.5;
		const result = TimeUtil.getHoursFromTimeString(timeString);
		assert.strictEqual(result, expected, 'Returns correct number of hours');
	});


	test('formatRelativeTime() returns correct relative strings', function(assert) {
		const LOCALE_TRANSLATIONS = {
			fs: {
				common: {
					date: {
						just_now: "Just now",
						minutes_ago: "{minutes} min ago",
						hour_ago: "{hour} hour ago",
						hours_ago: "{hours} hours ago",
						yesterday_at: "Yesterday at {time}",
						date_at_time: "{date} at {time}"
					}
				}
			}
		};
		this.intl.addTranslations('en', LOCALE_TRANSLATIONS);
		const now = moment(); // Current time
		const fourMinutesAgoInMilliseconds = now.clone().subtract(4, 'minutes');
		const tenMinutesAgoInMilliseconds = now.clone().subtract(10, 'minutes');
		const oneHourAgoInMilliseconds = now.clone().subtract(1, 'hour');
		const twoHoursAgoInMilliseconds = now.clone().subtract(2, 'hours');
		const oneDayAgoInMilliseconds = now.clone().subtract(1, 'day');
		const twoDaysAgoInMilliseconds = now.clone().subtract(2, 'days');

		assert.strictEqual(TimeUtil.formatRelativeTime(fourMinutesAgoInMilliseconds, service, dateTimeFormatService, this.intl), 'Just now', 'Returns correct string for 4 min ago');
		assert.strictEqual(TimeUtil.formatRelativeTime(tenMinutesAgoInMilliseconds, service, dateTimeFormatService, this.intl), '10 min ago', 'Returns correct string for 10 min ago');
		assert.strictEqual(TimeUtil.formatRelativeTime(oneHourAgoInMilliseconds, service, dateTimeFormatService, this.intl), '1 hour ago', 'Returns correct string for 1 hour ago');
		assert.strictEqual(TimeUtil.formatRelativeTime(twoHoursAgoInMilliseconds, service, dateTimeFormatService, this.intl), '2 hours ago', 'Returns correct string for 2 hours ago');
		assert.strictEqual(TimeUtil.formatRelativeTime(oneDayAgoInMilliseconds, service, dateTimeFormatService, this.intl),
			`Yesterday at ${moment(oneDayAgoInMilliseconds).format("h:mm A")}`,
			'Returns correct string for 1 day ago'
		);
		assert.strictEqual(TimeUtil.formatRelativeTime(twoDaysAgoInMilliseconds, service, dateTimeFormatService, this.intl),
			`${moment(twoDaysAgoInMilliseconds).format("D MMM, YYYY")} at ${moment(twoDaysAgoInMilliseconds).format("h:mm A")}`,
			'Returns correct string for 2 days ago time format "(date) at (time)"'
		);
	});

});
