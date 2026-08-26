import { module, test, skip } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { hbs } from 'ember-cli-htmlbars';
import { render, settled } from '@ember/test-helpers';
import { setProperties } from '@ember/object';
import { capitalize } from '@ember/string';
// import TimeUtil from 'freshservice/utils/time-util';

// Setups
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { dataWithDelay } from 'freshservice/tests/lib/utils';
import { setupFroalaEditor } from 'freshservice/tests/lib/test-helpers/setup-froala-editor';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
// import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { setLocaleAndTimeZoneForMoment } from 'freshservice/tests/lib/set-locale-timezone-moment';

// Fixtures
import changeLifecycleTransition from 'freshservice/mirage/fixtures/change-lifecycle-transitions';
import workspaceListData from 'freshservice/mirage/fixtures/workspaces/list';

// Pages
// import EditPageObject from 'freshservice/tests/pages/components/module-changes/details/edit-form';
import PropertyFormConfig from 'freshservice/tests/pages/components/module-changes/details/property-form';
// import MaintenanceWindowSummary from 'freshservice/tests/pages/components/module-changes/details/maintenance-window';
// import ChangeDetails from 'freshservice/tests/pages/components/module-changes/details/common';
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';

const TEST_ACCOUNT = {
	temp_features: [],
	features: ['fr_project', 'form_templates', 'cmdb', 'itil_modules', 'business_rules'],
	isFreshidV2Account: true,
	isSingleWsMode: false,
	isMultiWorkspaceMode: true,
	installedApps: { freshrelease: true	},
	subscription: { subscription_plan: 'Enterprise' }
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
	preferences: { shortcuts_enabled: true },
	userData: { privileged_workspaces: { create_changes: [1, 2, 3, 4] } }
};

/**
 * This test module intends to test all the BR (8) + CLC (2) + MKP (5) action combinations
 * in Change details page.
 *
 * Ref: https://confluence.freshworks.com/x/VSY0HQ
 */
module(`Integration | Component | module-changes/details/br-clc-mkp-combinations-test`, function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupFroalaEditor(hooks);
	setupTranslations(hooks);
	setLocaleAndTimeZoneForMoment(hooks);

	async function renderComponent() {
		await render(hbs`
			{{!-- template-lint-disable block-indentation --}}
			<ModuleChanges::Details @model={{this.model}}/>
		`);
	}

	async function serverConfig(overrideOptions = {}) {
		this.server.fieldsConfig = {
			renderCustomFields: true,
			...overrideOptions
		};
	}

	hooks.beforeEach(async function () {
		this.store = this.owner.lookup('service:store');
		this.moment = this.owner.lookup('service:moment');

		this.server.loadFixtures('requesters');

		let groups = ['Change Team', 'Database Team'];
		groups.forEach(group => {
			this.server.create('group', 'withCustomNameTrait', { name: group });
		});

		this.store.pushPayload({ workspace: [this.server.create('workspace')] });

		stubCurrentAccount(TEST_ACCOUNT);
		stubCurrentUser(TEST_USER);

		this.server.get('/api/_/bootstrap/agents_groups', () => {
			return {
				agents: [],
				groups: this.server.db.groups
			}
		});
	});

	hooks.afterEach(async function () {
		this.store.unloadAll('change');
		this.owner.destroy('service:store');
		this.owner.destroy('service:current-user');
		this.owner.destroy('service:current-account');
	});

	async function setComponentProperties(server, store, changeId, transition, fieldLockConfig) {
		const mockChange = await store.findRecord('change', changeId, { include: 'requester' });
		let lifecycle;

		if (mockChange.stateFlowId) {
			createLifecycleData(server, store, mockChange, transition, fieldLockConfig);
			lifecycle = await store.findRecord('change-lifecycle', mockChange.stateFlowId, {
				adapterOptions: {
					workspaceId: 1
				}
			});
		}

		return {
			model: mockChange,
			lifecycle: lifecycle
		}
	}

	function createLifecycleData(server, store, mockChange, transition, fieldLockConfig) {
		transition = transition || changeLifecycleTransition[mockChange.stateFlowId];
		fieldLockConfig = fieldLockConfig || {
			1: [{ 9: 'group' }, { 25: 'customFields.custom_dropdown' }]
		}
		server.create('change-lifecycle', 'withTransitions', 'withStateProperties', {
			transitions: transition,
			name: 'Minor',
			state_properties: { field_lock_config: fieldLockConfig }
		});
	}

	async function fillMandatoryFields() {
		await PropertyFormConfig.fillCustomText('test field');
		await PropertyFormConfig.fillCustomPara('Some Random Paragraph');
		await PropertyFormConfig.toggleCustomCheckBox();
	}

	let brId = 100;
	const createBrForGroupAndGetTriggerValue = (server, action, withoutCondition, workspace_id=1, values=[]) => {
		if (!['enable', 'disable', 'show', 'hide', 'mandate', 'unmandate', 'populate', 'remove'].includes(action)) return;

		let conditionTriggerValue = `[${capitalize(action)} Group]`; // Ex: Enable Group, Populate Group, etc.

		let _actionData = { name: ['group_id', 'customFields.custom_dropdown'], property: action };
		['populate', 'remove'].includes(action) && (_actionData.values = values);

		let conditionData = withoutCondition ? null : [{
			name: 'customFields.custom_text',
			value: conditionTriggerValue,
			operator: 'is',
			evaluate_on: 'change'
		}]

		server.create('business-rule', 'forChangeModule', 'forEditForm', 'asNonReversible', {
			id: brId++,
			workspace_id,
			condition_data: { all: conditionData },
			action_data: { action: [ _actionData ] },
		});

		return conditionTriggerValue;
	};

	// Simulates API (slight) delay for BRs
	const mockApiWithDelay = (server, { brDelay = 100 } = {}) => {
		server.get('/api/_/ws/:id/business_rules', (schema, request) => {
			let wsId = parseInt(request.params.id);
			const { module_type, form_type } = request.queryParams;
			let response = {};

			if (module_type === 'change') {  // New & details pages
				response = {
					business_rules: schema.db.businessRules?.where({ workspace_id: wsId, form_type }),
					user: { 'email': 'sample@freshservice.com', 'language': 'en', 'first_name': 'Support', 'last_name': '', 'workspace_ids': [1] }
				}
			}
			return dataWithDelay(response, brDelay);
		});
	};

	/**
	 * Case 1: BR action on a CLC Locked field
	 *
	 * Allowed BR actions : Hide, Show, Disable, Unmandate
	 * Restricted BR actions : Enable, Mandate, SetOptions, RemoveOptions
	 */
	module('Test BR actions on CLC Locked field', function (hooks) {

		hooks.beforeEach(async function () {
			// Create a mock change
			this.server.create('change', 'withRequester', 'withPlannedStartDate', 'withPlannedEndDate', {
				id: 1, summary_status: { id: 1, name: 'Open' }, status: 1,
				state_flow_id: 1, workspace_id: 1, state_traversal: null, group_id: 2, // Database Team
			});
			mockApiWithDelay(this.server, { brDelay: 100 });
			this.testFieldValues = [
				{ name: 'groupId', label: 'Group', selected: 'Database Team' },
				{ name: 'customFields.custom_dropdown', label: 'Custom Dropdown', selected: null }
			];
		});

		const getDataForFields = (fields) => {
			const promises = fields.map(({ name, label, selected }) =>
				FormFields.getDataForField(name, true, null, true).then(data => ({ name, label, selected, data }))
			);

			return Promise.all(promises);
		};

		// 1.1
		test('BR tries to Enable a CLC Locked field --> Not allowed 🚫', async function (assert) {
			assert.expect(2 + 2);

			// BR : Enable group
			const brTriggerValue = createBrForGroupAndGetTriggerValue(this.server, 'enable');
			serverConfig.bind(this)();
			setProperties(this, await setComponentProperties(this.server, this.store, 1));
			await renderComponent();

			// 0. CLC Locks 'Group' & 'Custom Dropdown' fields on page load !!w
			const expected = await getDataForFields(this.testFieldValues);
			expected.forEach(({label, data}) => {
				assert.false(data.properties.editable, `[CLC] ${label} field is Locked (for status=Open), on page load`);
			});

			// 1. BR tries to Enable 'Group' & 'Custom Dropdown' fields --> Not allowed
			await PropertyFormConfig.fillCustomText(brTriggerValue);
			const actual = await getDataForFields(this.testFieldValues);
			actual.forEach(({label, data}) => {
				assert.false(data.properties.editable, `[BR tries Enable on CLC lock] Not allowed. ${label} field remains disabled`)
			});
		});

		// 1.2
		test('BR tries to Disable a CLC Locked field --> Allowed ✅', async function (assert) {
			assert.expect(2 + 2);

			// BR: Disable group
			const brTriggerValue = createBrForGroupAndGetTriggerValue(this.server, 'disable');
			serverConfig.bind(this)();
			setProperties(this, await setComponentProperties(this.server, this.store, 1));
			await renderComponent();

			// 0. CLC Locks 'Group' & 'Custom Dropdown' field on page load !!
			const expected = await getDataForFields(this.testFieldValues);
			expected.forEach(({label, data}) => {
				assert.false(data.properties.editable, `[CLC] ${label} field is Locked (for status=Open), on page load`);
			});

			// 1. BR tries to Disable 'Group' & 'Custom Dropdown' fields --> Allowed, but redundant action
			await PropertyFormConfig.fillCustomText(brTriggerValue);
			const actual = await getDataForFields(this.testFieldValues);
			actual.forEach(({label, data}) => {
				assert.false(data.properties.editable, `[BR tries Disable on CLC lock] Allowed. ${label} field remains disabled`)
			});
		});

		// 1.3
		test('BR tries to Show a CLC Locked field --> Allowed ✅', async function (assert) {
			assert.expect(4 + 4);

			// BR: Show group
			const brTriggerValue = createBrForGroupAndGetTriggerValue(this.server, 'show');
			serverConfig.bind(this)();
			setProperties(this, await setComponentProperties(this.server, this.store, 1));
			await renderComponent();

			// 0. CLC Locks 'Group' & 'Custom Dropdown' field on page load !!
			const expected = await getDataForFields(this.testFieldValues);
			expected.forEach(({label, data}) => {
				assert.false(data.properties.editable, `[CLC] ${label} field is Locked (for status=Open), on page load`);
				assert.false(data.properties.hidden, `[CLC] ${label} field is Visible (for status=Open), on page load`);
			});

			// 1. BR tries to Show Group field --> Allowed, but redundant action
			await PropertyFormConfig.fillCustomText(brTriggerValue);
			const actual = await getDataForFields(this.testFieldValues);
			actual.forEach(({label, data}) => {
				assert.false(data.properties.editable, `[BR tries Show on CLC lock] Allowed. ${label} field remains disabled`);
				assert.false(data.properties.hidden, `[BR tries Show on CLC lock] Allowed. ${label} field remains visible`);
			});
		});

		// 1.4
		test('BR tries to Hide a CLC Locked field --> Allowed ✅', async function (assert) {
			assert.expect(4 + 2);

			// BR: Hide group
			const brTriggerValue = createBrForGroupAndGetTriggerValue(this.server, 'hide');
			serverConfig.bind(this)();
			setProperties(this, await setComponentProperties(this.server, this.store, 1));
			await renderComponent();

			// 0. CLC Locks 'Group' field on page load !!
			const expected = await getDataForFields(this.testFieldValues);
			expected.forEach(({label, data}) => {
				assert.false(data.properties.editable, `[CLC] ${label} field is Locked (for status=Open), on page load`);
				assert.false(data.properties.hidden, `[CLC] ${label} field is Visible (for status=Open), on page load`);
			});

			// 1. BR tries to Hide Group field --> Allowed
			await PropertyFormConfig.fillCustomText(brTriggerValue);
			const actual = await getDataForFields(this.testFieldValues);
			actual.forEach(({label, data}) => {
				assert.true(data.properties.hidden, `[BR tries Hide on CLC lock] Allowed. ${label} field is hidden`);
			});
		});

		// 1.5
		test('BR tries to Mandate a CLC Locked field --> Not Allowed 🚫', async function (assert) {
			assert.expect(4 + 2);

			// BR: Mandate group
			const brTriggerValue = createBrForGroupAndGetTriggerValue(this.server, 'mandate');
			serverConfig.bind(this)();
			setProperties(this, await setComponentProperties(this.server, this.store, 1));
			await renderComponent();

			// 0. CLC Locks 'Group' field on page load !!
			const expected = await getDataForFields(this.testFieldValues);
			expected.forEach(({label, data}) => {
				assert.false(data.properties.editable, `[CLC] ${label} field is Locked (for status=Open), on page load`);
				assert.false(data.properties.required, `[CLC] ${label} field is not-mandated (for status=Open), on page load`);
			});

			// 1. BR tries to Mandate Group field --> Not allowed
			await PropertyFormConfig.fillCustomText(brTriggerValue);
			const actual = await getDataForFields(this.testFieldValues);
			actual.forEach(({label, data}) => {
				assert.false(data.properties.required, `[BR tries Mandate on CLC lock] Not allowed. ${label} field remains un-mandated`);
			});
		});

		// 1.6
		test('BR tries to Unmandate a CLC Locked field --> Allowed ✅', async function (assert) {
			assert.expect(4 + 2);

			// BR: Unmandate group
			const brTriggerValue = createBrForGroupAndGetTriggerValue(this.server, 'unmandate');
			serverConfig.bind(this)();
			setProperties(this, await setComponentProperties(this.server, this.store, 1));
			await renderComponent();

			// 0. CLC Locks 'Group' field on page load !!
			const expected = await getDataForFields(this.testFieldValues);
			expected.forEach(({label, data}) => {
				assert.false(data.properties.editable, `[CLC] ${label} field is Locked (for status=Open), on page load`);
				assert.false(data.properties.required, `[CLC] ${label} field is not-mandated (for status=Open), on page load`);
			});

			// 1. BR tries to Un-mandate Group field --> Allowed, but redundant
			await PropertyFormConfig.fillCustomText(brTriggerValue);
			const actual = await getDataForFields(this.testFieldValues);
			actual.forEach(({label, data}) => {
				assert.false(data.properties.required, `[BR tries Unmandate on CLC lock] Allowed. ${label} field remains un-mandated`);
			});
		});

		// 1.7
		test('BR tries to SetOptions on a CLC Locked field --> Not allowed 🚫', async function (assert) {
			assert.expect(4 + 2);

			// BR: SetOptions on group
			const brTriggerValue = createBrForGroupAndGetTriggerValue(this.server, 'populate', false, 1, [1]); // 2 = 'Change Team' with wsId=1
			serverConfig.bind(this)();
			setProperties(this, await setComponentProperties(this.server, this.store, 1));
			await renderComponent();

			// 0. CLC Locks 'Group' field on page load !!
			const expected = await getDataForFields(this.testFieldValues);
			expected.forEach(({label, data}, i) => {
				assert.false(data.properties.editable, `[CLC] ${label} field is Locked (for status=Open), on page load`);
				assert.equal(data.selected, this.testFieldValues[i].selected, `[CLC] Selected value is present for ${label} field, on page load`);
			});

			// 1. BR tries to SetOptions on Group field --> Not allowed
			await PropertyFormConfig.fillCustomText(brTriggerValue);
			const actual = await getDataForFields(this.testFieldValues);
			actual.forEach(({label, data}, i) => {
				assert.equal(data.selected, this.testFieldValues[i].selected, `[BR tries SetOptions on CLC lock] ${label} field value remains unchanged`);
			});
		});

		// 1.8
		test('BR tries to RemoveOptions from a CLC Locked field --> Not allowed 🚫', async function (assert) {
			assert.expect(4 + 4);

			// BR: RemoveOptions on group
			const brTriggerValue = createBrForGroupAndGetTriggerValue(this.server, 'remove', false,  1, [2]); // 2 = 'Database Team' with wsId=1
			serverConfig.bind(this)();
			setProperties(this, await setComponentProperties(this.server, this.store, 1));
			await renderComponent();

			// 0. CLC Locks 'Group' field on page load !!
			const expected = await getDataForFields(this.testFieldValues);
			expected.forEach(({ label, data }, i) => {
				assert.false(data.properties.editable, `[CLC] ${label} field is Locked (for status=Open), on page load`);
				assert.equal(data.selected, this.testFieldValues[i].selected, `[CLC] Selected value is present for ${label} field, on page load`);
			});

			// 1. BR tries to RemoveOptions (current selected choice) from Group field --> Not allowed
			await PropertyFormConfig.fillCustomText(brTriggerValue);
			const actual = await getDataForFields(this.testFieldValues);
			actual.forEach(({ label, data }, i) => {
				assert.false(data.properties.editable, `[BR tries RemoveOptions on CLC lock] Not allowed. ${label} field remains disabled`);
				assert.equal(data.selected, this.testFieldValues[i].selected, `[BR tries RemoveOptions on CLC lock] ${label} field value remains unchanged`);
			});
		});
	});


	/* ========================================================================================== */


	/**
	 * Case 2: BR action on a CLC Mandated field
	 *
	 * Allowed BR actions : Enable, Show, Mandate, SetOptions, RemoveOptions
	 * Restricted BR actions : Disable, Hide, Unmandate,
	 */
	module('Test BR actions on CLC Mandated field', function (hooks) {

		hooks.beforeEach(async function () {
			// Create a mock change
			this.server.create('change', 'withRequester', 'withPlannedStartDate', 'withPlannedEndDate', {
				id: 1, summary_status: { id: 1, name: 'Open' }, status: 1,
				state_flow_id: 1, workspace_id: 1, state_traversal: null, group_id: 2, // Database Team
			});
			mockApiWithDelay(this.server, { brDelay: 100 });
		});

		// 2.1
		test('BR tries to Enable a CLC Mandated field --> Allowed ✅', async function (assert) {
			// BR : Enable group
			const brTriggerValue = createBrForGroupAndGetTriggerValue(this.server, 'enable');
			serverConfig.bind(this)();
			setProperties(this, await setComponentProperties(this.server, this.store, 1, null, {}));
			await renderComponent();

			// Change Status value from `1` to `2` to trigger CLC mandate
			await FormFields.selectSingleByText('status', 'Planning');

			// 0. CLC Mandates 'Group' field on Status field transition !
			let groupField = await FormFields.getDataForField('groupId', true, null, true);
			assert.true(groupField.properties.required, '[CLC] Group field is Mandated by CLC status transition');
			assert.true(groupField.properties.editable, 'Field is editable');


			// 1. BR tries to Enable Group field --> Allowed
			await PropertyFormConfig.fillCustomText(brTriggerValue);
			groupField = await FormFields.getDataForField('groupId', true, null, true);
			assert.true(groupField.properties.editable, '[BR tries Enable on CLC mandate] Allowed. Field remains enabled');
		});

		// 2.2
		test('BR tries to Disable a CLC Mandated field --> Not allowed 🚫', async function (assert) {
			// BR: Disable group
			const brTriggerValue = createBrForGroupAndGetTriggerValue(this.server, 'disable');
			serverConfig.bind(this)();
			setProperties(this, await setComponentProperties(this.server, this.store, 1, null, {}));
			await renderComponent();

			// Change Status value from `1` to `2` to trigger CLC mandate
			await FormFields.selectSingleByText('status', 'Planning');

			// 0. CLC Mandates 'Group' field on Status field transition !
			let groupField = await FormFields.getDataForField('groupId', true, null, true);
			assert.true(groupField.properties.required, '[CLC] Group field is Mandated by CLC status transition');
			assert.true(groupField.properties.editable, 'Field is editable');

			// 1. BR tries to Disable Group field --> Not allowed
			await PropertyFormConfig.fillCustomText(brTriggerValue);
			groupField = await FormFields.getDataForField('groupId', true, null, true);
			assert.true(groupField.properties.editable, '[BR tries Disable on CLC mandate] Not allowed. Field remains enabled');
		});

		// 2.3
		test('BR tries to Show a CLC Mandated field --> Allowed ✅', async function (assert) {
			// BR: Show group
			const brTriggerValue = createBrForGroupAndGetTriggerValue(this.server, 'show');
			serverConfig.bind(this)();
			setProperties(this, await setComponentProperties(this.server, this.store, 1, null, {}));
			await renderComponent();

			// Change Status value from `1` to `2` to trigger CLC mandate
			await FormFields.selectSingleByText('status', 'Planning');

			// 0. CLC Mandates 'Group' field on Status field transition !
			let groupField = await FormFields.getDataForField('groupId', true, null, true);
			assert.true(groupField.properties.required, '[CLC] Group field is Mandated by CLC status transition');
			assert.false(groupField.properties.hidden, 'Field is visible');

			// 1. BR tries to Show Group field --> Allowed
			await PropertyFormConfig.fillCustomText(brTriggerValue);
			groupField = await FormFields.getDataForField('groupId', true, null, true);
			assert.false(groupField.properties.hidden, '[BR tries Show on CLC mandate] Allowed. Field remains visible');
		});

		// 2.4
		test('BR tries to Hide a CLC Mandated field --> Not allowed 🚫', async function (assert) {
			// BR: Hide group
			const brTriggerValue = createBrForGroupAndGetTriggerValue(this.server, 'hide');
			serverConfig.bind(this)();
			setProperties(this, await setComponentProperties(this.server, this.store, 1, null, {}));
			await renderComponent();

			// Change Status value from `1` to `2` to trigger CLC mandate
			await FormFields.selectSingleByText('status', 'Planning');

			// 0. CLC Mandates 'Group' field on Status field transition !
			let groupField = await FormFields.getDataForField('groupId', true, null, true);
			assert.true(groupField.properties.required, '[CLC] Group field is Mandated by CLC status transition');
			assert.false(groupField.properties.hidden, 'Field is visible');

			// 1. BR tries to Hide Group field --> Not allowed
			await PropertyFormConfig.fillCustomText(brTriggerValue);
			groupField = await FormFields.getDataForField('groupId', true, null, true);
			assert.false(groupField.properties.hidden, '[BR tried Hide on CLC mandate] Not allowed. Field remains visible');
		});

		// 2.5
		test('BR tries to Mandate a CLC Mandated field --> Allowed ✅', async function (assert) {
			// BR: Mandate group
			const brTriggerValue = createBrForGroupAndGetTriggerValue(this.server, 'mandate');
			serverConfig.bind(this)();
			setProperties(this, await setComponentProperties(this.server, this.store, 1, null, {}));
			await renderComponent();

			// Change Status value from `1` to `2` to trigger CLC mandate
			await FormFields.selectSingleByText('status', 'Planning');

			// 0. CLC Mandates 'Group' field on Status field transition !
			let groupField = await FormFields.getDataForField('groupId', true, null, true);
			assert.true(groupField.properties.required, '[CLC] Group field is Mandated by CLC status transition');

			// 1. BR tries to Mandate Group field --> Allowed
			await PropertyFormConfig.fillCustomText(brTriggerValue);
			groupField = await FormFields.getDataForField('groupId', true, null, true);
			assert.true(groupField.properties.required, '[BR tries Mandate on CLC mandate]  Allowed. Field remains mandated');
		});

		// 2.6
		test('BR tries to Unmandate a CLC Mandated field --> Not allowed 🚫', async function (assert) {
			// BR: Unmandate group
			const brTriggerValue = createBrForGroupAndGetTriggerValue(this.server, 'unmandate');
			serverConfig.bind(this)();
			setProperties(this, await setComponentProperties(this.server, this.store, 1, null, {}));
			await renderComponent();

			// Change Status value from `1` to `2` to trigger CLC mandate
			await FormFields.selectSingleByText('status', 'Planning');

			// 0. CLC Mandates 'Group' field on Status field transition !
			let groupField = await FormFields.getDataForField('groupId', true, null, true);
			assert.true(groupField.properties.required, '[CLC] Group field is Mandated by CLC status transition');

			// 1. BR tries to Unmandate Group field --> Not allowed
			await PropertyFormConfig.fillCustomText(brTriggerValue);
			groupField = await FormFields.getDataForField('groupId', true, null, true);
			assert.true(groupField.properties.required, '[BR tries Unmandate on CLC mandate] Not allowed. Field remains mandated');
		});

		// 2.7
		test('BR tries to SetOptions on a CLC Mandated field --> Allowed ✅', async function (assert) {
			// BR: SetOptions on group
			const brTriggerValue = createBrForGroupAndGetTriggerValue(this.server, 'populate', false, 1, [1]); // 1 = 'Change Team' with wsId=1
			serverConfig.bind(this)();
			setProperties(this, await setComponentProperties(this.server, this.store, 1, null, {}));
			await renderComponent();

			// Change Status value from `1` to `2` to trigger CLC mandate
			await FormFields.selectSingleByText('status', 'Planning');
			await settled();

			// 0. CLC Mandates 'Group' field on Status field transition !
			let groupField = await FormFields.getDataForField('groupId', true, null, true);
			assert.true(groupField.properties.required, '[CLC] Group field is Mandated by CLC status transition');
			assert.deepEqual(groupField.options, ['--', 'Change Team', 'Database Team'], '[CLC]: Field has 3 choices');

			// 1. BR tries to SetOptions on Group field --> Allowed
			await PropertyFormConfig.fillCustomText(brTriggerValue);
			groupField = await FormFields.getDataForField('groupId', true, null, true);
			assert.deepEqual(groupField.options, ['--', 'Change Team'], '[BR tries SetOptions on CLC mandate] Allowed. Field has only 2 choices now.');
		});

		// 2.8
		test('BR tries to RemoveOptions on a CLC Mandated field --> Allowed ✅', async function (assert) {
			// BR: RemoveOptions on group
			const brTriggerValue = createBrForGroupAndGetTriggerValue(this.server, 'remove', false, 1, [1, 2]); // Both choices from the dropdown
			serverConfig.bind(this)();
			setProperties(this, await setComponentProperties(this.server, this.store, 1, null, {}));
			await renderComponent();

			// Change Status value from `1` to `2` to trigger CLC mandate
			await FormFields.selectSingleByText('status', 'Planning');
			await settled();

			// 0. CLC Mandates 'Group' field on Status field transition !
			let groupField = await FormFields.getDataForField('groupId', true, null, true);
			assert.true(groupField.properties.required, '[CLC] Group field is Mandated by CLC status transition');
			assert.deepEqual(groupField.options, ['--', 'Change Team', 'Database Team'],
				'[CLC]: Field has 3 choices');

			// 1. BR tries to RemoveOptions on Group field --> Allowed
			await PropertyFormConfig.fillCustomText(brTriggerValue);
			groupField = await FormFields.getDataForField('groupId', true, null, true);
			assert.notDeepEqual(groupField.options, ['--', 'Change Team', 'Database Team'],
				'[BR tries RemoveOptions on CLC mandate] Allowed. Field choices count has changed.');
		});

		// 2.9 CLC cannot lock and mandate same field - since fail safe logic is written in code, covering the same in testcase
		test('BR tries to enable a CLC locked and mandate field - assumption case --> Not allowed 🚫', async function(assert) {
			// BR : Enable group
			const brTriggerValue = createBrForGroupAndGetTriggerValue(this.server, 'enable');

			let field_lock_config = {
				1: [{131: "group"}],
				2: [{132: "group"}]
			}
			serverConfig.bind(this)();
			setProperties(this, await setComponentProperties(this.server, this.store, 1, null, field_lock_config));
			await renderComponent();

			// Change Status value from `1` to `2` to trigger CLC mandate
			await FormFields.selectSingleByText('status', 'Planning');

			// 0. CLC Mandates 'Group' field on Status field transition !
			let groupField = await FormFields.getDataForField('groupId', true, null, true);
			assert.true(groupField.properties.required, '[CLC] Group field is Mandated by CLC status transition');
			assert.false(groupField.properties.editable, 'Field is non editable');


			// 1. BR tries to Enable Group field --> Not Allowed
			await PropertyFormConfig.fillCustomText(brTriggerValue);
			groupField = await FormFields.getDataForField('groupId', true, null, true);
			assert.false(groupField.properties.editable, '[BR tries Enable on CLC locked and mandate] Not Allowed. Field remains disabled');
		});
	});

	/* ========================================================================================== */


	/**
	 * Case 3 : Mkp actions on a CLC Locked field
	 *
	 * Allowed Mkp actions : Disable, Hide, Show
	 * Restricted Mkp actions : Enable, SetValue
	 */
	module('Test Mkp actions on CLC Locked field', function (hooks) {
		hooks.beforeEach(async function () {
			// Create a mock change
			this.server.create('change', 'withRequester', 'withPlannedStartDate', 'withPlannedEndDate', {
				id: 1, summary_status: { id: 1, name: 'Open' }, status: 1,
				state_flow_id: 1, workspace_id: 1, state_traversal: null, group_id: 2, // Database Team
			});
			this.marketplaceAdapter = this.owner.lookup('service:marketplaceAdapter');
		});

		// 3.1
		test('MKP tries to Enable a CLC Locked field --> Not allowed 🚫', async function (assert) {
			setProperties(this, await setComponentProperties(this.server, this.store, 1));
			await renderComponent();

			// 0. CLC Locks 'Group' field on page load !!
			let groupField = await FormFields.getDataForField('groupId', true, null, true);
			assert.false(groupField.properties.editable, '[CLC] Group field is Locked (for status=Open), on page load');

			// 1. MKP tries to Enable Group field --> Not allowed
			this.marketplaceAdapter.triggerAction('change', 'enable', { field: 'group_id' });
			await settled();
			groupField = await FormFields.getDataForField('groupId', true, null, true);
			assert.false(groupField.properties.editable, '[MKP tries Enable on CLC lock] Not allowed. Field remains disabled');
		});

		// 3.2
		test('MKP tries to Disable a CLC Locked field --> Allowed ✅', async function (assert) {
			setProperties(this, await setComponentProperties(this.server, this.store, 1));
			await renderComponent();

			// 0. CLC Locks 'Group' field on page load !!
			let groupField = await FormFields.getDataForField('groupId', true, null, true);
			assert.false(groupField.properties.editable, '[CLC] Group field is Locked (for status=Open), on page load');

			// 1. MKP tries to Disable Group field --> Allowed
			this.marketplaceAdapter.triggerAction('change', 'disable', { field: 'group_id' });
			await settled();
			groupField = await FormFields.getDataForField('groupId', true, null, true);
			assert.false(groupField.properties.editable, '[MKP tries Disable on CLC lock] Allowed. Field remains disabled');
		});

		// 3.3
		test('MKP tries to Show a CLC Locked field --> Allowed ✅', async function (assert) {
			setProperties(this, await setComponentProperties(this.server, this.store, 1));
			await renderComponent();

			// 0. CLC Locks 'Group' field on page load !!
			let groupField = await FormFields.getDataForField('groupId', true, null, true);
			assert.false(groupField.properties.editable, '[CLC] Group field is Locked (for status=Open), on page load');

			// 1. MKP tries to Show Group field --> Allowed
			this.marketplaceAdapter.triggerAction('change', 'show', { field: 'group_id' });
			await settled();
			groupField = await FormFields.getDataForField('groupId', true, null, true);
			assert.false(groupField.properties.hidden, '[MKP tries Show on CLC lock] Allowed. Field remains visible');
			assert.false(groupField.properties.editable, 'Field remains disabled');
		});

		// 3.4
		test('MKP tries to Hide a CLC Locked field --> Allowed ✅', async function (assert) {
			setProperties(this, await setComponentProperties(this.server, this.store, 1));
			await renderComponent();

			// 0. CLC Locks 'Group' field on page load !!
			let groupField = await FormFields.getDataForField('groupId', true, null, true);
			assert.false(groupField.properties.editable, '[CLC] Group field is Locked (for status=Open), on page load');

			// 1. MKP tries to Hide Group field --> Allowed
			this.marketplaceAdapter.triggerAction('change', 'hide', { field: 'group_id' });
			await settled();
			groupField = await FormFields.getDataForField('groupId', true, null, true);
			assert.true(groupField.properties.hidden, '[MKP tried Hide on CLC lock] Allowed. Field is hidden now');
		});

		// 3.5
		test('MKP tries to SetValue on a CLC Locked field --> Not allowed 🚫', async function (assert) {
			serverConfig.bind(this)({
				overrideFieldConfig: {
					custom_dropdown: { choices: [{ id: 1, value: 'test', label: 'test', display_id: 1 }] }
				}
			});

			setProperties(this, await setComponentProperties(this.server, this.store, 1));
			await renderComponent();

			// 0. CLC Locks 'Group' field on page load !!
			let groupField = await FormFields.getDataForField('groupId', true, null, true);
			assert.false(groupField.properties.editable, '[CLC] Group field is Locked (for status=Open), on page load');
			assert.equal(groupField.selected, 'Database Team', '[CLC] Selected value is present for the field')

			// 1. MKP tries to setValue Group field --> Not allowed
			this.marketplaceAdapter.triggerAction('change', 'setValue', { field: 'groupId', fieldValue: '1' }); // 'Database Team' --> 'Change Team'
			this.marketplaceAdapter.triggerAction('change', 'setValue', { field: 'custom_dropdown', fieldValue: 'test' }); // '' --> 'test'
			await settled();
			groupField = await FormFields.getDataForField('groupId', true, null, true);
			let customDDField = await FormFields.getDataForField('customFields.custom_dropdown', true, null, true);
			assert.equal(groupField.selected, 'Database Team', '[MKP tries SetValue on CLC lock] Not allowed. Selected value remains unchanged');
			assert.false(groupField.properties.editable, 'Field remains disabled');
			assert.equal(customDDField.selected, null, '[MKP tries SetValue on CLC mandate] Not allowed. Selected value remains unchanged');
			assert.false(customDDField.properties.editable, 'Field remains disabled');
		});
	});


	/* ========================================================================================== */


	/**
	 * Case 4 : Mkp actions on a CLC Mandated field
	 *
	 * Allowed Mkp actions : Enable, SetValue, Show
	 * Restricted Mkp actions : Disable, Hide
	 */
	module('Test Mkp actions on CLC Mandated field', function (hooks) {
		hooks.beforeEach(async function () {
			// Create a mock change
			this.server.create('change', 'withRequester', 'withPlannedStartDate', 'withPlannedEndDate', {
				id: 1, summary_status: { id: 1, name: 'Open' }, status: 1,
				state_flow_id: 1, workspace_id: 1, state_traversal: null, group_id: 2, // Database Team
			});
			this.marketplaceAdapter = this.owner.lookup('service:marketplaceAdapter');
		});

		// 4.1
		test('MKP tries to Enable a CLC Mandated field --> Allowed ✅', async function (assert) {
			setProperties(this, await setComponentProperties(this.server, this.store, 1, null, {}));
			await renderComponent();

			// Change Status value from `1` to `2` to trigger CLC mandate
			await FormFields.selectSingleByText('status', 'Planning');

			// 0. CLC Mandates 'Group' field on Status field transition !
			let groupField = await FormFields.getDataForField('groupId', true, null, true);
			assert.true(groupField.properties.required, '[CLC] Group field is Mandated by CLC status transition');
			assert.true(groupField.properties.editable, 'Field is editable');

			// 1. MKP tries to Enable Group field --> Allowed
			this.marketplaceAdapter.triggerAction('change', 'enable', { field: 'group_id' });
			await settled();
			groupField = await FormFields.getDataForField('groupId', true, null, true);
			assert.true(groupField.properties.editable, '[MKP tries Enable on CLC mandate] Allowed. Field remains enabled');
		});

		// 4.2
		test('MKP tries to Disable a CLC Mandated field --> Not allowed 🚫', async function (assert) {
			setProperties(this, await setComponentProperties(this.server, this.store, 1, null, {}));
			await renderComponent();

			// Change Status value from `1` to `2` to trigger CLC mandate
			await FormFields.selectSingleByText('status', 'Planning');

			// 0. CLC Mandates 'Group' field on Status field transition !
			let groupField = await FormFields.getDataForField('groupId', true, null, true);
			assert.true(groupField.properties.required, '[CLC] Group field is Mandated by CLC status transition');
			assert.true(groupField.properties.editable, 'Field is editable');

			// 1. MKP tries to Disable Group field --> Not allowed
			this.marketplaceAdapter.triggerAction('change', 'disable', { field: 'group_id' });
			await settled();
			groupField = await FormFields.getDataForField('groupId', true, null, true);
			assert.true(groupField.properties.editable, '[MKP tries Disable on CLC mandate] Not allowed. Field remains enabled');
		});

		// 4.3
		test('MKP tries to Show a CLC Mandated field --> Allowed ✅', async function (assert) {
			setProperties(this, await setComponentProperties(this.server, this.store, 1, null, {}));
			await renderComponent();

			// Change Status value from `1` to `2` to trigger CLC mandate
			await FormFields.selectSingleByText('status', 'Planning');

			// 0. CLC Mandates 'Group' field on Status field transition !
			let groupField = await FormFields.getDataForField('groupId', true, null, true);
			assert.true(groupField.properties.required, '[CLC] Group field is Mandated by CLC status transition');
			assert.false(groupField.properties.hidden, 'Field is visible');

			// 1. MKP tries to Show Group field --> Allowed
			this.marketplaceAdapter.triggerAction('change', 'show', { field: 'group_id' });
			await settled();
			groupField = await FormFields.getDataForField('groupId', true, null, true);
			assert.false(groupField.properties.hidden, '[MKP tries Show on CLC mandate] Allowed. Field remains visible');
		});

		// 4.4
		test('MKP tries to Hide a CLC Mandated field --> Not allowed 🚫', async function (assert) {
			setProperties(this, await setComponentProperties(this.server, this.store, 1, null, {}));
			await renderComponent();

			// Change Status value from `1` to `2` to trigger CLC mandate
			await FormFields.selectSingleByText('status', 'Planning');

			// 0. CLC Mandates 'Group' field on Status field transition !
			let groupField = await FormFields.getDataForField('groupId', true, null, true);
			assert.true(groupField.properties.required, '[CLC] Group field is Mandated by CLC status transition');
			assert.false(groupField.properties.hidden, 'Field is visible');

			// 1. MKP tries to Hide Group field --> Not allowed
			this.marketplaceAdapter.triggerAction('change', 'hide', { field: 'group_id' });
			await settled();
			groupField = await FormFields.getDataForField('groupId', true, null, true);
			assert.false(groupField.properties.hidden, '[MKP tried Hide on CLC mandate] Not allowed. Field remains visible');
		});

		// 4.5
		test('MKP tries to SetValue on a CLC Mandated field --> Allowed ✅', async function (assert) {
			serverConfig.bind(this)({
				overrideFieldConfig: {
					custom_dropdown: { choices: [{ id: 1, value: 'test', label: 'test', display_id: 1 }] }
				}
			});

			setProperties(this, await setComponentProperties(this.server, this.store, 1, null, {}));
			await renderComponent();

			// Change Status value from `1` to `2` to trigger CLC mandate on Group field
			await FormFields.selectSingleByText('status', 'Planning');

			// 0. CLC Mandates 'Group' field on Status field transition !
			let groupField = await FormFields.getDataForField('groupId', true, null, true);
			assert.true(groupField.properties.required, '[CLC] Group field is Mandated by CLC status transition');
			assert.equal(groupField.selected, 'Database Team', '[CLC] Selected value is present for the field')

			// 1. MKP tries to Enable Group field --> Allowed
			this.marketplaceAdapter.triggerAction('change', 'setValue', { field: 'groupId', fieldValue: '1' }); // 'Database Team' --> 'Change Team'
			this.marketplaceAdapter.triggerAction('change', 'setValue', { field: 'customFields.custom_dropdown', fieldValue: 'test' }); // '' --> 'test'
			await settled();
			groupField = await FormFields.getDataForField('groupId', true, null, true);
			let customDDField = await FormFields.getDataForField('customFields.custom_dropdown', true, null, true);
			assert.equal(groupField.selected, 'Change Team', '[MKP tries SetValue on CLC mandate] Allowed. Selected value changes');
			assert.true(groupField.properties.editable, 'Field remains enabled');
			assert.equal(customDDField.selected, 'test', '[MKP tries SetValue on CLC mandate] Allowed. Selected value changes');
			assert.true(customDDField.properties.editable, 'Field remains enabled');
		});
	 });


	/* ========================================================================================== */


	/**
	 * Case 5 : CLC Lock action on a BR acted field
	 * Allowed BR actions : Hide, Show, Disable, Unmandate
	 * Restricted BR actions: Enable, Mandate - when CLC is locking the field, these actions will be reverted
	 */
	module(`Test CLC Lock action on BR acted field`, function (hooks) {
		hooks.beforeEach(async function () {
			// Create a mock change
			this.server.create('change', 'withRequester', 'withPlannedStartDate', 'withPlannedEndDate', {
				id: 1, summary_status: { id: 1, name: 'Open' }, status: 1, change_type: 4,
				workspace_id: 1, state_traversal: null, group_id: 2, // Database Team
			});
			mockApiWithDelay(this.server, { brDelay: 100 });
		})

		// 5.1
		test('CLC tries to lock a BR Show field  --> Allowed ✅', async function (assert) {
			// BR : Show group
			createBrForGroupAndGetTriggerValue(this.server, 'show', true);
			serverConfig.bind(this)();
			setProperties(this, await setComponentProperties(this.server, this.store, 1));

			await renderComponent();

			// 0. BR tries to Show 'Group' field
			let groupField = await FormFields.getDataForField('groupId', true, null, true);
			assert.false(groupField.properties.hidden, `[BR] tries Show on Group field`);

			createLifecycleData(this.server, this.store, this.model, changeLifecycleTransition[1]);

			// Change type - Emergency to Minor to lock fields
			await FormFields.selectSingleByText('changeType', 'Minor');

			// Field mandatory fields
			await fillMandatoryFields();

			// update property fields
			await PropertyFormConfig.update();

			// 1. CLC locks group field after property update
			groupField = await FormFields.getDataForField('groupId', true, null, true);
			assert.false(groupField.properties.editable, `[CLC] Group field is locked after type update`);
			assert.false(groupField.properties.hidden, `[CLC tries Lock on BR Show] - Field remains visible`);
		});

		// 5.2
		test('CLC tries to lock a BR Hide field  --> Allowed ✅', async function (assert) {
			// BR : Hide group
			createBrForGroupAndGetTriggerValue(this.server, 'hide', true);
			serverConfig.bind(this)();
			setProperties(this, await setComponentProperties(this.server, this.store, 1));

			await renderComponent();

			// 0. BR tries to Hide 'Group' field
			let groupField = await FormFields.getDataForField('groupId', true, null, true);
			assert.true(groupField.properties.hidden, `[BR] tries Hide on Group field`);

			createLifecycleData(this.server, this.store, this.model, changeLifecycleTransition[1]);

			// Change type - Emergency to Minor to lock fields
			await FormFields.selectSingleByText('changeType', 'Minor');

			// Field mandatory fields
			await fillMandatoryFields();

			// update property fields
			await PropertyFormConfig.update();

			// 1. CLC locks group field after property update
			groupField = await FormFields.getDataForField('groupId', true, null, true);
			assert.false(groupField.properties.editable, `[CLC] Group field is locked after type update`);
			assert.true(groupField.properties.hidden, `[CLC tries Lock on BR Hide] - Field remains hidden`);

		});

		// 5.3
		test('CLC tries to lock a BR Enabled field  --> Not allowed 🚫', async function (assert) {
			// BR : Enable group
			createBrForGroupAndGetTriggerValue(this.server, 'enable', true);
			serverConfig.bind(this)();
			setProperties(this, await setComponentProperties(this.server, this.store, 1));

			await renderComponent();

			// 0. BR tries to Enable 'Group' & 'Custom Dropdown' fields
			let groupField = await FormFields.getDataForField('groupId', true, null, true);
			assert.true(groupField.properties.editable, `[BR] tries Enable on Group field`);

			createLifecycleData(this.server, this.store, this.model, changeLifecycleTransition[1]);

			// Change type - Emergency to Minor to lock fields
			await FormFields.selectSingleByText('changeType', 'Minor');

			// Field mandatory fields
			await fillMandatoryFields();

			// update property fields
			await PropertyFormConfig.update();

			// 1. CLC locks group field after property update
			groupField = await FormFields.getDataForField('groupId', true, null, true);
			assert.false(groupField.properties.editable, `[CLC] tries lock on BR Enabled field - Field is disabled`);
		});

		// 5.4
		test('CLC tries to lock a BR Disabled field  --> Allowed ✅', async function (assert) {
			// BR : Disable group
			createBrForGroupAndGetTriggerValue(this.server, 'disable', true);
			serverConfig.bind(this)();
			setProperties(this, await setComponentProperties(this.server, this.store, 1));

			await renderComponent();

			// 0. BR tries to Disable 'Group' & 'Custom Dropdown' fields
			let groupField = await FormFields.getDataForField('groupId', true, null, true);
			assert.false(groupField.properties.editable, `[BR] tries Disable on Group field`);

			createLifecycleData(this.server, this.store, this.model, changeLifecycleTransition[1]);

			// Change type - Emergency to Minor to lock fields
			await FormFields.selectSingleByText('changeType', 'Minor');

			// Field mandatory fields
			await fillMandatoryFields();

			// update property fields
			await PropertyFormConfig.update();

			// 1. CLC locks group field after property update
			groupField = await FormFields.getDataForField('groupId', true, null, true);
			assert.false(groupField.properties.editable, `[CLC] tries lock on BR Disabled field - Field remains disabled`);
		});

		// 5.5
		test('CLC tries to lock a BR Mandated field  --> Not allowed 🚫', async function (assert) {
			// BR : Mandate group
			createBrForGroupAndGetTriggerValue(this.server, 'mandate', true);

			serverConfig.bind(this)({
				overrideFieldConfig: {
					custom_dropdown: { choices: [{ id: 1, value: 'test', label: 'test', display_id: 1 }] }
				}
			});

			setProperties(this, await setComponentProperties(this.server, this.store, 1));

			await renderComponent();

			// 0. BR tries to Mandate 'Group' & 'Custom Dropdown' fields
			let groupField = await FormFields.getDataForField('groupId', true, null, true);
			assert.true(groupField.properties.required, `[BR] tries Mandate on Group field`);

			createLifecycleData(this.server, this.store, this.model, changeLifecycleTransition[1]);

			// Change type - Emergency to Minor to lock fields
			await FormFields.selectSingleByText('changeType', 'Minor');

			// Field mandatory fields
			await fillMandatoryFields();
			await FormFields.selectSingle('customFields.custom_dropdown', 1);

			// update property fields
			await PropertyFormConfig.update();

			// 1. CLC locks group field after property update
			groupField = await FormFields.getDataForField('groupId', true, null, true);
			assert.false(groupField.properties.editable, `[CLC] Group field is locked after type update`);
			assert.false(groupField.properties.required, `[BR] tries Mandate on Group field - Field is un-mandated by CLC`);
		});

		// 5.6
		test('CLC tries to lock a BR UnMandated field  --> Allowed ✅', async function (assert) {
			// BR : UnMandate group
			createBrForGroupAndGetTriggerValue(this.server, 'unmandate', true);
			serverConfig.bind(this)();
			setProperties(this, await setComponentProperties(this.server, this.store, 1));

			await renderComponent();

			// 0. BR tries to UnMandate 'Group' & 'Custom Dropdown' fields
			let groupField = await FormFields.getDataForField('groupId', true, null, true);
			assert.false(groupField.properties.required, `[BR] tries Mandate on Group field`);

			createLifecycleData(this.server, this.store, this.model, changeLifecycleTransition[1]);

			// Change type - Emergency to Minor to lock fields
			await FormFields.selectSingleByText('changeType', 'Minor');

			// Field mandatory fields
			await fillMandatoryFields();

			// update property fields
			await PropertyFormConfig.update();

			// 1. CLC locks group field after property update
			groupField = await FormFields.getDataForField('groupId', true, null, true);
			assert.false(groupField.properties.editable, `[CLC] Group field is locked after type update`);
			assert.false(groupField.properties.required, `[BR] tries Un on Group field - Field remains un-mandated`);
		});

	});


	/* ========================================================================================== */

	/**
	 * Case 6 : CLC Mandate action on a BR acted field
	 *
	 * Allowed BR actions : Show, Enable, Mandate
	 * Restricted BR actions : Disable, Hide, Unmandate - when CLC is mandating the field, these actions will be reverted
	 */
	module(`Test CLC Mandate action on BR acted field`, function (hooks) {
		hooks.beforeEach(async function () {
			// Create a mock change
			this.server.create('change', 'withRequester', 'withPlannedStartDate', 'withPlannedEndDate', {
				id: 1, summary_status: { id: 1, name: 'Open' }, status: 1,
				state_flow_id: 1, workspace_id: 1, state_traversal: null, group_id: 2, // Database Team
			});
			mockApiWithDelay(this.server, { brDelay: 100 });
		});

		// 6.1
		test('CLC tries to mandate a BR Show field --> Allowed ✅', async function(assert) {
			// BR: Show group
			const brTriggerValue = createBrForGroupAndGetTriggerValue(this.server, 'show');
			serverConfig.bind(this)();
			setProperties(this, await setComponentProperties(this.server, this.store, 1, null, {}));
			await renderComponent();

			// 0. BR tries to Show Group field --> Allowed
			await PropertyFormConfig.fillCustomText(brTriggerValue);
			let groupField = await FormFields.getDataForField('groupId', true, null, true);
			assert.false(groupField.properties.hidden, '[BR] tries Show on Group field');

			// Change Status value from `1` to `2` to trigger CLC mandate
			await FormFields.selectSingleByText('status', 'Planning');

			// 1. CLC Mandates 'Group' field on Status field transition !
			groupField = await FormFields.getDataForField('groupId', true, null, true);
			assert.true(groupField.properties.required, '[CLC] Group field is Mandated by CLC status transition');
			assert.false(groupField.properties.hidden, '[CLC tries Mandate on BR Show], Field remains visible');

		});

		// 6.2
		test('CLC tries to mandate a BR Hide field --> Not allowed 🚫', async function(assert) {
			// BR: Show group
			const brTriggerValue = createBrForGroupAndGetTriggerValue(this.server, 'hide');
			serverConfig.bind(this)();
			setProperties(this, await setComponentProperties(this.server, this.store, 1, null, {}));
			await renderComponent();

			// 0. BR tries to Hide Group field --> Allowed
			await PropertyFormConfig.fillCustomText(brTriggerValue);
			let groupField = await FormFields.getDataForField('groupId', true, null, true);
			assert.true(groupField.properties.hidden, '[BR] tries Hide on Group field');

			// Change Status value from `1` to `2` to trigger CLC mandate
			await FormFields.selectSingleByText('status', 'Planning');

			// 1. CLC Mandates 'Group' field on Status field transition !
			groupField = await FormFields.getDataForField('groupId', true, null, true);
			assert.true(groupField.properties.required, '[CLC] Group field is Mandated by CLC status transition');
			assert.false(groupField.properties.hidden, '[CLC tries Mandate on BR Hide], Field is visible');
		});

		// 6.3
		test('CLC tries to mandate a BR Enabled field --> Allowed ✅', async function(assert) {
			// BR: Show group
			const brTriggerValue = createBrForGroupAndGetTriggerValue(this.server, 'enable');
			serverConfig.bind(this)();
			setProperties(this, await setComponentProperties(this.server, this.store, 1, null, {}));
			await renderComponent();

			// 0. BR tries to Enable Group field --> Allowed
			await PropertyFormConfig.fillCustomText(brTriggerValue);
			let groupField = await FormFields.getDataForField('groupId', true, null, true);
			assert.true(groupField.properties.editable, '[BR] tries Enable on Group field');

			// Change Status value from `1` to `2` to trigger CLC mandate
			await FormFields.selectSingleByText('status', 'Planning');

			// 1. CLC Mandates 'Group' field on Status field transition !
			groupField = await FormFields.getDataForField('groupId', true, null, true);
			assert.true(groupField.properties.required, '[CLC] Group field is Mandated by CLC status transition');
			assert.true(groupField.properties.editable, '[CLC tries Mandate on BR Enable], Field remains enabled');
		});

		// 6.4
		test('CLC tries to mandate a BR Disabled field --> Not allowed 🚫', async function(assert) {
			// BR: Show group
			const brTriggerValue = createBrForGroupAndGetTriggerValue(this.server, 'disable');
			serverConfig.bind(this)();
			setProperties(this, await setComponentProperties(this.server, this.store, 1, null, {}));
			await renderComponent();

			// 0. BR tries to Disable Group field --> Allowed
			await PropertyFormConfig.fillCustomText(brTriggerValue);
			let groupField = await FormFields.getDataForField('groupId', true, null, true);
			assert.false(groupField.properties.editable, '[BR] tries Disable on Group field');

			// Change Status value from `1` to `2` to trigger CLC mandate
			await FormFields.selectSingleByText('status', 'Planning');

			// 1. CLC Mandates 'Group' field on Status field transition !
			groupField = await FormFields.getDataForField('groupId', true, null, true);
			assert.true(groupField.properties.required, '[CLC] Group field is Mandated by CLC status transition');
			assert.true(groupField.properties.editable, '[CLC tries Mandate on BR Disable], Field is enabled');
		});

		// 6.5
		test('CLC tries to mandate a BR Mandated field --> Allowed ✅', async function(assert) {
			// BR: Show group
			const brTriggerValue = createBrForGroupAndGetTriggerValue(this.server, 'mandate');
			serverConfig.bind(this)();
			setProperties(this, await setComponentProperties(this.server, this.store, 1, null, {}));
			await renderComponent();

			// 0. BR tries to Mandate Group field --> Allowed
			await PropertyFormConfig.fillCustomText(brTriggerValue);
			let groupField = await FormFields.getDataForField('groupId', true, null, true);
			assert.true(groupField.properties.required, '[BR] tries Mandate on Group field');

			// Change Status value from `1` to `2` to trigger CLC mandate
			await FormFields.selectSingleByText('status', 'Planning');

			// 1. CLC Mandates 'Group' field on Status field transition !
			groupField = await FormFields.getDataForField('groupId', true, null, true);
			assert.true(groupField.properties.required, '[CLC] Group field is Mandated by CLC status transition');
			assert.true(groupField.properties.required, '[CLC tries Mandate on BR Mandate], Field remains Mandatory');
		});

		// 6.6
		test('CLC tries to mandate a BR UnMandated field --> Not allowed 🚫', async function(assert) {
			// BR: Show group
			const brTriggerValue = createBrForGroupAndGetTriggerValue(this.server, 'unmandate');
			serverConfig.bind(this)();
			setProperties(this, await setComponentProperties(this.server, this.store, 1, null, {}));
			await renderComponent();

			// 0. BR tries to UnMandate Group field --> Allowed
			await PropertyFormConfig.fillCustomText(brTriggerValue);
			let groupField = await FormFields.getDataForField('groupId', true, null, true);
			assert.false(groupField.properties.required, '[BR] tries UnMandate on Group field');

			// Change Status value from `1` to `2` to trigger CLC mandate
			await FormFields.selectSingleByText('status', 'Planning');

			// 1. CLC Mandates 'Group' field on Status field transition !
			groupField = await FormFields.getDataForField('groupId', true, null, true);
			assert.true(groupField.properties.required, '[CLC] Group field is Mandated by CLC status transition');
			assert.true(groupField.properties.required, '[CLC tries Mandate on BR UnMandate], Field is Mandatory');
		});
	});


	/* ========================================================================================== */


	/**
	 * Case 7 : CLC Lock action on a MKP acted field
	 * Allowed MKP actions : Show, Hide, Disable, setValue
	 * Restricted MKP actions : Enable - when CLC is locking the field, these actions will be reverted
	 */
	module(`Test CLC Lock action on MKP acted field`, function (hooks) {
		hooks.beforeEach(async function () {
			// Create a mock change
			this.server.create('change', 'withRequester', 'withPlannedStartDate', 'withPlannedEndDate', {
				id: 1, summary_status: { id: 1, name: 'Open' }, status: 1, change_type: 4,
				workspace_id: 1, state_traversal: null, group_id: 2, // Database Team
			});
			this.marketplaceAdapter = this.owner.lookup('service:marketplaceAdapter');
		});

		// 7.1
		test('CLC tries to lock MKP Show field --> Allowed ✅', async function (assert) {

			serverConfig.bind(this)();
			setProperties(this, await setComponentProperties(this.server, this.store, 1));
			await renderComponent();

			// 0. MKP tries to Show Group field --> Not allowed
			this.marketplaceAdapter.triggerAction('change', 'show', { field: 'group_id' });
			await settled();

			let groupField = await FormFields.getDataForField('groupId', true, null, true);
			assert.false(groupField.properties.hidden, '[MKP] tries Show on Group field');

			createLifecycleData(this.server, this.store, this.model, changeLifecycleTransition[1]);

			// Change type - Emergency to Minor to lock fields
			await FormFields.selectSingleByText('changeType', 'Minor');

			// Field mandatory fields
			await fillMandatoryFields();

			// update property fields
			await PropertyFormConfig.update();

			// 1. CLC Locks 'Group' field on page load !!
			groupField = await FormFields.getDataForField('groupId', true, null, true);
			assert.false(groupField.properties.editable, '[CLC] Group field is locked after type update');
			assert.false(groupField.properties.hidden, '[MKP] tries Show on Group field - Fields remains visible');
		});

		// 7.2
		test('CLC tries to lock MKP Hide field --> Allowed ✅', async function (assert) {

			serverConfig.bind(this)();
			setProperties(this, await setComponentProperties(this.server, this.store, 1));
			await renderComponent();

			// 0. MKP tries to Hide Group field --> Not allowed
			this.marketplaceAdapter.triggerAction('change', 'hide', { field: 'group_id' });
			await settled();

			let groupField = await FormFields.getDataForField('groupId', true, null, true);
			assert.true(groupField.properties.hidden, '[MKP] tries Hide on Group field');

			createLifecycleData(this.server, this.store, this.model, changeLifecycleTransition[1]);

			// Change type - Emergency to Minor to lock fields
			await FormFields.selectSingleByText('changeType', 'Minor');

			// Field mandatory fields
			await fillMandatoryFields();

			// update property fields
			await PropertyFormConfig.update();

			// 1. CLC Locks 'Group' field on page load !!
			groupField = await FormFields.getDataForField('groupId', true, null, true);
			assert.false(groupField.properties.editable, '[CLC] Group field is locked after type update');
			assert.true(groupField.properties.hidden, '[MKP] tries Hide on Group field - Fields remains hidden');
		});

		// 7.3
		test('CLC tries to lock MKP Enable field --> Not Allowed 🚫', async function (assert) {

			serverConfig.bind(this)();
			setProperties(this, await setComponentProperties(this.server, this.store, 1));
			await renderComponent();

			// 0. MKP tries to Enable Group field --> Not allowed
			this.marketplaceAdapter.triggerAction('change', 'enable', { field: 'group_id' });
			await settled();

			let groupField = await FormFields.getDataForField('groupId', true, null, true);
			assert.true(groupField.properties.editable, '[MKP] tries Enable on Group field');

			createLifecycleData(this.server, this.store, this.model, changeLifecycleTransition[1]);

			// Change type - Emergency to Minor to lock fields
			await FormFields.selectSingleByText('changeType', 'Minor');

			// Field mandatory fields
			await fillMandatoryFields();

			// update property fields
			await PropertyFormConfig.update();

			// 1. CLC Locks 'Group' field on page load !!
			groupField = await FormFields.getDataForField('groupId', true, null, true);
			assert.false(groupField.properties.editable, '[CLC] Group field is locked after type update - Reverted MKP action');
		});

		// 7.4
		test('CLC tries to lock MKP Disable field --> Allowed ✅', async function (assert) {

			serverConfig.bind(this)();
			setProperties(this, await setComponentProperties(this.server, this.store, 1));
			await renderComponent();

			// 0. MKP tries to Disable Group field --> Not allowed
			this.marketplaceAdapter.triggerAction('change', 'disable', { field: 'group_id' });
			await settled();

			let groupField = await FormFields.getDataForField('groupId', true, null, true);
			assert.false(groupField.properties.editable, '[MKP] tries Disable on Group field');

			createLifecycleData(this.server, this.store, this.model, changeLifecycleTransition[1]);

			// Change type - Emergency to Minor to lock fields
			await FormFields.selectSingleByText('changeType', 'Minor');

			// Field mandatory fields
			await fillMandatoryFields();

			// update property fields
			await PropertyFormConfig.update();

			// 1. CLC Locks 'Group' field on page load !!
			groupField = await FormFields.getDataForField('groupId', true, null, true);
			assert.false(groupField.properties.editable, '[CLC] Group field is locked after type update');
			assert.false(groupField.properties.editable, '[MKP] tries Disable on Group field - Fields remains disabled');
		});

		// 7.5
		test('CLC tries to lock on a MKP SetValue field --> Allowed ✅', async function (assert) {
			serverConfig.bind(this)();
			setProperties(this, await setComponentProperties(this.server, this.store, 1, null, {}));
			await renderComponent();

			// 0. MKP set value on Group field
			this.marketplaceAdapter.triggerAction('change', 'setValue', { field: 'groupId', fieldValue: '1' }); // 'Database Team' --> 'Change Team'
			await settled();

			let groupField = await FormFields.getDataForField('groupId', true, null, true);
			assert.equal(groupField.selected, 'Change Team', '[MKP] tries Set value on Group field');

			createLifecycleData(this.server, this.store, this.model, changeLifecycleTransition[1]);

			// Change type - Emergency to Minor to lock fields
			await FormFields.selectSingleByText('changeType', 'Minor');

			// Field mandatory fields
			await fillMandatoryFields();

			// update property fields
			await PropertyFormConfig.update();

			// 1. CLC Locks 'Group' field on page load !!
			groupField = await FormFields.getDataForField('groupId', true, null, true);
			assert.false(groupField.properties.editable, '[CLC] Group field is locked after type update');
			assert.equal(groupField.selected, 'Change Team', '[MKP] tries Set value on Group field - Field still contains selected value');
		});

	});


	/* ========================================================================================== */


	/**
	 * Case 8 : CLC Mandate action on a MKP acted field
	 *
	 * Allowed MKP actions : Show, Enable, setValue
	 * Restricted MKP actions : Disable, Hide - when CLC is mandating the field, these actions will be reverted
	 */
	module(`Test CLC Mandate action on MKP acted field`, function (hooks) {
		hooks.beforeEach(async function () {
			// Create a mock change
			this.server.create('change', 'withRequester', 'withPlannedStartDate', 'withPlannedEndDate', {
				id: 1, summary_status: { id: 1, name: 'Open' }, status: 1,
				state_flow_id: 1, workspace_id: 1, state_traversal: null, group_id: 2, // Database Team
			});
			this.marketplaceAdapter = this.owner.lookup('service:marketplaceAdapter');
		});

		// 8.1
		test('CLC tries to mandate a MKP Show field --> Allowed ✅', async function (assert) {
			setProperties(this, await setComponentProperties(this.server, this.store, 1, null, {}));
			await renderComponent();

			// 0. MKP tries to Show Group field --> Allowed
			this.marketplaceAdapter.triggerAction('change', 'show', { field: 'group_id' });
			await settled();
			let groupField = await FormFields.getDataForField('groupId', true, null, true);
			assert.false(groupField.properties.hidden, '[MKP tries Show on Group field');

			// Change Status value from `1` to `2` to trigger CLC mandate
			await FormFields.selectSingleByText('status', 'Planning');

			// 1. CLC Mandates 'Group' field on Status field transition !
			groupField = await FormFields.getDataForField('groupId', true, null, true);
			assert.true(groupField.properties.required, '[CLC] Group field is Mandated by CLC status transition');
			assert.false(groupField.properties.hidden, 'Field remains Visible');
		});

		// 8.2
		test('CLC tries to mandate a MKP Hide field --> Not allowed 🚫', async function (assert) {
			setProperties(this, await setComponentProperties(this.server, this.store, 1, null, {}));
			await renderComponent();

			// 0. MKP tries to Hide Group field --> Allowed
			this.marketplaceAdapter.triggerAction('change', 'hide', { field: 'group_id' });
			await settled();
			let groupField = await FormFields.getDataForField('groupId', true, null, true);
			assert.true(groupField.properties.hidden, '[MKP tries Hide on Group field');

			// Change Status value from `1` to `2` to trigger CLC mandate
			await FormFields.selectSingleByText('status', 'Planning');

			// 1. CLC Mandates 'Group' field on Status field transition !
			groupField = await FormFields.getDataForField('groupId', true, null, true);
			assert.true(groupField.properties.required, '[CLC] Group field is Mandated by CLC status transition');
			assert.false(groupField.properties.hidden, '[CLC tries Mandate on MKP Hide] - Field is Visible');
		});

		// 8.3
		test('CLC tries to mandate a MKP Enabled field --> Allowed ✅', async function (assert) {
			setProperties(this, await setComponentProperties(this.server, this.store, 1, null, {}));
			await renderComponent();

			// 0. MKP tries to Enable Group field --> Allowed
			this.marketplaceAdapter.triggerAction('change', 'enable', { field: 'group_id' });
			await settled();
			let groupField = await FormFields.getDataForField('groupId', true, null, true);
			assert.true(groupField.properties.editable, '[MKP tries Enable on Group field');

			// Change Status value from `1` to `2` to trigger CLC mandate
			await FormFields.selectSingleByText('status', 'Planning');

			// 1. CLC Mandates 'Group' field on Status field transition !
			groupField = await FormFields.getDataForField('groupId', true, null, true);
			assert.true(groupField.properties.required, '[CLC] Group field is Mandated by CLC status transition');
			assert.true(groupField.properties.editable, 'Field remains editable');
		});

		// 8.4
		test('CLC tries to mandate a MKP Disabled field --> Not allowed 🚫', async function (assert) {
			setProperties(this, await setComponentProperties(this.server, this.store, 1, null, {}));
			await renderComponent();

			// 0. MKP tries to Disable Group field --> Allowed
			this.marketplaceAdapter.triggerAction('change', 'disable', { field: 'group_id' });
			await settled();
			let groupField = await FormFields.getDataForField('groupId', true, null, true);
			assert.false(groupField.properties.editable, '[MKP tries Disable on Group field');

			// Change Status value from `1` to `2` to trigger CLC mandate
			await FormFields.selectSingleByText('status', 'Planning');

			// 1. CLC Mandates 'Group' field on Status field transition !
			groupField = await FormFields.getDataForField('groupId', true, null, true);
			assert.true(groupField.properties.required, '[CLC] Group field is Mandated by CLC status transition');
			assert.true(groupField.properties.editable, '[CLC tries Mandate on MKP Disable] - Field is editable');
		});

		// 8.5
		test('CLC tries to mandate a MKP SetValue field --> Allowed ✅', async function (assert) {
			serverConfig.bind(this)({
				overrideFieldConfig: {
					custom_dropdown: { choices: [{ id: 1, value: 'test', label: 'test', display_id: 1 }] }
				}
			});

			setProperties(this, await setComponentProperties(this.server, this.store, 1, null, {}));
			await renderComponent();

			// 0. MKP tries to SetValue Group, custom_dropdown field --> Allowed
			this.marketplaceAdapter.triggerAction('change', 'setValue', { field: 'groupId', fieldValue: '1' }); // 'Change Team'
			this.marketplaceAdapter.triggerAction('change', 'setValue', { field: 'customFields.custom_dropdown', fieldValue: 'test' }); // '' --> 'test'
			await settled();

			let groupField = await FormFields.getDataForField('groupId', true, null, true);
			assert.equal(groupField.selected, 'Change Team', '[MKP] Selected value is present for the field')

			// Change Status value from `1` to `2` to trigger CLC mandate
			await FormFields.selectSingleByText('status', 'Planning');

			// 1. CLC Mandates 'Group' field on Status field transition !
			groupField = await FormFields.getDataForField('groupId', true, null, true);
			assert.true(groupField.properties.required, '[CLC] Group field is Mandated by CLC status transition');
			assert.equal(groupField.selected, 'Change Team', '[MKP] Selected value remains');
		});

	});


	/* ========================================================================================== */

	/**
	 * Case 9 : BR tries to SetOption/RemoveOptions on a Status dropdown whose choices(subset) are set by CLC transition.
	 * ! TODO
	 * Expectation: BR should succeed only with values present in the dropdown already, & skip others
	 */
	module(`Test CLC Mandate action on MKP acted field`, function (hooks) {
		hooks.beforeEach(async function () {
			// Create a mock change
			this.server.create('change', 'withRequester', 'withPlannedStartDate', 'withPlannedEndDate', {
				id: 1, summary_status: { id: 1, name: 'Open' }, status: 1,
				state_flow_id: 1, workspace_id: 1, state_traversal: null, group_id: 2, // Database Team
			});

			mockApiWithDelay(this.server, { brDelay: 100 });
		});

		test(`Test BR SetOption on Status dropdown with CLC transition subset choices`, async function (assert) {
			assert.expect();

			// Create BR rules
			this.server.create('business-rule', 'forChangeModule', 'forEditForm', 'asReversible', {
				workspace_id: 1,
				condition_data: {
					all: [{ name: 'priority', value: '2', operator: 'is', evaluate_on: 'current_entity' }]
				},
				action_data: {
					action: [
						{ name: ['status'], property: 'populate', values: [3,4,5] }
					]
				}
			});

			setProperties(this, await setComponentProperties(this.server, this.store, 1));
			await renderComponent();

			let field = this.store.peekAll('change-form-field').find(({ name }) => name === 'status');
			let totalStatusChoices = field.choices;
			assert.ok(totalStatusChoices.length, `Total status field choices count - ${totalStatusChoices.length}`);

			let statusField = await FormFields.getDataForField('status', true);
			assert.ok(statusField.options.length, `Status options count based on CLC transition - ${statusField.options.length}`);

			let clcStatusIds = [1,2,3]
			const clcStatusOptions = totalStatusChoices.filter(({ id }) => clcStatusIds.includes(id)).map(({ value }) => value);

			// Set priority value as Medium
			await FormFields.selectSingle('priority', 2);  //option 1 is index for Medium

			statusField = await FormFields.getDataForField('status', true);
			assert.ok(statusField.options.length, `Status options count after BR execution - ${statusField.options.length}`);

			// Status options after BR set option
			let brStatusOptions = statusField.options;
			brStatusOptions.forEach((option)=> {
				let brOptionInClcTransition = clcStatusOptions.includes(option);
				assert.true(brOptionInClcTransition, `BR set option applies over CLC status transition options - [${option}]`)
			})
		});

		test(`Test BR RemoveOptions on Status dropdown with CLC transition subset choices`, async function (assert) {
			assert.expect();

			// Create BR rules
			this.server.create('business-rule', 'forChangeModule', 'forEditForm', 'asReversible', {
				workspace_id: 1,
				condition_data: {
					all: [{ name: 'priority', value: '2', operator: 'is', evaluate_on: 'current_entity' }]
				},
				action_data: {
					action: [
						{ name: ['status'], property: 'remove', values: [3] }
					]
				}
			});

			setProperties(this, await setComponentProperties(this.server, this.store, 1));
			await renderComponent();

			let field = this.store.peekAll('change-form-field').find(({ name }) => name === 'status');
			let totalStatusChoices = field.choices;
			assert.ok(totalStatusChoices.length, `Total status field choices count - ${totalStatusChoices.length}`);

			let statusField = await FormFields.getDataForField('status', true);
			assert.ok(statusField.options.length, `Status options count based on CLC transition - ${statusField.options.length}`);

			let clcStatusIds = [1,2,3]
			const clcStatusOptions = totalStatusChoices.filter(({ id }) => clcStatusIds.includes(id)).map(({ value }) => value);

			// Set priority value as Medium
			await FormFields.selectSingle('priority', 2);  //option 1 is index for Medium

			statusField = await FormFields.getDataForField('status', true);
			assert.ok(statusField.options.length, `Status options count after BR execution - ${statusField.options.length}`);

			// status options after BR Remove
			let brStatusOptions = statusField.options;
			brStatusOptions.forEach((option)=> {
				let brOptionInClcTransition = clcStatusOptions.includes(option);
				assert.true(brOptionInClcTransition, `BR set option applies over CLC status transition options - [${option}]`)
			})
		})

	});

});
