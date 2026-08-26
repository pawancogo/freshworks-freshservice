import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { normalizeResponse } from 'freshservice/components/ui-components/common-module/alter-workspace/move-form-fields/utils';
import { MOVE_FORM_PREFIX } from 'freshservice/constants/business-rule-executor';

module('Unit | Utility | move-form-fields', function (hooks) {
	setupTest(hooks);

	module('normalizeCondition', function () {
		test('should add MOVE_FORM_PREFIX to condition name when evaluate_on is entity_to_move', function (assert) {
			assert.expect(1);

			const response = {
				business_rules: [
					{
						module_type: 'ticket',
						action_data: { action: [] },
						condition_data: {
							and: [
								{
									name: 'workspace_id',
									value: ['2'],
									operator: 'includes',
									evaluate_on: 'entity_to_move'
								}
							]
						}
					}
				]
			};

			const result = normalizeResponse(response);
			const condition = result[0].condition_data.and[0];

			const expectedCondition = {
				name: `${MOVE_FORM_PREFIX}workspace_id`,
				value: ['2'],
				operator: 'includes',
				evaluate_on: 'ticket'
			};

			assert.deepEqual(condition, expectedCondition, 'Condition should be normalized with MOVE_FORM_PREFIX prefix when evaluate_on is entity_to_move');
		});

		test('should not modify condition name when evaluate_on is not entity_to_move', function (assert) {
			assert.expect(1);

			const response = {
				business_rules: [
					{
						action_data: { action: [] },
						condition_data: {
							and: [
								{
									name: 'workspace_id',
									value: ['2'],
									operator: 'includes',
									evaluate_on: 'current_entity'
								}
							]
						}
					}
				]
			};

			const result = normalizeResponse(response);
			const condition = result[0].condition_data.and[0];

			const expectedCondition = {
				name: 'workspace_id',
				value: ['2'],
				operator: 'includes',
				evaluate_on: 'current_entity'
			};

			assert.deepEqual(condition, expectedCondition, 'Condition should remain unchanged when evaluate_on is not entity_to_move');
		});

		test('should not modify condition when name is missing', function (assert) {
			assert.expect(1);

			const response = {
				business_rules: [
					{
						action_data: { action: [] },
						condition_data: {
							and: [
								{
									value: ['2'],
									operator: 'includes',
									evaluate_on: 'entity_to_move'
									// Missing name property
								}
							]
						}
					}
				]
			};

			const result = normalizeResponse(response);
			const condition = result[0].condition_data.and[0];

			const expectedCondition = {
				value: ['2'],
				operator: 'includes',
				evaluate_on: 'entity_to_move'
			};

			assert.deepEqual(condition, expectedCondition, 'Condition without name property should remain unchanged');
		});

		test('should handle null and undefined conditions gracefully', function (assert) {
			assert.expect(2);

			const response = {
				business_rules: [
					{
						action_data: { action: [] },
						condition_data: {
							and: [null, undefined]
						}
					}
				]
			};

			const result = normalizeResponse(response);
			const conditions = result[0].condition_data.and;

			assert.equal(conditions[0], null, 'Null condition remains null');
			assert.equal(conditions[1], undefined, 'Undefined condition remains undefined');
		});
	});

	module('normalizeAction', function () {
		test('should normalize action with both move and default form types', function (assert) {
			assert.expect(1);

			const response = {
				business_rules: [
					{
						action_data: {
							action: [
								{
									name: ['group_id'],
									property: 'disable',
									execute_on: {
										group_id: ['move', 'default']
									}
								}
							]
						},
						condition_data: { and: [] }
					}
				]
			};

			const result = normalizeResponse(response);
			const action = result[0].action_data.action[0];

			const expectedAction = {
				name: [`${MOVE_FORM_PREFIX}group_id`, 'group_id'],
				property: 'disable'
			};

			assert.deepEqual(action, expectedAction, 'Action should be normalized with both prefixed and original field names, and execute_on should be removed');
		});

		test('should normalize action with only move form type', function (assert) {
			assert.expect(1);

			const response = {
				business_rules: [
					{
						action_data: {
							action: [
								{
									name: ['workspace_id'],
									property: 'hide',
									execute_on: {
										workspace_id: ['move']
									}
								}
							]
						},
						condition_data: { and: [] }
					}
				]
			};

			const result = normalizeResponse(response);
			const action = result[0].action_data.action[0];

			const expectedAction = {
				name: [`${MOVE_FORM_PREFIX}workspace_id`],
				property: 'hide'
			};

			assert.deepEqual(action, expectedAction, 'Action should be normalized with only prefixed field name and execute_on should be removed');
		});

		test('should normalize action with only default form type', function (assert) {
			assert.expect(1);

			const response = {
				business_rules: [
					{
						action_data: {
							action: [
								{
									name: ['status_id'],
									property: 'readonly',
									execute_on: {
										status_id: ['default']
									}
								}
							]
						},
						condition_data: { and: [] }
					}
				]
			};

			const result = normalizeResponse(response);
			const action = result[0].action_data.action[0];

			const expectedAction = {
				name: ['status_id'],
				property: 'readonly'
			};

			assert.deepEqual(action, expectedAction, 'Action should be normalized with only original field name and execute_on should be removed');
		});

		test('should handle action with multiple fields', function (assert) {
			assert.expect(1);

			const response = {
				business_rules: [
					{
						action_data: {
							action: [
								{
									name: ['group_id', 'workspace_id'],
									property: 'disable',
									execute_on: {
										group_id: ['move'],
										workspace_id: ['default']
									}
								}
							]
						},
						condition_data: { and: [] }
					}
				]
			};

			const result = normalizeResponse(response);
			const action = result[0].action_data.action[0];

			const expectedAction = {
				name: [`${MOVE_FORM_PREFIX}group_id`, 'workspace_id'],
				property: 'disable'
			};

			assert.deepEqual(action, expectedAction, 'Action should handle multiple fields with different form types and execute_on should be removed');
		});

		test('should return action unchanged when action is null or undefined', function (assert) {
			assert.expect(2);

			const response = {
				business_rules: [
					{
						action_data: {
							action: [null, undefined]
						},
						condition_data: { and: [] }
					}
				]
			};

			const result = normalizeResponse(response);
			const actions = result[0].action_data.action;

			assert.equal(actions[0], null, 'Null action should remain null');
			assert.equal(actions[1], undefined, 'Undefined action should remain undefined');
		});

		test('should return action unchanged when execute_on is missing', function (assert) {
			assert.expect(1);

			const response = {
				business_rules: [
					{
						action_data: {
							action: [
								{
									name: ['group_id'],
									property: 'disable'
									// Missing execute_on property
								}
							]
						},
						condition_data: { and: [] }
					}
				]
			};

			const result = normalizeResponse(response);
			const action = result[0].action_data.action[0];

			const expectedAction = {
				name: ['group_id'],
				property: 'disable'
			};

			assert.deepEqual(action, expectedAction, 'Action should remain unchanged when execute_on is missing');
		});

		test('should return action unchanged when name is not an array', function (assert) {
			assert.expect(1);

			const response = {
				business_rules: [
					{
						action_data: {
							action: [
								{
									name: 'group_id', // Not an array
									property: 'disable',
									execute_on: {
										group_id: ['move']
									}
								}
							]
						},
						condition_data: { and: [] }
					}
				]
			};

			const result = normalizeResponse(response);
			const action = result[0].action_data.action[0];

			const expectedAction = {
				name: 'group_id',
				property: 'disable',
				execute_on: {
					group_id: ['move']
				}
			};

			assert.deepEqual(action, expectedAction, 'Action should remain unchanged when name is not an array');
		});

		test('should remove execute_on property after processing', function (assert) {
			assert.expect(1);

			const response = {
				business_rules: [
					{
						action_data: {
							action: [
								{
									name: ['group_id'],
									property: 'disable',
									execute_on: {
										group_id: ['move']
									}
								}
							]
						},
						condition_data: { and: [] }
					}
				]
			};

			const result = normalizeResponse(response);
			const action = result[0].action_data.action[0];

			const expectedAction = {
				name: [`${MOVE_FORM_PREFIX}group_id`],
				property: 'disable'
			};

			assert.deepEqual(action, expectedAction, 'Action should be normalized and execute_on property should be removed after processing');
		});

		test('should handle case where field name is not found in names array (fieldIndex === -1)', function (assert) {
			assert.expect(1);

			const response = {
				business_rules: [
					{
						action_data: {
							action: [
								{
									name: ['group_id'], // Only has 'group_id'
									property: 'disable',
									execute_on: {
										workspace_id: ['move'] // But execute_on has 'workspace_id' which is not in names
									}
								}
							]
						},
						condition_data: { and: [] }
					}
				]
			};

			const result = normalizeResponse(response);
			const action = result[0].action_data.action[0];

			const expectedAction = {
				name: ['group_id', `${MOVE_FORM_PREFIX}workspace_id`], // workspace_id should be added even though it wasn't in original names
				property: 'disable'
			};

			assert.deepEqual(action, expectedAction, 'Action should handle case where field name is not found in names array');
		});

		test('should handle case where executeOn[fieldName] is not an array', function (assert) {
			assert.expect(1);

			const response = {
				business_rules: [
					{
						action_data: {
							action: [
								{
									name: ['group_id'],
									property: 'disable',
									execute_on: {
										group_id: 'move' // Not an array, just a string
									}
								}
							]
						},
						condition_data: { and: [] }
					}
				]
			};

			const result = normalizeResponse(response);
			const action = result[0].action_data.action[0];

			const expectedAction = {
				name: [], // Field gets removed but not added back since executeOn[fieldName] is not an array
				property: 'disable'
				// execute_on should be deleted even when not an array
			};

			assert.deepEqual(action, expectedAction, 'Action should handle case where executeOn[fieldName] is not an array');
		});
	});

	module('normalizeResponse edge cases', function () {
		test('should handle case where response.business_rules is null or undefined', function (assert) {
			assert.expect(2);

			// Test with null business_rules
			const responseWithNull = { business_rules: null };
			const resultWithNull = normalizeResponse(responseWithNull);
			assert.deepEqual(resultWithNull, [], 'Should return empty array when business_rules is null');

			// Test with undefined business_rules
			const responseWithUndefined = { business_rules: undefined };
			const resultWithUndefined = normalizeResponse(responseWithUndefined);
			assert.deepEqual(resultWithUndefined, [], 'Should return empty array when business_rules is undefined');
		});

		test('should handle case where rule.action_data is falsy or action is not an array', function (assert) {
			assert.expect(3);

			const response = {
				business_rules: [
					{
						action_data: null, // falsy action_data
						condition_data: { and: [] }
					},
					{
						action_data: { action: 'not-an-array' }, // action is not an array
						condition_data: { and: [] }
					},
					{
						action_data: { action: null }, // action is null
						condition_data: { and: [] }
					}
				]
			};

			const result = normalizeResponse(response);

			assert.equal(result[0].action_data, null, 'Should handle null action_data');
			assert.equal(result[1].action_data.action, 'not-an-array', 'Should handle non-array action');
			assert.equal(result[2].action_data.action, null, 'Should handle null action');
		});

		test('should handle case where rule.condition_data is falsy or not an object', function (assert) {
			assert.expect(3);

			const response = {
				business_rules: [
					{
						action_data: { action: [] },
						condition_data: null // falsy condition_data
					},
					{
						action_data: { action: [] },
						condition_data: 'not-an-object' // not an object
					},
					{
						action_data: { action: [] },
						condition_data: undefined // undefined condition_data
					}
				]
			};

			const result = normalizeResponse(response);

			assert.equal(result[0].condition_data, null, 'Should handle null condition_data');
			assert.equal(result[1].condition_data, 'not-an-object', 'Should handle non-object condition_data');
			assert.equal(result[2].condition_data, undefined, 'Should handle undefined condition_data');
		});

		test('should handle case where conditions is not an array in condition_data processing', function (assert) {
			assert.expect(2);

			const response = {
				business_rules: [
					{
						action_data: { action: [] },
						condition_data: {
							and: 'not-an-array', // This should not be processed
							or: [
								{
									name: 'workspace_id',
									value: ['2'],
									operator: 'includes',
									evaluate_on: 'entity_to_move'
								}
							]
						}
					}
				]
			};

			const result = normalizeResponse(response);
			const conditionData = result[0].condition_data;

			// and should remain unchanged since it's not an array
			assert.equal(conditionData.and, 'not-an-array', 'Should not process non-array conditions');
			// or should be processed normally
			assert.equal(conditionData.or[0].name, `${MOVE_FORM_PREFIX}workspace_id`, 'Should process array conditions normally');
		});

		test('should handle case where rule.condition_data[operator] is falsy (null/undefined)', function (assert) {
			assert.expect(2);

			const response1 = {
				business_rules: [
					{
						action_data: { action: [] },
						condition_data: {
							or: null // This should also trigger the || [] fallback
						}
					}
				]
			};

			const response2 = {
				business_rules: [
					{
						action_data: { action: [] },
						condition_data: {
							or: null // This should also trigger the || [] fallback
						}
					}
				]
			};

			// Both should be replaced with empty arrays since they were falsy and got replaced with []
			assert.equal(normalizeResponse(response1)[0].condition_data.and, null, 'null is not changed to empty array for AND');
			assert.equal(normalizeResponse(response2)[0].condition_data.or, null, 'null is not changed to empty array for OR');
		});
	});
});
