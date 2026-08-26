import { module, test, skip } from 'qunit';
import { setupTest } from 'ember-qunit';
import ticketFormFields from 'freshservice/mirage/fixtures/ticket-form-fields';
import srItem from 'freshservice/mirage/fixtures/sr-item-for-br';
import { deepCloneNestedObject } from 'freshservice/utils/common';
import BR_EXECUTOR_DATA from 'freshservice/mirage/fixtures/business-rules-executor';
import BR_EXECUTOR_UTILS from 'freshservice/utils/business-rule-executor';
import { BUSINESS_RULES_URL, customFieldModuleFieldsNameMap, relationShipMap } from 'freshservice/constants/business-rule-executor';
import moment from 'moment';
import { A } from '@ember/array';
import EmberObject from '@ember/object';

const getFormField = (fieldName) => ticketFormFields.find((f) => f.name === fieldName);
const getSRField = (fieldName) => srItem.custom_fields.find((f) => f.name === fieldName)

module('Unit | Utility | business-rule-executor', function(hooks) {
  setupTest(hooks);

  test('setChoices test asserts', function(assert) {
    const statusField = deepCloneNestedObject(getFormField('status')),
      populateConstraint = new Set([2, 3, 4]),
      populateChoicesOutput = JSON.stringify(statusField.choices.filter(choice => populateConstraint.has(choice.id)));

    BR_EXECUTOR_UTILS.setChoices(statusField.choices, populateConstraint, false); // popupate (3rd parameter action.property === 'remove')
    assert.equal(JSON.stringify(statusField.choices), populateChoicesOutput, "set Choices for 'populate'");

    const removeConstraint = new Set([2]),
      removeChoicesOutput = JSON.stringify(statusField.choices.filter(choice => !removeConstraint.has(choice.id)));

    BR_EXECUTOR_UTILS.setChoices(statusField.choices, removeConstraint, true); // remove
    assert.equal(JSON.stringify(statusField.choices), removeChoicesOutput, "set Choices for 'remove'");
  });

  test('setNestedChoices test asserts', function(assert) {
    const categoryField = getFormField('category'),
      categoryFieldPopulateSrc = deepCloneNestedObject(categoryField),
      categoryFieldRemoveSrc = deepCloneNestedObject(categoryField),
      constraint = new Set([58, 59, 60]);

    BR_EXECUTOR_UTILS.setNestedChoices(categoryFieldPopulateSrc, constraint, "populate");
    assert.equal(categoryFieldPopulateSrc.choices[0].display_id, 58);
    assert.equal(categoryFieldPopulateSrc.choices[0].nested_options[0].display_id, 59);
    assert.equal(categoryFieldPopulateSrc.choices[0].nested_options[0].nested_options[0].display_id, 60);

    BR_EXECUTOR_UTILS.setNestedChoices(categoryFieldRemoveSrc, constraint, "remove");
    assert.equal(categoryFieldRemoveSrc.choices[0].display_id, 68);
    assert.equal(categoryFieldRemoveSrc.choices[1].display_id, 73);
    assert.equal(categoryFieldRemoveSrc.choices[2].display_id, 76);
  });

  test('setFormservNestedChoices test asserts', function(assert) {
    const categoryField = getSRField('stage_1'),
      categoryFieldPopulateSrc = deepCloneNestedObject(categoryField),
      categoryFieldRemoveSrc = deepCloneNestedObject(categoryField),
      constraint = new Set(['Hardware_0', 'Hand Tools_1', 'Screw Driver_2']);

    BR_EXECUTOR_UTILS.setFormservNestedChoices(categoryFieldPopulateSrc, constraint, true); // populate
    assert.equal(JSON.stringify(categoryFieldPopulateSrc.choices), JSON.stringify(BR_EXECUTOR_DATA.postPopulateSRNested1.choices), "set setFormservNestedChoices level1 choices for 'populate'");
    assert.equal(JSON.stringify(categoryFieldPopulateSrc.fields[0].choices), JSON.stringify(BR_EXECUTOR_DATA.postPopulateSRNested1.fields[0].choices), "set setFormservNestedChoices level2 choices for 'populate'");
    assert.equal(JSON.stringify(categoryFieldPopulateSrc.fields[0].fields[0].choices), JSON.stringify(BR_EXECUTOR_DATA.postPopulateSRNested1.fields[0].fields[0].choices), "set setFormservNestedChoices level3 choices for 'populate'");

    BR_EXECUTOR_UTILS.setFormservNestedChoices(categoryFieldRemoveSrc, constraint, false); // remove
    assert.equal(JSON.stringify(categoryFieldRemoveSrc.choices), JSON.stringify(BR_EXECUTOR_DATA.postRemoveSRNested1.choices), "set setFormservNestedChoices level1 choices for 'remove'");
    assert.equal(JSON.stringify(categoryFieldRemoveSrc.fields[0].choices), JSON.stringify(BR_EXECUTOR_DATA.postRemoveSRNested1.fields[0].choices), "set setFormservNestedChoices level2 choices for 'remove'");
    assert.equal(JSON.stringify(categoryFieldRemoveSrc.fields[0].fields[0].choices), JSON.stringify(BR_EXECUTOR_DATA.postRemoveSRNested1.fields[0].fields[0].choices), "set setFormservNestedChoices level3 choices for 'remove'");
  });

  test('conditionsHash "not_selected" operator test asserts', function(assert) {
    assert.equal(BR_EXECUTOR_UTILS.conditionsHash.not_selected({valueNumber: 0}), true);
    assert.notEqual(BR_EXECUTOR_UTILS.conditionsHash.not_selected({valueNumber: 1}), true);
  });

  test('conditionsHash "selected" operator test asserts', function(assert) {
    assert.equal(BR_EXECUTOR_UTILS.conditionsHash.selected({valueNumber: 1}), true);
    assert.notEqual(BR_EXECUTOR_UTILS.conditionsHash.selected({valueNumber: 2}), true);
  });

  test('conditionsHash "is" operator test asserts', function(assert) {
    assert.equal(BR_EXECUTOR_UTILS.conditionsHash.is({valueString: 'lorem'}, {valueString: 'lorem'}), true);
    assert.equal(BR_EXECUTOR_UTILS.conditionsHash.is({valueString: '2'}, {valueString: '2'}), true);
    assert.equal(BR_EXECUTOR_UTILS.conditionsHash.is({valueString: 'ipsum'}, {valueString: 'lorem'}), false);
  });

  test('conditionsHash "is" operator with Array.isArray(field.value) test asserts', function(assert) {
    // Test with array of strings
    assert.true(BR_EXECUTOR_UTILS.conditionsHash.is({value: ['lorem', 'ipsum']}, {valueString: 'lorem'}), 'Array contains matching string');
    assert.false(BR_EXECUTOR_UTILS.conditionsHash.is({value: ['lorem', 'ipsum']}, {valueString: 'dolor'}), 'Array does not contain matching string');
    
    // Test with array of objects with id property
    assert.true(BR_EXECUTOR_UTILS.conditionsHash.is({value: [{id: 'lorem'}, {id: 'ipsum'}]}, {valueString: 'lorem'}), 'Array contains matching object with id');
    assert.false(BR_EXECUTOR_UTILS.conditionsHash.is({value: [{id: 'lorem'}, {id: 'ipsum'}]}, {valueString: 'dolor'}), 'Array does not contain matching object with id');
    
    // Test with array of numbers
    assert.true(BR_EXECUTOR_UTILS.conditionsHash.is({value: [1, 2, 3]}, {valueString: '2'}), 'Array contains matching number as string');
    assert.false(BR_EXECUTOR_UTILS.conditionsHash.is({value: [1, 2, 3]}, {valueString: '5'}), 'Array does not contain matching number as string');
    
    // Test with empty array
    assert.false(BR_EXECUTOR_UTILS.conditionsHash.is({value: []}, {valueString: 'lorem'}), 'Empty array returns false');
    
    // Test case insensitive matching (array values are converted to lowercase)
    assert.true(BR_EXECUTOR_UTILS.conditionsHash.is({value: ['LOREM', 'IPSUM']}, {valueString: 'lorem'}), 'Case insensitive matching works for arrays');
  });

  test('conditionsHash "is_not" operator test asserts', function(assert) {
    assert.equal(BR_EXECUTOR_UTILS.conditionsHash.is_not({valueString: 'lorem'}, {valueString: 'lorem'}), false);
    assert.equal(BR_EXECUTOR_UTILS.conditionsHash.is_not({valueString: '2'}, {valueString: '2'}), false);
    assert.equal(BR_EXECUTOR_UTILS.conditionsHash.is_not({valueString: 'ipsum'}, {valueString: 'lorem'}), true);
  });

  test('conditionsHash "is_not" operator with Array.isArray(field.value) test asserts', function(assert) {
    // Test with array of strings
    assert.false(BR_EXECUTOR_UTILS.conditionsHash.is_not({value: ['lorem', 'ipsum']}, {valueString: 'lorem'}), 'Array contains matching string, should return false');
    assert.true(BR_EXECUTOR_UTILS.conditionsHash.is_not({value: ['lorem', 'ipsum']}, {valueString: 'dolor'}), 'Array does not contain matching string, should return true');
    
    // Test with array of objects with id property
    assert.false(BR_EXECUTOR_UTILS.conditionsHash.is_not({value: [{id: 'lorem'}, {id: 'ipsum'}]}, {valueString: 'lorem'}), 'Array contains matching object with id, should return false');
    assert.true(BR_EXECUTOR_UTILS.conditionsHash.is_not({value: [{id: 'lorem'}, {id: 'ipsum'}]}, {valueString: 'dolor'}), 'Array does not contain matching object with id, should return true');
    
    // Test with array of numbers
    assert.false(BR_EXECUTOR_UTILS.conditionsHash.is_not({value: [1, 2, 3]}, {valueString: '2'}), 'Array contains matching number as string, should return false');
    assert.true(BR_EXECUTOR_UTILS.conditionsHash.is_not({value: [1, 2, 3]}, {valueString: '5'}), 'Array does not contain matching number as string, should return true');
    
    // Test with empty array
    assert.true(BR_EXECUTOR_UTILS.conditionsHash.is_not({value: []}, {valueString: 'lorem'}), 'Empty array should return true for is_not');
    
    // Test case insensitive matching (array values are converted to lowercase)
    assert.false(BR_EXECUTOR_UTILS.conditionsHash.is_not({value: ['LOREM', 'IPSUM']}, {valueString: 'lorem'}), 'Case insensitive matching works for arrays, should return false');
    assert.true(BR_EXECUTOR_UTILS.conditionsHash.is_not({value: ['LOREM', 'IPSUM']}, {valueString: 'dolor'}), 'Case insensitive matching works for arrays, should return true');
  });

  test('conditionsHash "greater_than_or_eql" operator test asserts', function(assert) {
    assert.equal(BR_EXECUTOR_UTILS.conditionsHash.greater_than_or_eql({valueNumber: 3}, {valueNumber: 2}), true);
    assert.equal(BR_EXECUTOR_UTILS.conditionsHash.greater_than_or_eql({valueNumber: 2}, {valueNumber: '2'}), true);
    assert.equal(BR_EXECUTOR_UTILS.conditionsHash.greater_than_or_eql({valueNumber: 2}, {valueNumber: 3}), false);
  });

  test('conditionsHash "less_than_or_eql" operator test asserts', function(assert) {
    assert.equal(BR_EXECUTOR_UTILS.conditionsHash.less_than_or_eql({valueNumber: 3}, {valueNumber: 2}), false);
    assert.equal(BR_EXECUTOR_UTILS.conditionsHash.less_than_or_eql({valueNumber: 2}, {valueNumber: '2'}), true);
    assert.equal(BR_EXECUTOR_UTILS.conditionsHash.less_than_or_eql({valueNumber: 2}, {valueNumber: 3}), true);
  });

  test('conditionsHash "greater_than" operator test asserts', function(assert) {
    assert.equal(BR_EXECUTOR_UTILS.conditionsHash.greater_than({valueNumber: 3}, {valueNumber: 2}), true);
    assert.equal(BR_EXECUTOR_UTILS.conditionsHash.greater_than({valueNumber: 2}, {valueNumber: '2'}), false);
    assert.equal(BR_EXECUTOR_UTILS.conditionsHash.greater_than({valueNumber: 2}, {valueNumber: 3}), false);
  });

  test('conditionsHash "less_than" operator test asserts', function(assert) {
    assert.equal(BR_EXECUTOR_UTILS.conditionsHash.less_than({valueNumber: 3}, {valueNumber: 2}), false);
    assert.equal(BR_EXECUTOR_UTILS.conditionsHash.less_than({valueNumber: 2}, {valueNumber: '2'}), false);
    assert.equal(BR_EXECUTOR_UTILS.conditionsHash.less_than({valueNumber: 2}, {valueNumber: 3}), true);
  });

  test('conditionsHash "starts_with" operator test asserts', function(assert) {
    assert.equal(BR_EXECUTOR_UTILS.conditionsHash.starts_with({valueStringTrimmed: 'lorem ipsum'}, {valueString: 'lorem'}), true);
    assert.equal(BR_EXECUTOR_UTILS.conditionsHash.starts_with({valueStringTrimmed: '2ipsum'}, {valueString: '2'}), true);
    assert.equal(BR_EXECUTOR_UTILS.conditionsHash.starts_with({valueStringTrimmed: 'lorem'}, {valueString: 'ipsum lorem'}), false);
  });

  test('conditionsHash "starts_with" operator with Array.isArray(field.value) test asserts', function(assert) {
    // Test with array of strings
    assert.true(BR_EXECUTOR_UTILS.conditionsHash.starts_with({value: ['lorem ipsum', 'dolor sit']}, {valueString: 'lorem'}), 'Array contains value that starts with condition');
    assert.false(BR_EXECUTOR_UTILS.conditionsHash.starts_with({value: ['lorem ipsum', 'dolor sit']}, {valueString: 'sit'}), 'Array does not contain value that starts with condition');
    
    // Test with array of numbers
    assert.true(BR_EXECUTOR_UTILS.conditionsHash.starts_with({value: [123, 456, 789]}, {valueString: '12'}), 'Array contains number that starts with condition');
    assert.false(BR_EXECUTOR_UTILS.conditionsHash.starts_with({value: [123, 456, 789]}, {valueString: '99'}), 'Array does not contain number that starts with condition');
    
    // Test with mixed array
    assert.true(BR_EXECUTOR_UTILS.conditionsHash.starts_with({value: ['lorem', 123, 'dolor']}, {valueString: 'lor'}), 'Mixed array contains value that starts with condition');
    assert.true(BR_EXECUTOR_UTILS.conditionsHash.starts_with({value: ['lorem', 123, 'dolor']}, {valueString: '1'}), 'Mixed array contains number that starts with condition');
    
    // Test with empty array
    assert.false(BR_EXECUTOR_UTILS.conditionsHash.starts_with({value: []}, {valueString: 'lorem'}), 'Empty array returns false');
    
    // Test case insensitive matching (array values are converted to lowercase)
    assert.true(BR_EXECUTOR_UTILS.conditionsHash.starts_with({value: ['LOREM IPSUM', 'DOLOR SIT']}, {valueString: 'lorem'}), 'Case insensitive matching works for arrays');
    assert.false(BR_EXECUTOR_UTILS.conditionsHash.starts_with({value: ['LOREM IPSUM', 'DOLOR SIT']}, {valueString: 'sit'}), 'Case insensitive matching works for arrays');
  });

  test('conditionsHash "ends_with" operator test asserts', function(assert) {
    assert.equal(BR_EXECUTOR_UTILS.conditionsHash.ends_with({valueStringTrimmed: 'ipsum lorem'}, {valueString: 'lorem'}), true);
    assert.equal(BR_EXECUTOR_UTILS.conditionsHash.ends_with({valueStringTrimmed: '2ipsum2'}, {valueString: '2'}), true);
    assert.equal(BR_EXECUTOR_UTILS.conditionsHash.ends_with({valueStringTrimmed: 'lorem'}, {valueString: 'lorem ipsum'}), false);
  });

  test('conditionsHash "ends_with" operator with Array.isArray(field.value) test asserts', function(assert) {
    // Test with array of strings
    assert.true(BR_EXECUTOR_UTILS.conditionsHash.ends_with({value: ['ipsum lorem', 'sit dolor']}, {valueString: 'lorem'}), 'Array contains value that ends with condition');
    assert.false(BR_EXECUTOR_UTILS.conditionsHash.ends_with({value: ['ipsum lorem', 'sit dolor']}, {valueString: 'ipsum'}), 'Array does not contain value that ends with condition');
    
    // Test with array of numbers
    assert.true(BR_EXECUTOR_UTILS.conditionsHash.ends_with({value: [123, 456, 789]}, {valueString: '23'}), 'Array contains number that ends with condition');
    assert.false(BR_EXECUTOR_UTILS.conditionsHash.ends_with({value: [123, 456, 789]}, {valueString: '99'}), 'Array does not contain number that ends with condition');
    
    // Test with mixed array
    assert.true(BR_EXECUTOR_UTILS.conditionsHash.ends_with({value: ['lorem', 123, 'dolor']}, {valueString: 'rem'}), 'Mixed array contains value that ends with condition');
    assert.true(BR_EXECUTOR_UTILS.conditionsHash.ends_with({value: ['lorem', 123, 'dolor']}, {valueString: '3'}), 'Mixed array contains number that ends with condition');
    
    // Test with empty array
    assert.false(BR_EXECUTOR_UTILS.conditionsHash.ends_with({value: []}, {valueString: 'lorem'}), 'Empty array returns false');
    
    // Test case insensitive matching (array values are converted to lowercase)
    assert.true(BR_EXECUTOR_UTILS.conditionsHash.ends_with({value: ['IPSUM LOREM', 'SIT DOLOR']}, {valueString: 'lorem'}), 'Case insensitive matching works for arrays');
    assert.false(BR_EXECUTOR_UTILS.conditionsHash.ends_with({value: ['IPSUM LOREM', 'SIT DOLOR']}, {valueString: 'ipsum'}), 'Case insensitive matching works for arrays');
  });

  test('conditionsHash "is_empty" operator test asserts', function(assert) {
    // String values
    assert.false(BR_EXECUTOR_UTILS.conditionsHash.is_empty({valueStringTrimmed: 'lorem'}), 'Non-empty string is not empty');
    assert.true(BR_EXECUTOR_UTILS.conditionsHash.is_empty({valueStringTrimmed: ''}), 'Empty string is empty');
    
    // Array values (for multi-select, attachment fields)
    assert.true(BR_EXECUTOR_UTILS.conditionsHash.is_empty({value: []}), 'Empty array is empty');
    assert.false(BR_EXECUTOR_UTILS.conditionsHash.is_empty({value: [1, 2, 3]}), 'Non-empty array is not empty');
    assert.false(BR_EXECUTOR_UTILS.conditionsHash.is_empty({value: ['lorem']}), 'Array with values is not empty');
    
    // Object with length property (EmberData relationships)
    assert.true(BR_EXECUTOR_UTILS.conditionsHash.is_empty({value: {length: 0}}), 'Object with length 0 is empty');
    assert.false(BR_EXECUTOR_UTILS.conditionsHash.is_empty({value: {length: 3}}), 'Object with length > 0 is not empty');
    
    // Null/undefined values
    assert.true(BR_EXECUTOR_UTILS.conditionsHash.is_empty({value: null, valueStringTrimmed: ''}), 'Null value is empty');
    assert.true(BR_EXECUTOR_UTILS.conditionsHash.is_empty({value: undefined, valueStringTrimmed: ''}), 'Undefined value is empty');
  });

  test('conditionsHash "is_not_empty" operator test asserts', function(assert) {
    // String values
    assert.true(BR_EXECUTOR_UTILS.conditionsHash.is_not_empty({valueStringTrimmed: 'lorem'}), 'Non-empty string is not empty');
    assert.false(BR_EXECUTOR_UTILS.conditionsHash.is_not_empty({valueStringTrimmed: ''}), 'Empty string is empty');
    
    // Array values (for multi-select, attachment fields)
    assert.false(BR_EXECUTOR_UTILS.conditionsHash.is_not_empty({value: []}), 'Empty array is empty');
    assert.true(BR_EXECUTOR_UTILS.conditionsHash.is_not_empty({value: [1, 2, 3]}), 'Non-empty array is not empty');
    assert.true(BR_EXECUTOR_UTILS.conditionsHash.is_not_empty({value: ['lorem']}), 'Array with values is not empty');
    
    // Object with length property (EmberData relationships)
    assert.false(BR_EXECUTOR_UTILS.conditionsHash.is_not_empty({value: {length: 0}}), 'Object with length 0 is empty');
    assert.true(BR_EXECUTOR_UTILS.conditionsHash.is_not_empty({value: {length: 3}}), 'Object with length > 0 is not empty');
    
    // Null/undefined values
    assert.false(BR_EXECUTOR_UTILS.conditionsHash.is_not_empty({value: null, valueStringTrimmed: ''}), 'Null value is empty');
    assert.false(BR_EXECUTOR_UTILS.conditionsHash.is_not_empty({value: undefined, valueStringTrimmed: ''}), 'Undefined value is empty');
  });

  test('conditionsHash "contains" operator test asserts', function(assert) {
    assert.equal(BR_EXECUTOR_UTILS.conditionsHash.contains({value: 'lorem'}, {value: ['lorem']}), true);
    assert.equal(BR_EXECUTOR_UTILS.conditionsHash.contains({value: ['lorem']}, {value: 'lorem'}), true);
    assert.equal(BR_EXECUTOR_UTILS.conditionsHash.contains({value: ['lorem']}, {value: ['lorem']}), true);
    assert.equal(BR_EXECUTOR_UTILS.conditionsHash.contains({value: 'ipsum'}, {value: ['lorem']}), false);
    assert.equal(BR_EXECUTOR_UTILS.conditionsHash.contains({value: ['ipsum']}, {value: 'lorem'}), false);
    assert.equal(BR_EXECUTOR_UTILS.conditionsHash.contains({value: ['ipsum']}, {value: ['lorem']}), false);
  });

  test('conditionsHash "does_not_contain" operator test asserts', function(assert) {
    assert.equal(BR_EXECUTOR_UTILS.conditionsHash.does_not_contain({value: 'lorem'}, {value: ['lorem']}), false);
    assert.equal(BR_EXECUTOR_UTILS.conditionsHash.does_not_contain({value: ['lorem']}, {value: 'lorem'}), false);
    assert.equal(BR_EXECUTOR_UTILS.conditionsHash.does_not_contain({value: ['lorem']}, {value: ['lorem']}), false);
    assert.equal(BR_EXECUTOR_UTILS.conditionsHash.does_not_contain({value: 'ipsum'}, {value: ['lorem']}), true);
    assert.equal(BR_EXECUTOR_UTILS.conditionsHash.does_not_contain({value: ['ipsum']}, {value: 'lorem'}), true);
    assert.equal(BR_EXECUTOR_UTILS.conditionsHash.does_not_contain({value: ['ipsum']}, {value: ['lorem']}), true);
  });

  // Have to revisit these cases in br fixes 3, as cases itself are not valid
  skip('conditionsHash "date_operators" operator test asserts', function(assert) {

    const currentUser = this.owner.lookup('service:current-user');
    const dateString = moment('2022-06-24', 'YYYY-MM-DD').format(); // 2022-06-24T00:00:00+05:30
    const twoDaysAgo = moment().subtract(2, 'days').format();
    const twoDaysAway = moment().add(2, 'days').format();
    const services = { currentUser };

    assert.equal(BR_EXECUTOR_UTILS.conditionsHash.date_operators({value: 'lorem'}, {operator: 'is_empty_empty'}, services), false);
    assert.equal(BR_EXECUTOR_UTILS.conditionsHash.date_operators({value: 'lorem'}, {operator: 'is_empty'}, services), true);
    assert.equal(BR_EXECUTOR_UTILS.conditionsHash.date_operators({value: dateString}, {value: [moment('2022-06-24', 'YYYY-MM-DD').format(), moment('2022-06-25', 'YYYY-MM-DD').format()], operator: 'is_in_the_range'}, services), true);
    assert.equal(BR_EXECUTOR_UTILS.conditionsHash.date_operators({value: dateString}, {value: [moment('2022-06-24', 'YYYY-MM-DD').format(), moment('2022-06-24', 'YYYY-MM-DD').format()], operator: 'is_in_the_range'}, services), true);
    assert.equal(BR_EXECUTOR_UTILS.conditionsHash.date_operators({value: dateString}, {value: moment('2022-06-24', 'YYYY-MM-DD').format(), operator: 'is'}, services), true);
    assert.equal(BR_EXECUTOR_UTILS.conditionsHash.date_operators({value: dateString}, {value: moment('2022-06-25', 'YYYY-MM-DD').format(), operator: 'is_not'}, services), true);
    assert.equal(BR_EXECUTOR_UTILS.conditionsHash.date_operators({value: dateString}, {operator: 'is_not_empty'}, services), false);
    assert.equal(BR_EXECUTOR_UTILS.conditionsHash.date_operators({value: dateString}, {value: moment('2022-06-23', 'YYYY-MM-DD').format(), operator: 'greater_than'}, services), true);
    assert.equal(BR_EXECUTOR_UTILS.conditionsHash.date_operators({value: dateString}, {value: moment('2022-06-24', 'YYYY-MM-DD').format(), operator: 'greater_than_or_eql'}, services), true);
    assert.equal(BR_EXECUTOR_UTILS.conditionsHash.date_operators({value: dateString}, {value: moment('2022-06-25', 'YYYY-MM-DD').format(), operator: 'less_than'}, services), true);
    assert.equal(BR_EXECUTOR_UTILS.conditionsHash.date_operators({value: dateString}, {value: moment('2022-06-24', 'YYYY-MM-DD').format(), operator: 'less_than_or_eql'}, services), true);
    assert.equal(BR_EXECUTOR_UTILS.conditionsHash.date_operators({value: twoDaysAgo}, {value: '', valueNumber: 2, operator: 'exactly_ago'}, services), true);
    assert.equal(BR_EXECUTOR_UTILS.conditionsHash.date_operators({value: twoDaysAgo}, {value: '', valueNumber: 8, operator: 'not_exactly_ago'}, services), true);
    assert.equal(BR_EXECUTOR_UTILS.conditionsHash.date_operators({value: twoDaysAway}, {value: '', valueNumber: 2, operator: 'exactly_away'}, services), true);
    assert.equal(BR_EXECUTOR_UTILS.conditionsHash.date_operators({value: twoDaysAway}, {value: '', valueNumber: 8, operator: 'not_exactly_away'}, services), true);
    assert.equal(BR_EXECUTOR_UTILS.conditionsHash.date_operators({value: twoDaysAgo}, {value: '', valueNumber: 2, operator: 'atleast_ago'}, services), true);
    assert.equal(BR_EXECUTOR_UTILS.conditionsHash.date_operators({value: twoDaysAgo}, {value: '', valueNumber: 8, operator: 'not_atleast_ago'}, services), true);
    assert.equal(BR_EXECUTOR_UTILS.conditionsHash.date_operators({value: twoDaysAway}, {value: '', valueNumber: 2, operator: 'atleast_away'}, services), true);
    assert.equal(BR_EXECUTOR_UTILS.conditionsHash.date_operators({value: twoDaysAway}, {value: '', valueNumber: 8, operator: 'not_atleast_away'}, services), true);
  });

  test('BUSINESS_RULES_URL test', function(assert) {
        // Mock window.strategyUtils.getStrategy to return true for BR_INCLUDE_WORKSPACE
    const originalStrategyUtils = window.strategyUtils;
    
    window.strategyUtils = {
      registerStrategy: () => {},
      getStrategy: (key) => {
        if (key === 'BR_INCLUDE_WORKSPACE') {
          return false;
        }
        return null;
      }
    };
    assert.equal(BUSINESS_RULES_URL({moduleType: 'ticket', cfNamePrefix: 'cf_'}), 'business_rules?ember_api=true&module_type=ticket&item_id=null&requester=&requested_for=&include_workspace=false&filter_by_default_form_action=true&form_type=new_form&user_type=null&module_id=&cf_name_prefix=cf_');

    // Restore original strategyUtils
    window.strategyUtils = originalStrategyUtils;
  });

  test('MSP_ENV: BUSINESS_RULES_URL test', function(assert) {
    // Mock window.strategyUtils.getStrategy to return true for BR_INCLUDE_WORKSPACE
    const originalAccountMode = window.ACCOUNT_ATTRIBUTES.bootstrap.mode;
    const originalStrategyUtils = window.strategyUtils;
    window.ACCOUNT_ATTRIBUTES.bootstrap.mode = 'msp';
    window.strategyUtils = {
      registerStrategy: () => {},
      getStrategy: (key) => {
        if (key === 'BR_INCLUDE_WORKSPACE') {
          return true;
        }
        return null;
      }
    };

    assert.equal(BUSINESS_RULES_URL({moduleType: 'ticket', cfNamePrefix: 'cf_'}), 'business_rules?ember_api=true&module_type=ticket&item_id=null&requester=&requested_for=&include_workspace=true&form_type=new_form&user_type=null&module_id=&cf_name_prefix=cf_');
    
    // Restore original strategyUtils
    window.strategyUtils = originalStrategyUtils;
    window.ACCOUNT_ATTRIBUTES.bootstrap.mode = originalAccountMode;
  });

  test('optimizeRulesAndPrepareInitData test', function(assert) {
    const rules = [{
      "condition_data": {"all": [{ "name": "status", "evaluate_on": "ticket"}]},
      "action_data": {
        "action": [
          {
            "name": ["category"],
            "values": [{
              "display_id": 58,
              "nested_options": [{
                "display_id": 59,
                "nested_options": [{
                  "display_id": 60,
                  "nested_options": null
                },
                {
                  "display_id": 61,
                  "nested_options": null
                }]
              }]
            }],
            "property": "populate",
            "nested_levels": ["sub_category", "item_category"]
          },
          {
            "name": ["customFields.category"],
            "values": [{
              "display_id": 58,
              "nested_options": []
            },{
              "display_id": 59
            }],
            "property": "remove"
          },
          {
            "name": ["status"],
            "values": [1, 2, 3],
            "property": "populate"
          },
          {
            "name": ["status"],
            "values": [1],
            "property": "remove"
          },
          {
            "name": ["priority"],
            "values": [1, 2, 3],
            "property": "remove"
          },
          {
            "name": ["priority"],
            "values": [1],
            "property": "populate"
          }
        ]
      }
    }];
    const prefix = { formSchema: 'customFields.', fieldName: 'cf_' };
    const executionInitiators = new Set();
    assert.equal(rules[0].action_data.action.length, 6, 'Initial rule actions has length 6');

    // default & ticket module
    BR_EXECUTOR_UTILS.optimizeRulesAndPrepareInitData(rules, { module: 'ticket', prefix }, executionInitiators);

    assert.equal(rules[0].action_data.action.length, 5, 'Optimized rule actions has length 5');
    assert.deepEqual(rules[0].action_data.action[0].values, [58, 59, 60, 61 ], 'action values of nested field has been replaced with Display IDs - ');
    assert.deepEqual(rules[0].action_data.action[1].values, [59], 'action values has invalid data-format has been excluded');
    assert.deepEqual(rules[0].action_data.action[4].values, [1], 'delete "remove" from "remove > populate" action pattern has been succeeded');
    assert.equal(rules[0].action_data.action[4].property, "populate", 'delete "remove" from "remove > populate" action pattern has been succeeded - property name test');
    assert.equal(executionInitiators.has('status'), true, 'executionInitiators has set to have condition_data');
    assert.equal(executionInitiators.size, 1, 'executionInitiators has correct size');
    assert.deepEqual(customFieldModuleFieldsNameMap[rules[0].action_data.action[1].name], 'cf_category', 'customFieldModuleFieldsNameMap has been updated to have difference in "formSchema" & "fieldName" prefixes');

    // service_request module
    rules[0].condition_data = {"any": [{ "name": "customFields.cf_category", "evaluate_on": "service_request"}, { "name": "cf_category", "evaluate_on": "service_request"}]};
    BR_EXECUTOR_UTILS.optimizeRulesAndPrepareInitData(rules, { module: 'service_request', prefix }, executionInitiators);
    assert.equal(executionInitiators.size, 7, 'executionInitiators has been updated to have SR specific condition-naming patterns');
    assert.deepEqual([...executionInitiators], ["status", "customFields.cf_category", "customFieldsCfCategory", "category", "cf_category", "customFields.category", "cfCategory"], "executionInitiators has been updated correctly")
  });

  test('resetFieldStatesChoices test', function(assert) {
    const fieldState = {
      priority: { choices: [1, 2, 3], hasReverse: true },
      status: { choices: [4], hasReverse: false }
    };
    assert.equal(fieldState.priority.choices.length, 3, 'Default choices check');
    assert.equal(fieldState.status.choices.length, 1, 'Default choices check');
    BR_EXECUTOR_UTILS.resetFieldStatesChoices(fieldState);
    assert.equal(fieldState.priority.choices.length, 0, 'fieldState has been reset');
    assert.equal(fieldState.status.choices.length, 1, 'fieldState should not be reset');
  });

  test('excludeHiddenFields test', function(assert) {
    const payload = {status: 2, priority: 3, impact: 6, custom_fields: {customfield: 4}};
    const hiddenFields = ['priority', 'customFields.customfield', 'customField.cf_customfield1', 'customField.customfield2'];
    BR_EXECUTOR_UTILS.excludeHiddenFields(payload, hiddenFields, 'ticket');
    assert.deepEqual(payload, {priority: 3, status: 2, impact: 6, custom_fields: {}}, 'Ticket - Hidden custom fields has been excluded from payload');

    const srPayload = {status: 2, custom_fields: {'customfield1': 4, 'customfield2': 5, color: 6}};
    BR_EXECUTOR_UTILS.excludeHiddenFields(srPayload, hiddenFields, 'service_request');
    assert.deepEqual(srPayload, {status: 2, custom_fields: {color: 6}}, 'SR - HiddenFields has been excluded from payload');
  });

  test('brModifiedFieldStates test', function(assert) {
    const initialState = {
      optional: ['priority', 'status'],
      disabled: ['priority'],
      hidden: ['status']
    };
    const brState = {
      priority: { required: false },
      'customFields.customfield': { editable: false },
      'customField.cf_customfield': { editable: true },
      'customFields.hiddenCustomfield': { hidden: true },
    };

    const ticketActual = BR_EXECUTOR_UTILS.brModifiedFieldStates({ initialState, brState, module: 'ticket', accountId: 1 });
    const ticketExpected = {
      "hidden": ["customFields.hiddenCustomfield"],
      "validationExcludes": {
        "disabled": ["customfield_1", "hiddenCustomfield_1"],
        "hidden": ["hiddenCustomfield_1"],
        "optional": ["customfield_1", "customField.cf_customfield", "hiddenCustomfield_1"]
      }
    };

    assert.deepEqual(ticketActual, ticketExpected, 'Ticket - brModifiedFieldStates test');

    const srBrState = {
      priority: { required: true },
      'customFields.customfield': { editable: false },
      'customField.cf_fieldname': { editable: true },
      'customField.customfield': { hidden: true },
    };
    const srFields = [
      {
        name: 'customfield',
        formserv_field_name: 'customfield_formserv_name'
      }, {
        name: 'cf_fieldname',
        formserv_field_name: 'cf_formserv_name'
      }
    ]
    const srActual = BR_EXECUTOR_UTILS.brModifiedFieldStates({ initialState, brState: srBrState, module: 'service_request', accountId: 1, fieldSchema: srFields });
    const srExpected = {
      "hidden": ["customField.customfield"],
      "validationExcludes": {
        "disabled": ["customfield_formserv_name", "customfield_formserv_name"],
        "hidden": ["customfield_formserv_name"],
        "optional": ["customfield_formserv_name","cf_formserv_name","customfield_formserv_name"]
      }
    };
    assert.deepEqual(srActual, srExpected, 'Ticket - brModifiedFieldStates test');
  });

  test('convertLookupFieldValues test', function(assert) {
    const invalidValue = 5;
    const sigleLookupValue = {id: 2};
    const multiLookupInvalidValue = [];
    const multiLookupValue = [{id: 2}, {id: 3}];
    assert.equal(BR_EXECUTOR_UTILS.convertLookupFieldValues(invalidValue), 5, 'invalidValue test');
    assert.equal(BR_EXECUTOR_UTILS.convertLookupFieldValues(sigleLookupValue), 2, 'sigleLookupValue test');
    assert.deepEqual(BR_EXECUTOR_UTILS.convertLookupFieldValues(multiLookupInvalidValue), [], 'multiLookupInvalidValue test');
    assert.deepEqual(BR_EXECUTOR_UTILS.convertLookupFieldValues(multiLookupValue), [2, 3], 'multiLookupValue test');
  });

  test('combinePopulateRemoveActions test', function(assert) {
    const action1 = [];
    const action2 = [{property: 'populate',values: new Set([1])}, {property: 'remove',values: new Set()}];
    const action3 = [{property: 'populate', values: new Set([1, 2, 3, 4])}, {property: 'remove',values: new Set([1, 2])}];

    assert.deepEqual(BR_EXECUTOR_UTILS.combinePopulateRemoveActions(action1), {}, 'empty action test');
    assert.deepEqual(Array.from(BR_EXECUTOR_UTILS.combinePopulateRemoveActions(action2).values), [1], 'empty "remove" action test');
    assert.deepEqual(BR_EXECUTOR_UTILS.combinePopulateRemoveActions(action3).property, 'populate', 'valid "populate > remove" property - test');
    assert.deepEqual(Array.from(BR_EXECUTOR_UTILS.combinePopulateRemoveActions(action3).values), [3, 4], 'valid "populate > remove" values - test');
  });

  test('setSrValidationExcludes test', function(assert) {
    const modelSchema = {
      childItems: [{
        service_item_id: 11,
        brExecutor: {
          getFieldStates: (childItemId) => { return {excludes: {[childItemId]: {optional: ['lorem', 'ipsum']}}} }
        }
      }, {
        service_item_id: 12,
        brExecutor: {
          getFieldStates: (childItemId) => { return {excludes: {[childItemId]: {optional: []}}} }
        }
      }]
    };
    const formId = 10;
    const brFieldStates = {
      excludes: { [formId]: { optional: ['bundleitem_13', 'bundleitem_14'] } }
    };

    const childItems = A([
      {id: 11, formId: 11},
      {id: 12, formId: 12}
    ]);

    BR_EXECUTOR_UTILS.setSrValidationExcludes(modelSchema, formId, brFieldStates, childItems);
    assert.deepEqual(brFieldStates.excludes.bundle_items, {'10':['13', '14']}, 'bundle_items - excludes test');
    assert.deepEqual(brFieldStates.excludes['11'], {optional: ['lorem', 'ipsum']}, 'child item - excludes test');
  });

  test('it maps requestedItems correctly', function(assert) {
    let mockModelWithItems = EmberObject.create({
      requestedItems: A([
        { item: { id: '1' } },
        { item: { id: '2' } },
        { item: { id: '3' } }
      ])
    });
    let resultWithItems = relationShipMap.requestedItems(mockModelWithItems);
    assert.deepEqual(resultWithItems, ['1', '2', '3'], 'Maps requestedItems correctly');

    // no requestedItems
    let mockModelWithNoItems = EmberObject.create({
      requestedItems: null
    });
    let resultWithNoItems = relationShipMap.requestedItems(mockModelWithNoItems);
    assert.deepEqual(resultWithNoItems, undefined, 'Handles no requestedItems correctly');

    // empty requestedItems
    let mockModelWithEmptyItems = EmberObject.create({
      requestedItems: A()
    });
    let resultWithEmptyItems = relationShipMap.requestedItems(mockModelWithEmptyItems);
    assert.deepEqual(resultWithEmptyItems, [], 'Handles empty requestedItems correctly');
  });

});
