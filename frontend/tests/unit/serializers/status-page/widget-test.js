import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { set } from '@ember/object';

module('Unit | Serializer | status page/widget', function(hooks) {
  setupTest(hooks);

	hooks.beforeEach(async function () {
		set(this, 'store', this.owner.lookup('service:store'));
		set(this, 'serializer', this.store.serializerFor('status-page/widget'));
	});

	test('it exists', function (assert) {
		assert.ok(this.serializer);
	});

	test('modelNameFromPayloadKey', function (assert) {
		assert.equal(
			this.serializer.modelNameFromPayloadKey('widget'),
			'status-page/widget',
			'Payload key is matched with status widget model name'
		);
		assert.equal(
			this.serializer.modelNameFromPayloadKey('widgets'),
			'status-page/widget',
			'Payload key is matched with status widget model name'
		);
		assert.equal(
			this.serializer.modelNameFromPayloadKey('random'),
			'random',
			'Payload key is matched with random name'
		);
	});
});
