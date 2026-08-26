import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { transformRuleEngineConditionToSearchQuery } from 'freshservice/utils/rule-search-query-transformer';

module('Unit | Utility | rule-search-query-transformer', function (hooks) {
	setupTest(hooks);
	hooks.beforeEach(async function () {
		stubCurrentAccount({
			mode: 'itsm'
		});
		this.ticketRuleBaseArgs = {
			mainEntityName: 'ticket',
			currentAccount: this.owner.lookup('service:current-account')
		}
	});

	test('should transform basic rule to search query', function (assert) {
		const ruleEngineQuery = {
			fields: [
				{
					fieldName: 'status',
					conditionName: 'is',
					fieldVal: 'open',
					domType: 'dropdown',
					selectedParentField: { name: 'ticket' }
				}
			]
		};

		const result = transformRuleEngineConditionToSearchQuery({
			ruleEngineQuery,
			...this.ticketRuleBaseArgs
		});

		assert.equal(result.length, 1, 'should return one transformed rule');
		assert.equal(result[0].condition, 'status', 'should have correct condition');
		assert.equal(result[0].operator, 'is_in', 'should transform operator correctly');
		assert.deepEqual(result[0].value, ['open'], 'should transform value correctly');
		assert.equal(result[0].type, 'default', 'should identify as default field type');
	});

	test('should handle rule with parent entity different from main entity', function (assert) {
		const ruleEngineQuery = {
			fields: [
				{
					fieldName: 'vip_user',
					conditionName: 'is',
					fieldVal: 'selected',
					domType: 'checkbox',
					selectedParentField: { name: 'requester' }
				}
			]
		};

		const result = transformRuleEngineConditionToSearchQuery({
			ruleEngineQuery,
			...this.ticketRuleBaseArgs
		});

		assert.equal(result[0].condition, 'requester_vip', 'should map field name correctly');
		assert.equal(result[0].operator, 'is', 'should handle checkbox operator');
		assert.true(result[0].value, 'should handle checkbox value');
		assert.equal(result[0].evaluate_on, 'requester', 'should set evaluate_on for parent entity');
	});

	test('should handle custom lookup field type', function (assert) {
		const ruleEngineQuery = {
			fields: [
				{
					fieldName: 'custom_lookup_field_1234',
					conditionName: 'is',
					fieldVal: { id: '123' },
					domType: 'dropdown',
					fieldType: 'custom_lookup',
					selectedFieldChoice: [{ name: 'lookup_field_1234', data_source: 'agents' }],
					selectedParentField: { name: 'ticket' }
				}
			]
		};

		const result = transformRuleEngineConditionToSearchQuery({
			ruleEngineQuery,
			...this.ticketRuleBaseArgs
		});

		assert.equal(result[0].condition, 'lookup_field', 'should use selected field choice name');
		assert.equal(result[0].datasource, '3', 'should include data source for agents as 3');
		assert.deepEqual(result[0].value, [{ id: '123' }], 'should format lookup value correctly');
		assert.equal(result[0].type, 'custom_field', 'should identify as custom field');
	});

	test('should handle custom lookup locations field type', function (assert) {
		const ruleEngineQuery = {
			fields: [
				{
					fieldName: 'custom_lookup_field_1234',
					dataSource: 'locations',
					conditionName: 'is',
					fieldVal: { id: '123' },
					domType: 'dropdown',
					fieldType: 'custom_lookup',
					selectedFieldChoice: [{ name: 'lookup_field_1234', data_source: 'locations' }],
					selectedParentField: { name: 'ticket' }
				}
			]
		};

		const result = transformRuleEngineConditionToSearchQuery({
			ruleEngineQuery,
			...this.ticketRuleBaseArgs
		});

		assert.equal(result[0].condition, 'lookup_field', 'should use selected field choice name');
		assert.notOk(result[0].datasource, 'should not include data source for location');
		// as location need the value without the object hash, should have the value as string array of ids
		assert.deepEqual(result[0].value, ["123"], 'should format lookup value correctly');
		assert.equal(result[0].type, 'custom_field', 'should identify as custom field');
	});

	test('should handle custom multi lookup field type', function (assert) {
		const ruleEngineQuery = {
			fields: [
				{
					fieldName: 'custom_multi_lookup_field_1234',
					conditionName: 'includes',
					fieldVal: [{ id: '123' }, { id: '456' }],
					domType: 'dropdown',
					fieldType: 'custom_multi_lookup',
					selectedFieldChoice: [{ name: 'multi_lookup_field_1234' }],
					selectedParentField: { name: 'ticket' }
				}
			]
		};

		const result = transformRuleEngineConditionToSearchQuery({
			ruleEngineQuery,
			...this.ticketRuleBaseArgs
		});

		assert.equal(result[0].condition, 'multi_lookup_field', 'should use selected field choice name');
		assert.deepEqual(result[0].value, [{ id: '123' }, { id: '456' }], 'should format multi lookup value correctly');
	});

	test('should handle associated fields with evaluate_on', function (assert) {
		const ruleEngineQuery = {
			fields: [
				{
					fieldName: 'catalog_category_ids',
					conditionName: 'includes',
					fieldVal: ['cat1', 'cat2'],
					domType: 'dropdown',
					selectedParentField: { name: 'ticket' }
				}
			]
		};

		const result = transformRuleEngineConditionToSearchQuery({
			ruleEngineQuery,
			...this.ticketRuleBaseArgs
		});

		assert.equal(result[0].condition, 'catalog_category_ids', 'should keep field name');
		assert.equal(result[0].evaluate_on, 'service_item', 'should set evaluate_on for associated field');
		assert.deepEqual(result[0].value, ['cat1', 'cat2'], 'should handle array values');
	});

	test('should handle catalog_item_ids as associated field', function (assert) {
		const ruleEngineQuery = {
			fields: [
				{
					fieldName: 'catalog_item_ids',
					conditionName: 'includes',
					fieldVal: ['item1'],
					domType: 'dropdown',
					selectedParentField: { name: 'ticket' }
				}
			]
		};

		const result = transformRuleEngineConditionToSearchQuery({
			ruleEngineQuery,
			...this.ticketRuleBaseArgs
		});

		assert.equal(result[0].evaluate_on, 'service_item', 'should set evaluate_on for catalog_item_ids');
	});

	test('should handle custom field with account_id suffix removal', function (assert) {
		const ruleEngineQuery = {
			fields: [
				{
					fieldName: 'custom_field_name_1234',
					conditionName: 'is',
					fieldVal: 'value',
					domType: 'text',
					selectedParentField: { name: 'ticket' }
				}
			]
		};

		const result = transformRuleEngineConditionToSearchQuery({
			ruleEngineQuery,
			...this.ticketRuleBaseArgs
		});

		assert.equal(result[0].condition, 'custom_field_name', 'should remove account_id suffix for custom fields');
		assert.equal(result[0].type, 'custom_field', 'should identify as custom field');
	});

	test('should handle different operators for number/decimal dom types', function (assert) {
		const testCases = [
			{ conditionName: 'is', expected: 'is' },
			{ conditionName: 'is_not', expected: 'is_not' },
			{ conditionName: 'greater_than_or_eql', expected: 'is_greater_than_or_equal' },
			{ conditionName: 'less_than_or_eql', expected: 'is_less_than_or_equal' }
		];

		assert.expect(testCases.length);

		testCases.forEach(testCase => {
			const ruleEngineQuery = {
				fields: [
					{
						fieldName: 'priority',
						conditionName: testCase.conditionName,
						fieldVal: 1,
						domType: 'number',
						selectedParentField: { name: 'ticket' }
					}
				]
			};

			const result = transformRuleEngineConditionToSearchQuery({
				ruleEngineQuery,
				...this.ticketRuleBaseArgs
			});

			assert.equal(result[0].operator, testCase.expected, `should map ${testCase.conditionName} to ${testCase.expected} for number type`);
		});
	});

	test('should handle decimal dom type operators', function (assert) {
		const ruleEngineQuery = {
			fields: [
				{
					fieldName: 'custom_decimal_field_1234',
					conditionName: 'greater_than_or_eql',
					fieldVal: 10.5,
					domType: 'decimal',
					selectedParentField: { name: 'ticket' }
				}
			]
		};

		const result = transformRuleEngineConditionToSearchQuery({
			ruleEngineQuery,
			...this.ticketRuleBaseArgs
		});

		assert.equal(result[0].operator, 'is_greater_than_or_equal', 'should handle decimal dom type operators');
	});

	test('should handle checkbox dom type', function (assert) {
		const ruleEngineQuery = {
			fields: [
				{
					fieldName: 'vip_user',
					conditionName: 'is',
					fieldVal: 'selected',
					domType: 'checkbox',
					selectedParentField: { name: 'ticket' }
				}
			]
		};

		const result = transformRuleEngineConditionToSearchQuery({
			ruleEngineQuery,
			...this.ticketRuleBaseArgs
		});

		assert.equal(result[0].operator, 'is', 'should use direct operator for checkbox');
		assert.true(result[0].value, 'should convert "selected" to true for checkbox');
	});

	test('should handle default operator mapping', function (assert) {
		const testCases = [
			{ conditionName: 'is_empty', expected: 'is_in' },
			{ conditionName: 'is_not_empty', expected: 'is_not_in' },
			{ conditionName: 'does_not_include', expected: 'is_not_in' },
			{ conditionName: 'includes', expected: 'is_in' },
			{ conditionName: 'is', expected: 'is_in' },
			{ conditionName: 'is_not', expected: 'is_not_in' }
		];

		assert.expect(testCases.length);

		testCases.forEach(testCase => {
			const ruleEngineQuery = {
				fields: [
					{
						fieldName: 'status',
						conditionName: testCase.conditionName,
						fieldVal: 'open',
						domType: 'dropdown',
						selectedParentField: { name: 'ticket' }
					}
				]
			};

			const result = transformRuleEngineConditionToSearchQuery({
				ruleEngineQuery,
				...this.ticketRuleBaseArgs
			});

			assert.equal(result[0].operator, testCase.expected, `should map ${testCase.conditionName} to ${testCase.expected}`);
		});
	});

	test('should handle empty operators with special values', function (assert) {
		const testCases = [
			{ conditionName: 'is_empty', expectedValue: ['-1'] },
			{ conditionName: 'is_not_empty', expectedValue: ['-1'] }
		];

		assert.expect(testCases.length);

		testCases.forEach(testCase => {
			const ruleEngineQuery = {
				fields: [
					{
						fieldName: 'description',
						conditionName: testCase.conditionName,
						fieldVal: null,
						domType: 'text',
						selectedParentField: { name: 'ticket' }
					}
				]
			};

			const result = transformRuleEngineConditionToSearchQuery({
				ruleEngineQuery,
				...this.ticketRuleBaseArgs
			});

			assert.deepEqual(result[0].value, testCase.expectedValue, `should use special value for ${testCase.conditionName}`);
		});
	});

	test('should handle date dom type values', function (assert) {
		const dateValue = '2023-12-01';
		const ruleEngineQuery = {
			fields: [
				{
					fieldName: 'created_at',
					conditionName: 'is',
					fieldVal: dateValue,
					domType: 'date',
					selectedParentField: { name: 'ticket' }
				}
			]
		};

		const result = transformRuleEngineConditionToSearchQuery({
			ruleEngineQuery,
			...this.ticketRuleBaseArgs
		});

		assert.equal(result[0].value, dateValue, 'should preserve date value as is');
	});

	test('should handle array field values with mixed types', function (assert) {
		const ruleEngineQuery = {
			fields: [
				{
					fieldName: 'tags',
					conditionName: 'includes',
					fieldVal: ['string_tag', { id: '123' }, { id: 456 }],
					domType: 'dropdown',
					selectedParentField: { name: 'ticket' }
				}
			]
		};

		const result = transformRuleEngineConditionToSearchQuery({
			ruleEngineQuery,
			...this.ticketRuleBaseArgs
		});

		assert.deepEqual(result[0].value, ['string_tag', '123', '456'], 'should handle mixed array types correctly');
	});

	test('should handle string field values', function (assert) {
		const ruleEngineQuery = {
			fields: [
				{
					fieldName: 'subject',
					conditionName: 'includes',
					fieldVal: 'test subject',
					domType: 'text',
					selectedParentField: { name: 'ticket' }
				}
			]
		};

		const result = transformRuleEngineConditionToSearchQuery({
			ruleEngineQuery,
			...this.ticketRuleBaseArgs
		});

		assert.deepEqual(result[0].value, ['test subject'], 'should wrap string value in array');
	});

	test('should handle object field values', function (assert) {
		const ruleEngineQuery = {
			fields: [
				{
					fieldName: 'requester_id',
					conditionName: 'is',
					fieldVal: { id: 789 },
					domType: 'dropdown',
					selectedParentField: { name: 'ticket' }
				}
			]
		};

		const result = transformRuleEngineConditionToSearchQuery({
			ruleEngineQuery,
			...this.ticketRuleBaseArgs
		});

		assert.deepEqual(result[0].value, ['789'], 'should extract id from object and convert to string');
	});

	test('should handle lookup type with empty operators', function (assert) {
		const ruleEngineQuery = {
			fields: [
				{
					fieldName: 'custom_lookup_field_1234',
					conditionName: 'is_empty',
					fieldVal: null,
					domType: 'dropdown',
					fieldType: 'custom_lookup',
					selectedParentField: { name: 'ticket' }
				}
			]
		};

		const result = transformRuleEngineConditionToSearchQuery({
			ruleEngineQuery,
			...this.ticketRuleBaseArgs
		});

		assert.deepEqual(result[0].value, [{id: '-1'}], 'should use special empty value for lookup fields');
	});

	test('should handle lookup type with array values', function (assert) {
		const ruleEngineQuery = {
			fields: [
				{
					fieldName: 'custom_multi_lookup_field_1234',
					conditionName: 'includes',
					fieldVal: [{ id: '123' }, { id: '456' }],
					domType: 'dropdown',
					fieldType: 'custom_multi_lookup',
					selectedParentField: { name: 'ticket' }
				}
			]
		};

		const result = transformRuleEngineConditionToSearchQuery({
			ruleEngineQuery,
			...this.ticketRuleBaseArgs
		});

		assert.deepEqual(result[0].value, [{ id: '123' }, { id: '456' }], 'should preserve lookup object structure');
	});

	test('should handle lookup type with single value', function (assert) {
		const ruleEngineQuery = {
			fields: [
				{
					fieldName: 'custom_lookup_field_1234',
					conditionName: 'is',
					fieldVal: { id: '789' },
					domType: 'dropdown',
					fieldType: 'custom_lookup',
					selectedParentField: { name: 'ticket' }
				}
			]
		};

		const result = transformRuleEngineConditionToSearchQuery({
			ruleEngineQuery,
			...this.ticketRuleBaseArgs
		});

		assert.deepEqual(result[0].value, [{ id: '789' }], 'should wrap single lookup value in array');
	});

	test('should handle unknown operators by preserving them', function (assert) {
		const ruleEngineQuery = {
			fields: [
				{
					fieldName: 'status',
					conditionName: 'custom_operator',
					fieldVal: 'value',
					domType: 'dropdown',
					selectedParentField: { name: 'ticket' }
				}
			]
		};

		const result = transformRuleEngineConditionToSearchQuery({
			ruleEngineQuery,
			...this.ticketRuleBaseArgs
		});

		assert.equal(result[0].operator, 'custom_operator', 'should preserve unknown operators');
	});

	test('should handle approval_status field mapping', function (assert) {
		const ruleEngineQuery = {
			fields: [
				{
					fieldName: 'approval_status',
					conditionName: 'is',
					fieldVal: 'approved',
					domType: 'dropdown',
					selectedParentField: { name: 'ticket' }
				}
			]
		};

		const result = transformRuleEngineConditionToSearchQuery({
			ruleEngineQuery,
			...this.ticketRuleBaseArgs
		});

		assert.equal(result[0].condition, 'approval_status_id', 'should map approval_status to approval_status_id');
	});

	test('should handle requested_parent_catalog_category field mapping', function (assert) {
		const ruleEngineQuery = {
			fields: [
				{
					fieldName: 'requested_parent_catalog_category',
					conditionName: 'is',
					fieldVal: 'category1',
					domType: 'dropdown',
					selectedParentField: { name: 'ticket' }
				}
			]
		};

		const result = transformRuleEngineConditionToSearchQuery({
			ruleEngineQuery,
			...this.ticketRuleBaseArgs
		});

		assert.equal(result[0].condition, 'catalog_category_ids', 'should map requested_parent_catalog_category to catalog_category_ids');
	});

	test('should handle requested_parent_catalog_item field mapping', function (assert) {
		const ruleEngineQuery = {
			fields: [
				{
					fieldName: 'requested_parent_catalog_item',
					conditionName: 'is',
					fieldVal: 'item1',
					domType: 'dropdown',
					selectedParentField: { name: 'ticket' }
				}
			]
		};

		const result = transformRuleEngineConditionToSearchQuery({
			ruleEngineQuery,
			...this.ticketRuleBaseArgs
		});

		assert.equal(result[0].condition, 'catalog_item_ids', 'should map requested_parent_catalog_item to catalog_item_ids');
	});

	test('should handle vip_user field mapping for requester entity', function (assert) {
		const ruleEngineQuery = {
			fields: [
				{
					fieldName: 'vip_user',
					conditionName: 'is',
					fieldVal: 'selected',
					domType: 'checkbox',
					selectedParentField: { name: 'requester' }
				}
			]
		};

		const result = transformRuleEngineConditionToSearchQuery({
			ruleEngineQuery,
			...this.ticketRuleBaseArgs
		});

		assert.equal(result[0].condition, 'requester_vip', 'should map vip_user to vip for requester entity');
		assert.true(result[0].value, 'should convert "selected" to true for checkbox');
	});

	test('should handle rules without selectedParentField', function (assert) {
		const ruleEngineQuery = {
			fields: [
				{
					fieldName: 'priority',
					conditionName: 'is',
					fieldVal: 'high',
					domType: 'dropdown'
				}
			]
		};

		const result = transformRuleEngineConditionToSearchQuery({
			ruleEngineQuery,
			...this.ticketRuleBaseArgs
		});

		assert.equal(result[0].condition, 'priority', 'should use original field name when no parent field');
		assert.notOk(result[0].evaluate_on, 'should not set evaluate_on when no parent field');
	});

	test('should handle custom multi select dropdown field type', function (assert) {
		const ruleEngineQuery = {
			fields: [
				{
					fieldName: 'custom_multi_select_field_1234',
					conditionName: 'includes',
					fieldVal: ['option1', 'option2'],
					domType: 'dropdown',
					fieldType: 'custom_multi_select_dropdown',
					selectedFieldChoice: [{ name: 'multi_select_field_1234' }],
					selectedParentField: { name: 'ticket' }
				}
			]
		};

		const result = transformRuleEngineConditionToSearchQuery({
			ruleEngineQuery,
			...this.ticketRuleBaseArgs
		});

		assert.equal(result[0].condition, 'multi_select_field', 'should use selected field choice name for multi select');
		assert.deepEqual(result[0].value, ['option1', 'option2'], 'should handle multi select values');
	});

	test('should handle undefined fieldVal gracefully', function (assert) {
		const ruleEngineQuery = {
			fields: [
				{
					fieldName: 'status',
					conditionName: 'is',
					fieldVal: undefined,
					domType: 'dropdown',
					selectedParentField: { name: 'ticket' }
				}
			]
		};

		const result = transformRuleEngineConditionToSearchQuery({
			ruleEngineQuery,
			...this.ticketRuleBaseArgs
		});

		assert.deepEqual(result[0].value, [undefined], 'should handle undefined fieldVal');
	});

	test('should handle null fieldVal gracefully', function (assert) {
		const ruleEngineQuery = {
			fields: [
				{
					fieldName: 'status',
					conditionName: 'is',
					fieldVal: null,
					domType: 'dropdown',
					selectedParentField: { name: 'ticket' }
				}
			]
		};

		const result = transformRuleEngineConditionToSearchQuery({
			ruleEngineQuery,
			...this.ticketRuleBaseArgs
		});

		assert.deepEqual(result[0].value, [undefined], 'should handle null fieldVal');
	});

	test('should handle empty ruleEngineQuery fields', function (assert) {
		const ruleEngineQuery = {
			fields: []
		};

		const result = transformRuleEngineConditionToSearchQuery({
			ruleEngineQuery,
			...this.ticketRuleBaseArgs
		});

		assert.equal(result.length, 0, 'should return empty array for empty fields');
	});

	test('should handle ruleEngineQuery without fields property', function (assert) {
		const ruleEngineQuery = {};

		const result = transformRuleEngineConditionToSearchQuery({
			ruleEngineQuery,
			...this.ticketRuleBaseArgs
		});

		assert.notOk(result, 'should handle missing fields property gracefully');
	});

	test('should handle checkbox with not_selected value', function (assert) {
		const ruleEngineQuery = {
			fields: [
				{
					fieldName: 'vip_user',
					conditionName: 'is',
					fieldVal: 'not_selected',
					domType: 'checkbox',
					selectedParentField: { name: 'ticket' }
				}
			]
		};

		const result = transformRuleEngineConditionToSearchQuery({
			ruleEngineQuery,
			...this.ticketRuleBaseArgs
		});

		assert.false(result[0].value, 'should convert "not_selected" to false for checkbox');
	});

	test('should handle multiple rules in single query', function (assert) {
		const ruleEngineQuery = {
			fields: [
				{
					fieldName: 'status',
					conditionName: 'is',
					fieldVal: 'open',
					domType: 'dropdown',
					selectedParentField: { name: 'ticket' }
				},
				{
					fieldName: 'priority',
					conditionName: 'is_not',
					fieldVal: 'low',
					domType: 'dropdown',
					selectedParentField: { name: 'ticket' }
				}
			]
		};

		const result = transformRuleEngineConditionToSearchQuery({
			ruleEngineQuery,
			...this.ticketRuleBaseArgs
		});

		assert.equal(result.length, 2, 'should handle multiple rules');
		assert.equal(result[0].condition, 'status', 'should handle first rule');
		assert.equal(result[1].condition, 'priority', 'should handle second rule');
	});

	test('should handle lookup field with undefined id', function (assert) {
		const ruleEngineQuery = {
			fields: [
				{
					fieldName: 'custom_lookup_field_1234',
					conditionName: 'is',
					fieldVal: { id: undefined },
					domType: 'dropdown',
					fieldType: 'custom_lookup',
					selectedParentField: { name: 'ticket' }
				}
			]
		};

		const result = transformRuleEngineConditionToSearchQuery({
			ruleEngineQuery,
			...this.ticketRuleBaseArgs
		});

		assert.deepEqual(result[0].value, [{ id: undefined }], 'should handle undefined id in lookup field');
	});

	test('should handle lookup field without selectedFieldChoice', function (assert) {
		const ruleEngineQuery = {
			fields: [
				{
					fieldName: 'custom_lookup_field_1234',
					conditionName: 'is',
					fieldVal: { id: '123' },
					domType: 'dropdown',
					fieldType: 'custom_lookup',
					selectedParentField: { name: 'ticket' }
				}
			]
		};

		const result = transformRuleEngineConditionToSearchQuery({
			ruleEngineQuery,
			...this.ticketRuleBaseArgs
		});

		assert.equal(result[0].condition, 'custom_lookup_field', 'should use original field name when no selectedFieldChoice');
		assert.notOk(result[0].datasource, 'should not set datasource when no selectedFieldChoice');
	});
});
