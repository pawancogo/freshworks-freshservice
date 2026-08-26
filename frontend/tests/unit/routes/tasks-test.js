import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import sinon from 'sinon';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import * as setModuleTabObj from 'freshservice/utils/set-module-tab';

const testCurrentAccount = {
	features: ['task_management']
};

const testCurrentUser = {
	userData: {
		ability_list: ['manage_tickets', 'view_problems', 'view_changes', 'view_releases', 'view_projects', 'manage_ticket_tasks']
	}
};

module('Unit | Route | tasks', function (hooks) {
	setupTest(hooks);

	hooks.beforeEach(function () {
		stubCurrentAccount(testCurrentAccount);
		stubCurrentUser(testCurrentUser);
	});

	test('it exists', function (assert) {
		let route = this.owner.lookup('route:tasks');
		assert.ok(route);
	});

	test('beforeModel calls setModuleTab when transition.from is present', function (assert) {
		assert.expect(1);

		let route = this.owner.lookup('route:tasks');
		let setModuletabStub = sinon.stub(setModuleTabObj, 'setModuleTab');
		let transitionToStub = sinon.stub(route, 'transitionTo');

		let transition = {
			abort: sinon.stub(),
			from: { name: 'from.route' },
			targetName: 'target.route',
			to: { queryParams: {} }
		};

		route.beforeModel(transition);

		assert.ok(setModuletabStub.calledWith('target.route'), 'setModuleTab was called with the correct target name');
		
		setModuletabStub.restore();
		transitionToStub.restore();
	});
});
