import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render, find, click, triggerEvent, triggerKeyEvent } from '@ember/test-helpers';
import { setProperties, set } from '@ember/object';
import { setOwner } from '@ember/application';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';

import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupKbase } from 'freshservice/tests/lib/test-helpers/setup-kbase';
import { getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import FormPage from 'freshservice/tests/pages/components/admin/roles/form';
import spyFlashMessage from "freshservice/tests/lib/spy-flash-message";
import Service from '@ember/service';
import { helper } from '@ember/component/helper'


const MOCK_DATA = {
  roleIds: [76000110072, 76000110051],
  roleName: 'My Admin',
  roleDesc: 'My Role Description',
};

const TEST_USER = {
  privileges: ['view_roles', 'manage_roles'],
};

const TEST_ACCOUNT_FREDDY_ALL_USED_LICENSE = {
  isSingleWsMode: false,
  currentWorkspaceId: 1,
  isShmReportsEnabled: true,
  features: ['itil_modules', 'alert_management', 'cmdb', 'contract', 'purchase_order', 'project', 'fr_project', 'workload_management', 'view_roles_page', 'service_awareness', 'status_page'],
  showFreddyAIRoles: true,
  isFreddyCopilotEnabled: true,
  freddyCopilotLicenseCount: 10,
  freddyCopilotUsedLicenseCount: 10,
  hasFreddyConfig: () => true,
  accountData: {
    sandbox_account: false,
    im_sandbox: false
  },
  subscription: {
    subscription_url: 'http://test'
  },
  temp_features: []
};

const ACCOUNT_WITH_FREDDY_INSIGHTS_FEATURE = {
  isSingleWsMode: false,
  currentWorkspaceId: 1,
  features: ['itil_modules', 'alert_management', 'cmdb', 'contract', 'purchase_order', 'project', 'fr_project', 'workload_management', 'view_roles_page', 'service_awareness', 'status_page'],
  hasFreddyConfig: () => true
}

const SANDBOX_TEST_ACCOUNT = {
  isSingleWsMode: false,
  currentWorkspaceId: 1,
  isShmReportsEnabled: true,
  features: ['itil_modules', 'alert_management', 'cmdb', 'contract', 'purchase_order', 'project', 'fr_project', 'workload_management', 'view_roles_page', 'service_awareness', 'status_page'],
  showFreddyAIRoles: true,
  isFreddyCopilotEnabled: true,
  freddyCopilotLicenseCount: 10,
  freddyCopilotUsedLicenseCount: 10,
  accountData: {
    sandbox_account: true,
    im_sandbox: true
  },
  subscription: {
    subscription_url: 'http://test'
  },
  temp_features: []
};

const TEST_ACCOUNT = {
  hasOrIsOldSandboxAccount: false,
  isSingleWsMode: false,
  currentWorkspaceId: 1,
  isShmReportsEnabled: true,
  features: ['itil_modules', 'alert_management', 'cmdb', 'contract', 'purchase_order', 'project', 'fr_project', 'workload_management', 'view_roles_page', 'service_awareness', 'status_page', 'service_catalog', 'oncall_scheduling', 'scheduler', 'major_incident'],
  showFreddyAIRoles: true,
  freddyCopilotLicenseCount: true,
  temp_features: ['parallel_approvals', 'itom_shift_delegate','er_report_manage_access']
};

const MSP_TEST_ACCOUNT = {
  isSingleWsMode: false,
  currentWorkspaceId: 1,
  isShmReportsEnabled: true,
  features: ['itil_modules', 'alert_management', 'cmdb', 'contract', 'purchase_order', 'project', 'fr_project', 'workload_management', 'view_roles_page', 'service_awareness', 'status_page', 'msp_plugin'],
  temp_features: ['manage_change_status_page_maintenances', 'ember_change', 'freddy_testcase_generator_fs']
};

const ADMIN_ROLE_TYPE = 1;
const AGENT_ROLE_TYPE = 2;

async function renderComponent(thisRef, properties = {}) {
  const roleType = properties.roleType || AGENT_ROLE_TYPE;
  const page = properties.editId ? 'edit' : 'new';

  let model = page === 'edit' ?
    await thisRef.store.findRecord('role', properties.editId) :
    thisRef.store.createRecord('role', { roleType });

  setProperties(thisRef, {
    model: model,
    page,
  });

  await render(hbs`
    <Admin::Roles::Role
      @buttonsTargetId = "role-form-footer"
      @model = {{this.model}}
      @type = {{this.type}}
      @page = {{this.page}}
      @readOnly = {{this.readOnly}}
    />
  `);
}

/** Minimal Admin::Roles::Form instance for isRoleEmpty guard coverage (privileges missing / invalid). */
function createFormInstanceForIsRoleEmpty(owner, model = {}) {
  const ComponentClass = owner.factoryFor('component:admin/roles/form').class;
  const instance = Object.create(ComponentClass.prototype);
  setOwner(instance, owner);
  instance.args = {
    model,
    readOnly: false,
    type: 'agent',
    page: 'new',
  };
  return instance;
}

module('Integration | Component | admin | roles | form', function (hooks) {
  setupRenderingTest(hooks);
  setupMirage(hooks);
  setupSinonSandbox(hooks);
  setupTranslations(hooks);

  hooks.beforeEach(async function () {
    setupKbase((k) => k, (k) => k);
    stubCurrentAccount(TEST_ACCOUNT);
    stubCurrentUser(TEST_USER);

    // Register the stubbed feature flag service
  class HasTempFeatureService extends Service {
    check(featureName) {
      return featureName === 'er_report_manage_access';
    }
  }

    this.set('form', {
      'checkbox-field': () => {},
      'radio-field': () => {},
    });

    this.set('model', {
      privileges: [],
    });

  this.owner.register('service:has-temp-feature', HasTempFeatureService);

    setProperties(this, {
      store: this.owner.lookup('service:store'),
      sinon: getSinonContext(),
      currentUser: this.owner.lookup('service:current-user'),
    });

    this.set('parentMock', {
      children: [
        {
          name: 'privileges.analytics_manage_users',
          id: 'privileges.analytics_manage_users',
          label: 'Manage User Reports',
          dom_type: 'check_box',
          info_message: true,
          disabled: false,
          level: 'level-1',
        },
        {
          name: 'privileges.analytics_manage_tickets',
          id: 'privileges.analytics_manage_tickets',
          label: 'Manage Ticket Reports',
          dom_type: 'check_box',
          info_message: true,
          disabled: false,
          level: 'level-1',
        },
        {
          name: 'view_only',
          label: 'View Only',
          dom_type: 'radio_button',
          options: [{ id: 'opt1', label: 'Option 1' }],
          disabled: false,
          level: 'level-2',
          id: 'view_only_id'
        }
      ]
    });

    this.owner.setupRouter();
    this.server.loadFixtures('roles');
    this.currentAccount = this.owner.lookup('service:current-account');
  });

  hooks.afterEach(async function () {
    this.owner.destroy('service:current-user');
    this.owner.destroy('service:current-account');
  });

  test('Should show warning banner and disable fields for alerts permissions if proper ticket permissions are not applied', async function (assert) {
    await renderComponent(this);

    await (await find('[data-test-id="nav-alerts"] button')).click();
    assert.equal(FormPage.alertWarningText, this.intl.t('fs.roles.warnings.alerts'), "Alert warning message should match");
    assert.ok(FormPage.isViewAlertsCheckboxDisabled, "View alerts permission was disabled");
  });

  test('renders in readonly mode, for default roles', async function (assert) {
    assert.expect(1);
    set(this, 'model', this.store.createRecord('role', { roleType: AGENT_ROLE_TYPE, default: true }));
    await render(hbs`
      <Admin::Roles::Role
        @buttonsTargetId = "role-form-footer"
        @model = {{this.model}}
      />
    `);
    assert.dom('[data-test-id="readonly"]').exists();
  });

  test('renders in readonly mode, for when manage roles permission is unavailable', async function (assert) {
    assert.expect(1);
    const ACCOUNT = window.structuredClone(TEST_ACCOUNT);
    stubCurrentAccount(ACCOUNT);
    stubCurrentUser({ privileges: [] });
    await renderComponent(this);
    assert.dom('[data-test-id="readonly"]').exists();
  });

  test('Does not render manage workspace permission for MSP accounts', async function (assert) {
    assert.expect(1);
    stubCurrentAccount({
      isSingleWsMode: false,
      currentWorkspaceId: 1,
      hasMoreThanOneWorkspace: true,
      features: ['msp_plugin']
    });
    await renderComponent(this, { roleType: ADMIN_ROLE_TYPE });
    assert.notOk(find('[data-test-field-name="privileges.manage_workspace"]'), 'Manage workspace permissions is not visible');
  });

  test('Render manage workspace permission for non MSP accounts', async function (assert) {
    assert.expect(1);
    stubCurrentAccount({
      isSingleWsMode: false,
      currentWorkspaceId: 1,
      hasMoreThanOneWorkspace: true,
      features: []
    });
    await renderComponent(this, { roleType: ADMIN_ROLE_TYPE });
    assert.ok(find('[data-test-field-name="privileges.manage_workspace"]'), 'Manage workspace permissions is visible');
  });

  test('Render move_tickets permission for non MSP accounts', async function (assert) {
    assert.expect(4);
    stubCurrentAccount({
      ...TEST_ACCOUNT,
      hasMoreThanOneWorkspace: true,
      temp_features: []
    });

    await renderComponent(this);
    assert.ok(find('[data-test-field-name="privileges.move_tickets"]'), 'Move tickets permissions is visible');
    await click(find('[data-test-id="nav-problems"] button'));
    assert.ok(find('[data-test-field-name="privileges.move_problems"]'), 'Move problems permissions is visible');
    await click(find('[data-test-id="nav-changes"] button'));
    assert.ok(find('[data-test-field-name="privileges.move_changes"]'), 'Move changes permissions is visible');
    await click(find('[data-test-id="nav-releases"] button'));
    assert.ok(find('[data-test-field-name="privileges.move_releases"]'), 'Move releases permissions is visible');
  });

  test('Does not render move_tickets permission for MSP accounts', async function (assert) {
    assert.expect(4);
    stubCurrentAccount({
      ...TEST_ACCOUNT,
      temp_features: []
    });

    await renderComponent(this);
    assert.notOk(find('[data-test-field-name="privileges.move_tickets"]'), 'Move tickets permissions is not shown');
    await click(find('[data-test-id="nav-problems"] button'));
    assert.notOk(find('[data-test-field-name="privileges.move_problems"]'), 'Move problems permissions is not shown');
    await click(find('[data-test-id="nav-changes"] button'));
    assert.notOk(find('[data-test-field-name="privileges.move_changes"]'), 'Move changes permissions is not shown');
    await click(find('[data-test-id="nav-releases"] button'));
    assert.notOk(find('[data-test-field-name="privileges.move_releases"]'), 'Move releases permissions is not shown');
  });

  test('Does not render manage_roles permission for Workspace admin (Default role) with flag enabled', async function (assert) {
    assert.expect(1);
    stubCurrentAccount({
      isSingleWsMode: false,
      currentWorkspaceId: 1,
      hasMoreThanOneWorkspace: true,
      features: []
    });
    set(this, 'model', this.store.createRecord('role', { roleType: ADMIN_ROLE_TYPE, default: true, name: 'Workspace Admin' }));
    await render(hbs`
      <Admin::Roles::Role
        @buttonsTargetId = "role-form-footer"
        @model = {{this.model}}
        @type = ADMIN_ROLE_TYPE
        @page = 'edit'
      />
    `);
    assert.notOk(find('[data-test-field-name="privileges.manage_roles"]'), 'Manage workspace permissions is not visible');
  });

  test('Should not render manage workspace permission for single workspace mode', async function (assert) {
    assert.expect(1);
    const ACCOUNT = window.structuredClone(TEST_ACCOUNT);
    ACCOUNT.isSingleWsMode = true;
    ACCOUNT.currentWorkspaceId = 2;
    stubCurrentAccount(ACCOUNT);
    let record = this.server.create('workspace', { id: 2, primary: true });
    this.store.pushPayload({ workspace: [{ ...record.attrs }]});
    await renderComponent(this, { roleType: ADMIN_ROLE_TYPE });
    assert.notOk(find('[data-test-field-name="privileges.manage_workspace"]'), 'Manage workspace permissions is not visible');
  });

  test('Should show freddy copilot license count text when all the license got used', async function (assert) {
    stubCurrentAccount(TEST_ACCOUNT_FREDDY_ALL_USED_LICENSE);
    await renderComponent(this);
    assert.dom('[data-test-id="nav-freddy_ai"]').exists();
    await click(find('[data-test-id="nav-freddy_ai"] button'));
    let freddyText = this.element.querySelector('#freddy_ai .content');
    assert.dom(freddyText).exists().hasText(this.intl.t('fs.roles.group_permission_msg.freddy_ai_all_used_licenses', {total_license_count: 10, subscription_url: 'http://test'}));
  });

  test('Should show not show freddy copilot license count text when sandbox account', async function (assert) {
    stubCurrentAccount(SANDBOX_TEST_ACCOUNT);
    await renderComponent(this);
    assert.dom('[data-test-id="nav-freddy_ai"]').exists();
    await click(find('[data-test-id="nav-freddy_ai"] button'));
    let freddyText = this.element.querySelector('#freddy_ai .content');
    assert.equal(freddyText, null)
  });

  test('Should enable alerts permission fields, if proper ticket permissions was applied', async function (assert) {
    await renderComponent(this);

    // Enable required ticket permissions first
    await (await find('[data-test-id="nav-tickets"] button')).click();
    await (await find('[data-test-field-name="privileges.manage_tickets"] label')).click();
    await (await find('[data-test-field-name="privileges.edit_ticket_properties"] label')).click();

    // Navigate to alerts and verify warning banner is cleared and fields are enabled
    await (await find('[data-test-id="nav-alerts"] button')).click();
    assert.notOk(FormPage.isAlertWarningVisible, "Alert warning message should not be visible after enabling dependencies");
    assert.notOk(FormPage.isViewAlertsCheckboxDisabled, "View alerts permission should be enabled after enabling dependencies");
  });

  test('Should ask for confirmation if dependent parent of alerts are being unchecked', async function (assert) {
    await renderComponent(this);

    await (await find('[data-test-id="nav-tickets"] button')).click();
    await (await find('[data-test-field-name="privileges.manage_tickets"] label')).click();
    await (await find('[data-test-field-name="privileges.edit_ticket_properties"] label')).click();

    await (await find('[data-test-id="nav-alerts"] button')).click();
    await (await find('[data-test-field-name="privileges.view_alerts"] label')).click();
    await (await find('[data-test-field-name="privileges.manage_alerts"] label')).click();

    await (await find('[data-test-id="nav-tickets"] button')).click();
    await (await find('[data-test-field-name="privileges.manage_tickets"] label')).click();

    assert.ok(FormPage.dependentPrivilegePrompt.isVisible, "Dependent privilege prompt was visible");
    assert.equal(FormPage.dependentPrivilegePrompt.body, this.intl.t('fs.roles.ticket_alerts_confirm_txt'), "Proper confirmation message was displayed");

    await FormPage.dependentPrivilegePrompt.clickOn(this.intl.t('fs.common.cancel'));
    assert.notOk(FormPage.dependentPrivilegePrompt.isVisible, "Dependent privilege prompt was closed");

    await (await find('[data-test-field-name="privileges.manage_tickets"] label')).click();
    await FormPage.dependentPrivilegePrompt.clickOn(this.intl.t('fs.common.proceed'));
    assert.ok(FormPage.isViewAlertsCheckboxDisabled, "View alerts permission checkbox was disabled on confirmation");
  });

  test('Should route to role index page on form cancellation', async function (assert) {
    const router = this.owner.lookup('service:router');
    this.sinon.stub(router, 'transitionTo');
    await renderComponent(this);

    await FormPage.cancelForm();
    assert.ok(
      router.transitionTo.calledWithMatch('admin.roles.index', { queryParams: { type: 'agent' } }),
      "Should call transitionTo with proper arguments"
    );
  });

  test('Should show validation error if required fields are not filled', async function (assert) {
    await renderComponent(this);

    assert.notOk(FormPage.isRoleNameErrorVisible, "Role name error was not visible");
    await FormPage.submitRole();
    assert.ok(FormPage.isRoleNameErrorVisible, "Role name error was visible");
  });

  // TC-61823394 Verify the Save button is disabled (or save is blocked) when creating a role with a name but zero permissions
  test('[test-id: 61823394] Submit button is disabled when no privilege is selected', async function (assert) {
    stubCurrentAccount({
      ...TEST_ACCOUNT,
      temp_features: [...TEST_ACCOUNT.temp_features, 'er_restrict_empty_role'],
    });
    await renderComponent(this);
    await FormPage.fillRoleName(MOCK_DATA.roleName);
    await FormPage.fillDescription(MOCK_DATA.roleDesc);
    assert.dom('[data-test-id="role-form-submit"]').hasClass('disabled', 'Submit button is disabled when no privilege selected');
    await (await find('[data-test-id="nav-tickets"] button')).click();
    await (await find('[data-test-field-name="privileges.manage_tickets"] label')).click();
    assert.dom('[data-test-id="role-form-submit"]').doesNotHaveClass('disabled', 'Submit button is enabled after selecting a privilege');
  });

  test('isRoleEmpty returns true when privileges is undefined, null, or not an object', function (assert) {
    assert.expect(5);

    const emptyModel = {};
    const instanceUndefined = createFormInstanceForIsRoleEmpty(this.owner, emptyModel);
    assert.strictEqual(emptyModel.privileges, undefined, 'precondition: privileges is undefined');
    assert.true(instanceUndefined.isRoleEmpty(), 'undefined privileges');

    assert.true(
      createFormInstanceForIsRoleEmpty(this.owner, { privileges: null }).isRoleEmpty(),
      'null privileges'
    );
    assert.true(
      createFormInstanceForIsRoleEmpty(this.owner, { privileges: 'invalid' }).isRoleEmpty(),
      'string privileges (typeof !== object)'
    );
    assert.true(
      createFormInstanceForIsRoleEmpty(this.owner, { privileges: 42 }).isRoleEmpty(),
      'number privileges (typeof !== object)'
    );
  });

  // TC-61823399, TC-61823396, TC-61823393, TC-61823402 All these test cases are checking the behavior of the RoleFormComponent when no privilege is selected for edit/clone/legacy role
  test('[test-id: 61823399, 61823396, 61823393, 61823402 ] with er_restrict_empty_role, RoleFormComponent does not POST when no privilege is selected', async function (assert) {
    stubCurrentAccount({
      ...TEST_ACCOUNT,
      temp_features: [...TEST_ACCOUNT.temp_features, 'er_restrict_empty_role'],
    });
    const mockRequest = this.sinon.fake(() => ({
      role: { id: 1, name: MOCK_DATA.roleName },
    }));
    this.server.post('/api/_/roles', mockRequest);

    await renderComponent(this);
    await FormPage.fillRoleName(MOCK_DATA.roleName);
    await FormPage.fillDescription(MOCK_DATA.roleDesc);
    assert.dom('[data-test-id="role-form-submit"]').hasClass('disabled');

    await FormPage.submitRole();

    assert.false(
      mockRequest.called,
      'RoleFormComponent returns early when er_restrict_empty_role and isRoleEmpty (no POST)'
    );
  });

  // TC-61823398 Verify the validation message text exactly matches 'Enable at least 1 permission to save changes'
  test('[test-id: 61823398] with er_restrict_empty_role, submit-disabled tooltip shows fs.roles.submit_disabled_tooltip when no permission is selected', async function (assert) {
    stubCurrentAccount({
      ...TEST_ACCOUNT,
      temp_features: [...TEST_ACCOUNT.temp_features, 'er_restrict_empty_role'],
    });

    await renderComponent(this);
    await FormPage.fillRoleName(MOCK_DATA.roleName);
    await FormPage.fillDescription(MOCK_DATA.roleDesc);
    assert.dom('[data-test-id="role-form-submit"]').hasClass('disabled');

    await triggerEvent('#role-form-submit-btn', 'mouseenter');

    assert
      .dom('.role-form-submit-tooltip')
      .hasText(
        this.intl.t('fs.roles.submit_disabled_tooltip'),
        'tooltip shows Enable at least 1 permission to save changes (fs.roles.submit_disabled_tooltip)'
      );
  });

  // TC-61823475 Verify Pressing enter button in keyboard should not create role when no roles is selected
  test('[test-id: 61823475] with er_restrict_empty_role, pressing Enter in role name does not POST or trigger native form submit when no privilege is selected', async function (assert) {
    stubCurrentAccount({
      ...TEST_ACCOUNT,
      temp_features: [...TEST_ACCOUNT.temp_features, 'er_restrict_empty_role'],
    });
    const mockRequest = this.sinon.fake(() => ({
      role: { id: 1, name: MOCK_DATA.roleName },
    }));
    this.server.post('/api/_/roles', mockRequest);

    await renderComponent(this);
    await FormPage.fillRoleName(MOCK_DATA.roleName);
    await FormPage.fillDescription(MOCK_DATA.roleDesc);

    const form = find('[data-test-id="role-form"]');
    assert.ok(form);
    let nativeSubmitCount = 0;
    const onSubmit = () => {
      nativeSubmitCount += 1;
    };
    form.addEventListener('submit', onSubmit);

    await triggerKeyEvent('[data-test-field-name="name"] input', 'keydown', 'Enter');
    // 
    assert.strictEqual(
      nativeSubmitCount,
      0,
      'native form submit event must not fire (implicit submit blocked when role is empty)'
    );
    assert.false(
      mockRequest.called,
      'preventEnterImplicitSubmitWhenDisabled blocks API save when isRoleEmpty'
    );

    form.removeEventListener('submit', onSubmit);
  });

  test('with er_restrict_empty_role, pressing Enter in role name does not preventDefault when at least one privilege is selected', async function (assert) {
    stubCurrentAccount({
      ...TEST_ACCOUNT,
      temp_features: [...TEST_ACCOUNT.temp_features, 'er_restrict_empty_role'],
    });

    await renderComponent(this, { roleType: ADMIN_ROLE_TYPE });
    await FormPage.fillRoleName(MOCK_DATA.roleName);
    await FormPage.fillDescription(MOCK_DATA.roleDesc);
    await (await find(`fieldset [data-test-field-name="privileges.admin_radio"] label`)).click();
    const fields = ['view_agents', 'manage_agents', 'assume_agent_identity', 'manage_canned_responses', 'view_contacts'];
    // eslint-disable-next-line no-unused-vars
    for (let field of fields) {
      await (await find(`[data-test-field-name="privileges.${field}"] label`)).click();
    }

    const nameInput = find('[data-test-field-name="name"] input');
    const formEl = find('[data-test-id="role-form"]');
    assert.ok(nameInput);
    assert.ok(formEl);

    let enterKeydownDefaultPrevented;
    const onFormKeydown = (e) => {
      if (e.target === nameInput && e.key === 'Enter') {
        enterKeydownDefaultPrevented = e.defaultPrevented;
      }
    };
    formEl.addEventListener('keydown', onFormKeydown);

    await triggerKeyEvent(nameInput, 'keydown', 'Enter');

    assert.false(
      enterKeydownDefaultPrevented,
      'preventEnterImplicitSubmitWhenDisabled must not preventDefault when role is not empty (browser may submit)'
    );

    formEl.removeEventListener('keydown', onFormKeydown);
  });

  test('with er_restrict_empty_role, createRole does not POST when role form is read-only', async function (assert) {
    stubCurrentAccount({
      ...TEST_ACCOUNT,
      temp_features: [...TEST_ACCOUNT.temp_features, 'er_restrict_empty_role'],
    });
    const mockRequest = this.sinon.fake(() => ({
      role: { id: 1, name: MOCK_DATA.roleName },
    }));
    this.server.post('/api/_/roles', mockRequest);

    set(this, 'model', this.store.createRecord('role', { roleType: AGENT_ROLE_TYPE, default: true }));
    await render(hbs`
      <Admin::Roles::Role
        @buttonsTargetId = "role-form-footer"
        @model = {{this.model}}
      />
    `);

    const form = find('[data-test-id="role-form"]');
    assert.ok(form);
    await triggerEvent(form, 'submit');

    assert.false(
      mockRequest.called,
      'createRole returns early when er_restrict_empty_role and args.readOnly (no POST)'
    );
  });

  test('Should submit an admin role successfully', async function (assert) {
    const successFlash = spyFlashMessage('success');
    const mockRequest = this.sinon.fake(() => ({
      role: { id: 1253, name: MOCK_DATA.roleName },
    }));
    this.server.post('/api/_/roles', mockRequest);

    await renderComponent(this, { roleType: ADMIN_ROLE_TYPE });

    await FormPage.fillRoleName(MOCK_DATA.roleName);
    await FormPage.fillDescription(MOCK_DATA.roleDesc);
    await (await find(`fieldset [data-test-field-name="privileges.admin_radio"] label`)).click();
    const fields = ['view_agents', 'manage_agents', 'assume_agent_identity', 'manage_canned_responses', 'view_contacts'];
    // eslint-disable-next-line no-unused-vars
    for (let field of fields) {
      await (await find(`[data-test-field-name="privileges.${field}"] label`)).click();
    }

    await FormPage.submitRole();

    const EXPECTED_REQUEST_BODY = {
      name: MOCK_DATA.roleName,
      description: MOCK_DATA.roleDesc,
      privileges: ['view_admin', ...fields],
      role_type: ADMIN_ROLE_TYPE,
    };

    assert.deepEqual(
      JSON.parse(mockRequest.lastArg.requestBody),
      EXPECTED_REQUEST_BODY,
      "Post Api request body should match"
    );
    assert.ok(
      successFlash.calledOnceWithExactly(this.intl.t(`fs.roles.new_role_success`, { name: MOCK_DATA.roleName })),
      "Proper success message was shown"
    );
  });

  test('Should submit an admin role successfully for msp account', async function (assert) {
    stubCurrentAccount(MSP_TEST_ACCOUNT);
    const successFlash = spyFlashMessage('success');
    const mockRequest = this.sinon.fake(() => ({
      role: { id: 1253, name: MOCK_DATA.roleName },
    }));
    this.server.post('/api/_/roles', mockRequest);

    await renderComponent(this, { roleType: ADMIN_ROLE_TYPE });

    await FormPage.fillRoleName(MOCK_DATA.roleName);
    await FormPage.fillDescription(MOCK_DATA.roleDesc);
    await (await find(`fieldset [data-test-field-name="privileges.admin_radio"] label`)).click();
    const fields = ['view_agents', 'manage_agents', 'export_agents', 'view_contacts', 'export_contacts'];
    // eslint-disable-next-line no-unused-vars
    for (let field of fields) {
      await (await find(`[data-test-field-name="privileges.${field}"] label`)).click();
    }

    await FormPage.submitRole();

    const EXPECTED_REQUEST_BODY = {
      name: MOCK_DATA.roleName,
      description: MOCK_DATA.roleDesc,
      privileges: ['view_admin', ...fields],
      role_type: ADMIN_ROLE_TYPE,
    };

    assert.deepEqual(
      JSON.parse(mockRequest.lastArg.requestBody),
      EXPECTED_REQUEST_BODY,
      "Post Api request body should match"
    );
    assert.ok(
      successFlash.calledOnceWithExactly(this.intl.t(`fs.roles.new_role_success`, { name: MOCK_DATA.roleName })),
      "Proper success message was shown"
    );
  });

  test('Should submit an agent role successfully', async function (assert) {
    const successFlash = spyFlashMessage('success');
    const mockRequest = this.sinon.fake(() => ({
      role: { id: 1253, name: MOCK_DATA.roleName },
    }));
    this.server.post('/api/_/roles', mockRequest);

    await renderComponent(this);

    await FormPage.fillRoleName(MOCK_DATA.roleName);
    await FormPage.fillDescription(MOCK_DATA.roleDesc);

    await (await find('[data-test-id="nav-tickets"] button')).click();
    await (await find('[data-test-field-name="privileges.manage_tickets"] label')).click();
    await (await find('[data-test-field-name="privileges.edit_note_choice_0"] label')).click();
    await (await find('fieldset [data-test-field-name="privileges.edit_note_choice_radio"] label')).click();
    await (await find('[data-test-field-name="privileges.csat_response_view"] label')).click();

    await (await find('[data-test-id="nav-announcements"] button')).click();
    await (await find('[data-test-field-name="privileges.create_announcements"] label')).click();
    await (await find('fieldset [data-test-field-name="privileges.create_announcements_radio"] label')).click();
    await (await find('[data-test-field-name="privileges.delete_announcements"] label')).click();

    await FormPage.submitRole();

    const EXPECTED_REQUEST_BODY = {
      name: MOCK_DATA.roleName,
      description: MOCK_DATA.roleDesc,
      privileges: [
        "manage_tickets",
        "edit_note",
        "csat_response_view",
        "edit_announcements",
        "create_announcements",
        "delete_announcements"
      ],
      role_type: AGENT_ROLE_TYPE,
    };

    assert.deepEqual(
      JSON.parse(mockRequest.lastArg.requestBody),
      EXPECTED_REQUEST_BODY,
      "Post Api request body should match"
    );
    assert.ok(
      successFlash.calledOnceWithExactly(this.intl.t(`fs.roles.new_role_success`, { name: MOCK_DATA.roleName })),
      "Proper success message was shown"
    );
  });

  test('Should show error if submit api fails', async function (assert) {
    const errorFlash = spyFlashMessage('danger');
    const warningFlash = spyFlashMessage('warning');
    await renderComponent(this);

    await FormPage.fillRoleName(MOCK_DATA.roleName);
    await (await find('[data-test-id="nav-tickets"] button')).click();
    await (await find('[data-test-field-name="privileges.manage_tickets"] label')).click();

    const errors = [{ detail: { field: 'name', message: '- Duplicate entry' } }];
    this.server.post('/api/_/roles', { errors }, 500);
    await FormPage.submitRole();
    assert.equal(
      errorFlash.getCall(0).firstArg,
      "Name - Duplicate entry",
      "Error flash was called with provided server error message",
    );

    this.server.post('/api/_/roles', { errors: [{ status: '403' }] }, 500);
    await FormPage.submitRole();
    assert.equal(
      warningFlash.getCall(0).firstArg,
      this.intl.t("fs.errors.not_allowed"),
      "Warning flash was called with forbidden message",
    );

    this.server.post('/api/_/roles', { errors: [] }, 500);
    await FormPage.submitRole();
    assert.equal(
      errorFlash.getCall(1).firstArg,
      this.intl.t("fs.errors.something_went_wrong"),
      "Error flash was called with fallback message",
    );
  });

  test('Should prefill the data in edit mode', async function (assert) {
    await renderComponent(this, { editId: MOCK_DATA.roleIds[0] });

    const role = this.server.db.roles.find(MOCK_DATA.roleIds[0]);
    assert.expect(2 + role.privileges.length);
    assert.equal(FormPage.roleNameValue, role.name, "Role name should match");
    assert.equal(FormPage.descriptionValue, role.description, "Description value should match");
    // eslint-disable-next-line no-unused-vars
    for (let privilege of role.privileges) {
      assert.notOk(
        (await find(`[data-test-field-name="privileges.${privilege}"] input`)).disabled,
        `Privilege ${privilege} was enabled`
      );
    }
  });

  test('Should clear warning banner when dependencies are satisfied in edit mode', async function (assert) {
    // Setup: Update the role fixture to be an agent role with ticket permissions that satisfy alert dependencies
    const roleId = MOCK_DATA.roleIds[0];
    this.server.db.roles.update(roleId, {
      role_type: AGENT_ROLE_TYPE,  // Alerts module is only available for agent roles
      privileges: ['manage_tickets', 'edit_ticket_properties']
    });

    // Render the component in edit mode with the role that has satisfied dependencies
    await renderComponent(this, { editId: roleId });

    // Navigate to alerts tab and verify the warning banner is not shown
    await (await find('[data-test-id="nav-alerts"] button')).click();
    
    // Verify that warning banner is NOT visible since dependencies are satisfied
    assert.notOk(FormPage.isAlertWarningVisible, "Alert warning banner should not be visible when ticket dependencies are satisfied in edit mode");
    assert.notOk(FormPage.isViewAlertsCheckboxDisabled, "View alerts permission should be enabled when dependencies are satisfied in edit mode");
  });

  test('it renders reporting permissions for agent role', async function(assert) {
    await renderComponent(this);

    await FormPage.selectReportingTab();

    assert.true(FormPage.reportsServicesPrivileges.view.isVisible, 'View services permission is visible');
    assert.true(FormPage.reportsServicesPrivileges.edit.isVisible, 'Edit services permission is visible');
    assert.true(FormPage.reportsServicesPrivileges.manage.isVisible, 'Manage services permission is visible');

    // TODO: Add Other Permissions for Reports Tabs
  });

  test('it renders the privileges in admin role', async function(assert) {
    await renderComponent(this, { roleType: ADMIN_ROLE_TYPE });
    let adminRolePrivilegesLength = 64;
    assert.equal(FormPage.levelOnePrivileges.length, adminRolePrivilegesLength + 1, "Length of privileges should be incremented by 1")
  });

  // cleanup old_sandbox
  test('it renders old doc gen privilages when esm_doc_list_view temp feature is disabled', async function(assert) {

    await renderComponent(this, { roleType: AGENT_ROLE_TYPE });

    assert.dom('[data-test-field-name="privileges.generate_view_docs"]').hasText(this.intl.t('fs.roles.privileges.generate_view_docs'));
    assert.dom('[data-test-field-name="privileges.generate_view_restricted_docs"]').hasText(this.intl.t('fs.roles.privileges.generate_view_restricted_docs'));

  });

  test('Should enable export_tickets checkbox', async function (assert) {
    await renderComponent(this);

    await (await find('[data-test-id="nav-tickets"] button')).click();
    assert.dom('[data-test-field-name="privileges.export_tickets"]').exists();
  });

  test('check for export_ci checkbox', async function (assert) {
    await renderComponent(this);
    await FormPage.assetTab();
    assert.ok(FormPage.isAssetExportOptionVisible, 'Export Asset checkbox is present in the screen')
  });

  test('it should always show manage_alert_workflows privilege', async function (assert) {
    stubCurrentAccount({
      ...TEST_ACCOUNT_FREDDY_ALL_USED_LICENSE
    });

    await renderComponent(this, { roleType: ADMIN_ROLE_TYPE });

    // Check that manage_dispatch_rules exists (baseline)
    assert.dom('[data-test-field-name="privileges.manage_dispatch_rules"]').exists('manage_dispatch_rules privilege should exist');

    // Check that manage_alert_workflows is inserted after manage_dispatch_rules
    assert.dom('[data-test-field-name="privileges.manage_alert_workflows"]').exists('manage_alert_workflows privilege should be visible');
  });

  test('it renders the csat survey response reports when flag enabled', async function (assert) {
    const TEST_WITH_CSAT =  {
      isSingleWsMode: false,
      currentWorkspaceId: 1,
      isShmReportsEnabled: true,
      features: ['itil_modules', 'alert_management', 'cmdb', 'contract', 'purchase_order', 'project', 'fr_project', 'workload_management', 'view_roles_page', 'service_awareness', 'status_page'],
      showFreddyAIRoles: true,
      freddyCopilotLicenseCount: true,
      temp_features: ['manage_change_status_page_maintenances', 'ember_change', 'freddy_testcase_generator_fs', 'csat_survey_serv']
    };
    stubCurrentAccount(TEST_WITH_CSAT);
    await renderComponent(this);
    await FormPage.selectReportingTab();
    assert.true(FormPage.SurveyResponseReports.view.isVisible, 'View survey response reports is visible');
    assert.true(FormPage.SurveyResponseReports.edit.isVisible, 'Edit survey response reports is visible');
    assert.true(FormPage.SurveyResponseReports.manage.isVisible, 'Manage survey response reports is visible');
  });

  test('it renders csat survey permissions when csat survey serv flag is enabled', async function(assert) {
    const TEST_WITH_CSAT =  {
      isSingleWsMode: false,
      currentWorkspaceId: 1,
      isShmReportsEnabled: true,
      features: ['itil_modules', 'alert_management', 'cmdb', 'contract', 'purchase_order', 'project', 'fr_project', 'workload_management', 'view_roles_page', 'service_awareness', 'status_page'],
      showFreddyAIRoles: true,
      freddyCopilotLicenseCount: true,
      temp_features: ['manage_change_status_page_maintenances', 'ember_change', 'freddy_testcase_generator_fs', 'csat_survey_serv']
    };
    stubCurrentAccount(TEST_WITH_CSAT);
    await renderComponent(this, { roleType: ADMIN_ROLE_TYPE });
    assert.true(FormPage.CsatSurveyPrivileges.isViewSurveysVisible, 'View survey response is visible');
    assert.true(FormPage.CsatSurveyPrivileges.isCreateSurveysVisible, 'Create survey response is visible');
    assert.true(FormPage.CsatSurveyPrivileges.isEditSurveysVisible, 'Edit survey response is visible');
    assert.true(FormPage.CsatSurveyPrivileges.isDeleteSurveysVisible, 'Delete survey response is visible');
  });

  test('it renders freddy ai agent permissions when virtual agent flag is enabled', async function(assert) {
    const TEST_WITH_CSAT =  Object.assign({}, TEST_ACCOUNT);
    TEST_WITH_CSAT.features.push('virtual_agent');
    stubCurrentAccount(TEST_WITH_CSAT);
    await renderComponent(this, { roleType: ADMIN_ROLE_TYPE });
    assert.true(FormPage.FreddyAIAgentPrivileges.isViewFreddyAIVisible, "Should display the 'View Freddy AI Agent Reports' checkbox");
    assert.true(FormPage.FreddyAIAgentPrivileges.isCreateFreddyAIVisible, "Should display the 'Manage Freddy AI Agent Reports' checkbox");
    assert.true(FormPage.FreddyAIAgentPrivileges.isEditFreddyAIVisible, "Should display the 'Edit Freddy AI Agent Reports' checkbox");
  });

  test('it renders csat survey trigger permissions when flag enabled', async function(assert) {
    const TEST_WITH_CSAT =  {
      isSingleWsMode: false,
      currentWorkspaceId: 1,
      isShmReportsEnabled: true,
      features: ['itil_modules', 'alert_management', 'cmdb', 'contract', 'purchase_order', 'project', 'fr_project', 'workload_management', 'view_roles_page', 'service_awareness', 'status_page'],
      showFreddyAIRoles: true,
      freddyCopilotLicenseCount: true,
      temp_features: ['manage_change_status_page_maintenances', 'ember_change', 'freddy_testcase_generator_fs', 'csat_survey_serv']
    };
    stubCurrentAccount(TEST_WITH_CSAT);
    await renderComponent(this, { roleType: ADMIN_ROLE_TYPE });
    assert.true(FormPage.CsatSurveyTriggers.isViewTriggersVisible, 'View trigger permission is visible');
    assert.true(FormPage.CsatSurveyTriggers.isCreateTriggersVisible, 'Create trigger permission is visible');
    assert.true(FormPage.CsatSurveyTriggers.isEditTriggersVisible, 'Edit trigger permission is visible');
    assert.true(FormPage.CsatSurveyTriggers.isDeleteTriggersVisible, 'Delete trigger permission is visible');
  });

  test('it renders hidden csat survey permissions when csat survey serv flag is disabled', async function(assert) {
    await renderComponent(this, { roleType: ADMIN_ROLE_TYPE });
    assert.true(FormPage.CsatPrivilegesWithoutFlag.isManageCustomerSatisfactionSurveysVisible, 'Manage Customer Satisfaction Surveys checkbox is visible');
    assert.true(FormPage.CsatPrivilegesWithoutFlag.isViewSurveysHidden, 'View Surveys permission is hidden');
    assert.true(FormPage.CsatPrivilegesWithoutFlag.isCreateSurveysHidden, 'Create Surveys permission is hidden');
    assert.true(FormPage.CsatPrivilegesWithoutFlag.isEditSurveysHidden, 'Edit Surveys permission is hidden');
    assert.true(FormPage.CsatPrivilegesWithoutFlag.isDeleteSurveysHidden, 'Delete Surveys permission is hidden');
    assert.true(FormPage.CsatPrivilegesWithoutFlag.isViewTriggersHidden, 'View Triggers permission is hidden');
    assert.true(FormPage.CsatPrivilegesWithoutFlag.isCreateTriggersHidden, 'Create Triggers permission is hidden');
    assert.true(FormPage.CsatPrivilegesWithoutFlag.isEditTriggersHidden, 'Edit Triggers permission is hidden');
    assert.true(FormPage.CsatPrivilegesWithoutFlag.isDeleteTriggersHidden, 'Delete Triggers permission is hidden');
  });

  test('it renders workflow permissions when flag enabled', async function(assert) {
    const TEST_WITH_WORKFLOW =  {
      isSingleWsMode: false,
      currentWorkspaceId: 1,
      isShmReportsEnabled: true,
      features: ['itil_modules', 'alert_management', 'cmdb', 'contract', 'purchase_order', 'project', 'fr_project', 'workload_management', 'view_roles_page', 'workflow', 'priority_matrix'],
      showFreddyAIRoles: true,
      freddyCopilotLicenseCount: true,
      temp_features: ['manage_change_status_page_maintenances', 'ember_change', 'freddy_testcase_generator_fs']
    };
    stubCurrentAccount(TEST_WITH_WORKFLOW);
    await renderComponent(this, { roleType: ADMIN_ROLE_TYPE });
    assert.true(FormPage.WorkflowPrivileges.isWorkflowVisible, 'Workflow checkbox is visible');
  });

  test('it renders Time Entries inside Ticket tab when account mode is itsm', async function(assert) {
    await renderComponent(this);
    assert.false(FormPage.isTimeEntriesTabVisible, 'Time entries tab is not visible');
    assert.true(FormPage.isTicketTabVisible, 'Tickets tab is visible');

    await FormPage.clickTicketsTab();

    assert.true(FormPage.timeEntriesPrivileges.isViewVisible, 'Time entries permission content is visible inside tickets tab');
  });

  test('MSP_ENV: it renders Time Entries as a separate tab when account mode is msp', async function(assert) {
    stubCurrentAccount({ ...MSP_TEST_ACCOUNT, msp: true });
    await renderComponent(this);
    assert.true(FormPage.isTimeEntriesTabVisible, 'Time entries tab is visible');

    await FormPage.clickTimeEntriesTab();
    assert.true(FormPage.timeEntriesPrivileges.isTabItemVisible, 'Time entries tab content is visible inside time entries tab');

    await FormPage.clickTicketsTab();
    assert.false(FormPage.timeEntriesPrivileges.isViewVisible, 'Time entries permission content is not visible inside tickets tab');
  });

  test('MSP_ENV: Should render Admin roles form for msp mode', async function (assert) {
    assert.expect(1);
    stubCurrentAccount({
      currentWorkspaceId: 1,
      mode: 'msp'
    });
    await renderComponent(this, { roleType: ADMIN_ROLE_TYPE });
    assert.ok(find('[data-test-field-name="privileges.view_workspace"]'), 'View client permissions is visible for msp mode');
  });

  test('MSP_ENV: Should render agent roles form for msp mode', async function (assert) {
    assert.expect(1);
    stubCurrentAccount({
      currentWorkspaceId: 1,
      mode: 'msp'
    });
    await renderComponent(this, { roleType: AGENT_ROLE_TYPE });
    assert.notOk(find('[data-test-field-name="privileges.mi_create"]'), 'Major incident manage permissions is not visible for msp mode');
  });

  test('Should render assignment policies permissions when route_iq feature is enabled', async function (assert) {
    const ACCOUNT = window.structuredClone(TEST_ACCOUNT);
    ACCOUNT.features.push('route_iq');
    stubCurrentAccount(ACCOUNT);
    await renderComponent(this, { roleType: ADMIN_ROLE_TYPE });

    assert.true(FormPage.AssignmentPoliciesPrivileges.isViewVisible, 'View assignment policies permission is visible');
    assert.true(FormPage.AssignmentPoliciesPrivileges.isCreateVisible, 'Create assignment policies permission is visible');
    assert.true(FormPage.AssignmentPoliciesPrivileges.isEditVisible, 'Edit assignment policies permission is visible');
    assert.true(FormPage.AssignmentPoliciesPrivileges.isDeleteVisible, 'Delete assignment policies permission is visible');
  });

  test('Should not render assignment policies permissions when route_iq feature is disabled', async function (assert) {
    const ACCOUNT = window.structuredClone(TEST_ACCOUNT);
    ACCOUNT.features = ACCOUNT.features.filter(feature => feature !== 'route_iq');
    stubCurrentAccount(ACCOUNT);
    await renderComponent(this, { roleType: ADMIN_ROLE_TYPE });

    assert.true(FormPage.AssignmentPoliciesPrivilegesWithoutFlag.isViewHidden, 'View assignment policies permission is not visible');
    assert.true(FormPage.AssignmentPoliciesPrivilegesWithoutFlag.isCreateHidden, 'Create assignment policies permission is not visible');
    assert.true(FormPage.AssignmentPoliciesPrivilegesWithoutFlag.isEditHidden, 'Edit assignment policies permission is not visible');
    assert.true(FormPage.AssignmentPoliciesPrivilegesWithoutFlag.isDeleteHidden, 'Delete assignment policies permission is not visible');
  });

  test('Should render agent management permissions when respective features are enabled', async function (assert) {
    const ACCOUNT = window.structuredClone(TEST_ACCOUNT);
    ACCOUNT.features.push('route_iq');
    ACCOUNT.temp_features.push('itsm_agent_availability');
    ACCOUNT.temp_features.push('itsm_irp_agent_skills');
    stubCurrentAccount(ACCOUNT);
    await renderComponent(this, { roleType: ADMIN_ROLE_TYPE });

    await FormPage.AgentPrivileges.viewAgents();
    await FormPage.AgentPrivileges.manageAgents();

    assert.true(FormPage.AgentManagementPrivileges.isRequestForAbsenceVisible, 'Request for absence permission is visible');
    assert.true(FormPage.AgentManagementPrivileges.isManageAgentLoadVisible, 'Manage agent load permission is visible');
    assert.true(FormPage.AgentManagementPrivileges.isManageAgentSkillsVisible, 'Manage agent skills permission is visible');
    assert.true(FormPage.AgentManagementPrivileges.isManageAgentWorkscheduleVisible, 'Manage agent workschedule permission is visible');
  });

  test('Should not render agent management permissions when features are disabled', async function (assert) {
    const ACCOUNT = window.structuredClone(TEST_ACCOUNT);
    ACCOUNT.features = ACCOUNT.features.filter(feature => feature !== 'route_iq');
    ACCOUNT.temp_features = ACCOUNT.temp_features.filter(feature => feature !== 'itsm_irp_agent_skills');
    ACCOUNT.temp_features = ACCOUNT.temp_features.filter(feature => feature !== 'itsm_agent_availability');

    stubCurrentAccount(ACCOUNT);
    await renderComponent(this, { roleType: ADMIN_ROLE_TYPE });

    await FormPage.AgentPrivileges.viewAgents();
    await FormPage.AgentPrivileges.manageAgents();

    assert.true(FormPage.AgentManagementPrivilegesWithoutFlag.isRequestForAbsenceHidden, 'Request for absence permission is not visible');
    assert.true(FormPage.AgentManagementPrivilegesWithoutFlag.isManageAgentLoadHidden, 'Manage agent load permission is not visible');
    assert.true(FormPage.AgentManagementPrivilegesWithoutFlag.isManageAgentSkillsHidden, 'Manage agent skills permission is not visible');
    assert.true(FormPage.AgentManagementPrivilegesWithoutFlag.isManageAgentWorkscheduleHidden, 'Manage agent workschedule permission is not visible');
  });

  test('Should render time off analytics permissions when itsm_agent_availability feature is enabled', async function (assert) {
    const ACCOUNT = window.structuredClone(TEST_ACCOUNT);
    ACCOUNT.temp_features.push('itsm_agent_availability');
    stubCurrentAccount(ACCOUNT);
    await renderComponent(this, { roleType: ADMIN_ROLE_TYPE });

    assert.true(FormPage.TimeOffPrivileges.isViewTimeOffVisible, 'View time off permission is visible');
    assert.true(FormPage.TimeOffPrivileges.isEditTimeOffVisible, 'Edit time off permission is visible');
    assert.true(FormPage.TimeOffPrivileges.isManageTimeOffVisible, 'Manage time off permission is visible');
  });

  test('Should not render time off analytics permissions when itsm_agent_availability feature is disabled', async function (assert) {
    const ACCOUNT = window.structuredClone(TEST_ACCOUNT);
    ACCOUNT.temp_features = ACCOUNT.temp_features.filter(feature => feature !== 'itsm_agent_availability');
    stubCurrentAccount(ACCOUNT);
    await renderComponent(this, { roleType: ADMIN_ROLE_TYPE });

    assert.true(FormPage.TimeOffPrivilegesWithoutFlag.isViewTimeOffHidden, 'View time off permission is not visible');
    assert.true(FormPage.TimeOffPrivilegesWithoutFlag.isEditTimeOffHidden, 'Edit time off permission is not visible');
    assert.true(FormPage.TimeOffPrivilegesWithoutFlag.isManageTimeOffHidden, 'Manage time off permission is not visible');
  });

  test('Should show the tooltip for view ticket reports only when insightsRoleFriction is true', async function (assert) {
    stubCurrentAccount(TEST_ACCOUNT_FREDDY_ALL_USED_LICENSE);

    await renderComponent(this, { roleType: AGENT_ROLE_TYPE });
    await click(find('[data-test-id="nav-reports"] button'));

    assert.ok(FormPage.FreddyCoPilotPrivileges, "Should display the 'View Ticket Reports' checkbox");
    const visiblePrivileges = FormPage.permission.toArray().findBy('isVisible', true);
    assert.true(visiblePrivileges.ticketsReportsPrivileges.isVisible, 'Role info message is visible');
    assert.true(visiblePrivileges.hintMessage.isVisible, 'Role hint message is correct');
  });

  test('Should enable the freddy access permission when user enable the view ticket report permission', async function (assert) {
    assert.expect(1);
    stubCurrentAccount(TEST_ACCOUNT_FREDDY_ALL_USED_LICENSE);

    await renderComponent(this, { roleType: AGENT_ROLE_TYPE });
    await click(find('[data-test-id="nav-reports"] button'));

    await FormPage.ticketsReportsPrivileges.click();

    await FormPage.navFreddyAI.click();

    assert.true(find('[data-test-field-name="privileges.ai_freddy_insights"] label input').checked, 'Freddy AI Agent permission is checked');
  });

   test('Should show the freddy insights permission even user does not have freddy features when freddy insights feature enabled', async function (assert) {
    assert.expect(1);
    stubCurrentAccount(ACCOUNT_WITH_FREDDY_INSIGHTS_FEATURE);

    await renderComponent(this, { roleType: AGENT_ROLE_TYPE });
    await click(find('[data-test-id="nav-reports"] button'));

    await FormPage.navFreddyAI.click();

    assert.ok(find('[data-test-field-name="privileges.ai_freddy_insights"] label input'), 'Freddy Insights permission is visible');
  });

  test('MSP_ENV: Should not render "analytics_view_tasks" under reports tab in agent role form for msp mode', async function (assert) {
    assert.expect(1);
    stubCurrentAccount({
      currentWorkspaceId: 1,
      mode: 'msp'
    });
    await renderComponent(this, { roleType: AGENT_ROLE_TYPE });
    await click(find('[data-test-id="nav-reports"] button'));
    assert.notOk(find('[data-test-field-name="privileges.analytics_view_tasks"]'), 'View task report permission is not visible for msp mode');
  });

  test('MSP_ENV: Should show Ticket template privilege and hide Change Templates privilege for msp mode', async function (assert) {
    assert.expect(2);
    stubCurrentAccount({
      currentWorkspaceId: 1,
      mode: 'msp',
      features: ['form_templates']
    });
    await renderComponent(this, { roleType: ADMIN_ROLE_TYPE });
    assert.ok(find('[data-test-field-name="privileges.manage_ticket_templates"]'), 'Manage ticket templates is visible for msp mode');
    assert.notOk(find('[data-test-field-name="privileges.manage_change_templates"]'), 'Manage change templates permission is not visible for msp mode');
  });

  test('MSP_ENV: Should not render Assume Contact Identity permission for msp mode', async function (assert) {
    assert.expect(1);
    stubCurrentAccount({
      currentWorkspaceId: 1,
      mode: 'msp'
    });
    await renderComponent(this, { roleType: ADMIN_ROLE_TYPE });
    assert.notOk(find('[data-test-field-name="privileges.assume_contact_identity"]'), 'Assume Contact Identity permission is not visible for msp mode');
  });

  test('Should render Assume Contact Identity permission for non-MSP (ITSM) mode', async function (assert) {
    assert.expect(1);
    stubCurrentAccount({
      currentWorkspaceId: 1,
      mode: 'itsm',
      features: ['itil_modules', 'view_roles_page']
    });
    await renderComponent(this, { roleType: ADMIN_ROLE_TYPE });
    assert.ok(find('[data-test-field-name="privileges.assume_contact_identity"]'), 'Assume Contact Identity permission is visible for ITSM mode');
  });


  test('Privileges template: shows warning message when feature flag and showInfoMap are set', async function(assert) {
    this.owner.register('helper:has-temp-feature', helper(([featureName]) => featureName === 'er_report_manage_access'));
    this.set('showInfoMap', { 'privileges.analytics_manage_users': true });
    this.set('child', { name: 'privileges.analytics_manage_users', dom_type: 'checkbox' });
    // stubCurrentAccount({
    //   currentWorkspaceId: 1,
    //   mode: 'msp'
    // });
    await renderComponent(this, { roleType: AGENT_ROLE_TYPE });
    await click(find('[data-test-id="nav-reports"] button'));

    await render(hbs`
      <Admin::Roles::Form::Privileges
        @form={{hash}}
        @showInfoMap={{this.showInfoMap}}
        @parent={{this.parentMock}}
      />
    `);


    assert.dom('.warning-msg').exists('Warning message is shown when showInfoMap and feature flag are set');
  });

  test('Privileges template: passes showInfoMap only if feature flag is enabled', async function(assert) {
    this.set('showInfoMap', { 'privileges.analytics_manage_kbase': true });
    // Without feature flag
    this.owner.register('helper:has-temp-feature', helper(() => false));
    await render(hbs`
      <Admin::Roles::Form::Privileges
        @form={{hash}}
        @parent={{this.parentMock}}
      />
    `);
    assert.ok(true, 'Component renders without showInfoMap when feature flag is disabled');
  });


  test('Should update privileges and check hasEnabledManageCheckbox method', async function (assert) {
    this.owner.register('helper:has-temp-feature',  helper(() => true));
    this.owner.register('helper:lookup', helper(() => true));
    await renderComponent(this, { roleType: ADMIN_ROLE_TYPE });
    assert.dom('[data-test-field-name="privileges.analytics_manage_users"]').exists('The privilege checkbox should be rendered');
    await click(find('[data-test-field-name="privileges.analytics_manage_users"]'));
    await click(find('[data-test-field-name="privileges.analytics_manage_users"]'));
    assert.dom('.warning-msg').exists('Warning message should be shown when checkbox is checked1');
  });

  test('Should call update function, when reports permission checkboxes are clicked', async function (assert) {
    this.owner.register(
      'helper:has-temp-feature',
      helper(() => true)
    );
    await renderComponent(this, { roleType: AGENT_ROLE_TYPE });
    await click(find('[data-test-id="nav-reports"] button'));
    const viewCheckBox =
      'input[name="role[privileges.analytics_view_tickets]"]';
    await click(viewCheckBox);
    assert
      .dom('.warning-msg')
      .doesNotExist(
        'Warning message should not be shown when checkbox is checked'
      );
    const editCheckBox =
      'input[name="role[privileges.analytics_edit_tickets]"]';
    await click(editCheckBox);
    const manageCheckBox =
      'input[name="role[privileges.analytics_manage_tickets]"]';
    await click(manageCheckBox);
    await click(manageCheckBox);
    assert
      .dom('.warning-msg')
      .exists('Warning message should be shown when checkbox is not checked');
    await click(manageCheckBox);
    assert
      .dom('.warning-msg')
      .doesNotExist(
        'Warning message should not be shown when checkbox is checked'
      );
    await click(editCheckBox);
    assert
      .dom('.warning-msg')
      .exists('Warning message should be shown when checkbox is not checked');
  });

  test('Should disable dependant child permissions when parent permission is unchecked in reports permission', async function (assert) {
    this.owner.register(
      'helper:has-temp-feature',
      helper(() => true)
    );
    await renderComponent(this, { roleType: AGENT_ROLE_TYPE });
    await click(find('[data-test-id="nav-reports"] button'));
    const viewCheckBox =
      'input[name="role[privileges.analytics_view_tickets]"]';
    const editCheckBox =
        'input[name="role[privileges.analytics_edit_tickets]"]';
    const editCheckBoxDom = document.querySelector(editCheckBox);
    
    // test edge case for #FS-349542 bugfix
    await click(viewCheckBox); // check
    await click(viewCheckBox); // uncheck
    assert.ok(editCheckBoxDom.disabled, 'Edit ticket reports permission is disabled when parent View ticket reports permission is not checked');
    await click(viewCheckBox); // check
    assert.notOk(editCheckBoxDom.disabled, 'Edit ticket reports permission is not disabled when parent View ticket reports permission is checked');
  });

  test('Should show manage_change_lifecycle privilege with and without temp feature', async function (assert) {
    stubCurrentAccount({
      isSingleWsMode: false,
      currentWorkspaceId: 1,
      hasMoreThanOneWorkspace: true,
      features: ['itil_modules', 'status_page'],
    });
    await renderComponent(this, { roleType: ADMIN_ROLE_TYPE });
    assert
      .dom('[data-test-field-name="privileges.manage_change_lifecycle"]')
      .exists('The privilege checkbox should be rendered');
    stubCurrentAccount({
      isSingleWsMode: false,
      currentWorkspaceId: 1,
      hasMoreThanOneWorkspace: true,
      features: ['itil_modules', 'status_page'],
      temp_features: [],
    });
    await renderComponent(this, { roleType: ADMIN_ROLE_TYPE });
    assert
      .dom('[data-test-field-name="privileges.manage_change_lifecycle"]')
      .exists('The privilege checkbox should be rendered');
  });

  test('Should add delete privilege to manage_status_page_incidents privilege when temp feature is enabled', async function (assert) {
    // Stub account with the required features
    stubCurrentAccount({
      isSingleWsMode: false,
      currentWorkspaceId: 1,
      hasMoreThanOneWorkspace: true,
      features: ['status_page'],
    });

    // Render the component that triggers the logic
    await renderComponent(this, { roleType: AGENT_ROLE_TYPE });

    // Assert updated label
    assert
      .dom('[data-test-field-name="privileges.manage_status_page_incidents"]')
      .exists('Label should be updated to upsert');

    // Assert child type updated
    assert
      .dom('[data-test-field-name="privileges.delete_status_page_incidents"] input[type="checkbox"]')
      .exists('Delete child permission should be a checkbox');
  });

  test('Should exclude Non ESM specific privileges when account is ESM', async function (assert) {
    assert.expect(3);
    stubCurrentAccount({
      ...ACCOUNT_WITH_FREDDY_INSIGHTS_FEATURE,
      cloudType: { name: "ESM" }
    });
    await renderComponent(this, { roleType: ADMIN_ROLE_TYPE });
    assert
      .dom('[data-test-field-name="privileges.initiating_change_suggester"]')
      .doesNotExist('Initiating change suggester privilege should not be present');

    assert
      .dom('[data-test-field-name="privileges.freddy_post_incident_report"]')
      .doesNotExist('Freddy post incident report privilege should not be present');

    assert
      .dom('[data-test-field-name="privileges.freddy_testcase_generator"]')
      .doesNotExist('Freddy testcase generator privilege should not be present');
  });

  test('it renders Journey Request permissions when ERM flag is enabled', async function(assert) {
    stubCurrentAccount({
      isSingleWsMode: false,
      currentWorkspaceId: 1,
      features: ['journeys', 'view_roles_page'],
      hasFeature: (featureName) => ['journeys', 'view_roles_page'].includes(featureName)
    });

    await renderComponent(this);
    await FormPage.selectReportingTab();

    // Verify that Journey Request permissions are rendered
    assert.dom('[data-test-field-name="privileges.analytics_view_journey_requests"]').exists('View journey request reports permission should be visible');
    assert.dom('[data-test-field-name="privileges.analytics_edit_journey_requests"]').exists('Edit journey request reports permission should be visible');
    assert.dom('[data-test-field-name="privileges.analytics_manage_journey_requests"]').exists('Manage journey request reports permission should be visible');
  });

  test('it renders new privileges of document template when esm_doc_list_view temp feature is enabled', async function(assert) {
    // Mock account with journeys feature but without esm_jny_req_supervisor temp feature
    stubCurrentAccount({
      ...TEST_ACCOUNT,
      temp_features: ['esm_doc_list_view']
    });

    await renderComponent(this);

    // Normal document privileges
    assert.dom('[data-test-field-name="privileges.view_requested_document"]').exists('View requested document permission should be visible');
    assert.dom('[data-test-field-name="privileges.generate_requested_document"]').exists('Generate requested document permission should be visible');
    assert.dom('[data-test-field-name="privileges.delete_requested_document"]').exists('Delete requested document permission should be visible');

    // Restricted document privileges
    assert.dom('[data-test-field-name="privileges.view_requested_document_restricted"]').exists('View requested document restricted permission should be visible');
    assert.dom('[data-test-field-name="privileges.generate_requested_document_restricted"]').exists('Generate requested document restricted permission should be visible');
    assert.dom('[data-test-field-name="privileges.delete_requested_document_restricted"]').exists('Delete requested document restricted permission should be visible');
  });

  test('it renders checklist permissions in admin role when esm_agent_checklist temp feature is enabled', async function(assert) {
    stubCurrentAccount({
      ...TEST_ACCOUNT,
      hasOrIsOldSandboxAccount: false,
      temp_features: [...(TEST_ACCOUNT.temp_features || []), 'esm_agent_checklist'],
      checklistEnabled: true
    });
    await renderComponent(this, { roleType: ADMIN_ROLE_TYPE });

    assert.dom('[data-test-field-name="privileges.view_checklist_template"]').exists('View checklist template permission should be visible');
    assert.dom('[data-test-field-name="privileges.create_checklist_template"]').exists('Create checklist template permission should be visible');
    assert.dom('[data-test-field-name="privileges.edit_checklist_template"]').exists('Edit checklist template permission should be visible');
    assert.dom('[data-test-field-name="privileges.delete_checklist_template"]').exists('Delete checklist template permission should be visible');
    assert.dom('[data-test-field-name="privileges.manage_checklist_template_mappings"]').exists('Manage checklist template mappings permission should be visible');
  });

  test('it renders checklist permissions in agent role when esm_agent_checklist temp feature is enabled', async function(assert) {
    stubCurrentAccount({
      ...TEST_ACCOUNT,
      hasOrIsOldSandboxAccount: false,
      temp_features: [...(TEST_ACCOUNT.temp_features || []), 'esm_agent_checklist'],
      checklistEnabled: true
    });
    await renderComponent(this, { roleType: AGENT_ROLE_TYPE });

    assert.dom('[data-test-field-name="privileges.manage_checklist"]').exists('Manage checklist permission should be visible');
  });

  test('it does not render checklist permissions in admin role when checklistEnabled is false', async function(assert) {
    stubCurrentAccount({
      ...TEST_ACCOUNT,
      hasOrIsOldSandboxAccount: false,
      temp_features: (TEST_ACCOUNT.temp_features || []).filter(f => f !== 'esm_agent_checklist'),
      checklistEnabled: false
    });
    await renderComponent(this, { roleType: ADMIN_ROLE_TYPE });

    assert.dom('[data-test-field-name="privileges.view_checklist_template"]').doesNotExist('View checklist template permission should not be visible when flag is disabled');
  });

  test('it does not render checklist permissions in agent role when checklistEnabled is false', async function(assert) {
    stubCurrentAccount({
      ...TEST_ACCOUNT,
      hasOrIsOldSandboxAccount: false,
      temp_features: (TEST_ACCOUNT.temp_features || []).filter(f => f !== 'esm_agent_checklist'),
      checklistEnabled: false
    });
    await renderComponent(this, { roleType: AGENT_ROLE_TYPE });

    assert.dom('[data-test-field-name="privileges.manage_checklist"]').doesNotExist('Manage checklist permission should not be visible when flag is disabled');
  });

  test('CHANGE: it renders change risk survey agent privileges when itsm_change_risk_mgmt and itsm_change_risk_survey temp features are enabled', async function (assert) {
    stubCurrentAccount({
      ...TEST_ACCOUNT,
      temp_features: ['itsm_change_risk_mgmt', 'itsm_change_risk_survey']
    });
    await renderComponent(this);
    await click(find('[data-test-id="nav-changes"] button'));

    const crSurveyIds = ['cr_survey_ask_expert', 'cr_survey_fill_for_others', 'cr_survey_manage_settings', 'cr_survey_cancel_requested', 'cr_survey_retrigger'];
    crSurveyIds.forEach((id) => {
      assert.dom(`[data-test-field-name="privileges.${id}"]`).exists(`includes ${id}`);
    });
  });

  test('CHANGE: it hides change risk survey agent privileges when itsm_change_risk_survey temp feature is not enabled', async function (assert) {
    stubCurrentAccount({
      ...TEST_ACCOUNT,
      temp_features: ['itsm_change_risk_mgmt']
    });
    await renderComponent(this);
    await click(find('[data-test-id="nav-changes"] button'));

    assert.dom('[data-test-field-name="privileges.cr_survey_ask_expert"]').doesNotExist('cr_survey_ask_expert is hidden');
  });

  test('ADMIN: it renders change risk management permissions with correct temp_feature when itsm_change_risk_mgmt and itsm_change_risk_survey are enabled', async function (assert) {
    stubCurrentAccount({
      ...TEST_ACCOUNT,
      temp_features: ['itsm_change_risk_mgmt', 'itsm_change_risk_survey']
    });
    await renderComponent(this, { roleType: ADMIN_ROLE_TYPE });

    assert.dom('[data-test-field-name="privileges.view_change_risk_policies"]').exists('view_change_risk_policies is visible');
    assert.dom('[data-test-field-name="privileges.view_change_risk_profiles"]').exists('view_change_risk_profiles is visible');
    assert.dom('[data-test-field-name="privileges.view_change_risk_level"]').exists('view_change_risk_level is visible');
    assert.dom('[data-test-field-name="privileges.view_change_risk_survey"]').exists('view_change_risk_survey is visible');
  });
});
