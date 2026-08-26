import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { run } from '@ember/runloop';

module('Unit | Model | custom-field', function(hooks) {
	setupTest(hooks);
	hooks.beforeEach(async function () {
		this.createCustomField = (dataSource, type) => {
			let store = this.owner.lookup('service:store');
			let obj = {
				fieldOptions: {
					data_source: dataSource
				}
			}
			if(type) {
				obj.type = type;
			}
			return store.createRecord('custom-field', {...obj});
		}
	});

	test('optionValuePath returns id for D42 lookup field', function(assert) {
		let model = run(() => this.createCustomField('10', 1));

		assert.equal(
			model.optionValuePath,
			'id',
			'optionValuePath returns id for D42 lookup field'
		);
	});

	test('optionValuePath returns value for non-D42 lookup field', function(assert) {
		let model = run(() => this.createCustomField('4', 1));

		assert.equal(
			model.optionValuePath,
			'value',
			'optionValuePath returns value for non-D42 lookup field'
		);
	});

	test('optionLabelPath returns text for D42 lookup field', function(assert) {
		let model = run(() => this.createCustomField('11'));

		assert.equal(
			model.optionLabelPath,
			'text',
			'optionLabelPath returns text for D42 lookup field'
		);
	});

	test('optionLabelPath returns value for non-D42 lookup field', function(assert) {
		let model = run(() => this.createCustomField('4'));

		assert.equal(
			model.optionLabelPath,
			'value',
			'optionLabelPath returns value for non-D42 lookup field'
		);
	});
});

