import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { difference, filter, every, intersection } from 'freshservice/utils/set-utils';

module('Unit | Utility | set-utils', function(hooks) {
	setupTest(hooks);
	test('Basic Set Difference', function(assert) {
		const setA = new Set([1, 2, 3, 4]);
		const setB = new Set([2, 3]);

		const differenceSet = difference(setA, setB);

		assert.deepEqual(differenceSet, new Set([1, 4]), 'Correct difference set');
	});

	test('Empty Set Difference', function(assert) {
		const setA = new Set([1, 2, 3]);
		const setB = new Set([1, 2, 3]);

		const differenceSet = difference(setA, setB);

		assert.deepEqual(differenceSet, new Set(), 'Empty difference set');
	});

	test('One Set Empty', function(assert) {
		const setA = new Set();
		const setB = new Set([1, 2, 3]);

		const differenceSet = difference(setA, setB);

		assert.deepEqual(differenceSet, new Set(), 'Empty difference set');
	});

	test('Different Data Types', function(assert) {
		const setA = new Set([1, 'hello', true]);
		const setB = new Set(['hello', false]);

		const differenceSet = difference(setA, setB);

		assert.deepEqual(differenceSet, new Set([1, true]), 'Correct difference set with different data types');
	});

	test("should return true when all elements satisfy the condition", function(assert) {
		const set = new Set([1, 2, 3, 4, 5]);
		const result = every(set, num => num > 0);
		assert.true(result, "All elements are positive, so the result is true");
	});

	test("should return false when at least one element does not satisfy the condition", function(assert) {
		const set = new Set([1, 2, 3, 4, -1]);
		const result = every(set, num => num > 0);
		assert.false(result, "At least one element is not positive, so the result is false");
	});

	test("should return true for an empty set", function(assert) {
		const set = new Set();
		const result = every(set, () => false);
		assert.true(result, "Empty set always returns true regardless of the condition");
	});

	test("should handle a set with one element correctly", function(assert) {
		const set = new Set([42]);
		const resultTrue = every(set, num => num === 42);
		const resultFalse = every(set, num => num !== 42);
		assert.true(resultTrue, "Single element satisfies the condition, so the result is true");
		assert.false(resultFalse, "Single element does not satisfy the condition, so the result is false");
	});

	test("should work with non-numeric values", function(assert) {
		const set = new Set(["apple", "banana", "cherry"]);
		const result = every(set, str => typeof str === "string");
		assert.true(result, "All elements are strings, so the result is true");
	});

	test("should stop evaluating once a condition fails", function(assert) {
		let evaluations = 0;
		const set = new Set([1, 2, -3, 4, 5]);
		every(set, num => {
			evaluations++;
			return num > 0;
		});
		assert.equal(evaluations, 3, "Function stops evaluating after finding the first failure");
	});

	test("should filter elements based on the callback condition", function(assert) {
		const set = new Set([1, 2, 3, 4, 5]);
		const result = filter(set, num => num % 2 === 0);
		assert.deepEqual([...result], [2, 4], "Filters even numbers correctly");
	});

	test("should return an empty set if no elements satisfy the condition", function(assert) {
		const set = new Set([1, 2, 3, 4, 5]);
		const result = filter(set, num => num > 10);
		assert.deepEqual([...result], [], "Returns an empty set when no elements satisfy the condition");
	});

	test("should return the original set if all elements satisfy the condition", function(assert) {
		const set = new Set([1, 2, 3, 4, 5]);
		const result = filter(set, num => num > 0);
		assert.deepEqual([...result], [1, 2, 3, 4, 5], "Returns the original set when all elements satisfy the condition");
	});

	test("should handle an empty set", function(assert) {
		const set = new Set();
		const result = filter(set, num => num % 2 === 0);
		assert.deepEqual([...result], [], "Returns an empty set when input set is empty");
	});

	test("filter should handle a set with one element correctly", function(assert) {
		const set = new Set([42]);
		const resultTrue = filter(set, num => num === 42);
		const resultFalse = filter(set, num => num !== 42);
		assert.deepEqual([...resultTrue], [42], "Filters correctly when the condition matches the single element");
		assert.deepEqual([...resultFalse], [], "Returns an empty set when the single element does not match the condition");
	});

	test("filter should work with non-numeric values", function(assert) {
		const set = new Set(["apple", "banana", "cherry"]);
		const result = filter(set, str => str.startsWith("b"));
		assert.deepEqual([...result], ["banana"], "Filters strings correctly based on the condition");
	});

	test("Intersection with common elements", function(assert) {
		const set1 = new Set([1, 2, 3, 4, 5]);
		const set2 = new Set([3, 4, 5, 6, 7]);
		const expected = new Set([3, 4, 5]);
		assert.deepEqual(intersection(set1, set2), expected, "Should return the common elements");
	});

	test("Intersection with no common elements", function(assert) {
		const set3 = new Set([1, 2, 3]);
		const set4 = new Set([4, 5, 6]);
		const expected = new Set();
		assert.deepEqual(intersection(set3, set4), expected, "Should return an empty set");
	});

	test("Intersection with one empty set", function(assert) {
		const set5 = new Set([1, 2, 3]);
		const set6 = new Set();
		const expected = new Set();
		assert.deepEqual(intersection(set5, set6), expected, "Should return an empty set");
		const set7 = new Set();
		const set8 = new Set([4, 5, 6]);
		assert.deepEqual(intersection(set7, set8), expected, "Should return an empty set");
	});

	test("Intersection with identical sets", function(assert) {
		const set9 = new Set([1, 2, 3]);
		const set10 = new Set([1, 2, 3]);
		const expected = new Set([1,2,3]);
		assert.deepEqual(intersection(set9, set10), expected, "Should return the same set");
	});
})
