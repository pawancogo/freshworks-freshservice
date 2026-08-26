import { module, test, skip } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { hbs } from 'ember-cli-htmlbars';
import { render, getContext, settled, waitFor, findAll } from '@ember/test-helpers';
import { clickTrigger } from 'ember-power-select/test-support/helpers';
import { A } from '@ember/array';
import { set } from '@ember/object';

import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupFroalaEditor } from 'freshservice/tests/lib/test-helpers/setup-froala-editor'
import { decodeJWT }  from 'freshservice/tests/helpers/decode-jwt';
import { getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';

import { pad } from 'freshservice/utils/common';

import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import NewChange from 'freshservice/tests/pages/components/module-changes/new-change';
import AssociateAsset from 'freshservice/tests/pages/components/app-components/associate-assets-modal/associate-asset';
import EntityTemplates from 'freshservice/tests/pages/components/ui-components/common-module/entity-templates';

// fixtures
import matchingWindows from 'freshservice/mirage/fixtures/matching-windows';

import { NEW_CHANGE_FIELD_CONFIG } from 'freshservice/constants/common/form-field-configs/new-entity/change';

const hasAllTypesOfFields = (assert) => {
	let assertions = [
		...NewChange.allTypesOfFields.default,
		...NewChange.allTypesOfFields.custom,
		...NewChange.allTypesOfFields.additional,
	];
	assertions.forEach((assertion) => assert.ok(assertion));
};

const MOCK_DATA = {
	newChange: {
		requesterId: 'support@freshservice.com',
		searchReqText: 'support',
		subject: 'Test Subject',
		description: 'Test Description',
		customText: 'Custom text',
		customPara: 'Custom para',
		planningField: 'Test data for planning field'
	}
};

const MOCK_ERRORS = {
	SERVER_ERROR: { status: '500' }
};

const ESM_TEST_ACCOUNT = {
	features: ['itil_modules', 'business_rules', 'form_templates', 'cmdb'],
	temp_features: [],
	isSingleWsMode: false,
	isMultiWorkspaceMode: true
};

const ESM_TEST_USER = {
	isAdmin: true,
	privileges: ['manage_changes', 'view_changes', 'view_ci', 'edit_changes'],
	preferences: { shortcuts_enabled: true },
	userData: {
		privileged_workspaces: { create_changes: [2, 3] }
	}
};

const MATCHING_WINDOW_RESPONSE_DATA_WITH_BW = {
	blackout_found: true,
	blackout_window: {
		name: "blackoutwindow",
		id: 1
	},
	maintenance_found: false
};

const MATCHING_WINDOW_RESPONSE_DATA_WITH_MW = {
	blackout_found: false,
	maintenance_found: true
};

const MATCHING_WINDOW_RESPONSE_DATA_WITHOUT_MW_BW = {
	blackout_found: false,
	maintenance_found: false
};

const MOCK_STATE_LIST = [
	{id:1, value:'Open'},
	{id:2, value:'Planning'},
	{id:3, value:'Awaiting Approval'},
	{id:4, value:'Pending Release1'},
	{id:5, value:'Pending Review'},
	{id:6, value:'Closed'}
];

const CHANGE_TYPE_CHOICES = [
	{ id: 1, value: 'Minor', visible: true },
	{ id: 2, value: 'Standard', visible: true },
	{ id: 3, value: 'Major', visible: true },
	{ id: 4, value: 'Emergency', visible: true },
	{ id: 5, value: 'Retrospective', visible: false },
	{ id: 6, value: 'Significant', visible: false },
	{ id: 7, value: 'Pre-approved', visible: false },
	{ id: 8, value: 'Normal', visible: false }
];

const ATTACHMENT = {
	attachment_url: '',
	canonical_url: '',
	content_type: 'image/png',
	created_at: '2023-10-04T09:24:17-04:00',
	id: 2,
	name: 'Image.png',
	size: 56034,
	updated_at: '2023-10-04T09:24:28-04:00'
}

module('Integration | Component | module-changes/new', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupFroalaEditor(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function () {
		const workspaces = this.server.createList('workspace', 3);
		stubCurrentAccount({...ESM_TEST_ACCOUNT, workspaces: workspaces });
		stubCurrentUser(ESM_TEST_USER);

		this.sinon = getSinonContext();

		this.server.loadFixtures('agents');

		this.store = this.owner.lookup('service:store');
		this.router = this.owner.lookup('service:router');
		this.moment = this.owner.lookup('service:moment');
		this.marketplaceAdapter = this.owner.lookup('service:marketplaceAdapter');

		window.CONNECTOR_APPS_IDS = [448911];

		this.moment.setLocale('en');

		this.sinon.stub(this.marketplaceAdapter, 'initializeMarketplaceManager');
		this.sinon.stub(this.router, 'transitionTo');

		await this.store.pushPayload({ workspaces: workspaces });

		this.server.get('/api/_/change-templates/:id', (schema, request) => {
			return { change_template: schema.db.changeTemplates.find(request.params.id) };
		});

		this.server.get('/api/_/change-templates', () => {
			return {
				change_templates: [{ id: 1, name: "Template", type: "shared", workspace_id: 2 }],
				meta: { max_template_count: 1 }
			}
		});

		this.server.get('/api/_/ws/:workspace_id/change-management/matching-lifecycle-info', (schema, request) => {
			let changeType = request.queryParams.change_type;
			let lifecycles = schema.db.changeLifecycles;

			if (changeType === 4 || !lifecycles.length) {
				return { state_flow: {} }
			}

			const lifecycle = lifecycles.filter(x => {
				if(x.condition_data.value == changeType) return x;
			})[0];

			return { state_flow: lifecycle || {} };
		});
	});

	hooks.afterEach(function () {
		this.store.unloadAll('agent');
		this.store.unloadAll('change');
		this.store.unloadAll('change-form-field');

		this.owner.destroy('service:marketplaceAdapter');
		this.owner.destroy('service:moment');
		this.owner.destroy('service:store');
	});

	this.renderComponent = async (apps = []) => {
		const context = getContext();
		context.sinon.stub(context.marketplaceAdapter, 'getApps').returns(Promise.resolve(apps));
		await render(hbs`
			{{!-- template-lint-disable block-indentation --}}
			<ModuleChanges::New />
		`);
	};

	async function serverConfig(overrideOptions = {}) {
		this.server.fieldsConfig = {
			renderCustomFields: true,
			...overrideOptions
		};
	}

	async function fillMandatoryFieldValues(params = {}) {
		if (!params.excludeChangeType) {
			await FormFields.selectSingle('changeType', '1');
		}
		await FormFields.autocompleteSelectMultiple('requesterId', MOCK_DATA.newChange.requesterId, '0');
		await NewChange.fillSubject(MOCK_DATA.newChange.subject);
		await NewChange.fillDescription(MOCK_DATA.newChange.description);
		await FormFields.selectSingle('priority', '1'); // Low

		let plannedStartDate = this.moment.moment(new Date()).format("YYYY-MM-DD");
		const [startYear, startMonth] = plannedStartDate.split('-');
		const updatedStartMonthVal = pad(`${startMonth - 1}`, 2);
		await FormFields.calendarSelectAnySingleDate("plannedStartDate", updatedStartMonthVal, startYear, plannedStartDate);

		let plannedEndDate = this.moment.moment(new Date()).add(1, "days").format("YYYY-MM-DD");
		const [endYear, endMonth] = plannedStartDate.split('-');
		const updatedEndMonthVal = pad(`${endMonth - 1}`, 2);
		await FormFields.calendarSelectAnySingleDate("plannedEndDate", updatedEndMonthVal, endYear, plannedEndDate);

		await NewChange.fillCustomTextField(MOCK_DATA.newChange.customText);
		await NewChange.fillCustomParaField(MOCK_DATA.newChange.customPara);
		await NewChange.toggleCustomCheckboxField();
	}

	function successfulTransition(assert, successFlashSpy) {
		assert.ok(successFlashSpy.calledOnce, 'Change is created');
		assert.ok(this.router.transitionTo.calledOnce);
		assert.ok(
			this.router.transitionTo.calledWithMatch('changes.show.index',),
			"Redirected to the ember change details page"
		);
	}

	function triggerMatchingWindowAPI(responseData) {
		this.server.post('/api/_/change_windows/matching_windows', (schema, request) => {
			if (request.requestBody && JSON.parse(request.requestBody).type === 'blackout_events') {
				return responseData;
			} else {
				return { change_windows: matchingWindows[23] };
			}
		});
	}

	function createChangeTemplate(params) {
		this.server.create('change-template', {
			workspace_id: params.workspace_id,
			template_data: params.template_data
		});
	}

	function createChangeLifecycle(params) {
		this.server.create('change-lifecycle', 'withCustomConditionData', {
			name: params.name,
			status: 3,
			workspace_id: params.workspace_id,
			transitions: {},
			state_list: params.state_list,
			change_type: params.change_type
		});
	}

	async function pageLoadAssertsForTemplateCases(assert) {
		//  Page load
		let workspaceField = await FormFields.getDataForField('workspaceId', true);
		assert.equal(workspaceField.selected, null, 'Selected workspace is empty on page load');

		let changeTypeField = await FormFields.getDataForField('changeType', true);
		assert.equal(changeTypeField.selected, 'Minor', 'Selected change type is Minor on page load');

		let statusField = await FormFields.getDataForField('status', true);
		assert.equal(statusField.selected, 'Open', 'Selected status is open - first status option');
		assert.true(statusField.properties.editable, 'Status field is not disabled as CLC is not applied since workspace is empty');
	}

	async function associateAssetToChange() {
		this.server.createList('asset-type', 30);
		this.server.createList('asset', 40);
		this.server.loadFixtures('associated_assets');

		await NewChange.associateAssetBtn();
		await waitFor(AssociateAsset.assetTable);
		await AssociateAsset.selectAllAssetList();
		await AssociateAsset.clickAssociateAssetBtn();
	}

	// 1.
	test('Should render new change page elements ', async function (assert) {
		await this.renderComponent();

		assert.ok(NewChange.hasBreadCrumbs, 'Breadcrumbs is visible');
		assert.ok(NewChange.hasNewChangeForm, 'New Change form is visible');
	});

	// 2.
	test('Should render change new form', async function(assert) {
		serverConfig.bind(this)();
		await this.renderComponent();

		assert.expect(21);
		//Check all fields are rendered (Both default & custom fields)
		hasAllTypesOfFields(assert);
	});

	test('Verify default values pre filled in the change form', async function (assert) {
		serverConfig.bind(this)({
			renderCustomFields: false,
			overrideFieldConfig: {
				change_type: { placeholder: 'Minor' },
				priority: { placeholder: 'Low' }
			}
		});
		await this.renderComponent();

		let changeTypeField = await FormFields.getDataForField('changeType', true);
		assert.equal(changeTypeField.selected, null, '[Change Type] field is not selected with default value - Minor as it has placeholder configured');

		let statusField = await FormFields.getDataForField('status', true);
		assert.equal(statusField.selected, 'Open', '[Status] field is selected with default value - Open');

		let priorityField = await FormFields.getDataForField('priority', true);
		assert.equal(priorityField.selected, null, '[Priority] field has placeholder configured, default value will be - null');

		let impactField = await FormFields.getDataForField('impact', true);
		assert.equal(impactField.selected, 'Low', '[Impact] field is selected with default value - Low');

		let riskField = await FormFields.getDataForField('risk', true);
		assert.equal(riskField.selected, 'Low', '[Risk] field is selected with default value - Low');
	});

	// 3.
	test('Should not show apps pane when there are no marketplace apps installed', async function (assert) {
		await this.renderComponent();

		assert.notOk(NewChange.hasAppsIconPane, 'Apps pane is not visible');
	});

	// 4.
	test('Should show apps pane when there are marketplace apps installed', async function (assert) {
		let apps = [{
			id: 1,
			displayName: 'dummy',
			location: 'new_change_sidebar'
		}];

		await this.renderComponent(apps);

		assert.ok(NewChange.hasAppsIconPane, 'Apps pane is visible');
	});

	// 5.
	test('Should be able to save the new form when all the required fields are filled', async function (assert) {
		const successFlashSpy = spyFlashMessage('success');

		serverConfig.bind(this)();
		await this.renderComponent();

		await fillMandatoryFieldValues.bind(this)();

		await NewChange.saveBtn();

		assert.expect(3);
		successfulTransition.bind(this)(assert, successFlashSpy);
	});

	// 6.
	test('All the required fields must be filled before form submit else it throws error', async function (assert) {
		await this.renderComponent();

		await FormFields.autocompleteSelectMultiple('requesterId', MOCK_DATA.newChange.requesterId, '0');
		await NewChange.fillDescription(MOCK_DATA.newChange.description);
		await NewChange.saveBtn();

		assert.ok(NewChange.hasSubjectFieldError, 'Required field error is visible');
	});

	// 7.
	test('Verify new change form submit failure case - (Server Error)', async function (assert) {
		const dangerFlashSpy = spyFlashMessage('danger');

		// Mocking the api to throw error
		this.server.post('/api/_/changes', { errors: [MOCK_ERRORS.SERVER_ERROR] }, 500);

		serverConfig.bind(this)();
		await this.renderComponent();

		await fillMandatoryFieldValues.bind(this)();

		await NewChange.saveBtn();

		assert.ok(dangerFlashSpy.calledOnce, 'Change creation failed with server error, as expected, with 500');
	});

	// 8.
	test('Planned date update hint text should be visible in matching window field on selecting value for maintenance window', async function (assert) {
		await this.renderComponent();

		await FormFields.selectSingle('changeWindowId', '1');
		assert.ok(NewChange.hasMaintenanceWindowPlannedDateUpdateHint, 'Maintenance window planned date update hint is visible')
	});

	// 9.
	test('Planned date update hint text should not be visible in matching window field on clearing value for maintenance window', async function (assert) {
		await this.renderComponent();

		await FormFields.selectSingle('changeWindowId', '1');
		assert.ok(NewChange.hasMaintenanceWindowPlannedDateUpdateHint, 'Maintenance window planned date update hint is visible');
		await FormFields.selectSingle('changeWindowId', '0');
		assert.notOk(NewChange.hasMaintenanceWindowPlannedDateUpdateHint, 'Maintenance window planned date update hint is not visible')
	});

	// 10.
	test('Show blackout window warning popup on change form submit if blackout window is available in the change planned start and end date range', async function(assert) {
		triggerMatchingWindowAPI.bind(this)(MATCHING_WINDOW_RESPONSE_DATA_WITH_BW);

		serverConfig.bind(this)();
		await this.renderComponent();

		// fill mandatory fields
		await fillMandatoryFieldValues.bind(this)();

		// submit change form
		await NewChange.saveBtn();

		// if blackout window is present, show warning popup
		assert.ok(NewChange.isBlackoutWindowWarningVisible, 'Blackout window warning popup is visible');
	});

	// 11.
	test('Clicking on Submit in blackout window warning popup should submit change form', async function(assert) {
		const successFlashSpy = spyFlashMessage('success');

		triggerMatchingWindowAPI.bind(this)(MATCHING_WINDOW_RESPONSE_DATA_WITH_BW);

		serverConfig.bind(this)();
		await this.renderComponent();

		// fill mandatory fields
		await fillMandatoryFieldValues.bind(this)();

		// submit change form
		await NewChange.saveBtn();

		assert.ok(NewChange.isBlackoutWindowWarningVisible, 'Blackout window warning popup is visible');
		await NewChange.blackoutWindowSubmitBtn();

		assert.expect(4);
		successfulTransition.bind(this)(assert, successFlashSpy);
	});

	// 12.
	test('Show maintenance window confirmation popup on change form submit if maintenance window is available in the future date of change planned start date and maintenance window field doesnt have value', async function(assert) {
		triggerMatchingWindowAPI.bind(this)(MATCHING_WINDOW_RESPONSE_DATA_WITH_MW);

		let overrideFieldConfig = {
			additionalCustomFields : [
				{ name: 'msf_custom_multiselect_ws1',
					label: 'Custom Multiselect - WS1',
					field_type: 'custom_multi_select_dropdown',
					required: false, required_for_closure: false,
					workspace_id: 1,
					choices: [{"id": 1, "value": "First choice"}, {"id": 2, "value": "Second choice"}]
				},
			]
		}

		serverConfig.bind(this)(overrideFieldConfig);
		await this.renderComponent();

		// fill mandatory fields
		await fillMandatoryFieldValues.bind(this)();
		await FormFields.autocompleteSelectMultipleWithoutSearch('customFields.msf_custom_multiselect_ws1', 0);

		// submit change form
		await NewChange.saveBtn();

		// if blackout window is present, show warning popup
		assert.ok(NewChange.isMaintenanceWindowConfirmationVisible, 'Maintenance window confirmation popup is visible');
	});

	// 13.
	test('Clicking on Skip in maintenance window confirmation popup should submit change form', async function(assert) {
		const successFlashSpy = spyFlashMessage('success');

		triggerMatchingWindowAPI.bind(this)(MATCHING_WINDOW_RESPONSE_DATA_WITH_MW);

		serverConfig.bind(this)();
		await this.renderComponent();

		// fill mandatory fields
		await fillMandatoryFieldValues.bind(this)();

		// submit change form
		await NewChange.saveBtn();

		assert.ok(NewChange.isMaintenanceWindowConfirmationVisible, 'Maintenance window warning popup is visible');
		await NewChange.maintenanceWindowSkipBtn();

		assert.expect(4);
		successfulTransition.bind(this)(assert, successFlashSpy);
	});

	// 14.
	test('Clicking on Associate in maintenance window confirmation popup should scroll to maintenance window field', async function(assert) {
		triggerMatchingWindowAPI.bind(this)(MATCHING_WINDOW_RESPONSE_DATA_WITH_MW);

		serverConfig.bind(this)();
		await this.renderComponent();

		// fill mandatory fields
		await fillMandatoryFieldValues.bind(this)();

		// submit change form
		await NewChange.saveBtn();

		assert.ok(NewChange.isMaintenanceWindowConfirmationVisible, 'Maintenance window warning popup is visible');
		await NewChange.maintenanceWindowAssociateBtn();

		assert.notOk(NewChange.isMaintenanceWindowConfirmationVisible, 'Maintenance window warning popup is closed')
	});

	// 15.
	test('Dont show maintenance window confirm popup on submit and save change if maintenance window field is disabled or hidden', async function(assert) {
		const successFlashSpy = spyFlashMessage('success');

		triggerMatchingWindowAPI.bind(this)(MATCHING_WINDOW_RESPONSE_DATA_WITH_MW);

		NEW_CHANGE_FIELD_CONFIG['default_change_window']['hasEditPermission'] = false;

		serverConfig.bind(this)();
		await this.renderComponent();

		// fill mandatory fields
		await fillMandatoryFieldValues.bind(this)();

		// submit change form
		await NewChange.saveBtn();

		assert.notOk(NewChange.isMaintenanceWindowConfirmationVisible, 'Maintenance window warning popup should not be visible');

		assert.expect(4);
		successfulTransition.bind(this)(assert, successFlashSpy);

		// resetting fieldConfig as updated config should be reverted for other cases to pass
		NEW_CHANGE_FIELD_CONFIG['default_change_window']['hasEditPermission'] = true;
	});

	// 16.
	test('Dont show maintenance window confirm popup on submit and save change if maintenance window field already has value', async function(assert) {
		const successFlashSpy = spyFlashMessage('success');

		triggerMatchingWindowAPI.bind(this)(MATCHING_WINDOW_RESPONSE_DATA_WITH_MW);

		serverConfig.bind(this)();
		await this.renderComponent();

		// fill mandatory fields
		await fillMandatoryFieldValues.bind(this)();

		// Fill value for maintenance window
		await FormFields.selectSingle('changeWindowId', '1');

		// submit change form
		await NewChange.saveBtn();

		assert.notOk(NewChange.isMaintenanceWindowConfirmationVisible, 'Maintenance window warning popup should not be visible');

		assert.expect(4);
		successfulTransition.bind(this)(assert, successFlashSpy);
	});

	// 17.
	test('If new change has asset associated and asset collision is detected, show asset collision warning popup - maintenance window confirmation popup scenario should fail for asset collision detection has to happen', async function(assert) {
		serverConfig.bind(this)();
		await this.renderComponent();

		// fill mandatory fields
		await fillMandatoryFieldValues.bind(this)();

		// Fill value for maintenance window
		await FormFields.selectSingle('changeWindowId', '1');

		await associateAssetToChange.bind(this)();
		// chk whether asset is associated
		assert.ok(NewChange.assetCard.length > 0, "Asset is associated");

		triggerMatchingWindowAPI.bind(this)(MATCHING_WINDOW_RESPONSE_DATA_WITH_MW);

		// submit change form
		await NewChange.saveBtn();

		assert.ok(NewChange.isAssetCollisionWarningVisible, "Asset collision warning popup is visible")
	});

	// 18.
	test('If asset collision is not detected, submit change form', async function(assert) {
		const successFlashSpy = spyFlashMessage('success');

		serverConfig.bind(this)();
		await this.renderComponent();

		// fill mandatory fields
		await fillMandatoryFieldValues.bind(this)();

		this.server.get('/api/_/changes/detect-collision', {
			"collision": false,
			"result": {}
		});

		// Fill value for maintenance window
		await FormFields.selectSingle('changeWindowId', '1');

		await associateAssetToChange.bind(this)();

		// chk whether asset is associated
		assert.ok(NewChange.assetCard.length > 0, "Asset is associated");

		triggerMatchingWindowAPI.bind(this)(MATCHING_WINDOW_RESPONSE_DATA_WITH_MW);

		// submit change form
		await NewChange.saveBtn();

		assert.notOk(NewChange.isAssetCollisionWarningVisible, "Asset collision warning popup is not visible")

		assert.expect(5);
		successfulTransition.bind(this)(assert, successFlashSpy);
	});

	// 19.
	test('Should apply template with planning fields & able to delete attachment attached via template', async function(assert) {
		const PLANNING_FIELDS = {
		  change_reason: { description_text: 'a', description: '<p>a</p>\n', attachments: [] },
		  change_impact: { description_text: 'a', description: '<p>a</p>\n', attachments: [] },
		  change_plan: { description_text: 'a', description: '<p>a</p>\n', attachments: [ATTACHMENT] },
		  backout_plan: { description_text: 'a', description: '<p>a</p>\n', attachments: [] },
		  custom_fields: {
		    cfp_custom_planning_field_1: { description_text: 'a', description: '<p>a</p>\n', attachments: [ATTACHMENT] },
		    cfp_custom_planning_field_2: { description_text: 'a', description: '<p>a</p>\n', attachments: [] }
		  }
		}

		createChangeTemplate.bind(this)({
			template_data: {
				subject: 'Template with planning fields',
				change_type: 1,
				workspace_id: 2,
        planning_fields: PLANNING_FIELDS,
			},
			workspace_id: 2
		});

		await this.renderComponent();

		serverConfig.bind(this)();
		await FormFields.selectSingle('template', '0');
		await settled();

		const assertPlanningFields = (planningFieldsData, prefix = '') => {
			let fieldName, planningFieldHash;
			for ([fieldName, planningFieldHash] of Object.entries(planningFieldsData)) {
				if (fieldName === 'custom_fields') {
					assertPlanningFields(planningFieldHash, 'cf_');
				} else {
					let selector = `[data-test-id=${prefix}${fieldName}]`;
					assert.dom(`${selector} .froala-editor-container .fr-element`).hasText(planningFieldHash.description_text, `${fieldName} planning field has value set`);

					const attachmentsCount = planningFieldHash.attachments.length;
					assert.dom(`${selector} .attachment-list .list-file-item`).exists({ count: attachmentsCount }, `${fieldName} planning field has ${attachmentsCount} Attachments`);
				}
			}
		};

		assertPlanningFields(PLANNING_FIELDS);

		await NewChange.removeChangePlanAttachment.objectAt(0).deleteFile();
		assert.dom('[data-test-id="change_plan"] .attachment-list .list-file-item').exists({ count: 0 }, 'change_plan planning field Attachment is deleted successfully');

		let changePlanPlanningFieldModel = this.store.peekAll('change').firstObject.planningFields.change_plan;
		assert.equal((changePlanPlanningFieldModel.sharedAttachmentIds || []).length, 0, 'Attachment is deleted from Change Plan Planning Field Model shared attachments as well successfully');
	});

	// 20.
	test('Market place apps should rerender on template apply', async function(assert) {
		createChangeTemplate.bind(this)({
			template_data: {
				subject: 'Apply template',
				priority: 1,
				workspace_id: 2,
			},
			workspace_id: 2
		});

		await this.renderComponent();

		this.marketplaceAdapter.initializeMarketplaceManager.reset();

		await FormFields.selectSingle('template', '0');

		assert.equal(this.marketplaceAdapter.initializeMarketplaceManager.callCount, 1, 'Market place apps got reinitialized');
	});

	// 22.
	test('Should test for privileged workspace list in workspace field', async function (assert) {
		await this.renderComponent();

		await clickTrigger(NewChange.workspaceFieldSelector);
		let privilegedWorkspaces = ESM_TEST_USER.userData.privileged_workspaces.create_changes;
		let wsChoicesInDd = findAll('[data-test-field-name="workspaceId"] .ember-power-select-options > li');
		assert.equal(privilegedWorkspaces.length, wsChoicesInDd.length, 'Only filtered Workspaces are listed in workspace choices');
	});

	/*  --- New change page BR specific cases --- */

	// 23.BR executes on page load itself, as the condition matches default state & applies action on planning fields
	/**
	 * BR :
	 * 	- Condition : Priority = [Low]
	 *  - Action: Mandate = [ReasonForChange], Hide = [Impact], Disable = [GlobalPF1]
	 *  - is_reversible : true
	 *  - is_validation : false
	 *  - form_type : 'new_form'
	 */
	test('BR on Planning Fields : Should manipulate fields state', async function (assert) {
		assert.expect(9);

		this.server.create('business-rule', 'forChangeModule', 'asReversible', {
			workspace_id: 1, // Global workspace
			condition_data: {
				all: [{ name: 'risk', value: '1', operator: 'is', evaluate_on: 'change' }]
			},
			action_data: {
				action: [
					{ name: ['change_reason'], property: 'mandate' },
					{ name: ['change_impact'], property: 'hide' },
					{ name: ['customFields.cfp_custom_planning_field_1'], property: 'disable' }
				]
			}
		});

		// 1. BR gets auto-triggered during render, due to the default condition Risk = Low(1) matching on page load
		serverConfig.bind(this)();
		await this.renderComponent();

		// 2. Assert BR field states
		assert.ok(NewChange.reasonForChange_isRequired, '[BR] ReasonForChange = required');
		assert.notOk(NewChange.changeImpact_isVisible, '[BR] Impact = hidden');
		assert.ok(NewChange.globalCustomPlanningField1_isDisabled, '[BR] Global PF1 = disabled');

		// 3. Try submit, without filling mandatory planning field
		await NewChange.saveBtn();
		assert.ok(NewChange.reasonForChange_hasError, '[FormSubmit] ReasonForChange = in error state, as expected');

		// 4. Change the trigger, to check BR auto-reversal of the above states
		await FormFields.selectSingle('risk', '2'); // Change Risk = Low --> Medium

		// 5. Assert field state reversals
		assert.notOk(NewChange.reasonForChange_isRequired, '[BR Auto reversal] ReasonForChange = not required');
		assert.ok(NewChange.changeImpact_isVisible, '[BR Auto reversal] Impact = not hidden');
		assert.notOk(NewChange.globalCustomPlanningField1_isDisabled, '[BR Auto reversal] Global PF1 = not disabled');
		assert.ok(NewChange.reasonForChange_hasError, 'ReasonForChange = remains in error state (until submit again, just like other regular fields), as expected');

		await NewChange.saveBtn();
		assert.notOk(NewChange.reasonForChange_hasError, 'ReasonForChange = not in error state on submit click, as expected');
	});

	// 24. BR during Apply template
	// NOTE: Simulates legacy support L2 issue state --> https://freshworks.freshrelease.com/ws/FS/tasks/FS-147947
	/**
	 * BR on apply template :
	 * 	- Condition : Priority = [Low]
	 *  - Action: Mandate = [ReasonForChange, MaintenanceWindow],
	 * 						Hide = [Impact, Attachments],
	 * 						Disable = [GlobalPF1]
	 *  - is_reversible : true
	 *  - is_validation : false
	 *  - form_type : 'new_form'
	 */
	test('BR on Planning Fields : Should re-run on template apply', async function (assert) {
		assert.expect(9);

		// 1. Prep
		const changesService = this.owner.lookup('service:changes');

		createChangeTemplate.bind(this)({
			template_data: {
				subject: 'Apply template',
				priority: 1,
				workspace_id: 2,
			},
			workspace_id: 2
		});

		this.server.create('business-rule', 'forChangeModule', 'asReversible', {
			workspace_id: 2, // 'Test workspace'
			condition_data: {
				all: [{ name: 'priority', value: '1', operator: 'is', evaluate_on: 'change' }]
			},
			action_data: {
				action: [
					{ name: ['change_reason', 'change_window_id'], property: 'mandate' },
					{ name: ['change_impact', 'attachment_ids'], property: 'hide' },
					{ name: ['customFields.cfp_custom_planning_field_1'], property: 'disable' }
				]
			}
		});

		await this.renderComponent();

		// 1. Apply workspace
		serverConfig.bind(this)();
		await FormFields.selectSingle('workspaceId', '0');

		// 2. Attach spy to inspect BR retrigger
		this.sinon.spy(changesService.dynamicNFSFields, 'updateDynamicNFSFieldState');

		// 3. Apply template with Change fields & planning fields
		serverConfig.bind(this)();
		await FormFields.selectSingle('template', '0');
		await settled();

		// 4. NOTE: Applying template triggers BR on planning fields (as default state priority=low matches condition)

		// 5. Assert planning fields specific BR event was getting triggered to ensure BR flow ran
		assert.ok(changesService.dynamicNFSFields.updateDynamicNFSFieldState.callCount > 0, 'BR retrigger happened on apply-template');

		// 6. Assert BR field states after apply template
		assert.ok(NewChange.reasonForChange_isRequired, '[BR] ReasonForChange = required');
		assert.ok(NewChange.isMaintenanceWindowRequired, '[BR] Maintenance window = required');
		assert.notOk(NewChange.changeImpact_isVisible, '[BR] Impact = hidden');
		assert.notOk(NewChange.hasAttachFiles, '[BR] Attachments = hidden')
		assert.ok(NewChange.globalCustomPlanningField1_isDisabled, '[BR] Global PF1 disabled');

		// 7. Fill mandatory fields to submit the form
		await fillMandatoryFieldValues.bind(this)(); // Form fields
		await NewChange.click_reasonForChange();
		await waitFor('[data-test-id="change_reason"] .froala-editor-container', { timeout: 500 });
		await NewChange.fill_reasonForChange(MOCK_DATA.newChange.planningField);// Planning fields - reasonForChange due to BR
		await FormFields.selectSingleByText('changeWindowId', 'Change window 12');

		// 8. Intercept save call to get br jwt token
		let BRExcludesToken = '';
		this.server.post('/api/_/changes', (_schema, request) => {
			BRExcludesToken = JSON.parse(request.requestBody).br_validation_excludes;
			return { change: {} };
		});

		// 9. Form save
		await NewChange.saveBtn();

		// 10. Inspect Br-excludes request param
		let BRExcludesObjDecoded = await decodeJWT(BRExcludesToken);
		let BRExcludesExpected = {
			hidden: [],
			disabled: [],
			optional: ['change_reason', 'change_impact', 'attachment_ids', 'cfp_custom_planning_field_1_1']
		};

		// 11. Assert correctness of the decoded jwt token, with the current BR applied
		['optional', 'hidden', 'disabled'].forEach((attr) => {
			assert.deepEqual(BRExcludesObjDecoded[attr], BRExcludesExpected[attr], `[BR JWT] : '${BRExcludesExpected[attr]}' is present as '${attr}', as expected`);
		});
	});

	// 25. Mkp + BR
	// Hide all PF via Mkp and Show/Mandate few via BR, try submit
	/**
	 * Mkp : Hide all planning fields
	 * BR 1 :
	 * 	- Condition : Risk = [VeryHigh]
	 *  - Action: Show = [ReasonForChange, GlobalPF1]
	 *  - is_reversible : false
	 *  - is_validation : false
	 *  - form_type : 'new_form'
	 * BR 2 :
	 * 	- Condition : Impact = [High]
	 *  - Action: Mandate = [RolloutPlan, GlobalPF2]
	 *  - is_reversible : false
	 *  - is_validation : false
	 *  - form_type : 'new_form
	 * BR 3:
	 * 	- Condition :
	 * 	- Action: Non-Mandate: [GlobalPF2]
	 *  - is_reversible : false
	 *  - is_validation : false
	 *  - form_type : 'new_form
	 */
	test('BR on Planning Fields : Hide all via Mkp & Show,Mandate only few via BR & try submit', async function (assert) {
		assert.expect(20);
		const marketplaceAdapter = this.owner.lookup('service:marketplaceAdapter');

		// BR 1 : (auto reversal = false) [NewForm]: [Test workspace] : When Risk={VeryHigh}, Show={ReasonForChange,GlobalPF1}
		this.server.create('business-rule', 'forChangeModule', {
			workspace_id: 2,
			condition_data: { all: [{ name: 'risk', value: '3', operator: 'is', evaluate_on: 'change' }] },
			action_data: {
				action: [{ name: ['change_reason', 'customFields.cfp_custom_planning_field_1'], property: 'show' }]
			},
		});

		// BR 2 : (auto reversal = false) [NewForm]: [Test workspace] : When Impact={High}, Mandate={RolloutPlan,GlobalPF2}
		this.server.create('business-rule', 'forChangeModule', {
			workspace_id: 2,
			condition_data: { all: [{ name: 'impact', value: '3', operator: 'is', evaluate_on: 'change' }] },
			action_data: {
				action: [{ name: ['change_plan', 'customFields.cfp_custom_planning_field_2'], property: 'mandate' }]
			},
		});

		// BR 3 : (auto reversal = false) [NewForm]: [Test workspace] : When CustomNumberField={99}, NonMandate={GlobalPF2}
		this.server.create('business-rule', 'forChangeModule', {
			workspace_id: 2,
			condition_data: {
				all: [{ name: 'customFields.custom_number', value: '99', operator: 'is', evaluate_on: 'change' }]
			},
			action_data: {
				action: [{ name: ['customFields.cfp_custom_planning_field_2'], property: 'unmandate' }]
			},
		});

		// Render component
		await this.renderComponent(); // 1 BR will run since default state priority=low matches its conditions
		serverConfig.bind(this)({
			additionalWorkSpaceFields: [{ name: 'cfp_wf_custom_planning_field_1', field_type: 'planning_field', required: false, required_for_closure: false, workspace_id: 2 }]
		});
		await FormFields.selectSingle('workspaceId', '0'); // WS dropdown selection = 'Test workspace (id=1)'
		await FormFields.selectSingle('priority', '2'); // so reset that BR, & make not BR active

		assert.dom('.planning-fields-container').exists('[Page load]: All the planning fields are visible');
		assert.equal(NewChange.numAllPlanningFields, 4 + 2 + 1, 'Total of 8 fields are visible'); // 4 Default + 3 Global + 1 WS specific

		// ---- Set 1 : -----

		// Hide all planning fields via hide event from mkp
		marketplaceAdapter.triggerAction('newChange', 'hide', { field: 'planningFields' });
		await settled();
		assert.dom('.planning-fields-container').doesNotExist('[SET1][MKP]: All the planning fields are hidden, via mkp hide trigger');
		assert.equal(NewChange.numAllPlanningFields, 0, 'Total of 0 fields are visible now');

		// Trigger BR 1 to show [ReasonForChange, GlobalPF1] PF, when Risk=VeryHigh
		await FormFields.selectSingle('risk', '3');

		// Assert BR 1 actions
		assert.ok(NewChange.reasonForChange_isVisible, '[SET1][BR] Reason-for-change field is now made visible, as expected');
		assert.ok(NewChange.globalCustomPlanningField1_isVisible, '[SET1][BR] GlobalPf1 field is now made visible, as expected');

		// (assert for impact is not added since it gets visible due to auto-reversal for another BR)
		assert.notOk(NewChange.changePlan_isVisible, '[SET1] Rollout plan remains hidden, as expected');
		assert.notOk(NewChange.backoutPlan_isVisible, '[SET1] Backout plan remains hidden, as expected');
		assert.notOk(NewChange.globalCustomPlanningField2_isVisible, '[SET1] GlobalPf2 remains hidden, as expected');

		// ----- Set 2 : -----

		// Hide all via mkp
		marketplaceAdapter.triggerAction('newChange', 'hide', { field: 'planningFields' });
		await settled();

		assert.dom('.planning-fields-container').doesNotExist('[SET2][MKP]: All the planning fields are hidden, via mkp hide trigger');

		// Trigger BR 2 to mandate [RolloutPlan, GlobalPF2] PF, when Impact=High
		await FormFields.selectSingle('impact', '2');

		// Assert BR 2 actions
		assert.ok(NewChange.changePlan_isRequired, '[SET2][BR] Rollout-plan field is now made visible & mandated, as expected');
		assert.ok(NewChange.globalCustomPlanningField2_isRequired, '[SET2][BR] GlobalPf2 field is now made visible & mandated, as expected');

		// (assert for impact, reason-for-change, globalPf1 is not added since it gets visible due to auto-reversal for another BR)
		assert.notOk(NewChange.backoutPlan_isVisible, '[SET2] Backout plan remains hidden, as expected');

		await fillMandatoryFieldValues.bind(this)(); // (Form fields)

		let scrollIntoViewSpy = this.sinon.spy();
		Element.prototype.scrollIntoView = scrollIntoViewSpy;

		// Form save
		await NewChange.saveBtn();

		// Since all other fields except planning fields are filled, current focus has be to on the first required planning field in the form
		const autoScrolledElement = scrollIntoViewSpy.thisValues[0]?.getAttribute('data-test-id');
		assert.equal(autoScrolledElement, 'change_plan', '[FormSubmitPreReq] Rollout plan is auto-scrolled as its erroneous');

		const currentFocussedField = document.activeElement.parentElement?.parentElement?.getAttribute('data-test-id');
		assert.equal(currentFocussedField, 'change_plan', '[FormSubmitPreReq] Rollout plan is auto-focussed as its erroneous');

		// Expect errors on above required Pfs
		assert.ok(NewChange.changePlan_hasError, '[FormSubmitPreReq] Rollout-plan field is marked error due to blank, as expected');
		assert.ok(NewChange.globalCustomPlanningField2_hasError, '[FormSubmitPreReq] GlobalPf2 field is marked error due to blank, as expected');

		// Fill fields
		await NewChange.click_changePlan();
		await waitFor('[data-test-id="change_plan"] .froala-editor-container', { timeout: 500 });
		await NewChange.fill_changePlan(MOCK_DATA.newChange.planningField);

		// Expect no error states on the Pfs, as editor callback took care of resetting the inValid state
		assert.notOk(NewChange.changePlan_hasError, '[FormSubmitPreReq] Rollout-plan field error state reverted now on key enter');

		// ----- Set 3 : -----

		// BR 3 --> non-mandate GlobalPF2 when custom-number=99
		await NewChange.fillCustomNumberField(99);
		assert.notOk(NewChange.globalCustomPlanningField2_isRequired, '[SET3][BR] GlobalPf2 field is now made optional, as expected');

		// Form save
		await NewChange.saveBtn();

		assert.notOk(NewChange.globalCustomPlanningField2_hasError, '[FormSubmitPreReq] GlobalPf2 field error state got reverted now on key enter');
	});

	// 26. CLC + BR(run on trigger after page load)
	// Have a minor-type CLC active that disables Status field, during render.
	// Then try to enable it / set option via BR after page render  via some trigger and try save
	// NOTE: Simulates legacy support L2 issue state --> https://freshworks.freshrelease.com/ws/FS/tasks/FS-125688
	/**
	 * CLC : Minor type - Start state = Open
	 * BR : (clc conflict)
	 * 	- Condition : Impact = [Medium]
	 *  - Action: Enable = [Status] SetOption=[Pending on Status]
	 *  - is_reversible : false
	 *  - is_validation : false
	 *  - form_type : 'new_form
	 */
	test('Check BR on CLC applied Status field, where BR runs after page render', async function (assert) {
		assert.expect(8);

		createChangeLifecycle.bind(this)({
			name: 'Minor Change',
			change_type: 1,
			workspace_id: 2,
			transitions: {},
			state_list: MOCK_STATE_LIST
		});

		this.server.create('business-rule', 'forChangeModule', {
			workspace_id: 2,
			condition_data: { all: [{ name: 'impact', value: '2', operator: 'is', evaluate_on: 'change' }] },
			action_data: {
				action: [
					{ name: ['change_plan'], property: 'mandate' },
					{ name: ['status'], property: 'enable' },
					{ name: ['status'], property: 'populate', values: [2] } // Removes 'Open' from Status by setting other option
				]
			},
		});

		// Render component
		await this.renderComponent(); // 1 BR will run since default state priority=low matches its conditions

		serverConfig.bind(this)({
			overrideFieldConfig: {
				status: { required_for_closure: true, required: true }
			}
		});

		await FormFields.selectSingle('workspaceId', '0'); // WS dropdown selection = 'Test workspace (id=1)'

		assert.equal(NewChange.isStatusDisabled, 'true', '[CLC]: Status is disabled on page load');
		assert.equal(FormFields.getPSDropdownSelectedTextByName('status'), 'Open', '[CLC]: Status has Open choice as the initial value');

		// Trigger BR !!! to try enable Status & remove Open
		await FormFields.selectSingle('impact', '1');

		// Assert status field disable state and current value
		assert.ok(NewChange.changePlan_isRequired,
			'[BR ran?] Rollout plan is mandated, confirmed BR ran successfully');
		assert.equal(NewChange.isStatusDisabled, 'true',
			'[CLC-vs-BR, CLC wins]: Status remains disabled even after BR trying to enable it');
		assert.equal(FormFields.getPSDropdownSelectedTextByName('status'), 'Open',
			'[CLC-vs-BR, CLC wins]: Status has been re-set with Open choice as the initial value as per CLC, though BR tried to remove it');

		// Intercept save call to get br jwt token
		let BRExcludesToken = '';
		this.server.post('/api/_/changes', (_schema, request) => {
			let { br_validation_excludes } = JSON.parse(request.requestBody);
			BRExcludesToken = br_validation_excludes;
			return { change: {} };
		});

		// Fill mandatory fields to submit form
		await fillMandatoryFieldValues.bind(this)({ excludeChangeType: true }); // (Form fields)
		await NewChange.click_reasonForChange();
		await waitFor('[data-test-id="change_reason"] .froala-editor-container', { timeout: 500 });
		await NewChange.fill_reasonForChange(MOCK_DATA.newChange.planningField);
		await NewChange.click_changePlan();
		await waitFor('[data-test-id="change_plan"] .froala-editor-container', { timeout: 500 });
		await NewChange.fill_changePlan(MOCK_DATA.newChange.planningField);

		// Form save
		await NewChange.saveBtn();

		// Inspect Br-excludes request param
		let BRExcludesObjDecoded = BRExcludesToken ? await decodeJWT(BRExcludesToken) : '';

		assert.deepEqual(BRExcludesObjDecoded?.['optional'], ['status']);
		assert.deepEqual(BRExcludesObjDecoded?.['disabled'], ['status']);
		assert.deepEqual(BRExcludesObjDecoded?.['hidden'], []);
	});

	// 27. CLC + BR(run on page load)
	// Have a minor-type CLC active that disables Status field, during render.
	// Then try to enable it / remove option via BR during render and try save
	/**
	 * CLC : Minor type - Start state = Open
	 * BR : (clc conflict)
	 * 	- Condition : Impact = [Medium]
	 *  - Action: Enable = [Status] RemoveOption=[Open from Status]
	 *  - is_reversible : false
	 *  - is_validation : false
	 *  - form_type : 'new_form
	 */
	test('Check BR on CLC applied Status field, where BR runs during page render', async function (assert) {
		assert.expect(4);

		createChangeLifecycle.bind(this)({
			name: 'Minor Change',
			change_type: 1,
			workspace_id: 2,
			transitions: {},
			state_list: MOCK_STATE_LIST
		});

		this.server.create('business-rule', 'forChangeModule', {
			workspace_id: 2,
			condition_data: { all: null }, // Runs BR on page load directly, not based on any trigger
			action_data: {
				action: [
					{ name: ['change_plan'], property: 'mandate' },
					{ name: ['status'], property: 'enable' },
					{ name: ['status'], property: 'remove', values: [1] } // Removes Open from Status
				]
			},
		});

		// Render component --> BR triggers on page load itself
		await this.renderComponent();

		assert.notOk(NewChange.changePlan_isRequired, '[Initial] Rollout plan is not mandated');

		await FormFields.selectSingle('workspaceId', '0'); // WS dropdown selection = 'Test workspace (id=1)'

		/**
		 * What happens during render ?
		 * 	 - Since the BR is configured to run on page load(without any condition), until the
		 * lifecycle API call returns from network, BR runs successfully & removes 'Open' choice
		 * from the Status dropdown.
		 *   - Later, on receiving of the lifecycle api response, the CLC initial status value ('Open') gets updated
		 * in the Status dropdown (along with choice object creation since its not existent at this point of time)
		 */
		assert.ok(NewChange.changePlan_isRequired,
			'[BR ran?] Rollout plan is mandated, confirmed BR ran successfully');
		assert.equal(NewChange.isStatusDisabled, 'true',
			'[CLC-vs-BR, CLC wins]: Status remains disabled, on page load, even when BR tried to enable it');
		assert.equal(FormFields.getPSDropdownSelectedTextByName('status'), 'Open',
			'[CLC-vs-BR, CLC wins]: Status has been re-set with Open choice as the initial value as per CLC, though BR tried to remove it');
	});

	// 28. BR Set options with invalid choice
	// NOTE: Simulates legacy support L2 issue state --> https://freshworks.freshrelease.com/ws/FS/tasks/FS-149996
	test('BR : Try set-option with invalid choice ids in the BR', async function (assert) {
		assert.expect(6);

		this.server.create('business-rule', 'forChangeModule', 'asReversible', {
			workspace_id: 2, // Test workspace
			condition_data: {
				all: [{ name: 'priority', value: '2', operator: 'is', evaluate_on: 'change' }]
			},
			action_data: {
				action: [
					{ name: ['change_reason'], property: 'mandate' },
					{ name: ['customFields.custom_dropdown'], property: 'populate', values: [999999] } // Non existent choice
				]
			}
		});

		// 1. Set initial state
		await this.renderComponent();

		serverConfig.bind(this)({
			overrideFieldConfig: {
				custom_dropdown: { choices: [{ id: 1, value: 'test', label: 'test', display_id: 1 }] }
			}
		});

		await FormFields.selectSingle('workspaceId', '0'); // WS dropdown selection = 'Test workspace (id=1)'
		// 2. Assert initial state
		assert.notOk(NewChange.reasonForChange_isRequired, '[BeforeBR] Reason for change is not marked as required');
		await FormFields.selectSingle('customFields.custom_dropdown', '1');
		assert.equal(FormFields.getPSDropdownSelectedTextByName('customFields.custom_dropdown'), 'test', '[BeforeBR] Custom DD selected value is choice-2');

		// 3. Trigger BR --> Set non-existent choice
		await FormFields.selectSingle('priority', '1');
		await NewChange.openMaintenanceWindowDropdown(); // Simulate legacy support issue state --> https://freshworks.freshrelease.com/ws/FS/tasks/FS-149996

		// 4. Assert post BR state
		assert.ok(NewChange.reasonForChange_isRequired, '[AfterBR] Reason for change is marked as required via BR');

		await NewChange.openCustomDropdown();
		const doesPrevChoiceExists = await FormFields.checkIfOptionExists('customFields.custom_dropdown', 'test');
		assert.notOk(doesPrevChoiceExists, '[AfterBR] Previous choice is removed from the Custom DD choice list');

		// 5. Reverse BR trigger
		await FormFields.selectSingle('priority', '3');
		await NewChange.openMaintenanceWindowDropdown(); // Simulate legacy support issue state --> https://freshworks.freshrelease.com/ws/FS/tasks/FS-149996

		// 6. Assert post BR reversal states
		assert.notOk(NewChange.reasonForChange_isRequired, '[AfterBrReverse] Reason for change is not marked as required');

		await NewChange.openCustomDropdown();
		const doesPrevChoiceExistsAfterReverse = await FormFields.checkIfOptionExists('customFields.custom_dropdown', 'test');
		assert.ok(doesPrevChoiceExistsAfterReverse, '[AfterBrReverse] Previous choice is added back to the Custom DD choice list');
	});

	// 29. BRs try to SetOptions on ChangeType field based on some other field as trigger
	// NOTE: Simulates legacy support L2 issue state --> https://freshworks.freshrelease.com/ws/FS/tasks/FS-88035
	test('BR tries SetOptions on ChangeType field based on some other field as trigger', async function (assert) {
		assert.expect(1 + 2);

		// BR 1
		this.server.create('business-rule', 'forChangeModule', 'asReversible', {
			workspace_id: 2, // `Test workspace`
			condition_data: { all: [{ name: 'priority', value: '2', operator: 'is', evaluate_on: 'change' }] },
			action_data: { action: [{ name: ['change_type'], property: 'populate', values: [1, 2] }] } // [Minor, Standard]
		});

		// BR 2
		this.server.create('business-rule', 'forChangeModule', 'asReversible', {
			workspace_id: 2, // `Test workspace`
			condition_data: { all: [{ name: 'priority', value: '3', operator: 'is', evaluate_on: 'change' }] },
			action_data: { action: [{ name: ['change_type'], property: 'populate', values: [3, 4] }] } // [Major, Emergency]
		});

		const _assertChangeTypeChoices = async (expected = [], msg = '') => {
			const presenceCheckPromises = [
				!!await FormFields.checkIfOptionExists('changeType', 'Minor'),
				!!await FormFields.checkIfOptionExists('changeType', 'Standard'),
				!!await FormFields.checkIfOptionExists('changeType', 'Major'),
				!!await FormFields.checkIfOptionExists('changeType', 'Emergency')
			];
			const actual = await Promise.all(presenceCheckPromises);
			assert.deepEqual(actual, expected, msg);
		};

		// 1. Set initial state
		await this.renderComponent();

		await _assertChangeTypeChoices([true, true, true, true], '[Before BR] All 4 types [Major, Emergency, Minor, Standard] are present in the ChangeType field');

		await FormFields.selectSingle('workspaceId', '0');

		// 2. Trigger BR 1
		await FormFields.selectSingle('priority', '1');

		// 3. Assert post BR 1 states
		await _assertChangeTypeChoices([true, true, false, false], '[BR1] [Major, Emergency] are hidden in ChangeType field, as expected');

		// 4. Trigger BR 2
		await FormFields.selectSingle('priority', '2');

		// 5. Assert post BR 2 states
		await _assertChangeTypeChoices([false, false, true, true], '[BR2] [Minor, Standard] are hidden in ChangeType field, as expected');

	});

	/**
	 * 30. This is to test a sequential case where the CLC happens first, followed by BR as the trigger matches.
	 * Ref: https://freshworks.freshrelease.com/ws/FS/tasks/FS-173573
	 *
	 * Step 1: `Change_Type` field update to 'Minor' sets the `Status` field to 'Open' automatically and disables it.
	 * Step 2: Since we have a BR whose condition is `Status=[Open]`, now the BR is expected to be executed
	 * 		and results in the final state of Priority field getting disabled.
	 * Step 3: Reversals
	 *
	 * CLC : Minor type - Start Status = Open
	 * BR :
	 *  - Condition : Status = [Open] (== CLC start state !!)
	 *  - Action: Disable = [Priority]
	 *  - is_reversible : false
	 *  - is_validation : false
	 *  - form_type : 'new_form
	 */
	test('CLC + BR : Sequential execution of CLC and BR with BR trigger being CLC first Status choice', async function (assert) {

		createChangeLifecycle.bind(this)({
			name: 'Minor Change',
			change_type: 1,
			workspace_id: 2,
			transitions: {},
			state_list: MOCK_STATE_LIST
		});

		createChangeLifecycle.bind(this)({
			name: 'Standard Change',
			change_type: 2,
			workspace_id: 2,
			transitions: {},
			state_list: [{ id: 2, value: 'Planning' }, { id: 1, value: 'Open' }]
		});

		// BR, to disable priority when status is Open
		this.server.create('business-rule', 'forChangeModule', 'asReversible', {
			workspace_id: 2, // `Test workspace`
			condition_data: { all: [{ name: 'status', value: '1', operator: 'is', evaluate_on: 'change' }] },
			action_data: { action: [{ name: ['priority'], property: 'disable' }] }
		});

		await this.renderComponent();

		serverConfig.bind(this)({
			renderCustomFields: false,
			overrideFieldConfig: {
				change_type: { placeholder: 'Select change type' },
				status: { placeholder: 'Select status' }
			}
		});

		assert.notEqual(NewChange.isStatusDisabled, 'true', '[BeforeCLC] Status is not disabled');
		assert.notEqual(NewChange.isPriorityDisabled, 'true', '[BeforeBR] Priority is not disabled');
		await FormFields.selectSingle('status', '2'); // Status = Planning

		await FormFields.selectSingle('workspaceId', '0'); // WS dropdown selection = 'Test workspace (id=1)'

		// 1. Setting type=minor, auto sets Status to 'Open' via CLC and also disables it,
		// and inturn BR gets triggered as the condition matches and disables Priority
		await FormFields.selectSingle('changeType', '1');
		assert.equal(NewChange.isStatusDisabled, 'true', '[AfterCLC] Status is now disabled for Minor type as expected');
		assert.equal(NewChange.isPriorityDisabled, 'true', '[AfterBRSequential] Priority is now disabled');

		// 2. Reversal: Set type to next CLC, Status field is disabled with Planning status, which enables Priority via BR reversal
		await FormFields.selectSingle('changeType', '2');
		assert.equal(NewChange.isStatusDisabled, 'true', '[AfterCLCReversal] Status remains disabled for Standard type as expected');
		assert.notEqual(NewChange.isPriorityDisabled, 'true', '[BR Reversal] Priority is now enabled, as the Status value is not Open anymore');
	});

	/**
	 * 31. BR cascading execution with Set/Remove options in New Change form
	 * Ref: https://freshworks.freshrelease.com/ws/FS/tasks/FS-174345
	 *
	 * Step 1: CLC that has Open as start state for Minor type
	 * Step 2: BR, to remove option 'Minor'(or the default value) from Change Type when subject contains '[remove minor type]'
	 * Step 3: Assert initial state - Minor type selected, Status = Open, Status disabled
	 * Step 4: Trigger BR to remove Minor option
	 * Step 5: Assert post BR state - Minor type is present, Status = Open, Status is now enabled
	 * Step 6: BR reversal and assertions
	 *
	 * CLC : Minor type - Start Status = Open
	 * BR :
	 *  - Condition : Subject contains '[remove minor type]'
	 *  - Action: RemoveOption 'Minor' from Change Type
	 *  - is_reversible : false
	 *  - is_validation : false
	 *  - form_type : 'new_form
	 */
	test('Test BR cascading execution with Set/Remove options in New Change form', async function (assert) {
		assert.expect(12);

		createChangeLifecycle.bind(this)({
			name: 'Minor Change',
			change_type: 1,
			workspace_id: 2,
			transitions: {},
			state_list: MOCK_STATE_LIST
		});

		// BR, to remove option 'Minor'(or the default value) from Change Type when subject contains '[remove minor type]'
		this.server.create('business-rule', 'forChangeModule', 'asReversible', {
			workspace_id: 2, // `Test workspace`
			condition_data: {
				all: [{ name: 'subject', value: '[remove minor type]', operator: 'contains', evaluate_on: 'change' }]
			},
			action_data: {
				action: [
					{ name: ['change_type'], property: 'remove', values: [1] } // Remove `Minor` from `Change Type`
				]
			},
		});

		await this.renderComponent();

		serverConfig.bind(this)({
			renderCustomFields: false,
			overrideFieldConfig: {
				change_type: { placeholder: 'Select change type' }
			}
		});

		await FormFields.selectSingle('workspaceId', '0'); // WS dropdown selection = 'Test workspace (id=1)'

		const setMinorChangeTypeAndAssertCLCStates = async (tag) => {
			// Change type fixture data has placeholder set, so it will not auto-set to Minor. Set manually to Minor.
			await FormFields.selectSingle('changeType', '1');

			// Assert CLC initial state
			assert.equal(FormFields.getPSDropdownSelectedTextByName('changeType'), 'Minor', `${tag}[CLC] Change Type is Minor (CLC)`);
			assert.equal(FormFields.getPSDropdownSelectedTextByName('status'), 'Open', `${tag}[CLC] Status is Open, auto-selected`);
			assert.equal(NewChange.isStatusDisabled, 'true', `${tag}[CLC] Status is auto-disabled`);
		};

		await setMinorChangeTypeAndAssertCLCStates('[OnLoad]'); // 3 asserts

		// Trigger BR to remove Minor option
		await NewChange.fillSubject('[remove minor type]');

		// Assert post BR state
		// Ref bug fix : https://freshworks.freshrelease.com/ws/FS/tasks/FS-174345
		let isMinorTypeExists = await FormFields.checkIfOptionExists('changeType', 'Minor');
		assert.notOk(isMinorTypeExists, '[BR] Change Type Minor is removed by BR and not present in the dropdown, no active CLC');
		assert.equal(FormFields.getPSDropdownSelectedTextByName('changeType'), undefined, '[BR] No type is selected, as placeholder is present and Minor is removed');
		assert.equal(FormFields.getPSDropdownSelectedTextByName('status'), 'Open', '[BR] Status remains Open');
		assert.notEqual(NewChange.isStatusDisabled, 'true', '[BR] Status is now enabled back, since CLC is not active'); // Bug fix !! Earlier Status remained disabled

		// Reverse BR
		await NewChange.fillSubject('');

		isMinorTypeExists = await FormFields.checkIfOptionExists('changeType', 'Minor');
		assert.ok(isMinorTypeExists, '[AfterBRReversal] Change Type Minor is added back by BR and is present in the dropdown');
		assert.equal(FormFields.getPSDropdownSelectedTextByName('changeType'), undefined, '[AfterBRReversal] No type is selected, as placeholder is present');

		await setMinorChangeTypeAndAssertCLCStates('[AfterBRReversal]'); // 3 asserts
	});


	/**
	 * 32. Test on page load BR case that validates RequiredForClosure case (no CLC)
	 * Ref: https://freshworks.freshrelease.com/ws/FS/tasks/FS-175751
	 *
	 * 1. BR runs on page load, disables custom number field and sets status to Closed
	 * 2. Since status is closed now, fields that are marked as required for closure (cust text, cust num) should be mandated.
	 * 3. But, since BR disabled the field (cust num), it should not be marked as required.
	 * 4. Save the form and check the error state of the fields
	 * 5. Since custom number field is disabled, it should NOT BE in error state
	 * 6. Another field (cust text) that is required for closure, should be IN error state
	 * 7. Check rquired for closure is added for category & department field that is not affected by any BR
	 *
	 * CLC : nil
	 * BR :
	 *  - Condition : nil
	 *  - Action:
	 * 			SetOptions 'Closed' on Status field
	 * 			Disable custom number field
	 *  - is_reversible : false
	 *  - is_validation : false
	 *  - form_type : 'new_form
	 */
	test('Test on page load BR case that validates RequiredForClosure case (no CLC)', async function (assert) {
		const overrideFieldConfig = {
			overrideFieldConfig: {
				custom_text: { required_for_closure: true },
				custom_number: { required_for_closure: true },
				category: { required_for_closure: true },
				department: { required_for_closure: true }
			}
		}

		// BR (no condition), to disable custom number field and setOptions on Status field to contain only Closed choice --> to force trigger reqd for closure flow
		this.server.create('business-rule', 'forChangeModule', 'asReversible', {
			workspace_id: 2, // `Test workspace`
			condition_data: { all: null },
			action_data: {
				action: [
					{ name: ['customFields.custom_number'], property: 'disable' }, // --> Required for closure = true for this field !!
					{ name: ['status'], values: [6], property: 'populate' }
				]
			},
		});

		await this.renderComponent();

		serverConfig.bind(this)(overrideFieldConfig);

		// Render and select workspace to trigger BR (no condition)
		await FormFields.selectSingle('workspaceId', '0');
		// BR should have run now and disabled custom number field and set status to Closed
		assert.equal(FormFields.getPSDropdownSelectedTextByName('status'), 'Closed', '[After BR] Status = Closed, confirming BR ran');

		const reqForClosureField = await FormFields.getDataForField('customFields.custom_number', true, null, true);
		assert.false(reqForClosureField.properties.editable,
			'[After BR] [ReqdForClosureField] custom_number is in disabled state, as per BR');
		assert.false(reqForClosureField.properties.required,
			'[After BR] [ReqdForClosureField] custom_number is NOT in required state since BR disabled it despite set as reqd-for-closure');

		await NewChange.saveBtn();

		// Since BR disabled the custom number field despite reqd-for-closure, it should not be in error state
		assert.dom('[data-test-field-name="customFields.custom_number"]')
			.doesNotHaveClass('form-field--has-errors', '[OnSaveBtnClick] [ReqdForClosureFieldInBR] custom_number is NOT in error state');

		// Check one another required-for-closure field thats not part of BR, in error state
		assert.dom('[data-test-field-name="customFields.custom_text"]')
			.hasClass('form-field--has-errors', '[OnSaveBtnClick] [ReqdForClosureFieldNotInBR] custom_text is in error state');

		assert.dom('[data-test-field-name="category"] .star').exists();
		assert.dom('[data-test-field-name="departmentId"] .star').exists();
	});

	// ------ BR cases ends ------

	// 33. Asset collision should not be detected if change doesnt have asset associated or planned start and end date is empty or change is closed
	skip('For change with status closed, asset collision should not be detected even if it has asset associated', async function(assert) {
		const successFlashSpy = spyFlashMessage('success');

		serverConfig.bind(this)();

		await this.renderComponent();

		// fill mandatory fields
		await fillMandatoryFieldValues.bind(this)();

		// Fill value for maintenance window
		await FormFields.selectSingle('changeWindowId', '1');

		// Status - Closed
		await FormFields.selectSingle('status', 5);
		let statusField = await FormFields.getDataForField('status', true, null, true);
		assert.equal(statusField.selected, 'Closed', 'Selected status is Closed');

		// Required for close mandatory field
		await NewChange.fillCustomNumberField(99);

		await associateAssetToChange.bind(this)();
		// chk whether asset is associated
		assert.ok(NewChange.assetCard.length > 0, "Asset is associated");

		triggerMatchingWindowAPI.bind(this)(MATCHING_WINDOW_RESPONSE_DATA_WITH_MW);

		// submit change form
		await NewChange.saveBtn();

		assert.expect(5);
		successfulTransition.bind(this)(assert, successFlashSpy);
	});

	// 34. Even if a change is not closed and has asset associated, if planning dates are empty, asset collision will not be detected
	test('If planning dates are empty for a change, asset collision should not be checked', async function(assert) {
		const successFlashSpy = spyFlashMessage('success');

		this.config = { ...this.config, hasEmberShowEnabled: true };

		serverConfig.bind(this)();
		await this.renderComponent();

		// fill mandatory fields
		await fillMandatoryFieldValues.bind(this)();

		// Fill value for maintenance window
		await FormFields.selectSingle('changeWindowId', '1');

		// Status - Open
		let statusField = await FormFields.getDataForField('status', true, null, true);
		assert.equal(statusField.selected, 'Open', 'Selected status is Open');

		await associateAssetToChange.bind(this)();
		// chk whether asset is associated
		assert.ok(NewChange.assetCard.length > 0, "Asset is associated");

		await NewChange.clearPlannedStartDate();
		await NewChange.clearPlannedEndDate();

		triggerMatchingWindowAPI.bind(this)(MATCHING_WINDOW_RESPONSE_DATA_WITH_MW);

		// submit change form
		await NewChange.saveBtn();

		assert.expect(5);
		successfulTransition.bind(this)(assert, successFlashSpy);
	});

	// Disabled change type from field manager or removed change type options from BR

	// 35. Disabled change type should not be available in change type dropdown options
	test('Disabled change type should not be available in change type dropdown options', async function(assert) {
		serverConfig.bind(this)({
			renderCustomFields: false,
			overrideFieldConfig: {
				change_type: { placeholder: 'Select Change type' }
			}
		});
		await this.renderComponent();

		let field = this.store.peekAll('change-form-field').find(({ name }) => name === 'change_type');
		let changeTypeChoices = field.choices;

		assert.equal(changeTypeChoices.length, 8, 'Total number of change type is 8');

		let enabledChoices = changeTypeChoices.filter(({ visible }) => visible === true);
		assert.equal(enabledChoices.length, 4, 'Enabled change type is 4');

		let changeTypeField = await FormFields.getDataForField('changeType', true);
		assert.equal(changeTypeField.options.length, 4+1, 'Options count in dropdown along with placeholder');
		assert.equal(changeTypeField.options.length, enabledChoices.length + 1, 'Visible choices in dropdown is equal to enabled choice in form fields configuration along with placeholder as an option');
	});

	// 36.
	test('If placeholder is configured for change type, selected value should be empty on page load', async function (assert) {
		serverConfig.bind(this)({
			renderCustomFields: false,
			overrideFieldConfig: {
				change_type: { placeholder: 'Select Change type' }
			}
		});
		await this.renderComponent();

		let field = this.store.peekAll('change-form-field').find(({ name }) => name === 'change_type');

		assert.equal(field.placeholder, 'Select Change type', 'Placeholder is configured');

		let changeTypeField = await FormFields.getDataForField('changeType', true);
		assert.equal(changeTypeField.selected, null, 'Selected value is empty');
	});

	// 37.
	test('If placeholder is not configured for change type, first option available in dropdown should be the selected value on loading the form', async function(assert) {
		await this.renderComponent();

		let field = this.store.peekAll('change-form-field').find(({ name }) => name === 'change_type');

		let changeTypeField = await FormFields.getDataForField('changeType', true);
		assert.notEqual(changeTypeField.selected, 'Select Change type', 'Placeholder is not the selected value');

		let changeTypeChoices = field.choices;
		let firstOption = changeTypeChoices[0].value;
		assert.equal(changeTypeField.selected, firstOption, 'First available option is the selected value in change type field');
	})

	// 38.
	test('If Minor(first option in fields manager) is disabled in fields manager, next available option should be selected on page load', async function(assert) {
		serverConfig.bind(this)({
			renderCustomFields: false,
			overrideFieldConfig: {
				change_type: { choices: CHANGE_TYPE_CHOICES.map((x) => { if(x.value === 'Minor') x.visible = false; return x; }) }
			}
		});
		await this.renderComponent();

		let field = this.store.peekAll('change-form-field').find(({ name }) => name === 'change_type');

		assert.false(field.choices[0].visible, 'Minor is disabled');

		let firstOption = field.choices[0].value;
		let secondOption = field.choices[1].value;

		let changeTypeField = await FormFields.getDataForField('changeType', true);
		assert.notEqual(changeTypeField.selected, firstOption, 'Minor - First option is not the selected value as its disabled');
		assert.equal(changeTypeField.selected, secondOption, 'Standard - Second option is the selected value');

		set(field.choices[0], 'visible', true);
	});

	// 39. Without placeholder configured for change type
	test('Applying change template with CLC enabled change type should set change type value in form as configured in template and update status based on change type lifecycle', async function(assert) {
		assert.expect(4+4);

		// Apply template - Template with CLC enabled change type and without status
		createChangeTemplate.bind(this)({
			template_data: {
				subject: 'Template with CLC enabled change type and without status',
				change_type: 2,
				workspace_id: 2,
			},
			workspace_id: 2
		});

		await this.renderComponent();

		// Page load state assert
		await pageLoadAssertsForTemplateCases.bind(this)(assert);

		createChangeLifecycle.bind(this)({
			name: 'Standard Change',
			change_type: 2,
			workspace_id: 1,
			state_list: [
				{id:2, value:'Planning'},
				{id:1, value:'Open'},
				{id:6, value:'Closed'}
			]
		});

		// Apply template
		serverConfig.bind(this)();
		await FormFields.selectSingle('template', '0');
		await settled();

		let workspaceField = await FormFields.getDataForField('workspaceId', true);
		assert.notEqual(workspaceField.selected, null, 'Selected workspace is TE Test Workspace - templates workspace');

		let changeTypeField = await FormFields.getDataForField('changeType', true);
		assert.equal(changeTypeField.selected, 'Standard', 'Selected change type is Standard - after apply template');

		let statusField = await FormFields.getDataForField('status', true);
		assert.equal(statusField.selected, 'Planning', 'Selected status is planning for Standard - as per CLC');
		assert.false(statusField.properties.editable, 'Status field is disabled by CLC');
	});

	// 40.
	test('Applying template with CLC enabled change type and without status', async function(assert) {
		assert.expect(4+3);

		// Apply template -Template with CLC enabled change type and with status
		createChangeTemplate.bind(this)({
			template_data: {
				subject: 'Template with CLC enabled change type and with status',
				change_type: 2,
				workspace_id: 2,
				status: 1
			},
			workspace_id: 2
		});

		await this.renderComponent();

		// Page load state asser
		await pageLoadAssertsForTemplateCases.bind(this)(assert);

		createChangeLifecycle.bind(this)({
			name: 'Standard Change',
			change_type: 2,
			workspace_id: 1,
			state_list: [
				{ id:2, value:'Planning' },
				{ id:1, value:'Open' },
				{ id:6, value:'Closed' }
			]
		});

		// Apply template
		serverConfig.bind(this)();
		await FormFields.selectSingle('template', '0');
		await settled();

		let changeTypeField = await FormFields.getDataForField('changeType', true);
		assert.equal(changeTypeField.selected, 'Standard', 'Selected change type is Standard - after applying template');

		let statusField = await FormFields.getDataForField('status', true);
		assert.equal(statusField.selected, 'Planning', 'Selected status is planning for Standard - as per CLC, overrides status set in template which is Open');
		assert.false(statusField.properties.editable, 'Status field is disabled by CLC');
	});

	// 41.
	test('Applying template with CLC disabled change type and with status', async function(assert) {
		assert.expect(4+3);

		// Apply template - Template with CLC disabled change type and status
		createChangeTemplate.bind(this)({
			template_data: {
				subject: 'Template with CLC disabled change type and status',
				change_type: 4,
				workspace_id: 2,
				status: 1
			},
			workspace_id: 2
		});

		await this.renderComponent();

		// Page load state asser
		await pageLoadAssertsForTemplateCases.bind(this)(assert);

		// Apply template
		await FormFields.selectSingle('template', '0');
		await settled();

		let changeTypeField = await FormFields.getDataForField('changeType', true);
		assert.equal(changeTypeField.selected, 'Emergency', 'Selected change type is Emergency - after reapplying template');

		let statusField = await FormFields.getDataForField('status', true);
		assert.equal(statusField.selected, 'Open', 'Selected status is Open - CLC not enabled for Emergency, hence status set in template is applied');
		assert.true(statusField.properties.editable, 'Status field is enabled as CLC is not applicable');
	});

	// 42.
	test('Applying template with CLC disabled change type and without status', async function(assert) {
		assert.expect(4+3);

		// Apply template -Template with CLC disabled change type and without status
		createChangeTemplate.bind(this)({
			template_data: {
				subject: 'Template with CLC disabled change type and without status',
				change_type: 4,
				workspace_id: 2
			},
			workspace_id: 2,
		});

		await this.renderComponent();

		// Page load state asser
		await pageLoadAssertsForTemplateCases.bind(this)(assert);

		// Apply template
		serverConfig.bind(this)();
		await FormFields.selectSingle('template', '0');
		await settled();

		let changeTypeField = await FormFields.getDataForField('changeType', true);
		assert.equal(changeTypeField.selected, 'Emergency', 'Selected change type is Emergency - after reapplying template');

		let statusField = await FormFields.getDataForField('status', true);
		assert.equal(statusField.selected, null, 'Selected status is null as template doesnt have status set and also CLC is disabled for Emergency type');
		assert.true(statusField.properties.editable, 'Status field is enabled as CLC is not applicable');
	});

	// 43.
	test('If change type present in template is disabled, on applying template change type selected value will be empty', async function(assert) {
		const warningFlashSpy = spyFlashMessage('warning');
		const overrideFieldConfig = {
			renderCustomFields: false,
			overrideFieldConfig: {
				change_type: { choices: CHANGE_TYPE_CHOICES.map((x) => {
					if(x.value === 'Minor') {
						x.visible = false;
						return x;
					}

					return x;
				}) }
			}
		}

		// Create template and lifecycle data
		createChangeTemplate.bind(this)({
			template_data: {
				subject: 'Template with disabled change type and with status',
				change_type: 1,
				workspace_id: 2,
				status: 1
			},
			workspace_id: 2
		});

		createChangeLifecycle.bind(this)({
			name: 'Minor Change',
			change_type: 1,
			workspace_id: 1,
			state_list: [
				{id:2, value:'Planning'},
				{id:3, value:'Awaiting Approval'},
				{id:6, value:'Closed'}
			]
		});

		createChangeLifecycle.bind(this)({
			name: 'Standard Change',
			change_type: 2,
			workspace_id: 1,
			state_list: [
				{id:3, value:'Awaiting Approval'},
				{id:4, value:'Pending Release'},
				{id:6, value:'Closed'}
			]
		});

		await this.renderComponent();

		// Apply template
		serverConfig.bind(this)(overrideFieldConfig);
		await FormFields.selectSingle('template', '0');
		await settled();

		let workspaceField = await FormFields.getDataForField('workspaceId', true);
		assert.notEqual(workspaceField.selected, null, 'Selected workspace is TE Test Workspace - templates workspace');

		let changeTypeField = await FormFields.getDataForField('changeType', true);
		assert.notEqual(changeTypeField.selected, 'Minor', 'Selected change type is not Minor - after apply template as Minor is disabled');
		assert.equal(changeTypeField.selected, null, 'Selected change type is empty');

		let statusField = await FormFields.getDataForField('status', true);
		assert.equal(statusField.selected, 'Open', 'Selected status is Open - first option');
		assert.true(statusField.properties.editable, 'Status field is not disabled as change type is empty');

		assert.ok(warningFlashSpy.calledOnce, 'The selected change template has a disabled change type value. Please select your preferred change type.');

		let field = this.store.peekAll('change-form-field').find(({ name }) => name === 'change_type');

		set(field.choices[0], 'visible', true);
	});

	// 44.
	test('Clearing template should remove change type set using template there by resetting status field', async function(assert) {
		createChangeTemplate.bind(this)({
			template_data: {
				subject: 'Template with disabled change type and with status',
				change_type: 2,
				workspace_id: 2,
				status: 1
			},
			workspace_id: 2
		});

		createChangeLifecycle.bind(this)({
			name: 'Standard Change',
			workspace_id: 2,
			change_type: 2,
			state_list: [
				{ id:2, value:'Planning' },
				{ id:1, value:'Open' },
				{ id:6, value:'Closed' }
			]
		});

		await this.renderComponent();

		// Apply template
		await FormFields.selectSingle('template', '0');
		await settled();

		let workspaceField = await FormFields.getDataForField('workspaceId', true);
		assert.notEqual(workspaceField.selected, null, 'Selected workspace is TE Test Workspace - templates workspace');

		let changeTypeField = await FormFields.getDataForField('changeType', true);
		assert.equal(changeTypeField.selected, 'Standard', 'Selected change type is Standard - after apply template');

		let statusField = await FormFields.getDataForField('status', true);
		assert.equal(statusField.selected, 'Planning', 'Selected status is planning for Standard - as per CLC');
		assert.false(statusField.properties.editable, 'Status field is disabled by CLC');

		// Clear template
		assert.ok(EntityTemplates.hasClearTemplatesBtn);
		await EntityTemplates.clearAppliedTemplate();

		let templateField = await FormFields.getDataForField('template', true);
		assert.equal(templateField.selected, null, '[Template] field is empty');

		workspaceField = await FormFields.getDataForField('workspaceId', true);
		assert.equal(workspaceField.selected, null, 'Selected workspace is empty - clear template removes workspace');

		changeTypeField = await FormFields.getDataForField('changeType', true);
		assert.equal(changeTypeField.selected, 'Minor', 'Selected change type is Minor - reset to first option');

		statusField = await FormFields.getDataForField('status', true);
		assert.true(statusField.properties.editable, 'Status field is enabled');
	});

	// 45.
	test('Should apply template with department and save', async function(assert) {
		const successFlashSpy = spyFlashMessage('success');

		this.server.get('/itil/departments/user_departments', [{id: 1, name: 'Customer Support' }]);

		// Create template with department
		createChangeTemplate.bind(this)({
			template_data: {
				subject: 'Template with department',
				department_id: 1,
				department_name: 'Customer Support',
				workspace_id: 2,
			},
			workspace_id: 2
		});

		serverConfig.bind(this)();
		await this.renderComponent();

		await fillMandatoryFieldValues.bind(this)();

		// Apply template
		serverConfig.bind(this)();
		await FormFields.selectSingle('template', '0');
		await settled();

		let departmentField = await FormFields.getDataForField('departmentId', true);
		assert.equal(departmentField.selected, 'Customer Support', 'Selected department is Customer Support - after apply template');

		await fillMandatoryFieldValues.bind(this)();
		await FormFields.selectSingle('status', '1'); // Open
		await FormFields.selectSingle('impact', '1'); // Low
		await FormFields.selectSingle('risk', '1'); // Low

		await NewChange.saveBtn();

		assert.expect(3+1);
		successfulTransition.bind(this)(assert, successFlashSpy);
	});

	// 46.
	test('Populate maintenance window dropdown with proper options', async function(assert) {
		triggerMatchingWindowAPI.bind(this)();

		await this.renderComponent();

		await FormFields.selectSingle('workspaceId', '0');

		let workspaceMatchingWindows = matchingWindows[23];
		let workspaceMwCount = workspaceMatchingWindows.filter((mw) => !mw.locked && mw.show_window)?.length;
		let mwField = await FormFields.getDataForField('changeWindowId', true);
		assert.equal(mwField.options.length, workspaceMwCount + 1, 'Maintenance window count in dropdown is equal to count in api response'); // dd option count is along with placeholder
	});

	// 47.
	test('If no maintenance window is available for selected workspace, dropdown options should be empty', async function(assert) {
		await this.renderComponent();

		await FormFields.selectSingle('workspaceId', '0'); // WS dropdown selection = 'Sample IT workspace (id=30)'
		let workspaceMatchingWindows = [];

		let workspaceMwCount = workspaceMatchingWindows.filter((mw) => !mw.locked && mw.show_window)?.length;
		let mwField = await FormFields.getDataForField('changeWindowId', true);
		assert.equal(mwField.options.length, workspaceMwCount + 1, 'Maintenance window dropdown only contains placeholder'); // dd option count is along with placeholder
	});

	// 48.
	test('Matching window API for blackout events throws 5xx server error', async function(assert) {
		const dangerFlashSpy = spyFlashMessage('danger');

		await this.renderComponent();

		serverConfig.bind(this)();
		await FormFields.selectSingle('workspaceId', '0');
		await fillMandatoryFieldValues.bind(this)();

		// Mocking the api to throw error - dont move below line up
		// since mocking is required after data is filled for all fields otherwise matching window API will fail for other field changes
		this.server.post('/api/_/change_windows/matching_windows', { errors: [MOCK_ERRORS.SERVER_ERROR] }, 500);

		await NewChange.saveBtn();

		assert.ok(dangerFlashSpy.calledOnce, 'Maintenance window API for blackout events failed with server error, as expected, with 500');
	});

	// 49.
	test('Asset collision API throws 5xx server error while change creation', async function(assert) {
		const dangerFlashSpy = spyFlashMessage('danger');

		await this.renderComponent();

		serverConfig.bind(this)();
		await FormFields.selectSingle('workspaceId', '0');
		await fillMandatoryFieldValues.bind(this)();

		await associateAssetToChange.bind(this)();

		// chk whether asset is associated
		assert.ok(NewChange.assetCard.length > 0, "Asset is associated");

		triggerMatchingWindowAPI.bind(this)(MATCHING_WINDOW_RESPONSE_DATA_WITHOUT_MW_BW);

		// Mocking the api to throw error
		this.server.get('/api/_/changes/detect-collision', { errors: [MOCK_ERRORS.SERVER_ERROR] }, 500);

		await NewChange.saveBtn();

		assert.ok(dangerFlashSpy.calledOnce, 'Detect asset collision API failed with server error, as expected, with 500');
	});

	// 50.
	test('Matching lifecycle API throws 5xx error on change type change', async function(assert) {
		const dangerFlashSpy = spyFlashMessage('danger');

		await this.renderComponent();

		await FormFields.selectSingle('workspaceId', '0');
		// Mocking the api to throw error
		this.server.get('/api/_/ws/:id/change-management/matching-lifecycle-info', { errors: [MOCK_ERRORS.SERVER_ERROR] }, 500);

		// Changing change type will trigger matching lifecycle API call
		await FormFields.selectSingle('changeType', '2');

		assert.ok(dangerFlashSpy.calledOnce, 'Matching lifecycle API failed with server error as expected, with 500');
	});

	// 51.
	test('On workspace field value change, reset maintenance field value since maintenance field is workspace specific', async function(assert) {
		triggerMatchingWindowAPI.bind(this)();

		await this.renderComponent();

		await FormFields.selectSingle('workspaceId', '0');
		await FormFields.selectSingle('changeWindowId', '1');
		let maintenanceWindowField = await FormFields.getDataForField('changeWindowId', true);
		assert.ok(maintenanceWindowField.selected, `Selected Maintenance Window field value is ${maintenanceWindowField.selected}`);

		serverConfig.bind(this)();
		await FormFields.selectSingle('workspaceId', '1');
		maintenanceWindowField = await FormFields.getDataForField('changeWindowId', true);
		assert.equal(maintenanceWindowField.selected, undefined, 'Maintenance window field value is cleared');
	});

	// 52.
	test('Once matching window value is set, if subsequent matching window api does not contain MW data to show, MW field has to be reset ', async function(assert) {
		triggerMatchingWindowAPI.bind(this)();

		await this.renderComponent();

		await FormFields.selectSingle('workspaceId', '0');
		await FormFields.selectSingle('changeWindowId', '1');

		let maintenanceWindowField = await FormFields.getDataForField('changeWindowId', true);
		assert.ok(maintenanceWindowField.selected, `Selected Maintenance Window field value is ${maintenanceWindowField.selected}`);

		this.server.post('/api/_/change_windows/matching_windows', () => { return { change_windows: [] }; });

		// Changing status value to retrigger matching window API
		await FormFields.selectSingle('status', '2');

		maintenanceWindowField = await FormFields.getDataForField('changeWindowId', true);
		assert.equal(maintenanceWindowField.selected, undefined, 'Maintenance window field value is cleared');
	});

	// 53. Marketplace actions
	test('MKP interface actions on change property fields', async function(assert) {
		const marketplaceAdapter = this.owner.lookup('service:marketplaceAdapter');

		// Render component
		await this.renderComponent(); // 1 BR will run since default state priority=low matches its conditions

		await FormFields.selectSingle('workspaceId', '0'); // WS dropdown selection = 'Test workspace (id=1)'
		// Set value
		let plannedStartVal  = this.moment.moment(new Date()).format('DD MMM, YYYY');
		let plannedEndVal  = this.moment.moment(new Date()).format('DD MMM, YYYY');

		await marketplaceAdapter.triggerAction('newChange', 'setValue', { field: 'plannedStartDate', fieldValue: plannedStartVal });
		await marketplaceAdapter.triggerAction('newChange', 'setValue', { field: 'plannedEndDate', fieldValue: plannedEndVal });

		// Hide, Disable
		await marketplaceAdapter.triggerAction('newChange', 'hide', { field: 'risk' });
		await marketplaceAdapter.triggerAction('newChange', 'disable', { field: 'priority' });
		await marketplaceAdapter.triggerAction('newChange', 'disable', { field: 'category' });

		let riskField = await FormFields.getDataForField('risk', true);
		assert.true(riskField.properties.hidden, 'Risk field is hidden by MKP');

		let priorityField = await FormFields.getDataForField('priority', true);
		assert.false(priorityField.properties.editable, 'Priority field is disabled by MKP');

		let categoryField = await FormFields.getDataForField('category', true);
		assert.false(categoryField.properties.editable, 'Category field is disabled by MKP');

		let plannedStartField = await FormFields.getDataForField('plannedStartDate', true);
		assert.equal(plannedStartField.selected[0], plannedStartVal, 'Planned start date field value is set properly by Marketplace app');

		let plannedEndField = await FormFields.getDataForField('plannedEndDate', true);
		assert.equal(plannedEndField.selected[0], plannedEndVal, 'Planned end date field value is set properly by Marketplace app');
	});

	/**
	 * 54. Sequential execution of RequiredForClosure fields and CLC with Default Status setting first and overriding by CLC
	 * Ref: https://freshworks.freshrelease.com/ws/FS/tasks/FS-260791
	 *
	 * Steps:
	 * 1. Status is set to 'Closed' automatically (first option in status choices).
	 * 2. Fields marked as required for closure (custom_text) are mandated.
	 * 3. Changing Change_Type to 'Minor' sets Status to 'Open' and disables it.
	 * 4. Verify required-for-closure fields are updated based on the new status.
	 */
	test('CLC: Sequential execution of RequiredForClosure fields and CLC with Default Status setting first and overriding by CLC', async function (assert) {
		stubCurrentAccount({ ...ESM_TEST_ACCOUNT, isSingleWsMode: true, isMultiWorkspaceMode: false });

		const statusList = [
			{ id: 6, value: 'Closed' },
			{ id: 1, value: 'Open' },
			{ id: 2, value: 'Planning' },
			{ id: 3, value: 'Awaiting Approval' },
			{ id: 4, value: 'Pending Release' },
			{ id: 5, value: 'Pending Review' }
		];

		createChangeLifecycle.bind(this)({
			name: 'Minor Change',
			change_type: 1,
			workspace_id: 2,
			transitions: {},
			state_list: MOCK_STATE_LIST
		});

		serverConfig.bind(this)({
			renderCustomFields: true,
			overrideFieldConfig: {
				custom_text: { required_for_closure: true },
				status: { choices: statusList}
			}
		});

		await this.renderComponent();

		// Assert that custom_text is not required after CLC updates status to Open
		const reqForClosureField = await FormFields.getDataForField('customFields.custom_text', true, null, true);
		assert.false(
			reqForClosureField.properties.required, 
			'[After CLC] [ReqdForClosureField] custom_text is NOT in required state since CLC updated the status from Closed to Open');
	});

	// 56. Marketplace app in sidebar in multi-workspace mode
	test('Should show sidebar with app rendered when  workspace level app installation is enabled and workspace is selected in multi-workspace mode and there is an account-level marketplace app installed', async function (assert) {
		this.currentAccount = this.owner.lookup('service:currentAccount');
		this.sinon.stub(this.currentAccount, 'workspace_level_app_installation_enabled').value(true);

		const apps = [ this.server.create('marketplace-app', { id: 1, location: 'new_change_sidebar' }) ];
		this.marketplaceAdapter.isMarketplaceScriptInitialized = true;
		await this.renderComponent(apps);
		await FormFields.selectSingle('workspaceId', '0');

		assert.dom('[data-test-id="marketplace-app-1"]').exists('Marketplace app in sidebar is visible');
		assert.dom('[data-test-id="widget-sidebar-icon-1MkpWidget"]').exists('Widget icon in quick actions is visible');
		assert.notOk(NewChange.hasEmptyAppStateInSidebar, 'Empty app state in sidebar is not visible');
	});

	// 57. Global and workspace app behavior on workspace change in multi-workspace mode
	test('Should show or remove apps in sidebar when workspace is changed in multi-workspace mode depending upon apps installed on workspace given workspace level app flag is enabled', async function (assert) {
		this.currentAccount = this.owner.lookup('service:currentAccount');
		this.sinon.stub(this.currentAccount, 'workspace_level_app_installation_enabled').value(true);

		const account_level_app = this.server.create('marketplace-app', { id: 1, location: 'new_change_sidebar' });
		const workspace_2_app = this.server.create('marketplace-app', { id: 2, location: 'new_change_sidebar', appInstance: { workspaceId: 2 } });
		const workspace_3_app = this.server.create('marketplace-app', { id: 3, location: 'new_change_sidebar', appInstance: { workspaceId: 3 } });

		this.marketplaceAdapter.isMarketplaceScriptInitialized = true;
		await this.renderComponent([ account_level_app, workspace_2_app, workspace_3_app ]);

		// When workspace is not selected
		assert.dom('[data-test-id="marketplace-app-1"]').doesNotExist('Account level app is not visible in sidebar');
		assert.dom('[data-test-id="marketplace-app-2"]').doesNotExist('Apps for workspace id 2 is not visible in sidebar');
		assert.dom('[data-test-id="marketplace-app-3"]').doesNotExist('Apps for workspace id 3 is not visible in sidebar');
		assert.ok(NewChange.hasEmptyAppStateInSidebar, 'Empty app state in sidebar is visible before workspace selection');

		// On selecting workspace id 2	
		await FormFields.selectSingle('workspaceId', '0'); // workspace id: 2
		assert.dom('[data-test-id="marketplace-app-1"]').exists('Account level app is visible in sidebar');
		assert.dom('[data-test-id="marketplace-app-2"]').exists('Apps for workspace id 2 is visible in sidebar');
		assert.dom('[data-test-id="marketplace-app-3"]').doesNotExist('Apps for workspace id 3 is not visible in sidebar');
		assert.notOk(NewChange.hasEmptyAppStateInSidebar, 'Empty app state in sidebar is not visible after workspace selection');

		// On selecting workspace id 3
		await FormFields.selectSingle('workspaceId', '1'); // workspace id: 3
		assert.dom('[data-test-id="marketplace-app-1"]').exists('Account level app is visible in sidebar');
		assert.dom('[data-test-id="marketplace-app-2"]').doesNotExist('Apps for workspace id 2 is not visible in sidebar');
		assert.dom('[data-test-id="marketplace-app-3"]').exists('Apps for workspace id 3 is visible in sidebar');
		assert.notOk(NewChange.hasEmptyAppStateInSidebar, 'Empty app state in sidebar is not visible after workspace change');
	});

	// 58. Global and workspace app widget icons behavior on workspace change in multi-workspace mode
	test('Should show or remove apps in sidebar widget icons when workspace is changed in multi-workspace mode depending upon apps installed on workspace given workspace level app flag is enabled', async function (assert) {
		this.currentAccount = this.owner.lookup('service:currentAccount');
		this.sinon.stub(this.currentAccount, 'workspace_level_app_installation_enabled').value(true);

		const account_level_app = this.server.create('marketplace-app', { id: 1, location: 'new_change_sidebar' });
		const workspace_2_app = this.server.create('marketplace-app', { id: 2, location: 'new_change_sidebar', appInstance: { workspaceId: 2 } });
		const workspace_3_app = this.server.create('marketplace-app', { id: 3, location: 'new_change_sidebar', appInstance: { workspaceId: 3 } });

		this.marketplaceAdapter.isMarketplaceScriptInitialized = true;
		await this.renderComponent([ account_level_app, workspace_2_app, workspace_3_app ]);

		// When workspace is not selected
		assert.dom('[data-test-id="widget-sidebar-icon-1MkpWidget"]').doesNotExist('Widget icon for account level app is not visible in quick actions');
		assert.dom('[data-test-id="widget-sidebar-icon-2MkpWidget"]').doesNotExist('Widget icon for app with workspace id 2 is not visible in quick actions');
		assert.dom('[data-test-id="widget-sidebar-icon-3MkpWidget"]').doesNotExist('Widget icon for app with workspace id 3 is not visible in quick actions');

		// On selecting workspace id 2	
		await FormFields.selectSingle('workspaceId', '0'); // workspace id: 2
		assert.dom('[data-test-id="widget-sidebar-icon-1MkpWidget"]').exists('Widget icon for account level app is visible in quick actions');
		assert.dom('[data-test-id="widget-sidebar-icon-2MkpWidget"]').exists('Widget icon for app with workspace id 2 is visible in quick actions');
		assert.dom('[data-test-id="widget-sidebar-icon-3MkpWidget"]').doesNotExist('Widget icon for app with workspace id 3 is not visible in quick actions');

		// On selecting workspace id 3
		await FormFields.selectSingle('workspaceId', '1'); // workspace id: 3
		assert.dom('[data-test-id="widget-sidebar-icon-1MkpWidget"]').exists('Widget icon for account level app is visible in quick actions');
		assert.dom('[data-test-id="widget-sidebar-icon-2MkpWidget"]').doesNotExist('Widget icon for app with workspace id 2 is not visible in quick actions');
		assert.dom('[data-test-id="widget-sidebar-icon-3MkpWidget"]').exists('Widget icon for app with workspace id 3 is visible in quick actions');
	});

	// 59. Apps on sidebar in single workspace mode
	test('Should show app in sidebar in single workspace mode when workspace level app installation is enabled and there are marketplace apps available', async function (assert) {
		this.currentAccount = this.owner.lookup('service:currentAccount');
		this.sinon.stub(this.currentAccount, 'workspace_level_app_installation_enabled').value(true);
		this.sinon.stub(this.currentAccount, 'isSingleWsMode').value(true);
		this.sinon.stub(this.currentAccount, 'isMultiWorkspaceMode').value(false);
		// Resetting change_form_fields to exclude workspace id for single workspace mode
		serverConfig.bind(this)({ isSingleWorkspace: true });
		
		const apps = [ this.server.create('marketplace-app', { id: 1, location: 'new_change_sidebar' }) ];
		this.marketplaceAdapter.isMarketplaceScriptInitialized = true;
		await this.renderComponent(apps);

		assert.dom('[data-test-id="marketplace-app-1"]').exists('Account level app is visible in sidebar');
		assert.dom('[data-test-id="widget-sidebar-icon-1MkpWidget"]').exists('Widget icon for account level app is visible in quick actions');
		assert.notOk(NewChange.hasEmptyAppStateInSidebar, 'Empty app state in sidebar is not visible');
	});

	// 60. Apps on template change
	test('Should show app in sidebar on template change when workspace level app installation is enabled and there are marketplace apps available', async function (assert) {
		this.currentAccount = this.owner.lookup('service:currentAccount');
		this.sinon.stub(this.currentAccount, 'workspace_level_app_installation_enabled').value(true);

		// Create template that applies workspace 2
		createChangeTemplate.bind(this)({
			template_data: {
				subject: 'Test template subject',
				change_type: 2,
				workspace_id: 2,
			},
			workspace_id: 2
		});

		const app = this.server.create('marketplace-app', { id: 1, location: 'new_change_sidebar' });

		this.marketplaceAdapter.isMarketplaceScriptInitialized = true;
		await this.renderComponent([ app ]);

		// Initially, no workspace is selected, so no apps should be visible
		assert.ok(NewChange.hasEmptyAppStateInSidebar, 'Empty app state in sidebar is visible before template is applied');
		assert.dom('[data-test-id="marketplace-app-1"]').doesNotExist('App is not visible before template is applied');

		// Apply template which sets workspace to 2
		await FormFields.selectSingle('template', '0');
		await settled();

		// After template is applied, workspace is set and apps should be visible
		assert.notOk(NewChange.hasEmptyAppStateInSidebar, 'Empty app state in sidebar is not visible after template is applied');
		assert.dom('[data-test-id="marketplace-app-1"]').exists('App is visible in sidebar after template is applied');
	});

	// 61. Should not show app side bar if no app are installed for the placeholder
	test('Should not show app side bar if no app are installed for the placeholder', async function (assert) {
		this.currentAccount = this.owner.lookup('service:currentAccount');
		this.sinon.stub(this.currentAccount, 'workspace_level_app_installation_enabled').value(true);

		this.marketplaceAdapter.isMarketplaceScriptInitialized = true;
		await this.renderComponent();

		assert.notOk(NewChange.hasChangeNewWithSidebar, 'New change page is not in with sidebar layout when no apps are installed');
		assert.notOk(NewChange.hasChangeNewSidebar, 'New change page is not in sidebar layout when no apps are installed');
	});
});
