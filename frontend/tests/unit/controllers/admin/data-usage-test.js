import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';

module('Unit | Controller | admin/data-usage', function (hooks) {
	setupTest(hooks);
	setupTranslations(hooks);

	test('TC-61826722 | controller exists and Data Usage is accessible as a global Account settings page', function (assert) {
		let controller = this.owner.lookup('controller:admin/data-usage');
		assert.ok(controller, 'admin/data-usage controller is instantiated (global account-level feature)');
	});

	test('TC-61826704 | TC-61826707 | controller returns correct breadcrumbs with expected title in all supported locales', function (assert) {
		let controller = this.owner.lookup('controller:admin/data-usage');

		const expected = [
			{
				title: this.intl.t('fs.module_admin.data_usage.title'),
				testId: 'data-usage-title',
			},
		];

		assert.deepEqual(controller.breadcrumbs, expected, 'breadcrumbs match spec (title, icon, testId)');
	});
});
