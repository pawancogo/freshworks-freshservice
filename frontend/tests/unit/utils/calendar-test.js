import CalendarUtil from 'freshservice/utils/full-calendar';
import { module, test } from 'qunit';
import moment from 'moment';

module('Unit | Utility | calendar', function() {

	test('isEventStartOfTheDay should return true if date is 2022-06-11T00:00:00', function(assert) {
    assert.true(CalendarUtil.isEventStartOfTheDay('2022-06-11T00:00:00'))
  });

	test('isEventStartOfTheDay should return false if date is 2022-06-11T09:00:00', function(assert) {
    assert.false(CalendarUtil.isEventStartOfTheDay('2022-06-11T09:00:00'))
  });

	test('isEventStartOfTheDay should return false if date is 2022-06-11T23:59:59', function(assert) {
    assert.false(CalendarUtil.isEventStartOfTheDay('2022-06-11T23:59:59'))
  });

	test('isEventEndOfTheDay should return false if date is 2022-06-11T00:00:00', function(assert) {
    assert.false(CalendarUtil.isEventEndOfTheDay('2022-06-11T00:00:00'))
  });

	test('isEventEndOfTheDay should return false if date is 2022-06-11T09:00:00', function(assert) {
    assert.false(CalendarUtil.isEventEndOfTheDay('2022-06-11T09:00:00'))
  });

	test('isEventEndOfTheDay should return true if date is 2022-06-11T23:59:59', function(assert) {
    assert.true(CalendarUtil.isEventEndOfTheDay('2022-06-11T23:59:59'))
  });

	test('isEventDurationMoreThan24hr should return true for input start date 2022-06-08T09:00:00 and end date 2022-06-11T23:59:59', function(assert) {
    assert.true(CalendarUtil.isEventDurationMoreThan24hr('2022-06-08T09:00:00', '2022-06-11T23:59:59'));
  });

	test('isEventDurationMoreThan24hr should return false for input start date 2022-06-08T09:00:00 and end date 2022-06-11T13:30:00', function(assert) {
    assert.false(CalendarUtil.isEventDurationMoreThan24hr('2022-06-08T09:00:00', '2022-06-08T13:30:00'));
  });

	test('isEventDurationMoreThan24hr should return false for input start date 2022-06-08T09:00:00 and end date 2022-06-11T13:30:00', function(assert) {
    assert.false(CalendarUtil.isEventDurationMoreThan24hr('2022-06-08T09:00:00', '2022-06-09T08:30:00'));
  });

	test('createMulitdayEvents should create multiday events', function(assert) {
		let start = moment('2022-05-31T11:45:00-10:00').tz('Pacific/Honolulu');
		let end = moment('2022-06-11T15:15:00-10:00').tz('Pacific/Honolulu');
		let events = CalendarUtil.createMulitdayEvents(start, end);
		assert.equal(events.length, 3, '3 events should be created');

		start = moment('2022-05-31T00:00:00-10:00').tz('Pacific/Honolulu');
		end = moment('2022-06-11T23:59:00-10:00').tz('Pacific/Honolulu');
		events = CalendarUtil.createMulitdayEvents(start, end);
		assert.equal(events.length, 1, '1 event should be created');

		start = moment('2022-05-31T00:00:00-10:00').tz('Pacific/Honolulu');
		end = moment('2022-06-11T09:00:00-10:00').tz('Pacific/Honolulu');
		events = CalendarUtil.createMulitdayEvents(start, end);
		assert.equal(events.length, 2, '2 event should be created');

		start = moment('2022-05-31T09:00:00-10:00').tz('Pacific/Honolulu');
		end = moment('2022-06-11T23:59:00-10:00').tz('Pacific/Honolulu');
		events = CalendarUtil.createMulitdayEvents(start, end);
		assert.equal(events.length, 2, '2 event should be created');
  });

});
