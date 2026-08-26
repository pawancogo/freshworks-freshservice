import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';

module('Unit | Adapter | currency format', function(hooks) {
	setupTest(hooks);

	test('it exists', function(assert) {
		let adapter = this.owner.lookup('adapter:currency-format');
		assert.ok(adapter);
	});

	test('pathForType returns the correct path', function(assert) {
		let adapter = this.owner.lookup('adapter:currency-format');
		let path = adapter.pathForType('currency-format');
		assert.equal(path, 'currencies/currency_formats');
	});
});
