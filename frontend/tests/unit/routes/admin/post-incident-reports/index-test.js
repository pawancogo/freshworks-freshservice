import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import sinon from 'sinon';
import Service from '@ember/service';

module('Unit | Route | admin/post-incident-reports/index', function (hooks) {
	setupTest(hooks);

	test('beforeModel redirects to templates route', function (assert) {
		assert.expect(1);
		class StubCurrentAccountService extends Service {}
		this.owner.register('service:current-account', StubCurrentAccountService);
		const route = this.owner.lookup('route:admin/post-incident-reports/index');
		const replaceWithStub = sinon.stub(route, 'replaceWith');
		route.beforeModel();
		assert.ok(
			replaceWithStub.calledWith(
				'admin.post-incident-reports.manage.templates'
			),
			'beforeModel redirects to admin.post-incident-reports.manage.templates'
		);
	});
});
