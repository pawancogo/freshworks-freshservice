import { module, test } from 'qunit';
import { getLastFileModifiedTime } from 'freshservice/utils/attachment-utils';
import moment from 'moment';

module('Unit | Utility | attachment-utils', function() {
    test('it returns the correct modified time when lastModified is greater than 0', function(assert) {
        const lastModified = 1609459200000; // January 1, 2021 00:00:00 UTC
        const expected = 1609459200; // in seconds
        const result = getLastFileModifiedTime(lastModified);
        assert.equal(result, expected, 'The modified time is correct');
    });

    test('it returns the current time when lastModified is 0', function(assert) {
        const lastModified = -1609459200000;
        const currentTime = moment.utc().unix() + moment.utc().milliseconds() / 1000;
        const result = getLastFileModifiedTime(lastModified);
        assert.ok(Math.abs(result - currentTime) < 1, 'The modified time is close to the current time');
    });
});