import { module, test } from 'qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';
import { render, waitFor } from '@ember/test-helpers';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { setLocaleAndTimeZoneForMoment } from 'freshservice/tests/lib/set-locale-timezone-moment';
import { setupMirage } from 'ember-cli-mirage/test-support';
import spyFlashMessage from "freshservice/tests/lib/spy-flash-message";
import sinon from "sinon";
import workspaceListData from 'freshservice/mirage/fixtures/workspaces/list';
import print from 'freshservice/tests/pages/components/module-print/print';

const TEST_ACCOUNT = {
	features: ['form_templates', 'cmdb', 'itil_modules', 'business_rules'],
	isFreshidV2Account: true,
	subscription: {
		subscription_plan: 'Enterprise'
	},
	isSingleWsMode: false,
	isMultiWorkspaceMode: true,
};

const TEST_USER = {
	isAdmin: true,
	scoped_privileges: {
		0: [
			'edit_problems', 'edit_changes', 'view_changes', 'view_problems',
			'work_on_projects', 'manage_own_projects', 'manage_all_projects'
		],
		1: [], 2: [], 3: []
	},
	privileges: [
		'manage_tickets', 'manage_problems', 'manage_changes', 'edit_problems', 'edit_',
		'view_changes', 'view_problems', 'create_changes', 'create_problems',
		'work_on_projects', 'manage_own_projects', 'manage_all_projects', 'view_projects',
		'view_releases', 'edit_releases', 'create_releases', 'manage_releases', 'view_ci',
		'edit_ci', 'manage_ci'
	],
	language: 'en',
	userData: { privileged_workspaces: { create_changes: [1, 8, 11, 9] } }
}

const createApprovals = (server) => {
	const agent = server.create('agent', {
		id: 2,
		email: "test@freshservice.com",
		value: "Test",
		name: "Support"
	});

	server.create('approval', {
		change_id: 1, level_id: 1, member_id: 2, user_id: 2,
		member: agent,
		user: agent,
		status: { id: 5, name: 'requested' },
		type: { id: 1, name: 'everyone' },
		delegatee: {
			id: 1,
			email: "support@freshservice.com",
			value: "Support",
			name: "Support"
		}
	});
}

const createFullPageAppContainer = () => {
    let fpaContainer = document.createElement('div');
    fpaContainer.classList.add('full-screen-div');

    let testingContainer = document.querySelector('#ember-testing');
    testingContainer.append(fpaContainer);
}

module('Integration | Component | module-print/change', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setLocaleAndTimeZoneForMoment(hooks);
	setupTranslations(hooks);
	let printStub;

	hooks.beforeEach(async function () {
		printStub = sinon.stub(window, 'print');

		this.store = this.owner.lookup('service:store');
		this.moment = this.owner.lookup('service:moment');
		this.moduleFieldsService = this.owner.lookup('service:moduleFields');

		this.server.loadFixtures('users');
		this.server.loadFixtures('changes');
		this.server.loadFixtures('requesters');
		this.server.loadFixtures('agents_groups');
		this.store.pushPayload({ workspace: workspaceListData.workspaces });
		createFullPageAppContainer();
		stubCurrentAccount(TEST_ACCOUNT);
		stubCurrentUser(TEST_USER);
	});

	hooks.afterEach(function () {
		printStub.restore();
		this.store.unloadAll('change');
		this.owner.destroy('service:store');
		this.owner.destroy('service:current-user');
		this.owner.unregister('service:moduleFields');
	});

	async function renderComponent() {
		await render(hbs `<ModulePrint @module="change" @model={{this.model}}/>`);
		// Wait until print loader was removed
		await waitFor('.print-loader-container.hide', { timeout: 8000 });
	}

	test('should render change ticket', async function(assert) {
		this.set('model', await this.store.findRecord('change', 1, { include: 'requester' }));
		createApprovals(this.server);
		// Act
		await renderComponent();

		//Assertion
		assert.ok(print.change.isHeaderShown);
		assert.ok(print.change.isHeaderTicketStatusShown);
		assert.ok(print.change.isPropertiesShown);
		assert.ok(print.change.isDescriptionShown);
		assert.notOk(print.change.isAssetsShown);
		assert.ok(print.change.isApprovalsShown);
		assert.equal(print.change.peerRespondedStatusCount, 1);
		assert.ok(print.change.isPlanningFieldsShown);
		assert.equal(this.element.getElementsByClassName('full-screen-div')[0].style.margin, '0px', 'margin is set to 0');
		assert.ok(printStub.calledOnce);
	});

	test('should render change with planning fields', async function(assert) {
		this.set('model', await this.store.findRecord('change', 2, { include: 'requester' }));

		// Act
		await renderComponent();

		//Assertion
		assert.ok(print.change.isHeaderShown);
		assert.ok(print.change.isHeaderTicketStatusShown);
		assert.ok(print.change.isPropertiesShown);
		assert.ok(print.change.isDescriptionShown);
		assert.notOk(print.change.isAssetsShown);
		assert.notOk(print.change.isApprovalsShown);
		assert.ok(print.change.isPlanningFieldsShown);
		assert.notOk(print.change.isReleaseInfoShown);
		assert.ok(printStub.calledOnce);
	});

	test('should render change with business rules applied and release info shown', async function(assert) {
		// Prepare BR
		await this.server.create('business-rule', 'forChangeModule', 'forEditForm', 'asReversible', {
			workspace_id: 23,
			condition_data: {
				all: [{name: "priority", value: "1", operator: "is", evaluate_on: "change"}]
			},
			action_data: { action: [{name: ["change_type", "category"], "property": "hide"}] }
		});

		this.set('model', await this.store.findRecord('change', 5, { include: 'requester' }));

		// Act
		await renderComponent();

		//Assertion
		assert.ok(print.change.isHeaderShown);
		assert.ok(print.change.isHeaderTicketStatusShown);
		assert.ok(print.change.isPropertiesShown);
		assert.notOk(print.change.changeTypeField);
		assert.notOk(print.change.categoryField);
		assert.ok(print.change.isDescriptionShown);
		assert.notOk(print.change.isAssetsShown);
		assert.notOk(print.change.isApprovalsShown);
		assert.ok(print.change.isReleaseInfoShown);
		assert.ok(printStub.calledOnce);
	});

	test('should render change without cmdb and business rules feature', async function(assert) {
		const TEST_ACCOUNT_1 = {
			features: [],
			isSingleWsMode: false,
			isMultiWorkspaceMode: true,
		};
		stubCurrentAccount(TEST_ACCOUNT_1);
		this.set('model', await this.store.findRecord('change', 1, { include: 'requester' }));


		// Act
		await renderComponent();

		//Assertion
		assert.ok(print.change.isHeaderShown);
		assert.ok(print.change.isHeaderTicketStatusShown);
		assert.ok(print.change.isPropertiesShown);
		assert.ok(print.change.changeTypeField);
		assert.ok(print.change.categoryField);
		assert.ok(print.change.isDescriptionShown);
		assert.notOk(print.change.isAssetsShown);
		assert.notOk(print.change.isApprovalsShown);
		assert.notOk(print.change.isReleaseInfoShown);
		assert.ok(printStub.calledOnce);
	});

	test('Check flash message is shown when planing field api thrown error', async function(assert) {
		this.server.get('/api/_/changes/:id/planning-fields', () => new Response(500));
		const dangerFlashMessageSpy = spyFlashMessage('danger');
		this.set('model', await this.store.findRecord('change', 5, { include: 'requester' }));

		await render(hbs `<ModulePrint @module="change" @model={{this.model}}/>`);

		assert.ok(dangerFlashMessageSpy.calledOnce, 'Error message is shown');
	});

	test('should show print preview after images are loaded', async function(assert) {
		this.set('model', await this.store.findRecord('change', 6, { include: 'requester' }));
		assert.expect(5);

		// Act
		await renderComponent();

		const images = document.querySelectorAll('#print-content-section img');
		// Check if all images are loaded
		for(let image of images) {
			assert.ok(image.complete, 'Image is loaded');
		}

		assert.ok(printStub.calledOnce, 'print was called');
	});

	test('should render CMDB section when D42 is enabled and HAM feature is present', async function(assert) {
		// Enable HAM and D42
		const TEST_ACCOUNT_CMDB = {
			features: ['hardware_asset_management'],
			isSingleWsMode: false,
			isMultiWorkspaceMode: true,
			isD42Enabled: true
		};
		stubCurrentAccount(TEST_ACCOUNT_CMDB);
		this.set('model', await this.store.findRecord('change', 1, { include: 'requester' }));

		// Act
		await renderComponent();

		// Assert CMDB section is shown, assets section is not
		assert.ok(print.change.isCmdbShown, 'CMDB section is rendered');
		assert.notOk(print.change.isAssetsShown, 'Assets section is not rendered');

		// Assert Inventory section header and item
		assert.dom('[data-test-id="cmdb-inventory-section"] .cmdb-items-list li').hasTextContaining('Marshal BT', 'Inventory item is rendered');
		assert.dom('[data-test-id="cmdb-inventory-section"] .text-sec-small').hasTextContaining(this.intl.t('fs.d42.associations-panel.section.inventory'), 'Inventory section header is rendered');

		// Assert Business Services section header and item
		assert.dom('[data-test-id="cmdb-business-services-section"] .cmdb-items-list li').hasTextContaining('Business Service Alpha', 'Business Service item is rendered');
		assert.dom('[data-test-id="cmdb-business-services-section"] .text-sec-small').hasTextContaining(this.intl.t('fs.d42.associate_ci.category_dropdown.services'), 'Business Services section header is rendered');

		// Assert Software section is not shown
		assert.dom('[data-test-id="cmdb-software-section"]').doesNotExist('Software section is not rendered for change');

		assert.ok(printStub.calledOnce, 'print was called');
	});

	test('should hide inventory and business services when HAM is disabled', async function(assert) {
		const TEST_ACCOUNT_CMDB = {
			features: [],
			isSingleWsMode: false,
			isMultiWorkspaceMode: true,
			isD42Enabled: true
		};
		stubCurrentAccount(TEST_ACCOUNT_CMDB);
		this.set('model', await this.store.findRecord('change', 1, { include: 'requester' }));

		await renderComponent();

		assert.dom('[data-test-id="cmdb-inventory-section"]').doesNotExist('Inventory section is hidden when HAM is disabled');
		assert.dom('[data-test-id="cmdb-business-services-section"]').doesNotExist('Business Services section is hidden when HAM is disabled');
		assert.dom('[data-test-id="cmdb-software-section"]').doesNotExist('Software section is not rendered for change');
	});

	test('fetchAssociatedCisByType returns [] if id is not set', async function(assert) {
		let change = this.store.createRecord('change', {});
		let result = await change.fetchAssociatedCisByType('cis');

		assert.deepEqual(result, [], 'Returns empty array if id is not set');
	});

	test('fetchAssociatedCisByType handles failed fetch response', async function(assert) {
		let change = this.store.createRecord('change', { id: '123' });
		change.id = '123';

		const originalFetch = window.fetch;
		window.fetch = async () => ({
			ok: false,
			status: 500,
			statusText: 'Internal Server Error'
		});

		const consoleSpy = sinon.spy(console, 'error');

		let result = await change.fetchAssociatedCisByType('cis');

		assert.deepEqual(result, [], 'Returns empty array on failed response');
		assert.ok(consoleSpy.calledWith('Failed to fetch associated CIs: 500 Internal Server Error'), 'Logs error message');

		window.fetch = originalFetch;
		consoleSpy.restore();
	});

	test('fetchAssociatedCisByType handles fetch exception', async function(assert) {
		let change = this.store.createRecord('change', { id: '123' });
		change.id = '123';

		const originalFetch = window.fetch;
		const testError = new Error('Network error');
		window.fetch = async () => {
			throw testError;
		};

		const consoleSpy = sinon.spy(console, 'error');

		let result = await change.fetchAssociatedCisByType('cis');

		assert.deepEqual(result, [], 'Returns empty array on exception');
		assert.ok(consoleSpy.calledWith('Error fetching associated CIs:', testError), 'Logs error');

		window.fetch = originalFetch;
		consoleSpy.restore();
	});

});
