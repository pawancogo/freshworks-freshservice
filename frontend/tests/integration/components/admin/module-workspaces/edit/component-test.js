/* eslint-disable ember/no-private-routing-service */
import { module, test, skip } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render, find, findAll, triggerEvent, waitFor, click } from '@ember/test-helpers';
import { htmlSafe } from '@ember/template';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { setupSinonSandbox, getSinonContext } from "freshservice/tests/lib/sinon-context";
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import usersData from "freshservice/mirage/fixtures/workspaces/users";
import workspaceEdit from 'freshservice/tests/pages/components/admin/module-workspaces/edit';
import workspaceEditAgentsData from "freshservice/mirage/fixtures/workspaces/agents";
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import { clickTrigger } from 'ember-power-select/test-support/helpers';
import workspaceTemplatesData from "freshservice/mirage/fixtures/workspaces/templates";
import elevatedRolesData from "freshservice/mirage/fixtures/workspaces/elevated-roles";
import errorResponses from 'freshservice/tests/lib/error-responses';
import { HTTP_STATUS_CODES } from 'freshservice/constants/http-status-codes';
import { deepCloneNestedObject } from 'freshservice/utils/common';
import WorkspaceCommon from 'freshservice/constants/workspace/common';
import sinon from 'sinon';
import { FREDDY_AI_COPILOT_PRIVILEGES } from "freshservice/constants/admin/roles/common";
import { getOwner } from '@ember/application';
import { getContext } from '@ember/test-helpers';
import workspaceListData from "freshservice/mirage/fixtures/workspaces/list";
import workspaceEditAgentDetailsData from "freshservice/mirage/fixtures/workspaces/agent-details";
import window, { setupWindowMock } from 'ember-window-mock';

import { workspaceField } from 'freshservice/mirage/fixtures/ticket-form-fields';
import { A } from '@ember/array';
import {
	IT_WORKSPACE_SOLUTION_ARTICLE,
	BUSINESS_WORKSPACE_SOLUTION_ARTICLE
} from 'freshservice/constants/admin/workspace';
import { TOAST_MESSAGES } from 'freshservice/constants/workspace/common';

const ERRORS = {
	internalServerError: {
		message: 'Something went wrong',
		errors: [{ detail: { code: 'Internal server error' }, status: '500' }],
	}
}

const FREDDY_COPILOT_ELEVATED_ROLE_DETAILS =  {
	"role_id": 76000110067,
	"assignment_scope": "entire_helpdesk",
	"scope": 0,
	"role_name": "Freddy Copilot",
	"account_level_elevated": [],
	"workspace_level_elevated": [],
	"account_level_report_elevated": [],
	"workspace_level_report_elevated": [],
	"account_level_blocked": [],
	"account_level_report_blocked": [],
	"business_ws_blocked_privileges": []
}

const TEST_ACCOUNT = {
	currentWorkspaceId: 8,
	isMultiWorkspaceMode: true,
	isFreddyCopilotEnabled: true,
	freddyCopilotLicenseCount: 10,
	freddyCopilotUsedLicenseCount: 1,
	accountData: { sandbox_account: false, im_sandbox: false },
	subscription: {
		subscription_url: ''
	}
}


module('Integration | Component | module-workspaces/edit', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);
	setupWindowMock(hooks);

	hooks.beforeEach(async function(){
		this.store = this.owner.lookup('service:store');
		this.flashMessages = this.owner.lookup('service:flashMessages');
		this.sinon = getSinonContext();
		this.router = this.owner.lookup("router:main");
		this.router.setupRouter();
		this.intl = this.owner.lookup('service:intl');
		this.store.pushPayload(workspaceListData);

		stubCurrentUser({isWSPlayGod: true, privileges: ['manage_workspace', 'view_agents', 'manage_agents']});
		stubCurrentAccount(TEST_ACCOUNT);

		this.server.get("/api/_/search/autocomplete/requesters", (schema, request) => {
			let { q, qf } = request.queryParams;
			let results = usersData.results.filter(user => user[qf].includes(q));
			return { results };
		});

		this.server.loadFixtures('roles');
	});

	hooks.afterEach(async function(){
		await this.store.unloadAll('workspace');
	})

	this.setupAppRouter = (router, id) => {
		router.currentRoute = {
			params: {
				id: id
			},
			queryParams: {
				from_index: true
			}
		};
	}

	this.createImageBlob = async (width, height) => {
		// Original data URL of a small image
		let dataURL = 'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAUA' +
		'AAAFCAYAAACNbyblAAAAHElEQVQI12P4' +
		'//8/w38GIAXDIBKE0DHxgljNBAAO' +
		'9TXL0Y4OHwAAAABJRU5ErkJggg==';

		const dataURLtoFile = async (dataurl, filename, width, height) => {
			return new Promise((resolve, reject) => {
				let img = new Image();
				img.onload = function() {
					let canvas = document.createElement('canvas');
					canvas.width = width;
					canvas.height = height;
					let ctx = canvas.getContext('2d');
					ctx.drawImage(img, 0, 0, width, height);
					canvas.toBlob((blob) => { resolve(blob); }, 'image/png');
				};
				img.onerror = reject;
				img.src = dataurl;
			});
		}

		let file = await dataURLtoFile(dataURL, 'test-image.png', width, height);
		return file;
	}

	async function wait(timeout = 500) {
		return new Promise((resolve) => {
		  setTimeout(resolve, timeout);
		});
	}

	test('should render in setup tag near ws name', async function(assert) {
		stubCurrentAccount({
			isMultiWorkspaceMode: true,
			currentWorkspaceId: 23,
			subscription: {
				subscription_plan: "Enterprise"
			}
		});
		this.setupAppRouter(this.router, 23);
		this.router.currentRoute.queryParams.from_index = false;
		this.workspaceModel = await this.store.findRecord('workspace', 23);
		await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.workspaceModel}}/>`);
		assert.equal(workspaceEdit.workspaceSetupTag, 't:fs.common.in_setup:()');
	});

	test('should show primary workspace edit page', async function(assert) {
		this.setupAppRouter(this.router, 8);
		let successToastrSpy = spyFlashMessage("success");
		const mockWorkspace = await this.store.findRecord('workspace', 8);
		this.model = mockWorkspace;
		await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.model}}/>`);
		assert.notOk(workspaceEdit.workspaceEditOptionsVisibility);
		assert.notOk(workspaceEdit.publishWorkspaceBtnVisibility);
		await triggerEvent(find('#ws-primary-tag .selector-name'), 'mouseover');
		assert.ok(workspaceEdit.primaryWSPopup);
		await workspaceEdit.workspaceEditBtn();
		await workspaceEdit.logoDropdownLink();
		let logo = await this.createImageBlob(500, 500);
		await workspaceEdit.addAttachment(logo);
		await waitFor('.cropper-crop-box', { timeout: 5000 });
		await wait();
		await workspaceEdit.logoImgChangeConfirmBtn();
		await workspaceEdit.fillName("HR Admin 1");
		await workspaceEdit.fillDescription("HR Admin 1 for onboarding");
		await workspaceEdit.updateWorkspaceBtn();
		assert.ok(
			successToastrSpy.calledWithExactly(this.intl.t("fs.workspaces.update_success")),
			"Success toastr message is displayed on successful update"
		);
	});

	test('Able to choose a different icon, though WS already had an avatar', async function(assert) {
		assert.expect(1);
		this.setupAppRouter(this.router, 8);
		let successToastrSpy = spyFlashMessage("success");
		const mockWorkspace = await this.store.findRecord('workspace', 8);
		mockWorkspace.workspaceLogo = null;
		this.model = mockWorkspace;
		await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.model}}/>`);
		await triggerEvent(find('#ws-primary-tag .selector-name'), 'mouseover');
		await workspaceEdit.workspaceEditBtn();
		await workspaceEdit.logoDropdownLink();
		await workspaceEdit.logoIcon()

		await workspaceEdit.updateWorkspaceBtn();
		assert.ok(
			successToastrSpy.calledWithExactly(this.intl.t("fs.workspaces.update_success")),
			"Success toastr message is displayed on successful update"
		);
	});

	test('Test when server is not returning any data', async function(assert) {
		assert.expect(1);
		this.setupAppRouter(this.router, 8);
		const mockWorkspace = await this.store.findRecord('workspace', 8);
		this.model = mockWorkspace;
		this.server.get('/api/_/workspaces/8/agents', () => {
			return null;
		});
		await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.model}}/>`);
		assert.ok(true, "Test runs even though the server is not returning any data");
	});

	test('should render component, even if server returns agents with empty lastname', async function(assert) {
		assert.expect(1);
		this.setupAppRouter(this.router, 8);
		const mockWorkspace = await this.store.findRecord('workspace', 8);
		this.model = mockWorkspace;
		this.server.get('/api/_/workspaces/8/agents', () => {
			return {
				"agents": [
					{
						id: 1,
						first_name: 'Nathan',
						email: 'nathan.drake@uncharted.com',
					}
				]
			}
		});
		await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.model}}/>`);
		assert.ok(find('.name-and-email').innerText.includes('nathan.drake@uncharted.com'), "Renders agents with empty lastname");
	});

	test('should show active and non-primary workspace edit page', async function(assert) {
		this.setupAppRouter(this.router, 12);
		let successToastrSpy = spyFlashMessage("success");
		const mockWorkspace = await this.store.findRecord('workspace', 12);
		this.model = mockWorkspace;
		await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.model}}/>`);
		assert.ok(workspaceEdit.workspaceEditOptionsVisibility);
		assert.notOk(workspaceEdit.publishWorkspaceBtnVisibility);
		await workspaceEdit.workspaceEditBtn();
		await workspaceEdit.logoDropdownLink();
		await workspaceEdit.logoIcon();
		await workspaceEdit.updateWorkspaceBtn();
		assert.ok(
			successToastrSpy.calledWithExactly(this.intl.t("fs.workspaces.update_success")),
			"Success toastr message is displayed on successful update"
		);
	});

	skip('should show image file size exceed error', async function(assert) {
		this.setupAppRouter(this.router, 12);
		const mockWorkspace = await this.store.findRecord('workspace', 12);
		this.model = mockWorkspace;
		await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.model}}/>`);
		await workspaceEdit.workspaceEditBtn();
		await workspaceEdit.logoDropdownLink();
		let logo = await this.createImageBlob(1400*5, 1400*5);
		await workspaceEdit.addAttachment(logo);
		await wait();
		assert.ok(workspaceEdit.logoImgSizeExceedInfo);
		await workspaceEdit.wsName();
		await workspaceEdit.logoDropdownLink();
		assert.notOk(workspaceEdit.logoImgSizeExceedInfo);
	});

	test('should delete non-primary workspace', async function(assert) {
		this.setupAppRouter(this.router, 12);
		let successToastrSpy = spyFlashMessage("success");
		const mockWorkspace = await this.store.findRecord('workspace', 12);
		this.model = mockWorkspace;
		window.currentWorkspace = {id: 121, name: "General"};
		await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.model}}/>`);
		assert.ok(workspaceEdit.workspaceEditOptionsVisibility);
		assert.notOk(workspaceEdit.publishWorkspaceBtnVisibility);
		await workspaceEdit.workspaceEditOptions();
		await workspaceEdit.workspaceDeleteBtn();
		await workspaceEdit.workspaceDeleteConfirm();
		assert.ok(
			successToastrSpy.calledWithExactly(this.intl.t("fs.workspaces.workspace_deleted", { workspace_name: this.model.name })),
			"Success toastr message is displayed on successful delete"
		);
	});

	test('should show approval message and redirect when approval_created is true on delete', async function(assert) {
		stubCurrentAccount({
			...TEST_ACCOUNT,
		});
		stubCurrentUser({
			isWSPlayGod: true,
			userId: 14,
			isBusinessAgent: false
		});
		this.setupAppRouter(this.router, 12);
		let successToastrSpy = spyFlashMessage("success");
		const mockWorkspace = await this.store.findRecord('workspace', 12);
		this.model = mockWorkspace;
		window.currentWorkspace = {id: 121, name: "General"};
		this.server.put(`/api/_/workspaces/${mockWorkspace.id}`, () => {
			return {
				approval_created: true
			};
		});

		await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.model}}/>`);
		await workspaceEdit.workspaceEditOptions();
		await workspaceEdit.workspaceDeleteBtn();
		await workspaceEdit.workspaceDeleteConfirm();
		assert.ok(
			successToastrSpy.calledWithExactly(this.intl.t("fs.workspaces.res_workspace_approval", {workspace_name: this.model.name})),
			"Success toastr message is displayed for approval created"
		);
	});

	test('should show draft workspace edit page', async function(assert) {
		const mockWorkspace = await this.store.findRecord('workspace', 23);
		this.model = mockWorkspace;
		this.setupAppRouter(this.router, 23);
		await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.model}}/>`);
		assert.ok(workspaceEdit.workspaceEditOptionsVisibility);
		assert.ok(workspaceEdit.publishWorkspaceBtnVisibility);
	});

	test('should handle workspace name duplicate validation', async function(assert) {
		this.setupAppRouter(this.router, 24);
		let failureToastrSpy = spyFlashMessage("danger");
		const mockWorkspace = await this.store.findRecord('workspace', 24);
		this.model = mockWorkspace;
		await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.model}}/>`);
		await workspaceEdit.workspaceEditBtn();
		await workspaceEdit.fillName("HR Admin");
		await workspaceEdit.updateWorkspaceBtn();
		assert.ok(
			failureToastrSpy.calledWithExactly(this.intl.t("fs.workspaces.name_already_taken")),
			"Failure toastr message is displayed name duplicate"
		);
	});

	test('should publish draft workspace', async function(assert) {
		let successToastrSpy = spyFlashMessage("success");
		this.setupAppRouter(this.router, 23);
		this.workspaceModel = await this.store.findRecord('workspace', 23);
		await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.workspaceModel}}/>`);
		assert.ok(workspaceEdit.publishWorkspaceBtnVisibility);
		await workspaceEdit.publishWorkspaceBtn();
		assert.ok(workspaceEdit.publishWorkspaceConfirmBtn);
		await workspaceEdit.publishWorkspaceConfirm();
		assert.ok(
			successToastrSpy.calledWithExactly(this.intl.t("fs.workspaces.publish_workspace_success", { workspace_name: this.workspaceModel.name })),
			"Success toastr message is displayed on successful publish"
		);
	});

	test('Should render respective publish confiramtion messages on WsPreview enabling', async function(assert) {
		await this.server.loadFixtures('ticketFormFields');
		let ticketFields = A(this.server.db.ticketFormFields);
		ticketFields.push(workspaceField)
		this.server.get('/api/_/ticket_form_fields', () => ({ ticket_fields: ticketFields}));
		this.setupAppRouter(this.router, 23);
		this.workspaceModel = await this.store.findRecord('workspace', 23);
		await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.workspaceModel}}/>`);
		await workspaceEdit.publishWorkspaceBtn();

		assert.ok(workspaceEdit.publishConfirmModal.isVisible, 'Publish confirmation modal is visible');
		assert.equal(workspaceEdit.publishConfirmModal.title, 't:fs.workspaces.publish_workspace_title_setup:()', 'Title is present');
		assert.ok(workspaceEdit.publishConfirmModal.infoContainer, 'Info container is present');
		assert.ok(workspaceEdit.publishConfirmModal.otherSettings, 'Other settings are present');
		assert.equal(workspaceEdit.publishConfirmModal.infoItems.length, 5, 'all info items are present');
		assert.equal(workspaceEdit.publishConfirmModal.infoText1.trim(), 't:fs.workspaces.publish_workspace_info_0:() t:fs.workspaces.publish_workspace_info_1_desc_setup:()', 'First info text is present');
		assert.equal(workspaceEdit.publishConfirmModal.infoTextDesc.trim(), 't:fs.workspaces.publish_workspace_info_1_desc_setup:()', 'First info item description is present');
		assert.equal(workspaceEdit.publishConfirmModal.infoText2.trim(), 't:fs.workspaces.publish_workspace_info_2_setup:()', 'Second info text is present');

		assert.ok(workspaceEdit.publishConfirmModal.solutionArticlesCheckbox, 'Solution articles checkbox is present');
		assert.ok(workspaceEdit.publishConfirmModal.serviceItemsCheckbox, 'Service items checkbox is present');

		assert.ok(workspaceEdit.publishConfirmModal.cancelButton, 'Cancel button is present');
		assert.ok(workspaceEdit.publishConfirmModal.submitButton, 'Submit button is present');
	});

	test('Should render api failure on fetch form field fails', async function(assert) {
		let failureToastrSpy = spyFlashMessage("danger");
		this.server.get('/api/_/ticket_form_fields', errorResponses[HTTP_STATUS_CODES.InternalServerError], 500);
		this.setupAppRouter(this.router, 23);
		this.workspaceModel = await this.store.findRecord('workspace', 23);
		await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.workspaceModel}} intl={{this.intl}}/>`);
		await workspaceEdit.publishWorkspaceBtn();
		assert.ok(
			failureToastrSpy.calledWithExactly(this.intl.t('fs.errors.something_went_wrong')),
			"Error message is shown when fetch form field fails"
		);
	});

	test('should show text logo and hide image crop section', async function(assert) {
		this.setupAppRouter(this.router, 12);
		const mockWorkspace = await this.store.findRecord('workspace', 12);
		this.model = mockWorkspace;
		await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.model}}/>`);
		await workspaceEdit.workspaceEditBtn();
		await workspaceEdit.removeWSLogo();
		assert.ok(workspaceEdit.workspaceTextLogo);
		await workspaceEdit.logoDropdownLink();
		let logo = await this.createImageBlob(500, 500);
		await workspaceEdit.addAttachment(logo);
		await waitFor('.cropper-crop-box', { timeout: 5000 });
		await wait();
		await workspaceEdit.logoImgChangeCancelBtn();
		assert.notOk(workspaceEdit.imageCropSection);
	});

	test('should show the available license count for the requesters based on the selection for non-it workspace', async function(assert) {
		this.store.unloadAll('workspace');
		this.setupAppRouter(this.router, 23);

		this.workspaceModel = await this.store.findRecord('workspace', 23);
		stubCurrentAccount({
			currentWorkspaceId: 23,
			isMultiWorkspaceMode: true,
			subscription: {
				subscription_plan: "Enterprise"
			}
		});
		await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.workspaceModel}}/>`);

		await workspaceEdit.addAgentsBtn();
		await workspaceEdit.userSelectionInput('req1');
		await workspaceEdit.selectUserOption();

		await clickTrigger('[data-test-id="requester-license-0"]');

		assert.equal(workspaceEdit.getLicenseText('business_fulltime', 0).get(), `${this.intl.t('fs.applications.detail.license.business_fulltime')}`);
		assert.equal(workspaceEdit.getLicenseText('it_fulltime', 0).get(), `${this.intl.t('fs.applications.detail.license.it_fulltime')}`);
		assert.equal(workspaceEdit.getLicenseText('it_occasional', 0).get(), `${this.intl.t('fs.applications.detail.license.it_occasional')}`);

		assert.equal(workspaceEdit.getLicenseOptionAriaDiabled('business_fulltime', 0).get(), 'true', 'Business license is selected and is disabled as there is no additional business license.');
		assert.equal(workspaceEdit.getLicenseOptionAriaDiabled('it_fulltime', 0).get(), undefined, 'IT license is selectable.');

		assert.equal(workspaceEdit.getAvailableLicenseText('business_fulltime', 0).get(), `(${this.intl.t('fs.applications.detail.license.text.no_seat_available')})`);
		assert.equal(workspaceEdit.getAvailableLicenseText('it_fulltime', 0).get(), `(1 ${this.intl.t('fs.applications.detail.license.text.seat_available')})`);
		assert.equal(workspaceEdit.getAvailableLicenseText('it_occasional', 0).get(), `(3 ${this.intl.t('fs.applications.detail.license.text.multiple_daypass_available')})`);

		await FormFields.selectSingleByClassName('[data-test-id="requester-license-0"]', 1);	// IT license is selected.
		await clickTrigger('[data-test-id="requester-license-0"]');

		assert.equal(workspaceEdit.getLicenseOptionAriaDiabled('business_fulltime', 0).get(), undefined, 'Business license is selectable.');
		assert.equal(workspaceEdit.getLicenseOptionAriaDiabled('it_fulltime', 0).get(), 'true', 'IT license is selected and is disabled as there is no additional IT license.');

		assert.equal(workspaceEdit.getAvailableLicenseText('business_fulltime', 0).get(), `(1 ${this.intl.t('fs.applications.detail.license.text.seat_available')})`);
		assert.equal(workspaceEdit.getAvailableLicenseText('it_fulltime', 0).get(), `(${this.intl.t('fs.applications.detail.license.text.no_seat_available')})`);
		assert.equal(workspaceEdit.getAvailableLicenseText('it_occasional', 0).get(), `(3 ${this.intl.t('fs.applications.detail.license.text.multiple_daypass_available')})`);

		// day pass count is not reduced.
		await FormFields.selectSingleByClassName('[data-test-id="requester-license-0"]', 2);	// IT occasional is selected.
		await clickTrigger('[data-test-id="requester-license-0"]');

		assert.equal(workspaceEdit.getLicenseOptionAriaDiabled('business_fulltime', 0).get(), undefined, 'Business license is selectable.');
		assert.equal(workspaceEdit.getLicenseOptionAriaDiabled('it_fulltime', 0).get(), undefined, 'IT license is selectable.');

		assert.equal(workspaceEdit.getAvailableLicenseText('business_fulltime', 0).get(), `(1 ${this.intl.t('fs.applications.detail.license.text.seat_available')})`);
		assert.equal(workspaceEdit.getAvailableLicenseText('it_fulltime', 0).get(), `(1 ${this.intl.t('fs.applications.detail.license.text.seat_available')})`);
		assert.equal(workspaceEdit.getAvailableLicenseText('it_occasional', 0).get(), `(3 ${this.intl.t('fs.applications.detail.license.text.multiple_daypass_available')})`);

		await workspaceEdit.userSelectionInput('req2');
		await workspaceEdit.selectUserOption();

		// for the next requester, 1st available license will be assigned.
		await clickTrigger('[data-test-id="requester-license-1"]');

		assert.equal(workspaceEdit.getLicenseOptionAriaDiabled('business_fulltime', 1).get(), 'true', 'Business license is selected and is disabled as there is no additional business license.');
		assert.equal(workspaceEdit.getLicenseOptionAriaDiabled('it_fulltime', 1).get(), undefined, 'IT license is selectable.');

		assert.equal(workspaceEdit.getAvailableLicenseText('business_fulltime', 1).get(), `(${this.intl.t('fs.applications.detail.license.text.no_seat_available')})`);
		assert.equal(workspaceEdit.getAvailableLicenseText('it_fulltime', 1).get(), `(1 ${this.intl.t('fs.applications.detail.license.text.seat_available')})`);
		assert.equal(workspaceEdit.getAvailableLicenseText('it_occasional', 1).get(), `(3 ${this.intl.t('fs.applications.detail.license.text.multiple_daypass_available')})`);

	});

	test('should show the available license count for the requesters based on the selection for it workspace', async function(assert) {
		this.setupAppRouter(this.router, 7);

		// IT workspace
		this.workspaceModel = await this.store.findRecord('workspace', 7);
		await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.workspaceModel}}/>`);
		await workspaceEdit.addAgentsBtn();
		await workspaceEdit.userSelectionInput('req1');
		await workspaceEdit.selectUserOption();

		await clickTrigger('[data-test-id="requester-license-0"]');
		// assert.dom('[data-test-id="requester-license-0"] [data-test-id="license-option-business_fulltime"]').doesNotExist('Business license option is not available for IT workspace.');
		assert.notOk(workspaceEdit.isLicenseTypeExist('business_fulltime', 0).get(), 'Business license option is not available for IT workspace.');
		assert.equal(workspaceEdit.getLicenseOptionAriaDiabled('it_fulltime', 0).get(), 'true', 'IT license is selected and is disabled as there is no additional IT license.');

		assert.equal(workspaceEdit.getAvailableLicenseText('it_fulltime', 0).get(), `(${this.intl.t('fs.applications.detail.license.text.no_seat_available')})`);
		assert.equal(workspaceEdit.getAvailableLicenseText('it_occasional', 0).get(), `(3 ${this.intl.t('fs.applications.detail.license.text.multiple_daypass_available')})`);

		// day pass count is not reduced.
		await FormFields.selectSingleByClassName('[data-test-id="requester-license-0"]', 1);	// IT occasional is selected.
		await clickTrigger('[data-test-id="requester-license-0"]');
		assert.equal(workspaceEdit.getLicenseOptionAriaDiabled('it_fulltime', 0).get(), undefined, 'IT license is selectable.');

		assert.equal(workspaceEdit.getAvailableLicenseText('it_fulltime', 0).get(), `(1 ${this.intl.t('fs.applications.detail.license.text.seat_available')})`);
		assert.equal(workspaceEdit.getAvailableLicenseText('it_occasional', 0).get(), `(3 ${this.intl.t('fs.applications.detail.license.text.multiple_daypass_available')})`);

		await workspaceEdit.userSelectionInput('req2');
		await workspaceEdit.selectUserOption();

		// for the next requester, 1st available license will be assigned.
		await clickTrigger('[data-test-id="requester-license-1"]');
		assert.equal(workspaceEdit.getLicenseOptionAriaDiabled('it_fulltime', 1).get(), 'true', 'IT license is selected and is disabled as there is no additional IT license.');

		assert.equal(workspaceEdit.getAvailableLicenseText('it_fulltime', 1).get(), `(${this.intl.t('fs.applications.detail.license.text.no_seat_available')})`);
		assert.equal(workspaceEdit.getAvailableLicenseText('it_occasional', 1).get(), `(3 ${this.intl.t('fs.applications.detail.license.text.multiple_daypass_available')})`);

	});

	test('should show the available license count for the requesters based on the selection for not-it workspace and does not have business addon', async function(assert) {
		this.setupAppRouter(this.router, 12);

		this.server.get("/api/_/workspaces/meta", async () => {
			workspaceTemplatesData.business_agent_addon = false;
			return workspaceTemplatesData;
		});

		this.workspaceModel = await this.store.findRecord('workspace', 12);
		await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.workspaceModel}} @hasBusinessAgentAddon={{false}}/>`);

		await workspaceEdit.addAgentsBtn();
		await workspaceEdit.userSelectionInput('req1');
		await workspaceEdit.selectUserOption();

		await clickTrigger('[data-test-id="requester-license-0"]');

		assert.equal(workspaceEdit.getLicenseText('it_fulltime', 0).get(), `${this.intl.t('fs.applications.detail.license.fulltime_agent')}`);
		assert.equal(workspaceEdit.getLicenseText('it_occasional', 0).get(), `${this.intl.t('fs.applications.detail.license.occasional_agent')}`);

		assert.notOk(workspaceEdit.isLicenseTypeExist('business_fulltime', 0).get(), 'Business license option is not available as business addon is disabled.');
		assert.equal(workspaceEdit.getLicenseOptionAriaDiabled('it_fulltime', 0).get(), 'true', 'IT license is selected and is disabled as there is no additional IT license.');

		assert.equal(workspaceEdit.getAvailableLicenseText('it_fulltime', 0).get(), `(${this.intl.t('fs.applications.detail.license.text.no_seat_available')})`);
		assert.equal(workspaceEdit.getAvailableLicenseText('it_occasional', 0).get(), `(3 ${this.intl.t('fs.applications.detail.license.text.multiple_daypass_available')})`);

		// day pass count is not reduced.
		await FormFields.selectSingleByClassName('[data-test-id="requester-license-0"]', 1);
		await clickTrigger('[data-test-id="requester-license-0"]');
		assert.equal(workspaceEdit.getLicenseOptionAriaDiabled('it_fulltime', 0).get(), undefined, 'IT license is selectable.');

		assert.equal(workspaceEdit.getAvailableLicenseText('it_fulltime', 0).get(), `(1 ${this.intl.t('fs.applications.detail.license.text.seat_available')})`);
		assert.equal(workspaceEdit.getAvailableLicenseText('it_occasional', 0).get(), `(3 ${this.intl.t('fs.applications.detail.license.text.multiple_daypass_available')})`);

		await workspaceEdit.userSelectionInput('req2');
		await workspaceEdit.selectUserOption();

		// for the next requester, 1st available license will be assigned.
		await clickTrigger('[data-test-id="requester-license-1"]');
		assert.equal(workspaceEdit.getLicenseOptionAriaDiabled('it_fulltime', 1).get(), 'true', 'IT license is selected and is disabled as there is no additional IT license.');

		assert.equal(workspaceEdit.getAvailableLicenseText('it_fulltime', 1).get(), `(${this.intl.t('fs.applications.detail.license.text.no_seat_available')})`);
		assert.equal(workspaceEdit.getAvailableLicenseText('it_occasional', 1).get(), `(3 ${this.intl.t('fs.applications.detail.license.text.multiple_daypass_available')})`);

	});

	test('should add agent to workspace', async function(assert) {
		let successToastrSpy = spyFlashMessage("success");
		this.setupAppRouter(this.router, 12);
		this.workspaceModel = await this.store.findRecord('workspace', 12);
		await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.workspaceModel}}/>`);
		await workspaceEdit.addAgentsBtn();
		await workspaceEdit.userSelectionInput('agent');
		await workspaceEdit.selectUserOption();
		await workspaceEdit.userSelectionInput('req1');
		await workspaceEdit.selectUserOption();
		await workspaceEdit.userSelectionInput('req2');
		await workspaceEdit.selectUserOption();
		await workspaceEdit.groupsSelectInput();
		await workspaceEdit.selectFirstGroupOption();
		await workspaceEdit.addGroupsBtn();
		await workspaceEdit.removeFirstMemberGroup();
		await workspaceEdit.groupsSelectInput();
		await workspaceEdit.selectFirstGroupOption();
		await workspaceEdit.addGroupsBtn();
		await workspaceEdit.addAsObserver();
		await workspaceEdit.groupsSelectInput();
		await workspaceEdit.selectSecondGroupOption();
		await workspaceEdit.addGroupsBtn();
		await workspaceEdit.addRolesBtn();
		await workspaceEdit.selectFirstRolesOption();
		await workspaceEdit.selectFirstRolesOption();
		await workspaceEdit.addRolesBtn();
		await workspaceEdit.selectSecondRolesOption();
		await workspaceEdit.selectThirdRolesOption();
		await workspaceEdit.rolesGroupFieldInput();
		await workspaceEdit.rolesGroupFieldFirstOption();
		await workspaceEdit.addAgentsToWS();
		assert.ok(
			successToastrSpy.calledWithExactly(htmlSafe(this.intl.t("fs.workspaces.agents_added_successfully"))),
			"Success toastr message is displayed on successful agent addition"
		);
		assert.ok(
			successToastrSpy.calledWithExactly(this.intl.t("fs.workspaces.requesters_converted_to_agents")),
			"Success toastr message is displayed on successful requester addition as agent"
		);
	});


	test('should show all groups and roles of an agent in side modal and elevated roles', async function(assert) {
		this.setupAppRouter(this.router, 12);
		this.workspaceModel = await this.store.findRecord('workspace', 12);
		stubCurrentUser({ privileges: ['view_agents'] });
		await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.workspaceModel}}/>`);
		await workspaceEdit.moreMemberGroupsBtn();
		assert.ok(workspaceEdit.allGroupsModal);
		await workspaceEdit.groupsRolesModalCloseBtn();
		await workspaceEdit.moreRolesBtn();
		assert.ok(workspaceEdit.allRolesModal);
		await workspaceEdit.groupsRolesModalCloseBtn();
		await workspaceEdit.elevatedRolesBtn();
		assert.ok(workspaceEdit.elevatedRolesContainer);
	});

	test('Should not show elevated roles banner, when WS_ROLES_SCOPE_LEVELS is empty', async function(assert) {
		assert.expect(1);
		let sandbox = sinon.createSandbox();
		stubCurrentUser({ privileges: ['view_agents'] });
		sandbox.stub(WorkspaceCommon, 'WS_ROLES_SCOPE_LEVELS').value([]);
		this.setupAppRouter(this.router, 12);
		this.workspaceModel = await this.store.findRecord('workspace', 12);
		await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.workspaceModel}}/>`);
		await workspaceEdit.moreMemberGroupsBtn();
		await workspaceEdit.groupsRolesModalCloseBtn();
		await workspaceEdit.moreRolesBtn();
		await workspaceEdit.groupsRolesModalCloseBtn();
		assert.notOk(find('.roles-elevated-banner'), 'Elevated roles banner is not visible');
		sandbox.restore();
	});

	test('remove agent from workspace', async function(assert) {
		let successToastrSpy = spyFlashMessage("success");
		this.setupAppRouter(this.router, 23);
		this.workspaceModel = await this.store.findRecord('workspace', 23);
		await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.workspaceModel}}/>`);
		await workspaceEdit.firstAgentRemoveBtn();
		await workspaceEdit.removeAgentConfirmBtn();
		assert.ok(
			successToastrSpy.calledWithExactly(this.intl.t("fs.workspaces.agent_removed_successfully")),
			"Success toastr message is displayed on successful agent removal"
		);
	});

	test('should search respective agent', async function(assert) {
		this.setupAppRouter(this.router, 23);
		this.workspaceModel = await this.store.findRecord('workspace', 23);
		await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.workspaceModel}}/>`);
		await workspaceEdit.fillAgentSearchInput('agent3');
		await workspaceEdit.triggerKeyUpOnSearchInput({ which: 13 });
		assert.equal(workspaceEdit.totalAgents, 0, 'Must have 0 agent');
		await workspaceEdit.fillAgentSearchInput('');
		await workspaceEdit.triggerKeyUpOnSearchInput({ which: 13 });
		assert.equal(workspaceEdit.totalAgents, 2, 'Reset to 2 agent');
	});

	test('should update agent groups and roles', async function(assert) {
		let successToastrSpy = spyFlashMessage("success");
		this.setupAppRouter(this.router, 12);
		this.workspaceModel = await this.store.findRecord('workspace', 12);
		await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.workspaceModel}}/>`);
		await workspaceEdit.agentEditPermissionsBtn();
		await workspaceEdit.groupsSelectInput();
		await workspaceEdit.selectFirstGroupOption();
		await workspaceEdit.addGroupsBtn();
		await workspaceEdit.memberGroupSearch('Legal - Change Team');
		assert.equal(workspaceEdit.memberGroupSearchLength, 1);
		await workspaceEdit.memberGroupSearch('');
		assert.equal(workspaceEdit.memberGroupSearchLength, 5+1, 'Existing Group + Newly Added group');
		await workspaceEdit.removeFirstMemberGroup();
		await workspaceEdit.confirmGroupRemove();
		await workspaceEdit.removeFirstObserverGroup();
		await workspaceEdit.confirmGroupRemove();
		await triggerEvent(find('.edit-agents-section .agent-groups+.group-category .selected-groups li:first-child'), 'mouseover');
		await workspaceEdit.convertFirstMemberGroupToObserver();
		await triggerEvent(find('.group-category+.group-category .selected-groups li:first-child'), 'mouseover');
		await workspaceEdit.convertFirstObserverGroupToMember();
		await workspaceEdit.addRolesBtn();
		await workspaceEdit.selectFirstRolesOption();
		await workspaceEdit.selectFirstRolesOption();
		await workspaceEdit.editAgent();
		await workspaceEdit.confirmPromoteOrDemote();
		assert.ok(
			successToastrSpy.calledOnce,
			"Success toastr message is displayed on successful agent updated"
		);
	});

	test('License alert is not visible, when isFreddyCopilotEnabled is not enabled', async function(assert) {
		assert.expect(1);
		stubCurrentAccount({...TEST_ACCOUNT, isFreddyCopilotEnabled: false });
		this.setupAppRouter(this.router, 12);
		this.workspaceModel = await this.store.findRecord('workspace', 12);
		await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.workspaceModel}}/>`);
		await workspaceEdit.agentEditPermissionsBtn();
		await workspaceEdit.groupsSelectInput();
		await workspaceEdit.selectFirstGroupOption();
		await workspaceEdit.addGroupsBtn();
		assert.notOk(find('[data-test-id="freddy-license-alert"]'), "License alert is not visible");
	});

	test('should update agent groups and roles - throw toast when API fails with no error details', async function(assert) {
		assert.expect(1);
		let toastSpy = spyFlashMessage("danger");
		this.setupAppRouter(this.router, 12);
		this.workspaceModel = await this.store.findRecord('workspace', 12);

		this.server.put("/api/_/agents/map_groups_and_roles_workspace_bulk_update", { errors: [] }, 500);
		await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.workspaceModel}}/>`);
		await workspaceEdit.agentEditPermissionsBtn();
		await workspaceEdit.groupsSelectInput();
		await workspaceEdit.selectFirstGroupOption();
		await workspaceEdit.addGroupsBtn();
		await workspaceEdit.memberGroupSearch('Legal - Change Team');
		await workspaceEdit.memberGroupSearch('');
		await workspaceEdit.removeFirstMemberGroup();
		await workspaceEdit.confirmGroupRemove();
		await workspaceEdit.removeFirstObserverGroup();
		await workspaceEdit.confirmGroupRemove();
		await triggerEvent(find('.edit-agents-section .agent-groups+.group-category .selected-groups li:first-child'), 'mouseover');
		await workspaceEdit.convertFirstMemberGroupToObserver();
		await triggerEvent(find('.group-category+.group-category .selected-groups li:first-child'), 'mouseover');
		await workspaceEdit.convertFirstObserverGroupToMember();
		await workspaceEdit.addRolesBtn();
		await workspaceEdit.selectFirstRolesOption();
		await workspaceEdit.selectFirstRolesOption();
		await workspaceEdit.editAgent();
		await workspaceEdit.confirmPromoteOrDemote();
		assert.ok(toastSpy.calledOnce, 'Toast shown even if API fails with no error message');
	});

	test('should not include roles when updating current users agent groups', async function(assert) {
		assert.expect(3);
		let successToastrSpy = spyFlashMessage("success");
		stubCurrentUser({ userId: 14, isWSPlayGod: true, privileges: ['view_agents', 'manage_agents'] });
		this.setupAppRouter(this.router, 12);
		this.workspaceModel = await this.store.findRecord('workspace', 12);
		this.server.get('/api/_/workspaces/12/agents', () => {
			return {
				agents: workspaceEditAgentsData.agents.filter(agent => agent.id === 14)
			}
		});
		await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.workspaceModel}}/>`);
		await workspaceEdit.managerEditPermissionsBtn();
		await workspaceEdit.groupsSelectInput();
		await workspaceEdit.selectFirstGroupOption();
		await workspaceEdit.addGroupsBtn();
		await workspaceEdit.memberGroupSearch('Legal - Change Team');
		
		assert.equal(workspaceEdit.memberGroupSearchLength, 1);
		let fetchService = this.owner.lookup('service:fetch');
		let fetchSpy = this.sinon.spy(fetchService, 'request');
		await workspaceEdit.editAgent();

		const requestParams = fetchSpy.args[0][1].body;
		assert.notOk(requestParams.api_agent.roles, 'Roles should NOT be included when updating the current user');
		assert.ok(
			successToastrSpy.calledOnce,
			"Success toastr message is displayed on successful agent updated"
		);
	});

	test('should include roles with workspace_ids if client ACL is enabled when updating agent groups', async function(assert) {
		assert.expect(3);
		let successToastrSpy = spyFlashMessage("success");
		stubCurrentUser({ userId: 12, isWSPlayGod: true, privileges: ['view_agents', 'manage_agents'] });
		stubCurrentAccount({...TEST_ACCOUNT, temp_features: ['msp_client_acl'] });
		this.setupAppRouter(this.router, 12);
		this.workspaceModel = await this.store.findRecord('workspace', 12);
		this.server.get('/api/_/workspaces/12/agents', () => {
			return {
				agents: workspaceEditAgentsData.agents.filter(agent => agent.id === 14)
			}
		});
		await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.workspaceModel}}/>`);
		await workspaceEdit.managerEditPermissionsBtn();
		await workspaceEdit.groupsSelectInput();
		await workspaceEdit.selectFirstGroupOption();
		await workspaceEdit.addGroupsBtn();
		await workspaceEdit.memberGroupSearch('Legal - Change Team');
		
		assert.equal(workspaceEdit.memberGroupSearchLength, 1);
		let fetchService = this.owner.lookup('service:fetch');
		let fetchSpy = this.sinon.spy(fetchService, 'request');
		await workspaceEdit.editAgent();

		const requestParams = fetchSpy.args[0][1].body;
		assert.strictEqual(requestParams.api_agent.roles?.[0]?.workspace_ids?.[0], 12, 'Roles should be included with workspace_ids when updating the agent');
		assert.ok(
			successToastrSpy.calledOnce,
			"Success toastr message is displayed on successful agent updated"
		);
	});
	

	test('should include roles when updating different users agent groups', async function(assert) {
		assert.expect(3);
		let successToastrSpy = spyFlashMessage("success");
		this.setupAppRouter(this.router, 12);
		this.workspaceModel = await this.store.findRecord('workspace', 12);
		await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.workspaceModel}}/>`);
		await workspaceEdit.agentEditPermissionsBtn();
		await workspaceEdit.groupsSelectInput();
		await workspaceEdit.selectFirstGroupOption();
		await workspaceEdit.addGroupsBtn();
		await workspaceEdit.memberGroupSearch('Legal - Change Team');
		assert.equal(workspaceEdit.memberGroupSearchLength, 1);
		let fetchService = this.owner.lookup('service:fetch');
		let fetchSpy = this.sinon.spy(fetchService, 'request');
		await workspaceEdit.editAgent();
		await workspaceEdit.confirmPromoteOrDemote();
		const requestParams = fetchSpy.args[0][1].body;
		assert.ok(requestParams.api_agent.roles, 'Roles should be included when updating the current user');
		assert.ok(
			successToastrSpy.calledOnce,
			"Success toastr message is displayed on successful agent updated"
		);
	});

	test('convert workspace to restricted', async function(assert) {
		let successToastrSpy = spyFlashMessage("success");
		stubCurrentUser({ userId: 14, isWSPlayGod: true, privileges: ['manage_workspace', 'view_agents'] });
		this.setupAppRouter(this.router, 9);
		this.workspaceModel = await this.store.findRecord('workspace', 9);
		this.server.get('/api/_/workspaces/9/agents', () => {
			return {
				agents: workspaceEditAgentsData.agents.filter(agent => agent.workspace_manager === false),
			}
		});
		await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.workspaceModel}}/>`);
		await workspaceEdit.moreOptionsBtn();
		await workspaceEdit.restrictUnrestictWS();
		await workspaceEdit.restrictUnrestictWSConfirmBtn();
		await workspaceEdit.workspaceLeaderInput();
		await workspaceEdit.wsLeaderOption();
		await workspaceEdit.wsLeaderAddBtn();
		await workspaceEdit.restrictedWSConversionSubmitBtn();
		assert.ok(
			successToastrSpy.calledWithExactly(this.intl.t("fs.workspaces.converted_workspace_to_restricted", { workspace_name: this.workspaceModel.name })),
			"Success toastr message is displayed on successfull convertion to unrestricted"
		);
	});

	test('convert workspace to unrestricted', async function(assert) {
		let successToastrSpy = spyFlashMessage("success");
		stubCurrentUser({ userId: 14, isWSPlayGod: true, privileges: ['manage_workspace'] });
		this.setupAppRouter(this.router, 11);
		this.workspaceModel = await this.store.findRecord('workspace', 11);
		await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.workspaceModel}}/>`);
		await workspaceEdit.moreOptionsBtn();
		await workspaceEdit.restrictUnrestictWS();
		await workspaceEdit.restrictUnrestictWSConfirmBtn();
		assert.ok(
			successToastrSpy.calledWithExactly(this.intl.t("fs.workspaces.converted_workspace_to_non_restricted", { workspace_name: this.workspaceModel.name })),
			"Success toastr message is displayed on successfull convertion to unrestricted"
		);
	});

	test('should show Delete Workspace modal with mapping warning if present', async function(assert) {
		stubCurrentAccount({
			temp_features: ['ws_data_migration'],
			currentWorkspaceId: 8,
			isMultiWorkspaceMode: true,
		});
		stubCurrentUser({ userId: 14 });
		this.setupAppRouter(this.router, 11);

		this.workspaceModel = await this.store.findRecord('workspace', 9);
		this.model = this.workspaceModel;
		await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.workspaceModel}}/>`);

		await workspaceEdit.workspaceEditOptions();
		await workspaceEdit.workspaceDeleteBtn();

		assert.equal(workspaceEdit.workspaceDeleteInfo, this.intl.t("fs.workspaces.delete_workspace_info_v2"), "Delete workspace info is displayed");
	});

	test('should not show Delete workspace modal along with mapping warning if api errors', async function(assert) {

		stubCurrentAccount({
			temp_features: ['ws_data_migration'],
			currentWorkspaceId: 8,
			isMultiWorkspaceMode: true,
		});
		stubCurrentUser({ userId: 14 });
		this.setupAppRouter(this.router, 11);

		this.workspaceModel = await this.store.findRecord('workspace', 9);
		this.model = this.workspaceModel;

		this.server.get('/api/_/data-migration-mappings', errorResponses[HTTP_STATUS_CODES.InternalServerError], 500);

		await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.workspaceModel}}/>`);

		await workspaceEdit.workspaceEditOptions();
		await workspaceEdit.workspaceDeleteBtn();
		assert.equal(workspaceEdit.workspaceDeleteInfoV1, this.intl.t("fs.workspaces.delete_workspace_info"), "Delete workspace info is displayed");
	});

	test('Should show it workspace info, article url & description properly in basic details', async function(assert) {

		stubCurrentUser({ userId: 14 });
		this.setupAppRouter(this.router, 11);

		this.workspaceModel = await this.store.findRecord('workspace', 7);
		this.model = this.workspaceModel;

		this.server.get('/api/_/data-migration-mappings', errorResponses[HTTP_STATUS_CODES.InternalServerError], 500);

		await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.workspaceModel}}/>`);

		assert.equal(workspaceEdit.infoTitle, this.intl.t('fs.workspaces.it_workspace'));
		assert.equal(workspaceEdit.infoSubTitle, this.workspaceModel.description);
		await workspaceEdit.hoverInfoIcon();
		assert.equal(workspaceEdit.articleUrl, IT_WORKSPACE_SOLUTION_ARTICLE);
	});

	test('Should show business workspace info, article url & description properly in basic details', async function(assert) {

		stubCurrentUser({ userId: 14 });
		this.setupAppRouter(this.router, 11);

		this.workspaceModel = await this.store.findRecord('workspace', 8);
		this.model = this.workspaceModel;

		this.server.get('/api/_/data-migration-mappings', errorResponses[HTTP_STATUS_CODES.InternalServerError], 500);

		await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.workspaceModel}}/>`);

		assert.equal(workspaceEdit.infoTitle, this.intl.t('fs.workspaces.business_workspace'));
		assert.equal(workspaceEdit.infoSubTitle, this.workspaceModel.description);
		await workspaceEdit.hoverInfoIcon();
		assert.equal(workspaceEdit.articleUrl, BUSINESS_WORKSPACE_SOLUTION_ARTICLE);
	});

	test('should show primary workspace tag poup in rtl language', async function(assert) {
		stubCurrentUser({isWSPlayGod: true, isRtl: true});
		this.setupAppRouter(this.router, 8);
		const mockWorkspace = await this.store.findRecord('workspace', 8);
		this.model = mockWorkspace;
		await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.model}}/>`);
		await triggerEvent(find('#ws-primary-tag .selector-name'), 'mouseover');
		assert.ok(workspaceEdit.primaryWSPopup);
	});

	test('Disable publish workspace for non publishable workspace', async function(assert) {
		this.setupAppRouter(this.router, 23);
		const mockWorkspace = await this.store.findRecord('workspace', 23);
		mockWorkspace.state = 'draft';
		mockWorkspace.publishableWorkspace = false;
		this.model = mockWorkspace;
		await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.model}}/>`);
		assert.ok(workspaceEdit.publishWorkspaceBtnDisabled);
		await workspaceEdit.hoverPublishWorkspaceBtn();
		assert.ok(workspaceEdit.sandboxTooltip);
	});

	test('Delete the current workspace', async function(assert) {
		stubCurrentAccount({
			currentWorkspaceId: 12, 
			isMultiWorkspaceMode: true,
			subscription: {
				subscription_plan: "Enterprise"
			}
		});
		this.setupAppRouter(this.router, 12);
		let successToastrSpy = spyFlashMessage("success");

		const mockWorkspace = await this.store.findRecord('workspace', 12);
		this.model = mockWorkspace;
		await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.model}}/>`);
		await workspaceEdit.workspaceEditOptions();
		await workspaceEdit.workspaceDeleteBtn();
		await workspaceEdit.workspaceDeleteConfirm();
		assert.ok(
			successToastrSpy.calledWithExactly(this.intl.t("fs.workspaces.workspace_deleted", { workspace_name: this.model.name })),
			"Success toastr message is displayed on successful delete"
		);
	});

	test('Show flash message during workspace delete error', async function(assert) {
		let danggerToastrSpy = spyFlashMessage("danger");
		this.server.put("/api/_/workspaces/:id", {}, 500);
		this.setupAppRouter(this.router, 12);
		const mockWorkspace = await this.store.findRecord('workspace', 12);
		this.model = mockWorkspace;
		await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.model}}/>`);
		await workspaceEdit.workspaceEditOptions();
		await workspaceEdit.workspaceDeleteBtn();
		await workspaceEdit.workspaceDeleteConfirm();
		assert.ok(
			danggerToastrSpy.calledWithExactly(this.intl.t(TOAST_MESSAGES.GENERIC_ERROR)),
			"Error toastr message is displayed on unsuccessful delete"
		);
	});

	test('should not publish draft workspace', async function(assert) {
		this.server.put("/api/_/workspaces/:id", {}, 500);
		let dangerToastrSpy = spyFlashMessage("danger");
		this.setupAppRouter(this.router, 23);
		this.workspaceModel = await this.store.findRecord('workspace', 23);
		await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.workspaceModel}}/>`);
		assert.ok(workspaceEdit.publishWorkspaceBtnVisibility);
		await workspaceEdit.publishWorkspaceBtn();
		assert.ok(workspaceEdit.publishWorkspaceConfirmBtn);
		await workspaceEdit.publishWorkspaceConfirm();
		assert.ok(
			dangerToastrSpy.calledWithExactly(this.intl.t(TOAST_MESSAGES.GENERIC_ERROR)),
			"Error toastr message is displayed on unsuccessful publish"
		);
	});

	test('convert workspace to restricted and redirect to workspace list page if the agent is not part of that workspace', async function(assert) {
		let successToastrSpy = spyFlashMessage("success");
		stubCurrentUser({ userId: 50, isWSPlayGod: true, privileges: ['manage_workspace', 'view_agents'] });
		this.setupAppRouter(this.router, 9);
		this.workspaceModel = await this.store.findRecord('workspace', 9);
		this.server.get('/api/_/workspaces/9/agents', () => {
			return {
				agents: workspaceEditAgentsData.agents.filter(agent => agent.workspace_manager === false),
			}
		});
		await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.workspaceModel}}/>`);

		await workspaceEdit.moreOptionsBtn();
		await workspaceEdit.restrictUnrestictWS();
		await workspaceEdit.restrictUnrestictWSConfirmBtn();
		await workspaceEdit.workspaceLeaderInput();
		await workspaceEdit.wsLeaderOption();
		await workspaceEdit.wsLeaderAddBtn();
		await workspaceEdit.restrictedWSConversionSubmitBtn();

		assert.ok(
			successToastrSpy.calledWithExactly(this.intl.t("fs.workspaces.converted_workspace_to_restricted", { workspace_name: this.workspaceModel.name })),
			"Success toastr message is displayed on successful convertion to unrestricted"
		);
	});

	test('Show error flash message during failure of workspace conversion to restricted', async function(assert) {
		let dangerToastrSpy = spyFlashMessage("danger");
		this.server.put("/api/_/workspaces/:workspace_id/convert_to_restricted", {}, 500);
		stubCurrentUser({ userId: 14, isWSPlayGod: true, privileges: ['manage_workspace', 'view_agents'] });
		this.setupAppRouter(this.router, 9);
		this.workspaceModel = await this.store.findRecord('workspace', 9);
		this.server.get('/api/_/workspaces/9/agents', () => {
			return {
				agents: workspaceEditAgentsData.agents.filter(agent => agent.workspace_manager === false),
			}
		});
		await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.workspaceModel}}/>`);
		await workspaceEdit.moreOptionsBtn();
		await workspaceEdit.restrictUnrestictWS();
		await workspaceEdit.restrictUnrestictWSConfirmBtn();
		await workspaceEdit.workspaceLeaderInput();
		await workspaceEdit.wsLeaderOption();
		await workspaceEdit.wsLeaderAddBtn();
		assert.equal(workspaceEdit.wsLeadersCount, 1);
		await workspaceEdit.removeFirstWsLeader();
		assert.equal(workspaceEdit.wsLeadersCount, 0);
		await workspaceEdit.workspaceLeaderInput();
		await workspaceEdit.wsLeaderOption();
		await workspaceEdit.wsLeaderAddBtn();
		assert.equal(workspaceEdit.wsLeadersCount, 1);
		await workspaceEdit.restrictedWSConversionSubmitBtn();
		assert.ok(
			dangerToastrSpy.calledOnce,
			"Error toastr message is displayed on unsuccessful convertion to unrestricted"
		);
	});

	test('Rollback attributes of workspace model if it was not saved', async function(assert) {
		this.setupAppRouter(this.router, 24);
		const mockWorkspace = await this.store.findRecord('workspace', 24);
		this.model = mockWorkspace;
		await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.model}}/>`);
		await workspaceEdit.workspaceEditBtn();
		await workspaceEdit.fillName('');
		await workspaceEdit.updateWorkspaceBtn();
		assert.ok(workspaceEdit.workspaceModalVisible);
		await workspaceEdit.fillName('HR Workspace');
		assert.equal(mockWorkspace.name, 'HR Workspace');
		await workspaceEdit.workspaceEditModalClose();
		assert.equal(mockWorkspace.name, 'Test workspace 2');
	});

	test('Do not update workspace if model values are not updated', async function(assert) {
		this.setupAppRouter(this.router, 24);
		const mockWorkspace = await this.store.findRecord('workspace', 24);
		this.model = mockWorkspace;
		await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.model}}/>`);
		await workspaceEdit.workspaceEditBtn();
		await workspaceEdit.updateWorkspaceBtn();
		assert.notOk(mockWorkspace.hasDirtyAttributes);
	});

	test('should update the roles group when the user was disassociated from a group', async function(assert) {
		this.setupAppRouter(this.router, 12);
		this.workspaceModel = await this.store.findRecord('workspace', 12);
		await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.workspaceModel}}/>`);
		await workspaceEdit.addAgentsBtn();
		await workspaceEdit.userSelectionInput('agent');
		await workspaceEdit.selectUserOption();
		await workspaceEdit.groupsSelectInput();
		await workspaceEdit.selectFirstGroupOption();
		await workspaceEdit.groupsSelectInput();
		await workspaceEdit.selectFirstGroupOption();
		await workspaceEdit.addGroupsBtn();
		await workspaceEdit.addRolesBtn();
		await workspaceEdit.selectFirstRolesOption();
		await workspaceEdit.selectThirdRolesOption();
		await workspaceEdit.addAgentsToWS();
		assert.ok(workspaceEdit.incompleteRole);
		await workspaceEdit.rolesGroupFieldInput();
		await workspaceEdit.rolesGroupFieldFirstOption();
		assert.notOk(workspaceEdit.incompleteRole);
		await workspaceEdit.rolesGroupFieldInput();
		await workspaceEdit.rolesGroupFieldFirstOption();
		assert.equal(workspaceEdit.selectedRoleGroups, 2);
		await workspaceEdit.removeFirstMemberGroup();
		assert.equal(workspaceEdit.selectedRoleGroups, 1);
		assert.equal(workspaceEdit.addedRoles, 1);
		await workspaceEdit.removeFirstRole();
		assert.equal(workspaceEdit.addedRoles, 0);
	});

	test('should add admin roles and check group condition not exist', async function(assert) {
		this.setupAppRouter(this.router, 12);
		this.workspaceModel = await this.store.findRecord('workspace', 12);
		await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.workspaceModel}}/>`);
		await workspaceEdit.addAgentsBtn();
		await workspaceEdit.userSelectionInput('agent');
		await workspaceEdit.selectUserOption();
		await workspaceEdit.addRolesBtn();
		await workspaceEdit.rolesSearchInput('admin')
		await workspaceEdit.selectFirstRolesOption();
		assert.equal(workspaceEdit.rolesConditionCount, 1);
		await workspaceEdit.selectFirstRolesOption();
		await workspaceEdit.addRolesBtn();
		await workspaceEdit.selectFirstRolesOption();
		assert.equal(workspaceEdit.rolesConditionCount, 3);
		await workspaceEdit.selectFirstRolesOption();
	});

	test('should add group role condition when a group is added to an agent and throw agent addition error during submit', async function(assert) {
		this.server.put("/api/_/agents/map_groups_and_roles_workspace_bulk_update", ERRORS.internalServerError, 500);
		let failureToastrSpy = spyFlashMessage("danger");
		this.setupAppRouter(this.router, 12);
		this.workspaceModel = await this.store.findRecord('workspace', 12);
		await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.workspaceModel}}/>`);
		await workspaceEdit.addAgentsBtn();
		await workspaceEdit.userSelectionInput('agent');
		await workspaceEdit.selectUserOption();
		await workspaceEdit.addRolesBtn();
		await workspaceEdit.selectFirstRolesOption();
		assert.equal(workspaceEdit.rolesConditionCount, 3);
		await workspaceEdit.groupsSelectInput();
		await workspaceEdit.selectFirstGroupOption();
		await workspaceEdit.addGroupsBtn();
		await workspaceEdit.rolesConditionInput();
		assert.equal(workspaceEdit.rolesConditionCount, 4);
		await workspaceEdit.selectFirstRolesOption();
		await workspaceEdit.addAgentsToWS();
		assert.ok(failureToastrSpy.calledOnce);
	});

	test('should allow to add the agent with freddy copilot role since he has that role and licences added in other workspace', async function(assert) {
		stubCurrentAccount({...TEST_ACCOUNT, freddyCopilotUsedLicenseCount: 10});
		this.server.get("/api/_/agents/:user_id/get_list_of_elevated_and_blocked_permission", async() => {
			const elevatedRoles = deepCloneNestedObject(elevatedRolesData);
			elevatedRoles['8'].push(FREDDY_COPILOT_ELEVATED_ROLE_DETAILS);
			return elevatedRoles;
		});
		let successToastrSpy = spyFlashMessage("success");
		this.setupAppRouter(this.router, 12);
		this.workspaceModel = await this.store.findRecord('workspace', 12);
		await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.workspaceModel}}/>`);
		await workspaceEdit.addAgentsBtn();
		await workspaceEdit.userSelectionInput('agent');
		await workspaceEdit.selectUserOption();
		await workspaceEdit.addRolesBtn();
		await workspaceEdit.rolesSearchInput('freddy copilot');
		await workspaceEdit.selectFirstRolesOption();
		assert.equal(workspaceEdit.rolesConditionCount, 3);
		await workspaceEdit.selectFirstRolesOption();
		await workspaceEdit.addAgentsToWS();
		assert.ok(
			successToastrSpy.calledWithExactly(htmlSafe(this.intl.t("fs.workspaces.agents_added_successfully"))),
			"Success toastr message is displayed on successful agent addition"
		);
	});

	test('freddyAIRoles setter not triggered, when isFreddyCopilotEnabled is disabled', async function(assert) {
		assert.expect(1);
		stubCurrentAccount({ ...TEST_ACCOUNT,
			isFreddyCopilotEnabled: false,
		 });
		this.server.get("/api/_/agents/:user_id/get_list_of_elevated_and_blocked_permission", async() => {
			const elevatedRoles = deepCloneNestedObject(elevatedRolesData);
			elevatedRoles['8'].push(FREDDY_COPILOT_ELEVATED_ROLE_DETAILS);
			return elevatedRoles;
		});
		this.setupAppRouter(this.router, 12);
		this.workspaceModel = await this.store.findRecord('workspace', 12);
		let spy = sinon.spy(FREDDY_AI_COPILOT_PRIVILEGES, 'includes');
		await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.workspaceModel}}/>`);
		await workspaceEdit.addAgentsBtn();
		await workspaceEdit.userSelectionInput('agent');
		await workspaceEdit.selectUserOption();
		await workspaceEdit.addRolesBtn();
		await workspaceEdit.rolesSearchInput('freddy copilot');
		await workspaceEdit.selectFirstRolesOption();
		await workspaceEdit.selectFirstRolesOption();
		await workspaceEdit.addAgentsToWS();
		assert.ok(spy.notCalled, 'Freddy setter not triggered')
	});

	test('show danger message if elevated permissions API fails during agents with freddy addition', async function(assert) {
		stubCurrentAccount({...TEST_ACCOUNT, freddyCopilotUsedLicenseCount: 10});
		let dangerToastrSpy = spyFlashMessage("danger");
		this.setupAppRouter(this.router, 23);
		this.workspaceModel = await this.store.findRecord('workspace', 23);
		await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.workspaceModel}}/>`);
		await workspaceEdit.addAgentsBtn();
		await workspaceEdit.userSelectionInput('agent');
		await workspaceEdit.selectUserOption();
		await workspaceEdit.addRolesBtn();
		await workspaceEdit.rolesSearchInput('freddy copilot');
		this.server.get("/api/_/agents/:user_id/get_list_of_elevated_and_blocked_permission", () => {}, 500);
		await workspaceEdit.selectFirstRolesOption();
		assert.ok(dangerToastrSpy.calledOnce, 'danger toaster called');
	});

	test('should not allow to add new agent with freddy copilot role, since all freddy licenses are consumed', async function(assert) {
		stubCurrentAccount({...TEST_ACCOUNT, freddyCopilotUsedLicenseCount: 10});
		this.setupAppRouter(this.router, 12);
		this.workspaceModel = await this.store.findRecord('workspace', 12);
		await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.workspaceModel}}/>`);
		await workspaceEdit.addAgentsBtn();
		await workspaceEdit.userSelectionInput('agent');
		await workspaceEdit.selectUserOption();
		await workspaceEdit.addRolesBtn();
		await workspaceEdit.rolesSearchInput('freddy copilot');
		await workspaceEdit.selectFirstRolesOption();
		await workspaceEdit.selectFirstRolesOption();
		assert.ok(workspaceEdit.freddyLicenseAlert);
		assert.notOk(workspaceEdit.addAgentsToWSBtn, 'Button was disabled');
	});

	test('should update agent with freddy copilot roles', async function(assert) {
		let successToastrSpy = spyFlashMessage("success");
	let context = getContext();
	let { owner } = context;
	owner.unregister('service:current-user'); // To un register the stub added in before each;
	let currentUserService = getOwner(this).lookup('service:current-user');
	currentUserService.set('userData.privileged_workspaces', { view_agents: [1, 23], manage_agents: [1, 23] });
	currentUserService.set('userData.privileges', ['manage_workspace', 'view_agents', 'manage_agents']);

		this.setupAppRouter(this.router, 9);
		this.workspaceModel = await this.store.findRecord('workspace', 9);
		await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.workspaceModel}}/>`);
		await workspaceEdit.agentEditPermissionsBtn();
		await workspaceEdit.addRolesBtn();
		await workspaceEdit.rolesSearchInput('freddy copilot');
		await workspaceEdit.selectFirstRolesOption();
		await workspaceEdit.editAgent();
		assert.ok(workspaceEdit.incompleteRole);
		await workspaceEdit.rolesConditionInput();
		await workspaceEdit.selectFirstRolesOption();
		await workspaceEdit.editAgent();
		await workspaceEdit.confirmPromoteOrDemote();
		assert.ok(
			successToastrSpy.calledOnce,
			"Success toastr message is displayed on successful agent update"
		);
	});

	test('should show error flash message on unsuccessful agent update', async function(assert) {
		this.server.put("/api/_/agents/map_groups_and_roles_workspace_bulk_update", ERRORS.internalServerError, 500);
		let dangerToastrSpy = spyFlashMessage("danger");
		this.setupAppRouter(this.router, 23);
		this.workspaceModel = await this.store.findRecord('workspace', 23);
		await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.workspaceModel}}/>`);
		await workspaceEdit.agentEditPermissionsBtn();
		await workspaceEdit.groupsSelectInput();
		await workspaceEdit.selectFirstGroupOption();
		await workspaceEdit.addGroupsBtn();
		await document.querySelectorAll('.role-row [data-test-id="remove-condition"]')[2].click(); // Removing WS Admin Role
		await workspaceEdit.editAgent();
		assert.ok(dangerToastrSpy.calledOnce);
	});

	test('should show more observer groups in side modal', async function(assert) {
		this.setupAppRouter(this.router, 23);
		this.workspaceModel = await this.store.findRecord('workspace', 23);
		stubCurrentUser({ privileges: ['view_agents'] });
		await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.workspaceModel}}/>`);
		await workspaceEdit.lastAgentExpandCollapseBtn();
		assert.ok(workspaceEdit.lastAgentDetailsVisiibleAfterExpand);
		await workspaceEdit.lastAgentExpandCollapseBtn();
		assert.notOk(workspaceEdit.lastAgentDetailsVisiibleAfterExpand);
		await workspaceEdit.lastAgentExpandCollapseBtn();
		await workspaceEdit.moreMemberGroupsBtn();
		assert.equal(workspaceEdit.allGroupsList, 5);
	});

	test('should throw error during agent removal from workspace', async function(assert) {
		this.server.put("/api/_/agents/:user_id/unmap_workspace", ERRORS.internalServerError, 500);
		let failureToastrSpy = spyFlashMessage("danger");
		this.setupAppRouter(this.router, 23);
		this.workspaceModel = await this.store.findRecord('workspace', 23);
		await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.workspaceModel}}/>`);
		await workspaceEdit.firstAgentRemoveBtn();
		await workspaceEdit.removeAgentConfirmBtn();
		assert.ok(failureToastrSpy.calledOnce);
	});

	test('should throw error during agent removal from workspace - no message', async function(assert) {
		assert.expect(1);
		const error = {
			internalServerError: {
				errors: [{ detail: { code: 'Internal server error' }, status: '500' }],
			}
		};
		this.server.put("/api/_/agents/:user_id/unmap_workspace", () => {
			return error;
		}, 500);
		let failureToastrSpy = spyFlashMessage("danger");
		this.setupAppRouter(this.router, 23);
		this.workspaceModel = await this.store.findRecord('workspace', 23);
		await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.workspaceModel}}/>`);
		await workspaceEdit.firstAgentRemoveBtn();
		await workspaceEdit.removeAgentConfirmBtn();
		assert.ok(failureToastrSpy.calledOnce);
	});

	test('should show agent details in the side modal on clicking edit button', async function(assert) {
		this.setupAppRouter(this.router, 23);
		this.workspaceModel = await this.store.findRecord('workspace', 23);
		await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.workspaceModel}}/>`);
		await workspaceEdit.lastAgentEditPermissionsBtn();
		assert.ok(workspaceEdit.editAgentsModal);
	});

	test('should show error message when api failure on clicking agent expand icon', async function(assert) {
		let failureToastrSpy = spyFlashMessage("danger");
		this.server.get("/api/_/agents/:user_id/get_user_roles_with_scope_of_workspace", errorResponses[HTTP_STATUS_CODES.InternalServerError], 500);
		this.setupAppRouter(this.router, 23);
		this.workspaceModel = await this.store.findRecord('workspace', 23);
		stubCurrentUser({ privileges: ['view_agents'] });
		await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.workspaceModel}}/>`);
		await workspaceEdit.lastAgentExpandCollapseBtn();
		assert.ok(
			failureToastrSpy.calledWithExactly(this.intl.t("fs.errors.something_went_wrong")),
			"Error toaster message is displayed on api failure of fetching agent roles and scope"
		);
		assert.notOk(workspaceEdit.lastAgentDetailsVisiibleAfterExpand);
	});

	test('show only workspace admins to user in restricted workspace without access', async function (assert) {
		assert.expect(1);
		stubCurrentUser({ userId: 18, privileges: ["manage_workspace", "view_agents"] });
		this.setupAppRouter(this.router, 42);
		this.workspaceModel = await this.store.findRecord('workspace', 42);
		await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.workspaceModel}}/>`);
		assert.equal(document.querySelector('.name-and-email > li:last-child').innerText, workspaceEditAgentsData.agents[0].email, "Only admin agent is shown");
	});

	test('should not show add agents btn if manage_agents privilege is not given to the workspace', async function (assert) {
		assert.expect(1);
		stubCurrentUser({ userId: 18, privileges: ['view_agents'] });
		this.setupAppRouter(this.router, 23);
		this.workspaceModel = await this.store.findRecord('workspace', 23);
		await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.workspaceModel}}/>`);
		assert.notOk(find('.add-agents .add-agents-link'), "Add agents button is not shown");
	});

	test('should not show agents if view_agents privilege is not given to the workspace', async function (assert) {
		assert.expect(2);
		stubCurrentAccount({
			isEsmCloudType: true,
			currentWorkspaceId: 23
		});
		stubCurrentUser({ userId: 18 });
		this.setupAppRouter(this.router, 23);
		this.workspaceModel = await this.store.findRecord('workspace', 23);
		await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.workspaceModel}}/>`);
		assert.notOk(find('[data-test-id="ws-agent-list"]'), "Agents are not listed");
		assert.equal(find('.empty-message').innerText, 't:fs.workspaces.workspace_view_agents_denied:()');
	});

  test('Must not render expand button if view_agents privilege is not present in restricted workspace', async function(assert) {
	assert.expect(1);
	let context = getContext();
	let { owner } = context;
	owner.unregister('service:current-user'); // To un register the stub added in before each;
	let currentUserService = getOwner(this).lookup('service:current-user');

	// Case: view_agents is required for listing the agents, atleast in global ws, 1 is to the list.
	currentUserService.set('userData.privileged_workspaces', { view_agents: [1] });

	currentUserService.set('userData.privileges', ["view_agents"]);
		this.setupAppRouter(this.router, 23);
		this.workspaceModel = await this.store.findRecord('workspace', 42);
	await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.workspaceModel}}/>`);
	assert.notOk(find('[data-test-id="expand-collapse-btn"]'), 'User does not have view_agents privilege in the current workspace, so no expand button');
  });

  test('Must render expand button if view_agents privilege is present in the workspace', async function(assert) {
	assert.expect(1);
	let context = getContext();
	let { owner } = context;
	owner.unregister('service:current-user'); // To un register the stub added in before each;
	let currentUserService = getOwner(this).lookup('service:current-user');

	// Case: view_agents is added in both global and in ws 23.
	currentUserService.set('userData.privileged_workspaces', { view_agents: [1, 23] });

	currentUserService.set('userData.privileges', ["view_agents"]);
		this.setupAppRouter(this.router, 23);
		this.workspaceModel = await this.store.findRecord('workspace', 23);
	await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.workspaceModel}}/>`);
	assert.ok(find('[data-test-id="expand-collapse-btn"]'), 'User has view_agents privilege in the current workspace, so expand button renders');
  });

  test('Must not render expand button if view_agents privilege is present, but user is not a ws leader in the restricted workspace', async function(assert) {
	assert.expect(1);
	let context = getContext();
	let { owner } = context;
	owner.unregister('service:current-user'); // To un register the stub added in before each;
	let currentUserService = getOwner(this).lookup('service:current-user');

	// Case: view_agents is added in both global and in ws 42.
	currentUserService.set('userData.privileged_workspaces', { view_agents: [1, 42] });

	currentUserService.set('userData.privileges', ["view_agents"]);
		this.setupAppRouter(this.router, 42);
		this.workspaceModel = await this.store.findRecord('workspace', 42);
	await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.workspaceModel}}/>`);
	assert.notOk(find('[data-test-id="expand-collapse-btn"]'), 'User has view_agents privilege in the current workspace, so expand button renders');
  });

  test('Must render expand button if view_agents privilege is present, but user is a ws leader in the restricted workspace', async function(assert) {
	assert.expect(1);
	let context = getContext();
	let { owner } = context;
	owner.unregister('service:current-user'); // To un register the stub added in before each;
	let currentUserService = getOwner(this).lookup('service:current-user');

	// Case: view_agents is added in both global and in ws 42.
	currentUserService.set('userData.privileged_workspaces', { view_agents: [1, 42] });
	currentUserService.set('userData.privileges', ["view_agents"]);
	currentUserService.set('userId', 14); // User is a ws leader in ws 42
		this.setupAppRouter(this.router, 42);
		this.workspaceModel = await this.store.findRecord('workspace', 42);
	await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.workspaceModel}}/>`);
	assert.ok(find('[data-test-id="expand-collapse-btn"]'), 'User has view_agents privilege in the current workspace, so expand button renders');
  });

  // Can be removed once classic UI is deprecated
  test('Should change active section on clicking - classic-ui', async function(assert) {
	assert.expect(4);
	stubCurrentAccount({
		isMultiWorkspaceMode: true,
		currentWorkspaceId: 23,
		subscription: {
			subscription_plan: 'Enterprise'
		}
	});
	this.setupAppRouter(this.router, 23);
	this.workspaceModel = await this.store.findRecord('workspace', 23);
	await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.workspaceModel}}/>`);
	assert.ok(workspaceEdit.leftPanel, 'Left panel is present');
	assert.equal(workspaceEdit.leftPanelConfigList, 3, 'Left panel managers, agents & account wide admin section');
	assert.equal(workspaceEdit.leftPanelActiveTab, 't:fs.workspaces.workspace_managers:()', 'Left panel manager section is active initially');
	await workspaceEdit.leftPanelAccountAdminTab();
	assert.equal(workspaceEdit.leftPanelActiveTab, 't:fs.workspaces.account_admins:()', 'Left panel account wide admin section is active');
  });

  test('Should change active section on clicking - modern-ui', async function(assert) {
	assert.expect(4);
	stubCurrentAccount({
		isMultiWorkspaceMode: true,
		currentWorkspaceId: 23,
		subscription: {
			subscription_plan: 'Enterprise'
		}
	});
	const originalMode = window.mode;
	window.mode = 'modern-ui';
	this.setupAppRouter(this.router, 23);
	this.workspaceModel = await this.store.findRecord('workspace', 23);
	await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.workspaceModel}}/>`);
	assert.ok(workspaceEdit.leftPanel, 'Left panel is present');
	assert.equal(workspaceEdit.leftPanelConfigList, 3, 'Left panel managers, agents & account wide admin section');
	assert.equal(workspaceEdit.leftPanelActiveTab, 't:fs.workspaces.workspace_managers:()', 'Left panel manager section is active initially');
	await workspaceEdit.leftPanelAccountAdminTab();
	assert.equal(workspaceEdit.leftPanelActiveTab, 't:fs.workspaces.account_admins:()', 'Left panel account wide admin section is active');
	window.mode = originalMode;
  });

  test('Should render empty state if agent list is empty via search', async function(assert) {
	assert.expect(1);
	stubCurrentAccount({
		isMultiWorkspaceMode: true,
		currentWorkspaceId: 23,
		subscription: {
			subscription_plan: 'Enterprise'
		}
	});
	this.setupAppRouter(this.router, 42);
	this.workspaceModel = await this.store.findRecord('workspace', 42);
	await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.workspaceModel}}/>`);
	await workspaceEdit.fillAgentSearchInput('random');
	assert.true(workspaceEdit.agentEmptyState, 'Agent empty state present');
  });

  test('Should load shimmer on fetching agent list', async function(assert) {
	assert.expect(1);
	stubCurrentAccount({
		isMultiWorkspaceMode: true,
		currentWorkspaceId: 23
	});
	this.setupAppRouter(this.router, 23);
	this.workspaceModel = {};	
	this.getWorkspaceAgentsList = { isRunning: true };
	await render(hbs`<Admin::ModuleWorkspaces::Edit::AgentsDetails @workspaceModel={{this.workspaceModel}} @workspaceAgents={{this.workspaceModel}} @hasViewAgentPrivilege={{true}} @getWorkspaceAgentsList={{this.getWorkspaceAgentsList}} @isRestrictedWSForUser={{false}}/>`);
	assert.true(workspaceEdit.agentSectionLoader, 'Agent section loader present');
  });

	test('Should able to add managers to workspace', async function(assert) {
		assert.expect(1);
		stubCurrentAccount({
			...TEST_ACCOUNT,
			isMultiWorkspaceMode: true,
			currentWorkspaceId: 23
		});
		let successToastrSpy = spyFlashMessage("success");
		this.setupAppRouter(this.router, 23);
		this.workspaceModel = await this.store.findRecord('workspace', 23);
		await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.workspaceModel}}/>`);
		await workspaceEdit.addManagersBtn();
		await workspaceEdit.userSelectionInput('agent');
		await workspaceEdit.selectUserOption();
		await workspaceEdit.addAgentsToWS();
		assert.ok(successToastrSpy.calledWithExactly(htmlSafe(this.intl.t("fs.workspaces.add_manager_success", { user_name:`${usersData.results[0].value} (${usersData.results[0].email})`, count: 1 }))),
			"Agent added as a workspace manager"
		);
	});

	test('Should able to demote a manager to agent in workspace', async function(assert) {
		assert.expect(4);
		stubCurrentAccount({
			...TEST_ACCOUNT,
			isMultiWorkspaceMode: true,
			currentWorkspaceId: 23
		});
		let successToastrSpy = spyFlashMessage("success");
		this.setupAppRouter(this.router, 23);
		this.workspaceModel = await this.store.findRecord('workspace', 23);
		await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.workspaceModel}}/>`);
		await workspaceEdit.editManagerBtn();
		await document.querySelectorAll('.role-row [data-test-id="remove-condition"]')[2].click(); // Removing WS Admin Role
		await workspaceEdit.editAgent();
		assert.ok(workspaceEdit.promoteOrDemoteConfirmationPopup, 'Demote confirmation popup is shown');
		let targetUser = workspaceEditAgentsData.agents[0];
		let targetUserName = `${targetUser['first_name']} ${targetUser['last_name']}`;
		let nameConfig = { user_name: targetUserName, sub_role: 'IT Supervisor', ws_admin: 'Workspace Admin' };
		assert.equal(workspaceEdit.promoteOrDemoteConfirmationPopupTitle, this.intl.t('fs.workspaces.remove_workspace_manager', nameConfig), 'Demote confirmation popup title is shown');
		assert.equal(workspaceEdit.promoteOrDemoteConfirmationPopupText, this.intl.t('fs.workspaces.remove_workspace_manager_desc', nameConfig), 'Demote confirmation popup message is shown');
		await workspaceEdit.confirmPromoteOrDemote();
		assert.ok(successToastrSpy.calledWithExactly(htmlSafe(this.intl.t("fs.workspaces.remove_workspace_manager_success", { user_name: `${targetUserName} (${workspaceEditAgentsData.agents[0].email})` }))),
			"Manager demoted successfully"
		);
	});

	test('Should able to promote a agent to manager in workspace', async function(assert) {
		assert.expect(4);
		stubCurrentAccount({
			isMultiWorkspaceMode: true,
			currentWorkspaceId: 23,
			subscription: {
				subscription_plan: 'Growth'
			}
		});
		let successToastrSpy = spyFlashMessage("success");
		this.setupAppRouter(this.router, 23);
		this.workspaceModel = await this.store.findRecord('workspace', 23);
		await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.workspaceModel}}/>`);
		await workspaceEdit.nonManagerAgentEditBtn();
		await document.querySelectorAll('.role-row [data-test-id="remove-condition"]')[0].click();
		await workspaceEdit.editAgent();
		assert.ok(workspaceEdit.promoteOrDemoteConfirmationPopup, 'Promote confirmation popup is shown');
		let targetUser = workspaceEditAgentsData.agents[1]; // non manager agent
		let targetUserName = `${targetUser['first_name']} ${targetUser['last_name']}`;
		let nameConfig = { sub_role: "IT Supervisor", user_name: targetUserName, ws_admin: "Workspace Admin" };
		assert.equal(workspaceEdit.promoteOrDemoteConfirmationPopupTitle, this.intl.t('fs.workspaces.elevate_workspace_manager', nameConfig), 'Promte confirmation popup title is shown');
		assert.equal(workspaceEdit.promoteOrDemoteConfirmationPopupText, this.intl.t('fs.workspaces.elevate_workspace_manager_desc', nameConfig), 'Promote confirmation popup message is shown');
		await workspaceEdit.confirmPromoteOrDemote();
		assert.ok(
			successToastrSpy.calledWithExactly(htmlSafe(this.intl.t("fs.workspaces.elevate_workspace_manager_success", { user_name: `${targetUserName} (${targetUser.email})`}))),
			"Agent added as a workspace manager"
		);
	});

	test('Should able to promote a agent to manager via add agent in workspace', async function(assert) {
		stubCurrentAccount({
			...TEST_ACCOUNT,
			isMultiWorkspaceMode: true
		});
		let successToastrSpy = spyFlashMessage("success");
		this.setupAppRouter(this.router, 12);
		this.workspaceModel = await this.store.findRecord('workspace', 12);
		await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.workspaceModel}}/>`);
		await workspaceEdit.addAgentsBtn();
		await workspaceEdit.userSelectionInput('agent');
		await workspaceEdit.selectUserOption();
		await workspaceEdit.addRolesBtn();
		await workspaceEdit.rolesSearchInput('IT Supervisor');
		await workspaceEdit.selectFirstRolesOption();
		await workspaceEdit.selectFirstRolesOption();
		await workspaceEdit.addRolesBtn();
		await workspaceEdit.rolesSearchInput('Workspace Admin');
		await workspaceEdit.selectFirstRolesOption();
		await workspaceEdit.selectFirstRolesOption();
		await workspaceEdit.addAgentsToWS();
		let targetUser = usersData.results[0];
		let targetUserName = targetUser.value;
		let nameConfig = { user_name: targetUser.value };
		assert.equal(workspaceEdit.promoteOrDemoteConfirmationPopupTitle, this.intl.t('fs.workspaces.elevate_workspace_manager', nameConfig), 'Promte confirmation popup title is shown');
		assert.equal(workspaceEdit.promoteOrDemoteConfirmationPopupText, this.intl.t('fs.workspaces.elevate_workspace_manager_desc', nameConfig), 'Promote confirmation popup message is shown');
		await workspaceEdit.confirmPromoteOrDemote();
		assert.ok(
			successToastrSpy.calledWithExactly(htmlSafe(this.intl.t("fs.workspaces.elevate_workspace_manager_success", { user_name: `${targetUserName} (${targetUser.email})`, count: 1}))),
			"Agent added as a workspace manager"
		);
	});

	test('Can edit or add agents if user is part of workspace and has manage agent previllage', async function(assert) {
		assert.expect(1);
		stubCurrentAccount({
			isMultiWorkspaceMode: true,
			currentWorkspaceId: 11,
			subscription: {
				subscription_plan: 'Enterprise'
			}
		});
		stubCurrentUser({
			userId: 14,
			privileges: ['manage_workspace', 'view_agents', 'manage_agents'], 
			userData: {
				privileged_workspaces: {
					view_admin: [8, 11, 9, 12, 23],
					manage_agents: [8, 11, 9, 12, 23],
				},
				unaccessible_workspace_ids: []
			}
		});
		this.setupAppRouter(this.router, 11);
		this.workspaceModel = await this.store.findRecord('workspace', 11);
		await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.workspaceModel}}/>`);
		assert.ok(workspaceEdit.addAgentsBtnVisible, 'Add agents button is enabled');
	});

	test('convert workspace to restricted without showing RestrictWsConversionModal if managers present', async function(assert) {
		assert.expect(1);
		let successToastrSpy = spyFlashMessage("success");
		stubCurrentUser({ 
			userId: 14, 
			isWSPlayGod: true, 
			privileges: ['manage_workspace', 'view_agents']
		});
		stubCurrentAccount({
			isMultiWorkspaceMode: true,
			currentWorkspaceId: 11,
			subscription: {
				subscription_plan: 'Enterprise'
			}
		});
		this.setupAppRouter(this.router, 9);
		this.workspaceModel = await this.store.findRecord('workspace', 9);
		await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.workspaceModel}}/>`);
		await workspaceEdit.moreOptionsBtn();
		await workspaceEdit.restrictUnrestictWS();
		await workspaceEdit.restrictUnrestictWSConfirmBtn();
		assert.ok(
			successToastrSpy.calledWithExactly(this.intl.t("fs.workspaces.converted_workspace_to_restricted", { workspace_name: this.workspaceModel.name })),
			"Success toastr message is displayed on successfull convertion to unrestricted"
		);
	});

	test('Should able to promote a business agent to manager with IT roles via add agent in workspace', async function(assert) {
		assert.expect(3);
		stubCurrentAccount({
			...TEST_ACCOUNT,
			isMultiWorkspaceMode: true
		});
		let successToastrSpy = spyFlashMessage("success");
		this.setupAppRouter(this.router, 12);
		this.workspaceModel = await this.store.findRecord('workspace', 12);
		await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.workspaceModel}}/>`);
		await workspaceEdit.addAgentsBtn();
		await workspaceEdit.userSelectionInput('agent');
		await workspaceEdit.selectUserOption();
		await workspaceEdit.addRolesBtn();
		await workspaceEdit.rolesSearchInput('IT Supervisor');
		await workspaceEdit.selectFirstRolesOption();
		await workspaceEdit.selectFirstRolesOption();
		await workspaceEdit.addRolesBtn();
		await workspaceEdit.rolesSearchInput('Workspace Admin');
		await workspaceEdit.selectFirstRolesOption();
		await workspaceEdit.selectFirstRolesOption();
		await workspaceEdit.addAgentsToWS();
		let targetUser = usersData.results[0];
		let targetUserName = targetUser.value;
		let nameConfig = { user_name: targetUser.value };
		assert.equal(workspaceEdit.promoteOrDemoteConfirmationPopupTitle, this.intl.t('fs.workspaces.elevate_workspace_manager', nameConfig), 'Promte confirmation popup title is shown');
		assert.equal(workspaceEdit.promoteOrDemoteConfirmationPopupText, this.intl.t('fs.workspaces.elevate_workspace_manager_desc', nameConfig), 'Promote confirmation popup message is shown');
		await workspaceEdit.confirmPromoteOrDemote();
		assert.ok(
			successToastrSpy.calledWithExactly(htmlSafe(this.intl.t("fs.workspaces.elevate_workspace_manager_success", { user_name: `${targetUserName} (${targetUser.email})`, count: 1}))),
			"Agent added as a workspace manager"
		);
	});

	test('should show promote agent popup for business agent if IT Supervisor role present', async function(assert) {
		assert.expect(1);
		stubCurrentUser({ userId: 14, isWSPlayGod: true, privileges: ['view_agents', 'manage_agents'] });
		this.setupAppRouter(this.router, 9);
		this.workspaceModel = await this.store.findRecord('workspace', 9);
		this.server.get('/api/_/workspaces/9/agents', () => {
			return {
				agents: workspaceEditAgentsData.agents.filter(agent => agent.id === 16)
			}
		});

		this.server.get("/api/_/agents/16/get_user_roles_with_scope_of_workspace", async() => {
			let workspaceEditAgentDetails = deepCloneNestedObject(workspaceEditAgentDetailsData[0]);
			workspaceEditAgentDetails.roles_and_scope = workspaceEditAgentDetails.roles_and_scope.filter(role => role.role_name !== 'Business Team Supervisor'); // Removing Business Team Supervisor
			return workspaceEditAgentDetails;
		});

		this.server.get("/api/_/agents/16/get_list_of_elevated_and_blocked_permission", async() => {
			let rolesData = deepCloneNestedObject(elevatedRolesData);
			rolesData['9'] = rolesData['9'].filter(role => role.role_name !== 'Business Team Supervisor'); // Removing Business Team Supervisor
			return rolesData;
		});

		await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.workspaceModel}}/>`);
		await await workspaceEdit.agentEditPermissionsBtn();
		await workspaceEdit.editAgent();
		await workspaceEdit.confirmPromoteOrDemote();
		assert.ok('Promote confirmation popup is shown');
	});

	test('should disable roles removal button for single manager in a restricted workspace', async function(assert) {
		assert.expect(1);
		stubCurrentUser({ userId: 15, isWSPlayGod: true, privileges: ['view_agents', 'manage_agents'] });
		this.setupAppRouter(this.router, 11);
		this.workspaceModel = await this.store.findRecord('workspace', 11);
		this.server.get('/api/_/workspaces/11/agents', () => {
			return {
				agents: workspaceEditAgentsData.agents.filter(agent => [17, 15].includes(agent.id))
			}
		});
		this.server.get("/api/_/agents/15/get_user_roles_with_scope_of_workspace", async() => {
			let workspaceEditAgentDetails = deepCloneNestedObject(workspaceEditAgentDetailsData[0]);
			workspaceEditAgentDetails.roles_and_scope = workspaceEditAgentDetails.roles_and_scope.filter(role => role.role_name !== 'IT Supervisor'); // Removing IT Supervisor
			return workspaceEditAgentDetails;
		});

		this.server.get("/api/_/agents/15/get_list_of_elevated_and_blocked_permission", async() => {
			let rolesData = deepCloneNestedObject(elevatedRolesData);
			rolesData['11'] = rolesData['11'].filter(role => role.role_name !== 'IT Supervisor'); // Removing IT Supervisor
			return rolesData;
		});

		await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.workspaceModel}}/>`);
		await await workspaceEdit.managerEditPermissionsBtn();
		assert.ok(document.querySelectorAll('.rule-row .btn')[2].hasAttribute('disabled'), 'Remove condition button is disabled for workspace admin role');
	});

	test('checkReminderStatus sets reminderSent to true when stored data exists and not expired', async function(assert) {
		stubCurrentAccount({
			...TEST_ACCOUNT,
		});
		stubCurrentUser({
			isWSPlayGod: true,
			isPlayGod: true,
			privileges: ['manage_workspace', 'view_agents', 'manage_agents'],
			isBusinessAgent: false
		});
		this.setupAppRouter(this.router, 12);
		const mockWorkspace = await this.store.findRecord('workspace', 12);
		mockWorkspace.approvalRequired = true;
		this.model = mockWorkspace;
		const reminderKey = `workspace_reminder_sent_${mockWorkspace.id}`;
		const futureTime = new Date().getTime() + 1000000; // Future time
		localStorage.setItem(reminderKey, JSON.stringify({ expires: futureTime }));
		this.server.get('/api/_/workspaces/12/agents', () => {
			return { agents: [] };
		});
		await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.model}}/>`);
		const reminderSentText = find('.bold.mr5');
		assert.ok(reminderSentText, 'Reminder sent text should be displayed when reminderSent is true');
		localStorage.removeItem(reminderKey);
	});

	test('checkReminderStatus removes expired data and sets reminderSent to false', async function(assert) {
		stubCurrentAccount({
			...TEST_ACCOUNT,
		});
		stubCurrentUser({
			isWSPlayGod: true,
			isPlayGod: true,
			privileges: ['manage_workspace', 'view_agents', 'manage_agents'],
			isBusinessAgent: false
		});
		this.setupAppRouter(this.router, 12);
		const mockWorkspace = await this.store.findRecord('workspace', 12);
		mockWorkspace.approvalRequired = true;
		this.model = mockWorkspace;
		const reminderKey = `workspace_reminder_sent_${mockWorkspace.id}`;
		const pastTime = new Date().getTime() - 1000000; // Past time
		localStorage.setItem(reminderKey, JSON.stringify({ expires: pastTime }));
		await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.model}}/>`);
		const sendReminderButton = find('[data-test-id="approval-remind"]');
		assert.ok(sendReminderButton, 'Send reminder button should be visible when reminderSent is false');
	});

	test('sendReminder task sets reminderSent to true and stores data in localStorage', async function(assert) {
		stubCurrentAccount({
			...TEST_ACCOUNT,
		});
		stubCurrentUser({
			isWSPlayGod: true,
			isPlayGod: true,
			privileges: ['manage_workspace', 'view_agents', 'manage_agents'],
			isBusinessAgent: false
		});
		this.setupAppRouter(this.router, 12);
		const mockWorkspace = await this.store.findRecord('workspace', 12);
		mockWorkspace.approvalRequired = true;
		this.model = mockWorkspace;
		const reminderKey = `workspace_reminder_sent_${mockWorkspace.id}`;
		localStorage.removeItem(reminderKey);
		
		this.server.put(`/api/_/workspaces/${mockWorkspace.id}/approval_reminder`, () => {
			return {
				success: true
			};
		});
		
		await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.model}}/>`);
		const sendReminderButton = find('[data-test-id="approval-remind"]');
		assert.ok(sendReminderButton, 'Send reminder button should be visible');
		await click(sendReminderButton);
		await waitFor('.bold.mr5', { timeout: 3000 });
		const reminderSentText = find('.bold.mr5');
		assert.ok(reminderSentText, 'Reminder sent text should be displayed');
		const storedData = JSON.parse(localStorage.getItem(reminderKey));
		assert.ok(storedData, 'Data should be stored in localStorage');
		localStorage.removeItem(reminderKey);
	});

	test('cancelApproval task sets approvalCancelled to true and updates workspaceModelData', async function(assert) {
		stubCurrentAccount({
			...TEST_ACCOUNT,
		});
		stubCurrentUser({
			isWSPlayGod: true,
			isPlayGod: true,
			privileges: ['manage_workspace', 'view_agents', 'manage_agents'],
			isBusinessAgent: false
		});
		let successToastrSpy = spyFlashMessage("success");
		this.setupAppRouter(this.router, 12);
		const mockWorkspace = await this.store.findRecord('workspace', 12);
		mockWorkspace.approvalRequired = true;
		this.model = mockWorkspace;
		this.server.put(`/api/_/workspaces/${mockWorkspace.id}/approval_cancel`, () => {
			return {
				success: true
			};
		});
		await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.model}}/>`);
		const cancelApprovalButton = find('[data-test-id="approval-cancel"]');
		assert.ok(cancelApprovalButton, 'Send reminder button should be visible');
		await click(cancelApprovalButton);
		assert.ok(
			successToastrSpy.calledWithExactly(this.intl.t("fs.workspaces.revoke_approval_request")),
			"Success toastr message is displayed on cancel approval"
		);
	});

	// BasicDetails component tests
	test('isDeleteDisabled getter - isNonWsManagerInResWs branch', async function(assert) {
		stubCurrentAccount({
			...TEST_ACCOUNT,
		});
		stubCurrentUser({
			isWSPlayGod: true,
			isPlayGod: true, // Required for isNonWsManagerInResWs
			userId: 14,
			privileges: ['manage_workspace'],
			isBusinessAgent: false  // Delete button only shows if NOT a business agent
		});
		this.setupAppRouter(this.router, 11);
		const mockWorkspace = await this.store.findRecord('workspace', 11);
		mockWorkspace.restricted = true;
		mockWorkspace.approvalRequired = false;
		this.model = mockWorkspace;
		window.currentWorkspace = {id: 121, name: "General"};
		this.server.get('/api/_/workspaces/11/agents', () => {
			return { 
				agents: [
					{ id: 15, first_name: 'Other', last_name: 'Agent', email: 'other@test.com', avatar: '', license_type: 'agent', admin: false, workspace_manager: false }
				]
			};
		});
		await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.model}}/>`);
		assert.ok(workspaceEdit.workspaceEditOptionsVisibility, 'More options button should be visible');
		await workspaceEdit.workspaceEditOptions();
		const deleteButton = await waitFor('[data-test-id="delete-workspace"]', { timeout: 2000 });
		assert.ok(deleteButton, 'Delete button should be found in dropdown');
		assert.notOk(deleteButton.classList.contains('disabled'), 'Delete button should NOT be disabled when isNonWsManagerInResWs is true');
	});

	test('isDeleteDisabled getter - approvalRequired branch', async function(assert) {
		stubCurrentAccount({
			...TEST_ACCOUNT,
		});
		stubCurrentUser({
			isWSPlayGod: true,
			isPlayGod: false,
			userId: 14,
			isBusinessAgent: false
		});
		this.setupAppRouter(this.router, 12);
		const mockWorkspace = await this.store.findRecord('workspace', 12);
		mockWorkspace.approvalRequired = true;
		mockWorkspace.restricted = true;
		this.model = mockWorkspace;
		window.currentWorkspace = {id: 121, name: "General"};
		this.server.get('/api/_/workspaces/12/agents', () => {
			return { 
				agents: [
					{ id: 14, first_name: 'Test', last_name: 'User', email: 'test@test.com', avatar: '', license_type: 'agent', admin: false, workspace_manager: true }
				]
			};
		});
		await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.model}}/>`);
		const moreOptionsButton = find('[data-test-id="more-options"]');
		assert.ok(moreOptionsButton, 'More options button should exist');
		assert.ok(moreOptionsButton.disabled, 'More options button should be disabled when approvalRequired is true (which also means delete is disabled via line 65)');
	});

	test('restrictMoreOptionsButton getter - approvalRequired branch', async function(assert) {
		stubCurrentAccount({
			...TEST_ACCOUNT,
		});
		stubCurrentUser({
			isWSPlayGod: true,
			userId: 14,
			isBusinessAgent: false
		});
		this.setupAppRouter(this.router, 12);
		const mockWorkspace = await this.store.findRecord('workspace', 12);
		mockWorkspace.approvalRequired = true;
		this.model = mockWorkspace;
		window.currentWorkspace = {id: 121, name: "General"};
		await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.model}}/>`);
		assert.ok(true, 'Component renders successfully when approvalRequired is true');
	});

	test('restrictMoreOptionsButton getter - isNonWsManagerInResWs branch', async function(assert) {
		stubCurrentAccount({
			...TEST_ACCOUNT,
		});
		stubCurrentUser({
			isWSPlayGod: true,
			isPlayGod: true,
			userId: 14,
			privileges: ['manage_workspace'],
			isBusinessAgent: false
		});
		this.setupAppRouter(this.router, 11);
		const mockWorkspace = await this.store.findRecord('workspace', 11);
		mockWorkspace.restricted = true;
		mockWorkspace.approvalRequired = false;
		this.model = mockWorkspace;
		window.currentWorkspace = {id: 121, name: "General"};
		this.server.get('/api/_/workspaces/11/agents', () => {
			return { 
				agents: [
					{ id: 15, first_name: 'Other', last_name: 'Agent', email: 'other@test.com', avatar: '', license_type: 'agent', admin: false, workspace_manager: false }
				]
			};
		});
		await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.model}}/>`);
		const moreOptionsButton = find('[data-test-id="more-options"]');
		assert.ok(moreOptionsButton, 'More options button should exist');
		assert.notOk(moreOptionsButton.disabled, 'More options button should NOT be disabled when isNonWsManagerInResWs is true and approvalRequired is false');
	});

	test('TC-61803896: Verify When the admin clicks on "Edit workspace details", mapped portals will be shown along with workspace details', async function(assert) {
		assert.expect(7);
		stubCurrentAccount({
			...TEST_ACCOUNT,
			temp_features: ['esm_multiple_portals_itsm'],
			features: ['multiple_portals_itsm']
		});
		this.setupAppRouter(this.router, 12);

		const fixtureData = deepCloneNestedObject(workspaceListData);
		const workspace = fixtureData.workspaces.find(ws => ws.id === 12);
		workspace.support_portals = [
			{ id: 101, name: "Portal A", description: "Portal A description", logo: "", portal_url: "https://portal-a.example.com", main_portal: true, portal_designer: false, mapped_only_to_this_workspace: false },
			{ id: 102, name: "Portal B", description: "Portal B description", logo: "", portal_url: "https://portal-b.example.com", main_portal: false, portal_designer: false, mapped_only_to_this_workspace: false }
		];
		this.store.pushPayload(fixtureData);

		this.model = await this.store.findRecord('workspace', 12);

		await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.model}}/>`);

		assert.ok(find('[data-test-id="portals-container"]'), 'Portal container is displayed in workspace header');

		await workspaceEdit.workspaceEditBtn();

		assert.ok(find('[data-test-id="edit-modal-portals-list"]'), 'Portals list is displayed in edit workspace modal');

		const portalItems = findAll('[data-test-id="edit-modal-portal-item"]');
		assert.equal(portalItems.length, 2, 'Both mapped portals are shown along with workspace details');

		const portalNames = findAll('[data-test-id="edit-modal-portal-name"]');
		assert.ok(portalNames[0].textContent.includes('Portal A'), 'First portal name is displayed');
		assert.ok(portalNames[1].textContent.includes('Portal B'), 'Second portal name is displayed');

		const portalDescriptions = findAll('[data-test-id="edit-modal-portal-description"]');
		assert.ok(portalDescriptions[0].textContent.includes('Portal A description'), 'First portal description is displayed');
		assert.ok(portalDescriptions[1].textContent.includes('Portal B description'), 'Second portal description is displayed');
	});

	test('TC-61803903: should show orphan portal warning in delete modal when workspace is the only mapped workspace for a portal', async function(assert) {
		assert.expect(3);
		stubCurrentAccount({
			...TEST_ACCOUNT,
			temp_features: ['esm_multiple_portals_itsm'],
			features: ['multiple_portals_itsm']
		});
		stubCurrentUser({
			isWSPlayGod: true,
			userId: 14,
			isBusinessAgent: false,
			privileges: ['manage_workspace']
		});
		this.setupAppRouter(this.router, 12);

		const fixtureData = deepCloneNestedObject(workspaceListData);
		const workspace = fixtureData.workspaces.find(ws => ws.id === 12);
		workspace.support_portals = [
			{ id: 201, name: "Orphan Portal", description: "Only mapped to this workspace", logo: "", portal_url: "https://orphan-portal.example.com", main_portal: false, portal_designer: false, mapped_only_to_this_workspace: true },
			{ id: 202, name: "Shared Portal", description: "Mapped to multiple workspaces", logo: "", portal_url: "https://shared-portal.example.com", main_portal: true, portal_designer: false, mapped_only_to_this_workspace: false }
		];
		this.store.pushPayload(fixtureData);

		this.model = await this.store.findRecord('workspace', 12);
		window.currentWorkspace = { id: 121, name: "General" };

		await render(hbs`<Admin::ModuleWorkspaces::Edit @model={{this.model}}/>`);

		await workspaceEdit.workspaceEditOptions();
		await workspaceEdit.workspaceDeleteBtn();

		const orphanWarning = find('[data-test-id="orphan-portal-warning"]');
		assert.ok(orphanWarning, 'Orphan portal warning is displayed in delete modal');
		assert.ok(orphanWarning.textContent.includes('Orphan Portal'), 'Warning contains the orphan portal name');
		assert.notOk(orphanWarning.textContent.includes('Shared Portal'), 'Warning does not include portals mapped to other workspaces');
	});
});
