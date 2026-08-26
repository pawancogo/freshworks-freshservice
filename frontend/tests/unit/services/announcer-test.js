// Created via ChatGPT :)
// tests/unit/services/announcer-test.js
import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { tick } from 'freshservice/tests/lib/utils';

module('Unit | Service | announcer', function (hooks) {
	setupTest(hooks);

	test('it announces a message with default tone', function (assert) {
		const announcer = this.owner.lookup('service:announcer');
		announcer.announce('Test announcement');

		assert.deepEqual(announcer.messages, [{ message: 'Test announcement', tone: 'polite' }]);
	});

	test('it announces a message with specified tone', function (assert) {
		const announcer = this.owner.lookup('service:announcer');
		announcer.announce('Test announcement', { tone: 'assertive' });

		assert.deepEqual(announcer.messages, [{ message: 'Test announcement', tone: 'assertive' }]);
	});

	test('it removes messages over the maximum concurrent limit', function (assert) {
		const announcer = this.owner.lookup('service:announcer');

		// Announce more messages than the maximum concurrent limit
		for (let i = 0; i < announcer.maxMessageLimit + 1; i++) {
			announcer.announce(`Message ${i}`);
		}

		// Assert that only the last `MAX_CONCURRENT_MESSAGES` messages remain
		assert.equal(announcer.messages.length, announcer.maxMessageLimit);
		assert.deepEqual(
			announcer.messages,
			Array.from({ length: announcer.maxMessageLimit }, (_, i) => ({
				message: `Message ${i + 1}`,
				tone: 'polite',
			}))
		);
	});

	test('it can announce a message with assertive tone', function(assert) {
		let announcer = this.owner.lookup('service:announcer');
		announcer.immediate('Error: could not load data');

		assert.equal(announcer.messages.length, 1, 'the message was added to the messages array');
		assert.equal(announcer.messages[0].message, 'Error: could not load data', 'the correct message was added');
		assert.equal(announcer.messages[0].tone, 'assertive', 'the assertive tone was used');
	});

	test('it can announce a message with delay, used in cases where we wait for api data to announce', async function(assert) {
		let announcer = this.owner.lookup('service:announcer');
		announcer.announce('Test announcement', { delay: 500 });

		assert.notEqual(announcer.messages.length, 1, 'the message was not added to the messages array as it is delayed');
		await tick(1000);
		assert.equal(announcer.messages.length, 1, 'the message was now added to the messages after the delay');
	});

	test('it can alias the announce method', function(assert) {
    let announcer = this.owner.lookup('service:announcer');
    announcer.a('Hello, world!');

    assert.equal(announcer.messages.length, 1, 'the message was added to the messages array');
    assert.equal(announcer.messages[0].message, 'Hello, world!', 'the correct message was added');
    assert.equal(announcer.messages[0].tone, 'polite', 'the default tone was used');
  });
});
