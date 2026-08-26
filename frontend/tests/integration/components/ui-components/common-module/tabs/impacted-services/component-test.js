import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { render, waitFor } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setProperties } from '@ember/object';

//stubs
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import spyFlashMessage from "freshservice/tests/lib/spy-flash-message";

//fixtures
import TICKETS from 'freshservice/mirage/fixtures/tickets';

import IMPACTED_SERVICES from 'freshservice/tests/pages/components/module-tickets/impacted-service';
import Assets from 'freshservice/tests/pages/components/module-tickets/associated-asset';

const TEST_ACCOUNT = {
	isSingleWsMode: true,
	isMultiWorkspaceMode: false,
	features: ['service_awareness', 'cmdb']
};

const TEST_ACCOUNT_BUSINESS_IMPACT = {
	isSingleWsMode: true,
	isMultiWorkspaceMode: false,
	features: ['cmdb']
};

const MOCK_ERRORS = {
	SERVER_ERROR: { status: '500' }
};

async function renderComponent() {
	await render(
		hbs`<UiComponents::CommonModule::Tabs::ImpactedServices
			@model={{this.model}}
			@parentModel={{this.parentModel}}
			@moduleName = {{this.moduleName}}
			@permissions = {{this.permissions}}
			@updateTabCount = {{this.updateTabCount}}
		/>`
	);
}

async function getComponentProps(store, props = {}) {
	return {
		model: props.model || (props.moduleName === 'ticket' ? await store.findRecord('ticket', 375) : undefined),
		parentModel: props.parentModel,
		moduleName: props.moduleName || 'ticket',
		permissions: { impactedServices: { edit: props.canEdit } },
		...props
	}
}

module('Integration | Component | details | tabs | impacted-services', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function () {
		stubCurrentUser({
			privileges: ["manage_tickets", "view_ci", "manage_ci"]
		});
		stubCurrentAccount(TEST_ACCOUNT);
		this.store = this.owner.lookup('service:store');
		this.server.loadFixtures("tickets");
		await this.store.findAll('workspace');
		this.set('updateTabCount', () => { });
	});

	// 1. Empty state
	test('should render empty state if impacted service is empty', async function (assert) {
		setProperties(this, await getComponentProps(this.store, {
			model: TICKETS[0],
			canEdit: true
		}));
		await renderComponent();

		assert.ok(IMPACTED_SERVICES.emptyService, 'Empty state is visible');
	});

	// 2. Basic render test
	test('it renders and displays impacted service in expected format', async function (assert) {
		setProperties(this, await getComponentProps(this.store, {
			model: TICKETS[1],
			canEdit: true
		}));
		await renderComponent();
		assert.ok(IMPACTED_SERVICES.impactedService, 'Impacted service is visible');
		assert.equal(IMPACTED_SERVICES.impactedServiceCount, 1, 'Ticket has 1 impacted service');
	});

	//3. no delete privilege
	test('should not show remove service button if user does not have privilege', async function (assert) {
		stubCurrentAccount(TEST_ACCOUNT);
		const USER_PRIVILEGE = { privileges: ["manage_tickets", "view_ci", "manage_ci", "delete_ci"] };

		stubCurrentUser(USER_PRIVILEGE);
		setProperties(this, await getComponentProps(this.store, {
			model: TICKETS[1],
			canEdit: false
		}));
		await renderComponent();

		assert.ok(IMPACTED_SERVICES.impactedService, 'Impacted service is visible');
		assert.ok(IMPACTED_SERVICES.isRemoveAssociatedServiceBtnDisabled, 'Delete button is not visible');
	});

	test('should able to associate & remove impacted service', async function (assert) {
		stubCurrentAccount({
			...TEST_ACCOUNT,
			isSingleWsMode: true,
			isMultiWorkspaceMode: false
		});
		this.server.createList('service', 2);

		setProperties(this, await getComponentProps(this.store, {
			canEdit: true,
			moduleName: 'ticket'
		}));

		await renderComponent();

		assert.equal(IMPACTED_SERVICES.impactedServiceCount, 0, 'No impacted service are associated');
		await IMPACTED_SERVICES.addImpactedService();

		await waitFor('.associate-asset-modal');
		assert.ok(Assets.assetModalVisible, 'Associate asset modal is visible');

		await Assets.selectAssetFromList();
		await Assets.associateAsset();

		assert.equal(IMPACTED_SERVICES.impactedServiceCount, 1, 'impacted service are associated successfully');

		await IMPACTED_SERVICES.removeImpactedService();
		assert.ok(Assets.removeAssetModal, 'Remove asset modal is visible');
		await Assets.confirmRemoveBtn();

		assert.ok(IMPACTED_SERVICES.emptyStateVisible, 'Empty State is visible');
	});

	//Errors
	test('should able to throw error 500 when we associate asset', async function (assert) {
		this.server.put('/api/_/tickets/:id/associate-impacted-services', { errors: [{ 'detail': { code: MOCK_ERRORS.SERVER_ERROR } }] }, 500);
		this.server.createList('service', 2);
		let failureToastrSpy = spyFlashMessage("danger");
		let EXPECTED_TOASTR_MSG = this.intl.t("fs.errors.something_went_wrong");

		setProperties(this, await getComponentProps(this.store, {
			canEdit: true,
			moduleName: 'ticket'
		}));

		await renderComponent();

		await IMPACTED_SERVICES.addImpactedService();

		await waitFor('.associate-asset-modal');
		await Assets.selectAssetFromList();
		await Assets.associateAsset();

		// Assert
		assert.ok(
			failureToastrSpy.calledOnceWithExactly(EXPECTED_TOASTR_MSG),
			"Expected failure toastr is shown"
		);
	});

	test('should able to throw limit exceed error when we associate asset', async function (assert) {
		this.server.put('/api/_/tickets/:id/associate-impacted-services', { errors: [{ 'detail': { code: 'impacted_services_limit_exceeded' } }] }, 500);

		this.server.createList('service', 2);
		let failureToastrSpy = spyFlashMessage("danger");
		let EXPECTED_TOASTR_MSG = this.intl.t("fs.tickets.impacted_services.limit_exceeded");

		setProperties(this, await getComponentProps(this.store, {
			canEdit: true,
			moduleName: 'ticket'
		}));

		await renderComponent();
		await IMPACTED_SERVICES.addImpactedService();

		await waitFor('.associate-asset-modal');
		await Assets.selectAssetFromList();
		await Assets.associateAsset();

		// Assert
		assert.ok(
			failureToastrSpy.calledOnceWithExactly(EXPECTED_TOASTR_MSG),
			"Expected failure toastr is shown"
		);
	});

	test('should able to throw error when we remove asset', async function (assert) {
		stubCurrentAccount({
			...TEST_ACCOUNT,
			isSingleWsMode: true,
			isMultiWorkspaceMode: false
		});
		this.server.put('api/_/tickets/:id/detach-asset', {}, 500);

		this.server.createList('service', 2);
		let failureToastrSpy = spyFlashMessage("danger");
		let EXPECTED_TOASTR_MSG = this.intl.t("fs.errors.something_went_wrong");

		setProperties(this, await getComponentProps(this.store, {
			canEdit: true,
			moduleName: 'ticket'
		}));

		await renderComponent();
		await IMPACTED_SERVICES.addImpactedService();

		await waitFor('.associate-asset-modal');
		await Assets.modalCloseBtn();
		assert.notOk(Assets.assetModalVisible, 'Associate asset modal is closed');

		await IMPACTED_SERVICES.addImpactedService();
		await waitFor('.associate-asset-modal');

		await Assets.selectAssetFromList();
		await Assets.associateAsset();
		await IMPACTED_SERVICES.removeImpactedService();
		await Assets.confirmRemoveBtn();

		// Assert
		assert.ok(
			failureToastrSpy.calledOnceWithExactly(EXPECTED_TOASTR_MSG),
			"Expected failure toastr is shown"
		);
	});

	//Re-Analyze impacted services
	test('should show re-analyze impacted services button in change module & error case scenario in change module while associating', async function (assert) {
		this.server.createList('service', 2);
		this.server.get('/api/_/changes/:id/refresh-impacted-services', {}, 200);
		this.server.get('/api/_/changes/:id/assets', {
			associated_impacted_services: []
		});
		const successFlash = spyFlashMessage('success');
		let failureToastrSpy = spyFlashMessage("danger");
		let EXPECTED_TOASTR_MSG = this.intl.t("fs.errors.something_went_wrong");
		stubCurrentAccount(TEST_ACCOUNT_BUSINESS_IMPACT);

		setProperties(this, await getComponentProps(this.store, {
			canEdit: true,
			parentModel: this.server.create('change', 'withErrorAssociatedImpactedServices'),
			moduleName: 'change'
		}));

		await renderComponent();

		assert.ok(IMPACTED_SERVICES.reAnalyzeImpactServiceVisible);
		await IMPACTED_SERVICES.reAnalyzeImpactService();
		assert.ok(successFlash.calledOnce);

		await IMPACTED_SERVICES.addImpactedService();
		await waitFor('.associate-asset-modal');
		await Assets.selectAssetFromList();
		await Assets.associateAsset();

		// Assert
		assert.ok(
			failureToastrSpy.calledOnceWithExactly(EXPECTED_TOASTR_MSG),
			"Expected failure toastr is shown"
		);
	});

	test('should throw error when we click re-analyze impacted services button in change module', async function (assert) {
		this.server.get('/api/_/changes/:id/refresh-impacted-services', {}, 500);
		this.server.get('/api/_/changes/:id/assets', {
			associated_impacted_services: []
		});
		const failureToastrSpy = spyFlashMessage("danger");
		let EXPECTED_TOASTR_MSG = this.intl.t("fs.errors.something_went_wrong");
		stubCurrentAccount(TEST_ACCOUNT_BUSINESS_IMPACT);

		setProperties(this, await getComponentProps(this.store, {
			canEdit: true,
			parentModel: this.server.create('change'),
			moduleName: 'change'
		}));

		await renderComponent();

		assert.ok(IMPACTED_SERVICES.reAnalyzeImpactServiceVisible);
		await IMPACTED_SERVICES.reAnalyzeImpactService();
		// Assert
		assert.ok(
			failureToastrSpy.calledOnceWithExactly(EXPECTED_TOASTR_MSG),
			"Expected failure toastr is shown"
		);
	});
});
