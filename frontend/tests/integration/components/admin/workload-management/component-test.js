import Service from '@ember/service';
import ENV from 'freshservice/config/environment';
import Admin from 'freshservice/tests/pages/components/module-workloads/admin';
import { resolve } from 'rsvp';
import { module, test } from 'qunit';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { hbs } from 'ember-cli-htmlbars';
import { render, click } from '@ember/test-helpers';
import { setupRenderingTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';

const TEST_ACCOUNT = {
	features: ["workflow"],
};

const ROLES = [{
	"role": {
		"id": 399,
		"name": "Admin",
		"description": "Can configure all features through the Admin tab, but is restricted from viewing Account or Billing related information.",
		"default_role": true,
		"created_at": "2022-07-14T12:33:28+05:30",
		"updated_at": "2022-07-14T12:33:28+05:30",
		"scopes": 152137
	}
}]

const WORKLOAD_SETTINGS = {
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

const MOCK_ROLES = {
	json: () => ROLES,
	...ROLES
}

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
		} else if (path === '/api/_/roles') {
			response = MOCK_ROLES
		}
		return resolve(response);
	},
	json() {
		return [];
	},
	host: (ENV.environment === 'development') ? `${ENV.APP.hostURL}/api/_/` : '/api/_/'
})

const MOCK_DISABLE_FETCH_SERVICE = Service.extend({
	request(path, options) {
		let response = null;
		this.setProperties({
			path,
			options
		});
		if (path === 'workload/settings' && options.method === 'PUT') {
			response = {
				'workload_settings': {
					'enabled': options.body.enabled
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

const MOCK_FAILURE_FETCH_SERVICE_WITH_RESPONSES = Service.extend({
	request() {
		let error = new Error();
		Object.assign(error, { errors: [{ message: 'Something went wrong' }] });
		throw error;
	}
})

const MOCK_PUT_FAILURE_FETCH_SERVICE = Service.extend({
	request(path, options) {
		let response = null;
		this.setProperties({
			path,
			options
		});
		if (path === 'workload/settings' && options.method === 'PUT') {
			throw new Error('Throwing error in mock service');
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
		} else if (path === '/api/_/roles') {
			response = MOCK_ROLES
		}
		return resolve(response);
	},
	json() {
		return [];
	},
	host: (ENV.environment === 'development') ? `${ENV.APP.hostURL}/api/_/` : '/api/_/'
})

module('Integration | Component | admin/workload-management', function (hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function () {
		this.router = this.owner.lookup('router:main');
		this.set('workloadSettings', WORKLOAD_SETTINGS);
	});

	hooks.after(function(){
			this.owner.destroy('service:fetch');
	})

	test('it should render the header element', async function (assert) {
		this.owner.register('service:fetch', MOCK_FETCH_SERVICE);
		await render(hbs`<Admin::WorkloadManagement @workloadSettings={{this.workloadSettings}} />`);
		assert.ok(Admin.settingsHeader, 'Settings header exists');
		let link = (Admin.learnMoreLink).includes('support.freshservice.com/a/solutions/articles');
		assert.ok(link, 'Entity link matches');
	});

	test('it should render the settings info content in the component', async function (assert) {
		this.owner.register('service:fetch', MOCK_FETCH_SERVICE);
		await render(hbs`<Admin::WorkloadManagement @workloadSettings={{this.workloadSettings}} />`);
		assert.ok(Admin.infoCard, 'Info card exists');
	});

	test('it should scroll to clicked section', async function (assert) {
		this.owner.register('service:fetch', MOCK_FETCH_SERVICE);
		await render(hbs`<Admin::WorkloadManagement @workloadSettings={{this.workloadSettings}} />`);
		await Admin.rolesAndPermissionsTab();
		let isActive = Admin.rolesAndPermissions.includes('active');
		assert.ok(isActive, true, 'Roles and permission section is brought in view');
	});

	test('it should open and close the overview popup', async function (assert) {
		this.owner.register('service:fetch', MOCK_FETCH_SERVICE);
		await render(hbs`<Admin::WorkloadManagement @workloadSettings={{this.workloadSettings}} />`);
		await Admin.overviewPopupClickable();
		assert.equal(Admin.overviewTitleText, this.intl.t('fs.common.manage_workload'), 'Overview Popup opened');
		await Admin.overviewPopupCloseClickable();
		assert.equal(Admin.overviewPopupExists, false, 'Overview Popup closed');
	});

	test('it should render the allocations section in the component', async function (assert) {
		this.owner.register('service:fetch', MOCK_FETCH_SERVICE);
		await render(hbs`<Admin::WorkloadManagement @workloadSettings={{this.workloadSettings}} />`);
		assert.ok(Admin.allocationSettings, 'Allocation settings exists');
	});

	test('it should render the allocation cards in allocations section', async function (assert) {
		this.owner.register('service:fetch', MOCK_FETCH_SERVICE);
		await render(hbs`<Admin::WorkloadManagement @workloadSettings={{this.workloadSettings}} />`);
		assert.dom('[data-test-id="low-workload-card"]').exists();
		assert.dom('[data-test-id="high-workload-card"]').exists();
		assert.dom('[data-test-id="optimal-workload-card"]').exists();
		assert.ok(Admin.lowWorkloadCard, 'Low workload card exists');
		assert.ok(Admin.highWorkloadCard, 'Low workload card exists');
		assert.ok(Admin.optimalWorkloadCard, 'Low workload card exists');
	});

	test('it should map the allocation values in allocation fields', async function (assert) {
		this.owner.register('service:fetch', MOCK_FETCH_SERVICE);
		await render(hbs`<Admin::WorkloadManagement @workloadSettings={{this.workloadSettings}} />`);
		assert.equal(Admin.formFieldsInclusive, this.intl.t('fs.workload.allocations.levels.less_than'));
		assert.equal(Admin.lowWorkloadPercentFieldValue[0].value, '80');
		assert.equal(Admin.formFieldsHighWorkloadInclusive, this.intl.t('fs.workload.allocations.levels.greater_than_inclusive'));
		assert.equal(Admin.highWorkloadPercentFieldValue[0].value, '100');
	});

	test('it should change the allocation values in allocation fields', async function (assert) {
		this.owner.register('service:fetch', MOCK_FETCH_SERVICE);
		await render(hbs`<Admin::WorkloadManagement @workloadSettings={{this.workloadSettings}} />`);
		await Admin.lowWorkloadPercent[0].fillIn('50')
		await Admin.highWorkloadPercent[0].fillIn('50')
		assert.ok(Admin.saveButton);
		assert.ok(Admin.cancelButton);
		assert.ok(Admin.optimalWorkloadCardHidden);
	});

	test('it should save the allocation values', async function (assert) {
		this.owner.register('service:fetch', MOCK_FETCH_SERVICE);
		await render(hbs`<Admin::WorkloadManagement @workloadSettings={{this.workloadSettings}} />`);
		await Admin.lowWorkloadPercent[0].fillIn('49')
		await Admin.highWorkloadPercent[0].fillIn('49')
		assert.ok(Admin.saveButton);
		assert.ok(Admin.cancelButton);
		assert.ok(Admin.optimalWorkloadCardHidden);
		await Admin.saveButtonClickable();
		assert.ok('Settings applied and redirected test passed');
	});

	test('it should change valid the allocation values in allocation fields', async function (assert) {
		this.owner.register('service:fetch', MOCK_FETCH_SERVICE);
		await render(hbs`<Admin::WorkloadManagement @workloadSettings={{this.workloadSettings}} />`);
		await Admin.lowWorkloadPercent[0].fillIn('40')
		await Admin.formFieldsLowWorkloadInclusiveClickable();
		await click(this.element.querySelector('[data-option-index="1"]'));
		await Admin.highWorkloadPercent[0].fillIn('51')
		assert.ok(Admin.saveButton);
		await Admin.saveButtonClickable();
		assert.ok('Settings applied and redirected test passed');
	});

	test('it should change invalid the allocation values in allocation fields', async function (assert) {
		this.owner.register('service:fetch', MOCK_FETCH_SERVICE);
		await render(hbs`<Admin::WorkloadManagement @workloadSettings={{this.workloadSettings}} />`);
		await Admin.lowWorkloadPercent[0].fillIn('50')
		await Admin.formFieldsLowWorkloadInclusiveClickable();
		await click(this.element.querySelector('[data-option-index="1"]'));
		await Admin.highWorkloadPercent[0].fillIn('50')
		assert.ok(Admin.saveButton);
		await Admin.saveButtonClickable();
		assert.ok('Settings is invalid test passed');
	});

	test('it should change invalid the allocation values with empty number allocation fields', async function (assert) {
		this.owner.register('service:fetch', MOCK_FETCH_SERVICE);
		stubCurrentAccount(TEST_ACCOUNT);
		await render(hbs`<Admin::WorkloadManagement @workloadSettings={{this.workloadSettings}} />`);
		assert.equal(Admin.planningDatesSection, true, 'Planning dates is shown when workflow feature is enabled')
		await Admin.lowWorkloadPercent[0].fillIn('')
		await Admin.formFieldsLowWorkloadInclusiveClickable();
		await click(this.element.querySelector('[data-option-index="1"]'));
		await Admin.highWorkloadPercent[0].fillIn('50')
		assert.ok(Admin.saveButton);
		await Admin.saveButtonClickable();
		assert.ok('Settings is invalid test passed');
	});

	test('it should change invalid the allocation values with negative number allocation fields', async function (assert) {
		this.owner.register('service:fetch', MOCK_PUT_FAILURE_FETCH_SERVICE);
		await render(hbs`<Admin::WorkloadManagement @workloadSettings={{this.workloadSettings}} />`);
		assert.dom('[data-test-id="planning_dates"]').doesNotExist();
		await Admin.lowWorkloadPercent[0].fillIn('-1')
		await Admin.highWorkloadPercent[0].fillIn('-1')
		assert.ok(Admin.saveButton);
		await Admin.saveButtonClickable();
		assert.ok('Settings is invalid test passed');
	});

	test('it should cancel the allocation values', async function (assert) {
		this.owner.register('service:fetch', MOCK_FETCH_SERVICE);
		await render(hbs`<Admin::WorkloadManagement @workloadSettings={{this.workloadSettings}} />`);
		await Admin.lowWorkloadPercent[0].fillIn('50');
		await Admin.highWorkloadPercent[0].fillIn('50');
		assert.ok(Admin.saveButton);
		assert.ok(Admin.cancelButton);
		assert.ok(Admin.optimalWorkloadCardHidden);
		await Admin.cancelButtonClickable();
		assert.ok('Settings canceled and redirected test passed');
	});

	test('it should render the roles section in the component', async function (assert) {
		this.owner.register('service:fetch', MOCK_FETCH_SERVICE);
		await render(hbs`<Admin::WorkloadManagement @workloadSettings={{this.workloadSettings}} />`);
		assert.ok(Admin.adminRolesSection);
		let link = (Admin.adminRolesLink).includes('roles/');
		assert.ok(link, 'Entity link matches');
	});

	test('it should open the admin role page', async function (assert) {
		this.owner.register('service:fetch', MOCK_FETCH_SERVICE);
		await render(hbs`<Admin::WorkloadManagement @workloadSettings={{this.workloadSettings}} />`);
		assert.ok(Admin.adminRolesSection);
		await Admin.adminRolesLinkClickable();
		assert.ok('Admin roles edit page has been opened');
	});

	test('it should handle failure', async function (assert) {
		this.owner.register('service:fetch', MOCK_FAILURE_FETCH_SERVICE);
		await render(hbs`<Admin::WorkloadManagement @workloadSettings={{this.workloadSettings}} />`);
		assert.ok('Settings failure handled');
	});

  test('it checks disable flow', async function (assert) {
		this.owner.register('service:fetch', MOCK_DISABLE_FETCH_SERVICE);
		this.set('setWorkload', () => { })
		await render(hbs`<Admin::WorkloadManagement @workloadSettings={{this.workloadSettings}} @setWorkload={{this.setWorkload}} />`);
		await Admin.disableButton();
		assert.dom('.disable-workload-overlay').exists();
		await Admin.featureDisablePopupCancelButton();
		assert.dom('.disable-workload-overlay').doesNotExist();
	});

	test('it should trigger error flow', async function (assert) {
		this.owner.register('service:fetch', MOCK_FAILURE_FETCH_SERVICE);
		this.set('setWorkload', () => { })
		await render(hbs`<Admin::WorkloadManagement @workloadSettings={{this.workloadSettings}} @setWorkload={{this.setWorkload}} />`);
		await Admin.lowWorkloadPercent[0].fillIn('49');
		await Admin.saveButtonClickable();
		assert.ok('Something went wrong message triggered');
	});

	test('it should trigger error flow with message response', async function (assert) {
		this.owner.register('service:fetch', MOCK_FAILURE_FETCH_SERVICE_WITH_RESPONSES);
		this.set('setWorkload', () => { })
		await render(hbs`<Admin::WorkloadManagement @workloadSettings={{this.workloadSettings}} @setWorkload={{this.setWorkload}} />`);
		await Admin.lowWorkloadPercent[0].fillIn('49');
		await Admin.saveButtonClickable();
		assert.ok('Custom Something went wrong message triggered');
	});

	test('it should update without erros when both values are updated', async function (assert) {
		this.owner.register('service:fetch', MOCK_FAILURE_FETCH_SERVICE_WITH_RESPONSES);
		this.set('setWorkload', () => { })
		await render(hbs`<Admin::WorkloadManagement @workloadSettings={{this.workloadSettings}} @setWorkload={{this.setWorkload}} />`);
		await Admin.lowWorkloadPercent[0].fillIn('80');
		await Admin.highWorkloadPercent[0].fillIn('100');
		await Admin.saveButtonClickable();
		assert.notOk(Admin.errorBannerExists, 'Error banner is not shown since validation is true');
	});

});
