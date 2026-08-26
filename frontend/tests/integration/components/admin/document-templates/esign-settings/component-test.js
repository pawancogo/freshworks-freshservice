import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { set } from '@ember/object';
import { htmlSafe } from '@ember/template';
import { stubRouter } from 'freshservice/tests/lib/stub-router';
import sinon from "sinon";
import Service from '@ember/service';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import workspaceListData from "freshservice/mirage/fixtures/workspaces/list";

import documentTemplate from "freshservice/utils/document-template";
import esignSettings from 'freshservice/tests/pages/components/admin/document-templates/esign-settings';


class MockMarketplaceAdapterService extends Service {

	initializeMarketplaceManager() {
		return {
			getApps: () => {}
		};
	}
}


const ESM_TEST_USER = {
	privileges: ['service_catalog', 'manage_account'],
	userData: {
		privileged_workspaces: { manage_tickets: [8, 11, 9, 12, 23] }
	}
};
const ESM_TEST_ACCOUNT = {
	features: ['esign_usage'],
	isMultiWorkspaceMode: true,
	currentWorkspaceId: 8,
	subscription: {
		manage_subscription_url: "/subscription"
	}
};



module('Integration | Component | admin/document-templates/esign-settings/component', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function() {
		stubCurrentUser(ESM_TEST_USER);
		stubCurrentAccount(ESM_TEST_ACCOUNT);
		stubRouter();

		set(this, 'store', this.owner.lookup('service:store'));
		this.intl = this.owner.lookup('service:intl');
		set(this, 'currentAccount', this.owner.lookup('service:current-account'));
		set(this, 'currentUser', this.owner.lookup('service:current-user'));
		set(this, 'sinon', getSinonContext());

		this.store.pushPayload(workspaceListData);
		await this.store.findAll('workspace');
		let wsRecord = this.store.peekRecord('workspace', 8);
		this.server.create('workspace', { id: 8, name: wsRecord.name });

		this.owner.unregister('service:marketplaceAdapter');
		MockMarketplaceAdapterService.self = this;
		this.owner.register('service:marketplaceAdapter', MockMarketplaceAdapterService);
		this.sinon.stub(documentTemplate, 'workspaceIdFromUrl').returns('8');

		this.server.get('/api/_/esign_apps', (schema) => {
			return {
				esign_apps: schema.db.esignApps
			};
		});

	});

	hooks.after(function () {
		this.store.unloadAll('esignApp');
	});

	async function renderComponent(_this, spy) {
		_this.set('onAppSelect', spy);
		await render(hbs`<Admin::DocumentTemplates::EsignSettings
					@isLoadingFrame = {{false}}
					@onAppSelect    = {{this.onAppSelect}}/>`);
	}

	test("should render the e-sign settings component with native esign provider", async function(assert) {
		assert.expect(3);
		
		this.server.createList('esign-app', 2, {
			"esign_enabled": true,
			"app_enabled": true,
			"show_upgrade": false
		});
		this.server.get('/api/_/workspaces/:workspace_id/esign_settings', () => {
			return {
				esign_app_id: 0
			}
		});
		const spy = sinon.spy();
		
		await renderComponent(this, spy);
		assert.ok(esignSettings.isEsignProviderDropdownVisible, 'E-sign provider dropdown is visible');
		assert.equal(esignSettings.esignProviderSelectedOptionText, 'Freshservice', 'Native e-sign provider option was selected');
		assert.equal(esignSettings.isCreditUsageSection.isExpanded, 'true', 'Credit usage section is expanded');
	});

	test("should call app install callback successfully", async function(assert) {
		assert.expect(5);
		
		this.server.createList('esign-app', 2, {
			"installed_app_id": null,
			"esign_enabled": true,
			"app_enabled": true,
			"show_upgrade": false
		});
		const spy = sinon.spy();
		
		await renderComponent(this, spy);
		assert.equal(esignSettings.nonInstalledApps.length, 2, 'Non-installed apps are rendered');
		assert.equal(esignSettings.installedApps.length, 0, 'Installed apps are not rendered');
		assert.notOk(esignSettings.isAppUpdateNoteVisible, 'App update note is not visible');
		await esignSettings.nonInstalledApps.objectAt(0).installButton();
		const firstApp = this.store.peekRecord('esign-app', this.server.db.esignApps[0].id);
		assert.ok(spy.calledOnceWith(firstApp), "Esign app select called");
		assert.ok(esignSettings.isEsignAppModalVisible, 'Esign app sidemodel shown');
	});

	test("should call app update callback successfully during version upgrade", async function(assert) {
		assert.expect(9);
		
		this.server.createList('esign-app', 1, {
			"esign_enabled": true,
			"app_enabled": true,
			"show_upgrade": true
		});
		const spy = sinon.spy();
		
		await renderComponent(this, spy);
		assert.equal(esignSettings.nonInstalledApps.length, 0, 'Non-installed apps are not rendered');
		assert.equal(esignSettings.installedApps.length, 1, 'Installed apps are rendered');

		assert.ok(esignSettings.isAppUpdateNoteVisible, 'App update note is visible');
		assert.ok(esignSettings.installedApps.objectAt(0).isSettingsButtonVisible, 'Settings button is visible');
		assert.ok(esignSettings.installedApps.objectAt(0).isUpdateButtonVisible, 'Update button is visible');
		assert.ok(esignSettings.installedApps.objectAt(0).isWhatsNewButtonVisible, 'Whats New button is visible');

		await esignSettings.installedApps.objectAt(0).whatsNewButton();
		assert.ok(esignSettings.isWhatsNewModalVisible, 'Whats New modal shown');
		await esignSettings.whatsNewModalUpdateBtn();

		const firstApp = this.store.peekRecord('esign-app', this.server.db.esignApps[0].id);
		assert.ok(spy.calledOnceWith(firstApp), "Esign app select called");
		assert.ok(esignSettings.isEsignAppModalVisible, 'Esign app sidemodel shown');
	});

	test("should update provider cancel/change works successfully", async function(assert) {
		assert.expect(10);
		
		this.server.createList('esign-app', 1, {
			"name": "DocuSign",
			"esign_enabled": true,
			"app_enabled": true,
			"show_upgrade": false
		});
		const spy = sinon.spy();
		
		await renderComponent(this, spy);
		assert.equal(esignSettings.esignProviderSelectedOptionText, 'Freshservice', 'Native e-sign provider option was selected');
		assert.equal(esignSettings.isCreditUsageSection.isExpanded, 'true', 'Credit usage section is expanded');
		await esignSettings.esignProviderDropdownTrigger();

		// Select first custom app as esign provider
		await esignSettings.selectCustomAppFirstOption();
		assert.equal(esignSettings.esignProviderSelectedOptionText, 'DocuSign', 'Custom e-sign provider option was selected');
		assert.ok(esignSettings.isProviderConfirmModalVisible, 'Provider change confirmation modal is visible');


		// Cancel the selected custom app
		await esignSettings.providerChangeCancelBtn();
		assert.notOk(esignSettings.isProviderConfirmModalVisible, 'Provider change confirmation modal is not visible');
		assert.equal(esignSettings.esignProviderSelectedOptionText, 'Freshservice', 'Native e-sign provider option was selected');

		// Select first custom app as esign provider
		await esignSettings.esignProviderDropdownTrigger();
		await esignSettings.selectCustomAppFirstOption();
		assert.equal(esignSettings.esignProviderSelectedOptionText, 'DocuSign', 'Custom e-sign provider option was selected');
		assert.ok(esignSettings.isProviderConfirmModalVisible, 'Provider change confirmation modal is visible');
		await esignSettings.providerChangeConfirmBtn();
		assert.equal(esignSettings.esignProviderSelectedOptionText, 'DocuSign', 'Custom e-sign provider option was selected');
		assert.equal(esignSettings.isCreditUsageSection.isExpanded, 'false', 'Credit usage section is collapsed');
	});

	test("should show empty message for option, when there is no custom options to select", async function(assert) {
		assert.expect(1);
		
		this.server.createList('esign-app', 1, {
			"installed_app_id": null,
			"esign_enabled": true,
			"app_enabled": true,
			"show_upgrade": false
		});
		const spy = sinon.spy();

		await renderComponent(this, spy);
		await esignSettings.esignProviderDropdownTrigger();
		assert.ok(esignSettings.isEsignProviderEmptyStateVisible, 'Esign provider empty state is visible');
	});

	test("should show error banner when selected app was disabled", async function(assert) {
		assert.expect(1);
		
		this.server.createList('esign-app', 1, {
			"esign_enabled": true,
			"app_enabled": false,
			"show_upgrade": false
		});
		this.server.get('/api/_/workspaces/:workspace_id/esign_settings', () => {
			return {
				esign_app_id: this.server.db.esignApps[0].id
			}
		});
		const spy = sinon.spy();

		await renderComponent(this, spy);
		assert.ok(esignSettings.isEsignProviderErrorAlertVisible, 'Esign provider error alert is visible');
	});

	test("should show error toaster when esign app api got failed", async function(assert) {
		assert.expect(1);

		let failureToastrSpy = spyFlashMessage("danger");
		const spy = sinon.spy();
		this.server.get('/api/_/esign_apps', {}, 500);
		
		await renderComponent(this, spy);
		
		assert.ok(failureToastrSpy.calledOnce, 'Error toaster is shown');
	});

	test("should show error toaster when esign settings api (get) got failed", async function(assert) {
		assert.expect(1);

		let failureToastrSpy = spyFlashMessage("danger");
		const spy = sinon.spy();
		this.server.isWsEsignProviderGetError = true;

		await renderComponent(this, spy);
		
		assert.ok(failureToastrSpy.calledOnce, 'Error toaster is shown');
	});

	test("should show error toaster when esign settings api (patch) got failed", async function(assert) {
		assert.expect(1);

		let failureToastrSpy = spyFlashMessage("danger");
		const spy = sinon.spy();
		this.server.isWsEsignProviderSaveError = true;

		
		this.server.createList('esign-app', 1, {
			"name": "DocuSign",
			"esign_enabled": true,
			"app_enabled": true,
			"show_upgrade": false
		});
		
		await renderComponent(this, spy);

		// Select first custom app as esign provider
		await esignSettings.esignProviderDropdownTrigger();
		await esignSettings.selectCustomAppFirstOption();
		await esignSettings.providerChangeConfirmBtn();
		assert.ok(failureToastrSpy.calledOnce, 'Error toaster is shown');
	});


	test('Esign metering info shown - negative credits', async function(assert){
		assert.expect(1);
		this.server.isNegativeLeftUnits = true;
		const spy = sinon.spy();
		await renderComponent(this, spy);
		assert.equal(esignSettings.esignMeteringLeftUnits, '0', 'Left units are shown as 0');
	})

	test('Esign metering info failure', async function(assert){
		assert.expect(1);
		let failureToastrSpy = spyFlashMessage("danger");
		this.server.esignMeteringError = true
		const spy = sinon.spy();
		await renderComponent(this, spy);

		assert.ok(failureToastrSpy.calledOnce, 'Error toaster is shown');
	});

	test('View Usage link and usage modal assertions', async function(assert){
		assert.expect(3);
		stubCurrentAccount({
			features: ['esign_usage'],
			isMultiWorkspaceMode: true,
			currentWorkspaceId: 8,
			subscription: {
				manage_subscription_url: "/subscription"
			}
		});
		this.server.get('/api/_/document_templates/e_sign_consumption', () => {
			return {'data': {'total_units': 30, 'used_units': 2, 'comsumption_per': 0, 'left_units': 28}};
		});
		await renderComponent(this, sinon.spy());
		assert.equal(esignSettings.purchaseCreditsText, this.intl.t('fs.module_admin.document_templates.buy_credits'), 'Purchase credits link is shown');
		await esignSettings.viewUsageBtn();
		assert.ok(esignSettings.esignMeteringModalVisible, 'View usage modal is shown');
		await esignSettings.closeUsageModalBtn();
		assert.notOk(esignSettings.esignMeteringModalVisible, 'View usage modal is closed');
	});

	test('Error toaster is shown when esign provider api got failed because of app disabled', async function(assert){
		assert.expect(1);
		let failureToastrSpy = spyFlashMessage("danger");
		this.server.isWsEsignProviderDisabledError = true;
		this.server.createList('esign-app', 1, {
			"name": "DocuSign",
			"esign_enabled": true,
			"app_enabled": true,
			"show_upgrade": false
		});
		const spy = sinon.spy();
		await renderComponent(this, spy);

		await esignSettings.esignProviderDropdownTrigger();
		await esignSettings.selectCustomAppFirstOption();
		await esignSettings.providerChangeConfirmBtn();
		assert.ok(
            failureToastrSpy.calledOnceWithExactly(htmlSafe(this.intl.t('fs.module_admin.document_templates.esign_settings.esign_disabled_error', {app_name: 'DocuSign'}))),
            'Expected failure toastr is shown'
        );
	});

});
