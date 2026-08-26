import { module, test } from 'qunit';
import { TINYMCE_EDITOR_CONFIG_ARTICLE } from 'freshservice/constants/tinymce-editor/article';

const linkPostProcess = TINYMCE_EDITOR_CONFIG_ARTICLE.tinymceInit.link_attributes_postprocess;

module('Unit | constants | tinymce-editor/article', function () {
	module('link_attributes_postprocess', function () {
		test('strips redundant mailto: prefix when address already carries a scheme', function (assert) {
			const attrs = { href: 'mailto:https://example.com' };
			linkPostProcess(attrs);
			assert.strictEqual(
				attrs.href,
				'https://example.com',
				'mailto: prefix should be removed so the real scheme wins'
			);
		});

		test('leaves regular mailto addresses untouched', function (assert) {
			const attrs = { href: 'mailto:user@example.com' };
			linkPostProcess(attrs);
			assert.strictEqual(
				attrs.href,
				'mailto:user@example.com',
				'plain mailto address must remain unchanged'
			);
		});

		test('does nothing when href does not start with mailto:', function (assert) {
			const attrs = { href: 'https://example.com' };
			linkPostProcess(attrs);
			assert.strictEqual(
				attrs.href,
				'https://example.com',
				'non mailto href should be left as-is'
			);
		});

		test('does nothing when href is missing or not a string', function (assert) {
			const undefinedAttrs = {};
			linkPostProcess(undefinedAttrs);
			assert.deepEqual(undefinedAttrs, {}, 'missing href should not mutate attrs');

			const numericAttrs = { href: 42 };
			linkPostProcess(numericAttrs);
			assert.strictEqual(numericAttrs.href, 42, 'non-string href should be left as-is');
		});

		test('does not throw when attrs is null or undefined', function (assert) {
			assert.expect(2);
			linkPostProcess(undefined);
			assert.ok(true, 'undefined attrs should be handled gracefully via optional chaining');
			linkPostProcess(null);
			assert.ok(true, 'null attrs should be handled gracefully via optional chaining');
		});
	});
});
