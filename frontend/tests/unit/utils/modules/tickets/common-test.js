import { generateTktDeleteUrl } from 'freshservice/utils/modules/ticket/common';
import { module, test } from 'qunit';

module('Unit | Utility | generateTktDeleteUrl', function() {
	test('generates URL for non-archived ticket without additional parameters', function (assert) {
		const url = generateTktDeleteUrl(false, ['123']);
		assert.equal(url, 'tickets/123');
	});

	test('generates URL for archived ticket without additional parameters', function (assert) {
		const url = generateTktDeleteUrl(true, ['123']);
		assert.equal(url, 'tickets/delete_forever?ids=123&archived=true');
	});

	test('includes isExcludeChildIncidents parameter when necessary', function (assert) {
		const url = generateTktDeleteUrl(
			false,
			['123'],
			{ isExcludeChildIncidents: true },
			true
		);
		assert.equal(url, 'tickets/123?isExcludeChildIncidents=true');
	});

	test('does not include isExcludeChildIncidents parameter when includeParams is false', function (assert) {
		const url = generateTktDeleteUrl(
			false,
			['123'],
			{ isExcludeChildIncidents: true },
			false
		);
		assert.equal(url, 'tickets/123');
	});

	test('includes isExcludeChildIncidents parameter for archived tickets when includeParams is true', function (assert) {
		const url = generateTktDeleteUrl(
			true,
			['123'],
			{ isExcludeChildIncidents: true },
			true
		);
		assert.equal(
			url,
			'tickets/delete_forever?ids=123&archived=true&isExcludeChildIncidents=true'
		);
	});
});
