import { module, test, skip } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, click } from '@ember/test-helpers';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';

import { selectChoose } from 'ember-power-select/test-support';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import workspaceListData from "freshservice/mirage/fixtures/workspaces/list";
import moduleSamData from 'freshservice/mirage/constants/module-sam';
import form from 'freshservice/tests/pages/components/module-sam/form';

import hbs from 'htmlbars-inline-precompile';

import samDetails from 'freshservice/tests/pages/components/module-sam/sam-details';
import { setupHighCharts } from 'freshservice/tests/lib/test-helpers/setup-highcharts';

const ADMIN_USER = {
	privileges: ["admin_tasks", "manage_ci" , "view_ci", "export_ci"]
}

const CI_MANAGER = {
	privileges: ["manage_ci", "view_ci", "export_ci"]
}

const ROUTER_STUB  = {
	parent: {
		params : {
			sam_id : 3
		}
	}
};

const ACCOUNT_STUB = {
	features: ['saas_app_management'],
	subscription:{}
};

module('Integration | Component | module-sam | details - component test ', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);
	setupHighCharts(hooks);

	hooks.beforeEach(async function() {
		this.store = this.owner.lookup('service:store');
		this.store.pushPayload(workspaceListData);
		this.server.loadFixtures('sams');
		this.server.loadFixtures('applicationFields');


		let router = this.owner.lookup("router:main");
		router.currentRoute = ROUTER_STUB;
		router.setupRouter();
	});

	skip('on clicking view more description it should display full description', async function(assert) {
		// Act
		await render(hbs`<ModuleSam::Details/>`);

		//Asert if show more description button is visible for long texts
		assert.ok(samDetails.isViewMoreDescVisible);

		//Act
		await samDetails.descShowMore();

		//Asert if full description is shown after click of descShowMore
		assert.ok(samDetails.isFullDescVisible);
	});

	test('clicking on insight enable toggler should toggle the insight for that particular software', async function(assert) {
		stubCurrentAccount(ACCOUNT_STUB);
		stubCurrentUser(CI_MANAGER);

        this.server.get('/api/_/applications', () => {
            return {
                "user_count": 1,
                "installation_count": 0,
                "id": 3,
                "name": "Freshservice",
                "description": null,
                "notes": null,
                "publisher_id": 4,
                "created_at": "2025-04-11T13:30:51+05:30",
                "updated_at": "2025-04-11T13:30:52+05:30",
                "workspace_id": 2,
                "application_type": "saas",
                "status": "managed",
                "managed_by_id": 5,
                "category": null,
                "sources": [],
                "custom_field": {},
                "license_count": 3,
                "direct_integration_name": "",
                "allow_status_change": true,
                "manufacturer": {
                    "id": 4,
                    "created_at": "2025-04-11T13:28:32+05:30",
                    "updated_at": "2025-04-11T13:28:32+05:30",
                    "name": "Freshworks",
                    "user_id": null
                }
            };
        });

		// Act
		await render(hbs`<ModuleSam::Details/>`);

		await samDetails.toggleInsight();

		assert.ok(samDetails.isInsightEnabled, 'insight enabled');

		await samDetails.toggleInsight();

		assert.notOk(samDetails.isInsightEnabled, 'insight disabled');
	});

	test('It should display error toaster in case user tries to access a deleted app', async function(assert) {
		let errorFlashSpy = spyFlashMessage('danger');
		let expectedMsg = this.intl.t('fs.errors.generic_error');

		// application show api
		this.server.get('/api/_/applications/:id', () => {
			return {
				errors: [
					{
						status: 404
					}
				]
			};
		}, 500);

		// Act
		await render(hbs`<ModuleSam::Details/>`);

		// Assert
		assert.ok(await errorFlashSpy.calledWith(expectedMsg));
	});

	test('it should display integration banner if mkp app is present', async function(assert) {
		stubCurrentAccount(moduleSamData.SINGLE_WORKSPACE_WITH_SUBSCRIPTION);
		stubCurrentUser(CI_MANAGER);

		await render(hbs`<ModuleSam::Details/>`);

		assert.ok(samDetails.isIntegrationBannerVisible);

	});

	test('it should display app name in integration banner if banner is shown', async function(assert) {
		stubCurrentAccount(moduleSamData.SINGLE_WORKSPACE_WITH_SUBSCRIPTION);
		stubCurrentUser(CI_MANAGER);

		await render(hbs`<ModuleSam::Details/>`);

		assert.equal(samDetails.nameTextInBanner, this.intl.t('fs.applications.detail.direct_integration', {"software_name":"Slack"}));

	});

	test('it should display helptext with Continue in integration banner if user is admin', async function(assert) {

		let expectedMsg = this.intl.t('fs.applications.detail.admin_integration_text');
		let continueMsg = this.intl.t('fs.common.continue');

		stubCurrentUser(ADMIN_USER);

		await render(hbs`<ModuleSam::Details/>`);

		assert.equal(samDetails.userBasedTextInBanner, `${expectedMsg} ${continueMsg}`);

	});

	test('it should display helptext to contact Admin in integration banner if user is not admin', async function(assert) {

		stubCurrentUser(CI_MANAGER);

		let expectedMsg = this.intl.t('fs.applications.detail.user_integration_text');

		await render(hbs`<ModuleSam::Details/>`);

		assert.equal(samDetails.userBasedTextInBanner, `${expectedMsg}`);

	});

	test('it doesn`t have workspace name and logo in single workspace account', async function(assert) {
		stubCurrentAccount(moduleSamData.SINGLE_WORKSPACE_WITH_SUBSCRIPTION);
		stubCurrentUser(CI_MANAGER);

		await render(hbs`<ModuleSam::Details />`);

		assert.notOk(samDetails.isWorkspaceWrapperVisible, 'Workspace wrapper is not visible');
	});

	test('it has workspace name and logo in multi-workspace account', async function(assert) {
		stubCurrentAccount(moduleSamData.MULTI_WORKSPACE_WITH_SUBSCRIPTION);
		stubCurrentUser(CI_MANAGER);

		await render(hbs`<ModuleSam::Details />`);

		assert.ok(samDetails.isWorkspaceWrapperVisible, 'Workspace wrapper is visible');
		assert.ok(samDetails.isWorkspaceLogoVisible, 'Workspace logo is visible');
		assert.dom('[data-test-id="workspace-name"]').hasText('Legal Admin', 'Workspace name is visible');
	});

	test('it has move workspace option when account has manage asset permission and it is multi workspace account', async function(assert) {
		stubCurrentUser(moduleSamData.PRIVILEGED_WORKSPACE_STUB_USER);
		stubCurrentAccount(moduleSamData.MULTI_WORKSPACE_WITH_SUBSCRIPTION);

		await render(hbs`<ModuleSam::Details />`);
		await samDetails.clickMoreOption();

		assert.ok(samDetails.isMoveSoftwareButtonVisible, 'Move button is visible');
	});

	test('If move workspace saved successfully', async function(assert) {
		const successFlash = spyFlashMessage('success');
		stubCurrentUser(moduleSamData.PRIVILEGED_WORKSPACE_STUB_USER);

		// Mocking the api to throw error
		this.server.put('/api/_/applications/:id/move_workspace', {
			application : {
				'workspace_id': 8
			}
		}, 200);
		stubCurrentAccount(moduleSamData.MULTI_WORKSPACE_WITH_SUBSCRIPTION);

		await render(hbs`<ModuleSam::Details />`);
		await click('[data-test-id="more-options"]');
		assert.dom('[data-test-id="sam-move-button"]').exists();

		await click('[data-test-id="sam-move-button"]');
		assert.dom('[data-test-id="sam-move-workspace-modal"]').exists('move workspace form was opened');

		await click('.ember-power-select-trigger');
		await selectChoose('[data-test-field-name="workspaceId"]', '.ember-power-select-option', '0');
		await click('[data-test-id="move-workspace-button"]');
		assert.ok(successFlash.calledOnce);
	});

	test('it should show error toastr message when api throws 400', async function(assert) {
		const errorFlash = spyFlashMessage('danger');
		stubCurrentUser(moduleSamData.PRIVILEGED_WORKSPACE_STUB_USER);
		stubCurrentAccount(moduleSamData.MULTI_WORKSPACE_WITH_SUBSCRIPTION);

		// Mocking the api to throw error
		this.server.put('/api/_/applications/:id', {}, 400);

		await render(hbs`<ModuleSam::Details />`);

		await click('[data-test-id="more-options"]');
		await click('[data-test-id="sam-move-button"]');
		assert.dom('[data-test-id="sam-move-workspace-modal"]').exists('move workspace form was opened');

		await click('.ember-power-select-trigger');
		await selectChoose('[data-test-field-name="workspaceId"]', '.ember-power-select-option', '0');
		await click('[data-test-id="move-workspace-button"]');
		assert.ok(errorFlash.calledOnce);
	});

	test('clicking on edit button should open the form', async function(assert) {
		stubCurrentAccount(ACCOUNT_STUB);
		stubCurrentUser(CI_MANAGER);

		await render(hbs`<ModuleSam::Details/>`);
		await samDetails.edit();
		assert.ok(form.exists, 'software form is opened');
	});
});
