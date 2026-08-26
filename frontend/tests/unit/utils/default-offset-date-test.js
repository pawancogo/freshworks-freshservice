import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { getOffset, setDefaultOffset, convertTimeToUtc, convertUtcToLocalTime, UTC_DATETIME_FORMAT } from 'freshservice/utils/default-offset-date';
import moment from 'moment';

module('Unit | Utility | default-offset-date', function(hooks) {
	setupTest(hooks);

	test('getOffset() returns correct offset for given timezone', function(assert) {
		const timezone = 'Asia/Kolkata';
		const expectedOffset = 330;
		let actualOffset = getOffset(timezone);
		assert.strictEqual(actualOffset, expectedOffset, 'Returns correct offset for given timezone');
	});

	test('setDefaultOffset() sets default offset for given date and timezone', function(assert) {
		const date = '2024-04-30T12:00:00Z'; // Example date
		const timezone = 'Asia/Kolkata';
		const expectedOffset = getOffset(timezone);
		const expectedDate = moment(date).utcOffset(expectedOffset, true).format();

		let actualOffsetDate = setDefaultOffset(date, timezone);

		assert.strictEqual(actualOffsetDate, expectedDate, 'Sets default offset for given date and timezone');
	});

	test('convertTimeToUtc() converts date to UTC timezone format', function(assert) {
		const timezone = 'Asia/Kolkata';
		const dateInKolkata = moment.tz('2024-01-01 12:00', 'YYYY-MM-DD HH:mm', timezone); // Example date
		const expectedUtcDate = '2024-01-01T06:30:00Z'; // Expected UTC date

		let actualUtcDate = convertTimeToUtc(dateInKolkata, timezone);

		assert.strictEqual(actualUtcDate, expectedUtcDate, 'Converts date to UTC timezone format');
	});

	test('convertUtcToLocalTime() converts UTC date to local time for a timezone', function(assert) {
		const timezone = 'Asia/Kolkata';
		const utcDate = moment.utc('2024-01-01T12:00:00Z', UTC_DATETIME_FORMAT); // Example date
		const expectedLocalTime = '2024-01-01T17:30:00.000'; // Expected local date

		const convertedLocalTime = convertUtcToLocalTime(utcDate, timezone);

		assert.strictEqual(convertedLocalTime, expectedLocalTime);
	});

});
