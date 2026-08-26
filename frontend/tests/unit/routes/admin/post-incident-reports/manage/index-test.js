import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import sinon from 'sinon';

module(
	'Unit | Route | admin/post-incident-reports/manage/index',
	function (hooks) {
		setupTest(hooks);

		test('beforeModel redirects to templates route', function (assert) {
			assert.expect(1);
			const route = this.owner.lookup(
				'route:admin/post-incident-reports/manage/index'
			);
			const replaceWithStub = sinon.stub(route, 'replaceWith');
			route.beforeModel();
			assert.ok(
				replaceWithStub.calledWith(
					'admin.post-incident-reports.manage.templates'
				),
				'beforeModel redirects to admin.post-incident-reports.manage.templates'
			);
		});
	}
);
