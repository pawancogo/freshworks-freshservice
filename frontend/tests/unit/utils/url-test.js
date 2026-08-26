import { module, test } from 'qunit';
import { appendQueryParamsToRelativeUrl } from 'freshservice/utils/url';

module('Unit | Utility | url-utility', function () {
	test('should append query parameters to a relative URL', function (assert) {
		const url = '/search/autocomplete/requesters';
		const queryHash = {
			include_workspaces: 'true',
			belongs_to_workspace_id: '2',
		};

		const result = appendQueryParamsToRelativeUrl(url, queryHash);

		assert.equal(
			result,
			'/search/autocomplete/requesters?include_workspaces=true&belongs_to_workspace_id=2',
			'Appends query parameters correctly to the relative URL'
		);
	});

	test('should handle an empty queryHash', function (assert) {
		const url = '/search/autocomplete/requesters';
		const queryHash = {};

		const result = appendQueryParamsToRelativeUrl(url, queryHash);

		assert.equal(
			result,
			'/search/autocomplete/requesters',
			'Returns the original URL when queryHash is empty'
		);
	});

	test('should append query parameters to a URL that already has query parameters', function (assert) {
		const url = '/search/autocomplete/requesters?existing_param=value';
		const queryHash = {
			include_workspaces: 'true',
			belongs_to_workspace_id: '2',
		};

		const result = appendQueryParamsToRelativeUrl(url, queryHash);

		assert.equal(
			result,
			'/search/autocomplete/requesters?existing_param=value&include_workspaces=true&belongs_to_workspace_id=2',
			'Appends query parameters correctly to a URL that already has query parameters'
		);
	});

	test('should encode query parameter values', function (assert) {
		const url = '/search/autocomplete/requesters';
		const queryHash = {
			special_characters: 'value with spaces & symbols',
		};

		const result = appendQueryParamsToRelativeUrl(url, queryHash);

		assert.equal(
			result,
			'/search/autocomplete/requesters?special_characters=value+with+spaces+%26+symbols',
			'Encodes query parameter values correctly'
		);
	});

	test('should handle a relative URL without a leading slash', function (assert) {
		const url = 'search/autocomplete/requesters';
		const queryHash = {
			include_workspaces: 'true',
		};

		const result = appendQueryParamsToRelativeUrl(url, queryHash);

		assert.equal(
			result,
			'/search/autocomplete/requesters?include_workspaces=true',
			'Handles a relative URL without a leading slash correctly'
		);
	});
});
