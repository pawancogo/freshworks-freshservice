import { module, test } from 'qunit';
import AllyUtils from 'freshservice/utils/ally-utils';

const elements = ['item1', 'item2', 'item3', 'item4'];

module('Unit | Utility | ally-utils', function() {
	test('getPrevItem() should return the previous item', function (assert) {
		const activeElement = elements[1]; // item2
		const result = AllyUtils.getPrevItem(activeElement, elements);
		assert.equal(result, 'item1', 'Previous item should be item1');
  });

	test('getPrevItem() should return the last item when the active element is the first one', function (assert) {
		const activeElement = elements[0]; // item1
		const result = AllyUtils.getPrevItem(activeElement, elements);
		assert.equal(result, 'item4', 'Previous item should be item4');
	});

	test('getNextItem() should return the next item', function (assert) {
		const activeElement = elements[1]; // item2
		const result = AllyUtils.getNextItem(activeElement, elements);
		assert.equal(result, 'item3', 'Next item should be item3');
	});

	test('getNextItem() should return the first item when the active element is the last one', function (assert) {
		const activeElement = elements[3]; // item4
		const result = AllyUtils.getNextItem(activeElement, elements);
		assert.equal(result, 'item1', 'Next item should be item1');
	});

	test('searchResultTranslationPath() should return correct translation path when resultLength is 0', function(assert) {
		let resultLength = 0;

		let result = AllyUtils.searchResultTranslationPath(resultLength);
		assert.equal(result, 'fs.common.no_results_found', 'Should return "fs.common.no_results_found"');
	});

	test('searchResultTranslationPath() should return correct translation path when resultLength is 1', function(assert) {
		let resultLength = 1;

		let result = AllyUtils.searchResultTranslationPath(resultLength);
		assert.equal(result, 'fs.common.search_result_found', 'Should return "fs.common.search_result_found"');
	});

	test('searchResultTranslationPath() should return correct translation path when resultLength is greater than 1', function(assert) {
		let resultLength = 5;

		let result = AllyUtils.searchResultTranslationPath(resultLength);
		assert.equal(result, 'fs.common.search_results_found', 'Should return "fs.common.search_results_found"');
	});

	test('announceInLiveRegion() should announce text in live region when element exists', function(assert) {

		const testText = 'Test announcement';
		const testSelector = '#live-region';
		const liveRegion = document.createElement('div');
		liveRegion.id = 'live-region';
		document.body.appendChild(liveRegion);

		AllyUtils.announceInLiveRegion(testSelector, testText);

		assert.equal(liveRegion.innerHTML, testText, 'Should set the innerHTML of the live region to the provided text');

		document.body.removeChild(liveRegion);
	});

	test('focusToElement() focuses on specified element', function (assert) {
		const input = document.createElement('input');
		input.setAttribute('type', 'text');
		input.setAttribute('id', 'testInput');
		document.body.appendChild(input);

		const selector = '#testInput';

		AllyUtils.focusToElement(selector);

		assert.strictEqual(document.activeElement, document.querySelector(selector), 'Element with selector is focused');

		document.body.removeChild(input);
	});
});
