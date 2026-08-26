import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { run } from '@ember/runloop';

module('Unit | Model | entity task field', function(hooks) {
	setupTest(hooks);

	test('it exists', function(assert) {
		let store = this.owner.lookup('service:store');
		let model = store.createRecord('entity-task-field', {});
		assert.ok(model);
	});

	test('inputType computed property', function(assert) {
		let store = this.owner.lookup('service:store');
		let model = store.createRecord('entity-task-field', {
			domType: 'dropdown_blank',
			fieldOptions: {}
		});

		assert.equal(model.inputType, 'power-select-field', 'Correctly computes inputType for dropdown_blank');

		model.domType = 'big_number';
		assert.equal(model.inputType, 'number-field', 'Correctly computes inputType for big_number');

		model.domType = 'date';
		model.fieldOptions = { date_only: false };
		assert.equal(model.inputType, 'date-time-split-field', 'Correctly computes inputType for date with date_only false');

		model.domType = 'unknown_type';
		assert.equal(model.inputType, '', 'Returns empty string for unknown domType');
	});

	test('inputType computed property with run and set', function(assert) {
		let store = this.owner.lookup('service:store');
		let model = run(() => store.createRecord('entity-task-field', {
			domType: 'dropdown_blank',
			fieldOptions: {}
		}));

		assert.equal(model.inputType, 'power-select-field', 'Correctly computes inputType for dropdown_blank');

		run(() => model.set('domType', 'big_number'));
		assert.equal(model.inputType, 'number-field', 'Correctly computes inputType for big_number');

		run(() => model.set('domType', 'date'));
		run(() => model.set('fieldOptions', { date_only: false }));
		assert.equal(model.inputType, 'date-time-split-field', 'Correctly computes inputType for date with date_only false');

		run(() => model.set('domType', 'unknown_type'));
		assert.equal(model.inputType, '', 'Returns empty string for unknown domType');
	});
});
