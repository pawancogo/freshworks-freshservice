import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import FormSchemaHelper from 'freshservice/Class/form-fields/form-schema-helper';
module('Unit | Class | form-schema-helper', function (hooks) {
	setupTest(hooks);

	hooks.beforeEach(function(){
		this.formSchema = {
			fields: [
				{
					name: 'parentField1',
					hidden: false,
					fields: [
						{
							name: 'childField1',
							hidden: true
						},
						{
							name: 'childField2',
							hidden: true
						}
					]
				},
				{
					name: "parentField2",
					hidden: true
				},
			]
		}

		this.formSchemaHelper = new FormSchemaHelper(this.formSchema);
	});

	test('should find parent field', function (assert) {
		const field = this.formSchemaHelper.getField('parentField1');
		assert.equal(field.name, 'parentField1', 'should return expected field');
		assert.false(field.hidden, 'should return expected property value');
	});

	test('should find nested field', function (assert) {
		const field = this.formSchemaHelper.getField('childField1');
		assert.equal(field.name, 'childField1', 'should return expected field');
		assert.true(field.hidden, 'should return expected property value');
	});

	test('should return null for non-existent field', function (assert) {
		const field = this.formSchemaHelper.getField('non-existent field');
		assert.equal(field, null, 'should return null if field does not exist');
	});

	test('should retieve field property', function (assert) {
		const isHidden = this.formSchemaHelper.getFieldProperty('parentField2', 'hidden');
		assert.true(isHidden, 'should retieve respective field property');
	});

	test('should return undefined for invalid property', function (assert) {
		const invalidProp = this.formSchemaHelper.getFieldProperty('parentField1', 'invalidProp');
		assert.equal(invalidProp, undefined, 'should return undefined for invalid property');
	});

	test('updateField updates a field property', function (assert) {
		this.formSchemaHelper.updateField('childField1', { hidden: false });
		const updatedField = this.formSchemaHelper.getField('childField1');
		assert.false(updatedField.hidden, 'child field 1 hidden property is updated to false');
	});

	test('updateField does nothing for non-existent field', function (assert) {
		this.formSchemaHelper.updateField('non-existent field', { hidden: false });
		assert.ok(true, 'should not throw an error for non-existent field');
	});
});
