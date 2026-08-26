import Service from '@ember/service';
import ENV from 'freshservice/config/environment';
import Admin from 'freshservice/tests/pages/components/module-workloads/admin';

import { resolve } from 'rsvp';
import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupTranslations } from 'freshservice/tests/lib/intl';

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
					'enabled': true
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

module('Integration | Component | admin/workload-management/feature-enable', function (hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);

	hooks.after(function () {
		this.owner.destroy('service:fetch');
	});

	test('it renders the feature enable component', async function (assert) {
		await render(hbs`<Admin::WorkloadManagement::FeatureEnable />`);
		assert.ok(Admin.settingsHeader);
	});

	test('it renders the feature enable component with the video cover', async function (assert) {
		await render(hbs`<Admin::WorkloadManagement::FeatureEnable />`);
		let imageUrlMatch = Admin.adminFeatureOffImage.includes('admin-wlm-banner.svg');
		assert.ok(imageUrlMatch, 'Image banner displayed');
	});

	test('it renders the feature enable component with the top banner info', async function (assert) {
		await render(hbs`<Admin::WorkloadManagement::FeatureEnable />`);
		assert.equal(Admin.adminWorkloadTitleText, this.intl.t('fs.common.manage_workload'));
		assert.equal(Admin.adminWorkloadMainContent1, this.intl.t('fs.workload.admin_settings.content_1'));
		assert.equal(Admin.adminWorkloadMainContent2,  this.intl.t('fs.workload.admin_settings.content_2'));
	});

	test('it renders the feature enable component with the insight details', async function (assert) {
		await render(hbs`<Admin::WorkloadManagement::FeatureEnable />`);
		assert.equal(Admin.adminWorkloadTabsCount, 3, '3 tabs exist');
		await Admin.trackWorkloadTab();
		assert.equal(Admin.tabSelectedText2, this.intl.t('fs.workload.admin_settings.tab_heading_2'));
		await Admin.balanceWorkloadTab();
		assert.equal(Admin.tabSelectedText3, this.intl.t('fs.workload.admin_settings.tab_heading_3'));
		await Admin.assignedWorkTab();
		assert.equal(Admin.tabSelectedText1, this.intl.t('fs.workload.admin_settings.tab_heading_1'));
	});

	test('it checks enable flow', async function (assert) {
		this.owner.register('service:fetch', MOCK_FETCH_SERVICE);
		this.set('setWorkload', () => { })
		await render(hbs`<Admin::WorkloadManagement::FeatureEnable @setWorkload={{this.setWorkload}} />`);
		await Admin.enableButton();
		assert.dom('.activate-workload-overlay').exists();
		await Admin.featurePopupCancelButton();
		assert.dom('.activate-workload-overlay').doesNotExist();
	});

});
