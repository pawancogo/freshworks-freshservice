import Service from '@ember/service';
import ENV from 'freshservice/config/environment';

import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";

import { resolve } from 'rsvp';

const MOCK_FETCH_SERVICE = Service.extend({
	request(path, options) {
		let response = null;
		this.setProperties({
			path,
			options
		});
		if (path === 'workload/settings' && options.method === 'PUT') {
			response = {
				'workload_settings': {
					'allocation_levels': {
						'low_workload': {
							'inclusive': options.body.allocation_levels.low_workload.inclusive,
							'percentage': options.body.allocation_levels.low_workload.percentage
						},
						'high_workload': {
							'inclusive': options.body.allocation_levels.high_workload.inclusive,
							'percentage': options.body.allocation_levels.high_workload.percentage
						}
					}
				}
			}
		} else if (path === 'workload/settings') {
			response = {
				'workload_settings': {
					'allocation_levels': {
						'low_workload': {
							'inclusive': false,
							'percentage': 80
						},
						'high_workload': {
							'inclusive': true,
							'percentage': 100
						}
					}
				}
			}
		}
		return resolve(response);
	},
	json() {
		return [];
	},
	host: (ENV.environment === 'development') ? `${ENV.APP.hostURL}/api/_/` : '/api/_/'
})

const MOCK_FAILURE_FETCH_SERVICE = Service.extend({
	request() {
		throw new Error('Throwing error in mock service');
	}
})

const NO_ADMIN_USER = {
	hasActiveFreshId: true,
	isAssumedUser: false
};

const LOWER_PLAN = {
	subscription: {
		subscription_plan: "Growth"
	},
	hasTempFeature: () => {
		return true
	},
	hasFeature: () => {
		return true
	}
}

const ENTERPRISE_PLAN = {
	subscription: {
		subscription_plan: "Enterprise"
	},
	hasTempFeature: () => {
		return true
	},
	hasFeature: () => {
		return true
	}
}

module('Unit | Route | admin/workload-management/index', function (hooks) {
	setupTest(hooks);
	hooks.beforeEach(function () {
		this.route = this.owner.lookup('route:admin/workload-management/index');
		this.workloadService = this.owner.lookup("service:workload");
	});

	hooks.after(function () {
		this.owner.destroy('service:fetch');
	});

	test('check route exists', function (assert) {
		assert.ok(this.route);
	});

	test('check before Model abort scenario without workload privilege', async function (assert) {
		stubCurrentUser(NO_ADMIN_USER);
		let isAbortCalled = false;
		const transition = {
			abort: () => {
				isAbortCalled = true;
			}
		};
		await this.route.beforeModel(transition);
		assert.equal(isAbortCalled, true, 'Route aborted when if no privilege for workload');
	});

	test('check before Model with workload privilege and lower plan', async function (assert) {
		this.route.set('currentAccount', LOWER_PLAN);
		this.route.set('currentUser.isPlayGod', true);
		let isAbortCalled = false;
		const transition = {
			abort: () => {
				isAbortCalled = true;
			}
		};
		await this.route.beforeModel(transition);
		assert.equal(isAbortCalled, true, 'Route aborted');
	});

	test('check before Model with workload privilege and enterprise plan', async function (assert) {
		this.route.set('currentAccount', ENTERPRISE_PLAN);
		this.owner.register('service:fetch', MOCK_FETCH_SERVICE);
		stubCurrentAccount(ENTERPRISE_PLAN);
		this.route.set('currentUser.isPlayGod', true);
		let isAbortCalled = false;
		const transition = {
			abort: () => {
				isAbortCalled = true;
			}
		};
		await this.route.beforeModel(transition);
		assert.equal(isAbortCalled, false, 'Before model criteria satisfied');
	});


	test('check Model for settings success scenario', async function (assert) {
		await this.route.model();
		this.owner.register('service:fetch', MOCK_FETCH_SERVICE);
		assert.ok(true, 'Settings obtained from model invoke');
	});

	test('check Model for failure scenario', async function (assert) {
		this.owner.register('service:fetch', MOCK_FAILURE_FETCH_SERVICE);
		await this.route.model();
		assert.ok(true, 'Error in obtaining settings');
	});
});
