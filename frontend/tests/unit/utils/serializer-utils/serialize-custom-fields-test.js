import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { filterFormulaFields, filterFormulaFieldsByItemId, filterServiceItemFormulaFields } from 'freshservice/utils/serializer-utils/serialize-custom-fields';

module('Unit | Utility | serializer-utils | serialize-custom-fields', function(hooks) {
	setupTest(hooks);

	test('should filter out formula fields from custom fields (top-level and inside sections)', function(assert) {
		const customFields = {
			cf_regular_field: 'value1',
			cf_formula_field: 'calculated_value',
			cf_another_field: 'value2',
			cf_regular_in_section: 'section_value',
			cf_formula_in_section: 'calculated_in_section'
		};

		const serviceItem = {
			customFields: [
				{ name: 'cf_regular_field', field_options: {} },
				{ name: 'cf_formula_field', field_options: { formula: 'true' } },
				{ name: 'cf_another_field', field_options: {} },
				{
					name: 'dd_section',
					field_options: {},
					fields: [
						{ name: 'cf_regular_in_section', field_options: {} },
						{ name: 'cf_formula_in_section', field_options: { formula: 'true' } }
					]
				}
			]
		};

		const result = filterFormulaFields(customFields, serviceItem.customFields, { isFormulaField: field => field.field_options?.formula === 'true', normalizeFieldName: field => field.name });

		assert.strictEqual(result.cf_regular_field, 'value1', 'Regular field should be included');
		assert.strictEqual(result.cf_another_field, 'value2', 'Another regular field should be included');
		assert.notOk(result.cf_formula_field, 'Top-level formula field should be filtered out');
		assert.strictEqual(result.cf_regular_in_section, 'section_value', 'Non-formula field inside section should be included');
		assert.notOk(result.cf_formula_in_section, 'Formula field inside section should be filtered out');
	});

	test('should return original customFields when serviceItem has no valid customFields', function(assert) {
		const customFields = {
			cf_field1: 'value1',
			cf_field2: 'value2'
		};

		const serviceItem = {}; // No customFields property

		const result = filterServiceItemFormulaFields(customFields, serviceItem);

		assert.deepEqual(result, customFields, 'Should return original customFields when serviceItem.customFields is missing');
	});

	test('should filter formula fields when service item is found by itemId', function(assert) {
		const store = this.owner.lookup('service:store');

		store.pushPayload('service-item', {
			service_items: [
				{
					id: 100,
					display_id: 42,
					name: 'Test Item',
					custom_fields: [
						{ name: 'cf_regular_field', field_options: {} },
						{ name: 'cf_formula_field', field_options: { formula: 'true' } }
					]
				}
			]
		});

		const customFields = {
			cf_regular_field: 'value1',
			cf_formula_field: 'calculated_value'
		};

		const result = filterFormulaFieldsByItemId(customFields, 100, store);

		assert.strictEqual(result.cf_regular_field, 'value1', 'Regular field should be included');
		assert.notOk(result.cf_formula_field, 'Formula field should be filtered out');
	});

	test('should return original customFields when itemId parameter is missing', function(assert) {
		const store = this.owner.lookup('service:store');
		const customFields = { cf_field: 'value' };
		
		const result = filterFormulaFieldsByItemId(customFields, null, store);
		
		assert.deepEqual(result, customFields, 'Should return original customFields when itemId is null');
	});
});
