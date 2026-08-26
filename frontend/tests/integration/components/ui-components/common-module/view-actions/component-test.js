import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render, find } from '@ember/test-helpers';
import { set, setProperties } from '@ember/object';

// stubs & setups
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import Service from '@ember/service';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';


// fixtures
import agentsGroups from 'freshservice/mirage/fixtures/agents_groups';
import { FINANCE_WS_TICKET_FORM_FIELDS } from 'freshservice/mirage/fixtures/multi-workspace-ticket-form-fields';

// libs
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';

// utils
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import ViewActions from 'freshservice/tests/pages/components/ui-components/common-module/view-actions';

let MOCK_DATA = {
  name: 'Test',
  modelParams: { order_by: 'created_at', order_type: 'desc' },
  moduleConfig: {
    module: 'ticket',
    moduleViewModel: 'ticket-filter',
    moduleViewModelPlural: 'ticket-filters',
    moduleFieldsModel: 'ticket-form-field',
    restrictedFilterViews: ['archived_tickets'],
    viewActions: { permissions: { canCreateAndUpdateView: null } }
  },
  users: {
    adminUser: { isAdmin: true, privileges: ['manage_tickets', 'manage_agents'] },
    nonAdminUser: { isAdmin: false, privileges: ['manage_tickets'], groups: [1, 2, 3] },
  },
  account: { temp_features: [], is_single_ws_mode: false, isMultiWorkspaceMode: true },
  errors: {
    NotFound: { errors: [{ message: 'Not found!' }], code: 404 },
    InternalServerError: { errors: [{ message: 'Something went wrong!' }], code: 500 }
  }
}

const ADVANCED_QUERY_HASH = {
	all: [
		{
			condition: "status",
			operator: "is_in",
			type: "default",
			value: ['2']
		},
		{
			condition: "workspace_id",
			operator: "is",
			type: "default",
			value: [
			 {id: 9}
			]
		},
	]
}

class MockModuleService extends Service {
	viewAdvancedQueryHash = ADVANCED_QUERY_HASH;
}



async function renderComponent() {
  await render(hbs`
    <UiComponents::CommonModule::ViewActions
      @config={{this.moduleConfig}}
      @callback={{this.listPageCallback}}
      @resetViewQueryParams={{this.resetViewQueryParams}}
      @workspaceId={{this.workspaceId}}
      @modelParams={{this.modelParams}}
      @selectedView={{this.modelView}}
      @updateViews={{this.updateViews}}
      @saveSkippedViews={{this.moduleConfig.restrictedFilterViews}}
    />`
  );
}

async function getComponentProps(store, config = {}) {
  return {
    workspaceId: 1,
    moduleConfig: MOCK_DATA.moduleConfig,
    modelView: await store.findRecord(MOCK_DATA.moduleConfig.moduleViewModel, 2),
    moduleViews: await store.query(MOCK_DATA.moduleConfig.moduleViewModel, {}),
    modelParams: MOCK_DATA.modelParams,
    // cancel/redirect/update/delete actions
    listPageCallback: function() {},
    // updates existing filters with updated data
    updateViews: function() {},
    // reset sticky query params
    resetViewQueryParams: function() {},

    ...config
  }
}

module('Integration | Component | ui-components/common-module/view-actions', function(hooks) {
  setupRenderingTest(hooks);
  setupMirage(hooks);
  setupTranslations(hooks);
  setupSinonSandbox(hooks);

  hooks.beforeEach(function () {
		stubCurrentUser(MOCK_DATA.users.adminUser);
    let currentUser = this.owner.lookup('service:current-user');
    this.store = this.owner.lookup('service:store');
    this.server.loadFixtures(MOCK_DATA.moduleConfig.moduleViewModelPlural);

    set(MOCK_DATA.moduleConfig.viewActions.permissions, 'canCreateAndUpdateView', currentUser.hasAbility('manage_tickets'));
		stubCurrentAccount({ isSingleWsMode: true, isMultiWorkspaceMode: false });
  });

  test('Should render actions dropdown', async function(assert) {
    stubCurrentUser(MOCK_DATA.users.adminUser);

    setProperties(this, await getComponentProps(this.store));
    await renderComponent();

    assert.ok(ViewActions.exists);
  });

  test('Should render edit modal with fields', async function(assert) {
    stubCurrentUser(MOCK_DATA.users.adminUser);

    setProperties(this, await getComponentProps(this.store));
    await renderComponent();

    await FormFields.selectBasicDropdown('view-action-types', this.intl.t('fs.common.edit'));
    assert.ok(ViewActions.form.nameFieldExists);
    assert.equal(ViewActions.form.visibilityFieldCount, 4);
    assert.ok(ViewActions.form.groupFieldExists);
  });

  test('Should render edit modal with fields in multi workspace mode', async function(assert) {
    this.server.get('/api/_/ticket_form_fields', () => {
      return {
        ticket_fields: FINANCE_WS_TICKET_FORM_FIELDS,
        meta: {},
      };
    });

    stubCurrentUser(MOCK_DATA.users.adminUser);
    stubCurrentAccount(MOCK_DATA.account);

    this.store.findAll(MOCK_DATA.moduleConfig.moduleFieldsModel);

    setProperties(this, await getComponentProps(this.store, {
      workspaceId: 11
    }));
    await renderComponent();

    await FormFields.selectBasicDropdown('view-action-types', this.intl.t('fs.common.edit'));
    assert.ok(ViewActions.form.nameFieldExists);
    assert.equal(ViewActions.form.visibilityFieldCount, 4);
    assert.ok(ViewActions.form.groupFieldExists);
  });

  test('Should render delete modal', async function(assert) {
    stubCurrentUser(MOCK_DATA.users.adminUser);

    setProperties(this, await getComponentProps(this.store));
    await renderComponent();

    await FormFields.selectBasicDropdown('view-action-types', this.intl.t('fs.common.delete'));
    assert.ok(ViewActions.deleteModalExists);
  });

  test('Should delete view', async function(assert) {
    stubCurrentUser(MOCK_DATA.users.adminUser);

    let successFlash = spyFlashMessage('success');

    setProperties(this, await getComponentProps(this.store));
    await renderComponent();

    await FormFields.selectBasicDropdown('view-action-types', this.intl.t('fs.common.delete'));
    assert.ok(ViewActions.deleteModalExists);
    await ViewActions.perform.deleteView();
    assert.ok(successFlash.calledOnce);
  });

  test('Should throw error when trying to delete view', async function(assert) {
    this.server.delete('/api/_/ticket_filters/:id', () => {
      return MOCK_DATA.errors.NotFound;
    }, 404);

    stubCurrentUser(MOCK_DATA.users.adminUser);

    let dangerFlash = spyFlashMessage('danger');

    setProperties(this, await getComponentProps(this.store));
    await renderComponent();

    await FormFields.selectBasicDropdown('view-action-types', this.intl.t('fs.common.delete'));
    assert.ok(ViewActions.deleteModalExists);
    await ViewActions.perform.deleteView();
    assert.ok(dangerFlash.calledOnce);
  });

  test('Should show save, save as and discard changes buttons when model is dirty', async function(assert) {
    stubCurrentUser(MOCK_DATA.users.adminUser);

    let modelView = await this.store.findRecord(MOCK_DATA.moduleConfig.moduleViewModel, 2);
    set(modelView, 'name', MOCK_DATA.name);

    setProperties(this, await getComponentProps(this.store, { modelView }));
    await renderComponent();

    assert.equal(ViewActions.form.modifiedActionButtons, 3);
  });

  test('Should show save, save as and discard changes buttons when model is dirty in multi workspace mode', async function(assert) {
    stubCurrentUser(MOCK_DATA.users.adminUser);
    stubCurrentAccount(MOCK_DATA.account);

    let modelView = await this.store.findRecord(MOCK_DATA.moduleConfig.moduleViewModel, 2);
    set(modelView, 'name', MOCK_DATA.name);

    setProperties(this, await getComponentProps(this.store, { modelView }));
    await renderComponent();

    assert.equal(ViewActions.form.modifiedActionButtons, 2);
  });

  test('Should discard changes when model is dirty', async function(assert) {
    stubCurrentUser(MOCK_DATA.users.adminUser);

    let modelView = await this.store.findRecord(MOCK_DATA.moduleConfig.moduleViewModel, 2);
    set(modelView, 'name', MOCK_DATA.name);

    setProperties(this, await getComponentProps(this.store, { modelView }));
    await renderComponent();

    assert.equal(ViewActions.form.modifiedActionButtons, 3);
    await ViewActions.perform.discardChanges();
    // performing discard should rollback model changes
    assert.notOk(this.modelView.hasDirtyAttributes, false);
  });

  test('Should save when model is dirty', async function(assert) {
    stubCurrentUser(MOCK_DATA.users.adminUser);

    let successFlash = spyFlashMessage('success');
    let modelView = await this.store.findRecord(MOCK_DATA.moduleConfig.moduleViewModel, 2);
    set(modelView, 'name', MOCK_DATA.name);

    setProperties(this, await getComponentProps(this.store, { modelView }));
    await renderComponent();

    await ViewActions.perform.updateView();
    assert.ok(successFlash.calledOnce);
  });

  test('Should throw error when trying to save view', async function(assert) {
    this.server.put('/api/_/ticket_filters/:id', () => {
      return MOCK_DATA.errors.InternalServerError;
    }, 500);

    stubCurrentUser(MOCK_DATA.users.adminUser);

    let errorFlash = spyFlashMessage('danger');
    let modelView = await this.store.findRecord(MOCK_DATA.moduleConfig.moduleViewModel, 2);
    set(modelView, 'name', MOCK_DATA.name);

    setProperties(this, await getComponentProps(this.store, { modelView }));
    await renderComponent();

    await ViewActions.perform.updateView();
    assert.ok(errorFlash.calledOnce);
  });

  test('Should save as when model is dirty for a custom view', async function(assert) {
    stubCurrentUser(MOCK_DATA.users.adminUser);
    // as agent groups are fetch via bootstrap api we are directly pushing it into store
    this.store.pushPayload(agentsGroups);

    let successFlash = spyFlashMessage('success');
    let modelView = await this.store.findRecord(MOCK_DATA.moduleConfig.moduleViewModel, 2);
    set(modelView, 'name', MOCK_DATA.name);

    setProperties(this, await getComponentProps(this.store, { modelView }));
    await renderComponent();

    await ViewActions.perform.saveAsNewView();
    assert.ok(ViewActions.createModalExists);
    await ViewActions.perform.createView.submit();
    assert.ok(successFlash.calledOnce);
  });

  test('Should save as when model is dirty and close when clicked on cancel for a custom view', async function(assert) {
    stubCurrentUser(MOCK_DATA.users.adminUser);

    let modelView = await this.store.findRecord(MOCK_DATA.moduleConfig.moduleViewModel, 2);
    set(modelView, 'name', MOCK_DATA.name);

    setProperties(this, await getComponentProps(this.store, { modelView }));
    await renderComponent();

    await ViewActions.perform.saveAsNewView();
    assert.ok(ViewActions.createModalExists);
    await ViewActions.perform.createView.cancel();
  });

  test('Should save as when model is dirty for a default view', async function(assert) {
    stubCurrentUser(MOCK_DATA.users.nonAdminUser);
    // as agent groups are fetch via bootstrap api we are directly pushing it into store
    this.store.pushPayload(agentsGroups);

    let successFlash = spyFlashMessage('success');
    let modelView = await this.store.findRecord(MOCK_DATA.moduleConfig.moduleViewModel, 'incidents');
    set(modelView, 'name', MOCK_DATA.name);

    setProperties(this, await getComponentProps(this.store, { modelView }));
    await renderComponent();

    await ViewActions.perform.saveAsNewView();
    assert.ok(ViewActions.createModalExists);
    await ViewActions.perform.createView.submit();
    assert.ok(successFlash.calledOnce);
  });

  test('it should show visibility field if the user has manage_agents privilege', async function(assert) {
    assert.expect(1);
    stubCurrentAccount({ isSingleWsMode: true, isMultiWorkspaceMode: false });
    stubCurrentUser(MOCK_DATA.users.adminUser);
    let moduleConfig = {
      module: 'onboarding-request',
      moduleViewModel: 'onboarding-request-filter',
      moduleViewModelPlural: 'onboarding-request-filters',
      restrictedFilterViews: ['archived_tickets'],
      moduleFieldsModel: 'onboarding-request-form-field',
      viewActions: { permissions: { canCreateAndUpdateView: null } }
    };
    setProperties(this, await getComponentProps(this.store, { moduleConfig }));

    await renderComponent();
    await FormFields.selectBasicDropdown('view-action-types', this.intl.t('fs.common.edit'));
    assert.ok(find('[data-test-field-name="visibility"]'), 'Visibility options shown successfully');
  });

  test('it should not show visibility field if the user doesnt have manage_agents privilege', async function(assert) {
    assert.expect(1);
    stubCurrentAccount({ isSingleWsMode: true, isMultiWorkspaceMode: false });
    stubCurrentUser({ isAdmin: true, privileges: ['manage_tickets'] });
    let moduleConfig = {
      module: 'onboarding-request',
      moduleViewModel: 'onboarding-request-filter',
      moduleViewModelPlural: 'onboarding-request-filters',
      restrictedFilterViews: ['archived_tickets'],
      moduleFieldsModel: 'onboarding-request-form-field',
      viewActions: { permissions: { canCreateAndUpdateView: null } }
    };
    setProperties(this, await getComponentProps(this.store, { moduleConfig }));

    await renderComponent();
    await FormFields.selectBasicDropdown('view-action-types', this.intl.t('fs.common.edit'));
    assert.notOk(find('[data-test-field-name="visibility"]'), 'Visibility options not shown');
  });

	test('should show save button when multi select workspace is enabled', async function(assert) {
		stubCurrentAccount({...MOCK_DATA.account, temp_features: ['msp_ws_multi_select']});
		stubCurrentUser(MOCK_DATA.users.adminUser);

		setProperties(this, await getComponentProps(this.store));
		this.modelView.queryHash = [...this.modelView.queryHash, { condition: 'status', operator: 'is_in', value: [1] }];
		await renderComponent();
		assert.ok(ViewActions.perform.updateViewButtonExists);
	});

	test('should not show save button when workspace is changed', async function(assert) {
		stubCurrentAccount({...MOCK_DATA.account, temp_features: ['msp_ws_multi_select']});
		stubCurrentUser(MOCK_DATA.users.adminUser);

		setProperties(this, await getComponentProps(this.store), {
			modelView: await this.store.findRecord(MOCK_DATA.moduleConfig.moduleViewModel, 'msp_ticket_advanced_filter')
		});
		this.modelView.queryHash = [...this.modelView.queryHash, { condition: 'workspace_id', operator: 'is_in', value: [{id: 9}] }];
		await renderComponent();
		assert.notOk(ViewActions.perform.updateViewButtonExists);
	});

	test('should show save button when workspace is changed for advanced view', async function(assert) {
		stubCurrentAccount({...MOCK_DATA.account, temp_features: ['msp_ws_multi_select']});
		stubCurrentUser(MOCK_DATA.users.adminUser);

		setProperties(this, await getComponentProps(this.store, {
			modelView: await this.store.findRecord(MOCK_DATA.moduleConfig.moduleViewModel, 'advanced_multi_select_workspace')
		}));
		this.moduleService = this.owner.lookup(`service:${MOCK_DATA.moduleConfig.modulePlural}`);
		const advancedQueryHash = { ...this.modelView.advancedQueryHash, all: [...this.modelView.advancedQueryHash.all, { condition: 'workspace_id', operator: 'is_in', value: [{id: 8}] }] };

		this.owner.register('service:tickets', MockModuleService);
		this.modelView.advancedQueryHash = advancedQueryHash;
		this.modelView.default = false;
		await renderComponent();
		assert.ok(ViewActions.perform.updateViewButtonExists);
	});

	test('should not show save button when filters are not changed for advanced view', async function(assert) {
		stubCurrentAccount({...MOCK_DATA.account, temp_features: ['msp_ws_multi_select']});
		stubCurrentUser(MOCK_DATA.users.adminUser);

		setProperties(this, await getComponentProps(this.store, {
			modelView: await this.store.findRecord(MOCK_DATA.moduleConfig.moduleViewModel, 'msp_ticket_advanced_filter')
		}));

		this.owner.register('service:tickets', MockModuleService);
		this.modelView.advancedQueryHash = ADVANCED_QUERY_HASH;
		await renderComponent();
		assert.notOk(ViewActions.perform.updateViewButtonExists);

		this.modelView.queryHash = [...this.modelView.queryHash, { condition: 'status', operator: 'is_in', value: [2] }];
		await renderComponent();
		assert.notOk(ViewActions.perform.updateViewButtonExists);
	});

	test('should not show save button when filters are not changed for basic view', async function(assert) {
		stubCurrentAccount({...MOCK_DATA.account, temp_features: ['msp_ws_multi_select']});
		stubCurrentUser(MOCK_DATA.users.adminUser);

		setProperties(this, await getComponentProps(this.store, {
			modelView: await this.store.findRecord(MOCK_DATA.moduleConfig.moduleViewModel, 'advanced_multi_select_workspace')
		}));
		this.modelView.queryHash = [
			{
				condition: "status",
				operator: "is_in",
				type: "default",
				value: ['2']
			},
			{
				condition: "workspace_id",
				operator: "is",
				type: "default",
				value: [
				 {id: 9}
				]
			},
		];
		await renderComponent();
		assert.notOk(ViewActions.perform.updateViewButtonExists);

		this.modelView.advancedQueryHash = { ...this.modelView.advancedQueryHash, all: [...this.modelView.advancedQueryHash.all, { condition: 'status', operator: 'is_in', value: [2] }] };
		await renderComponent();
		assert.notOk(ViewActions.perform.updateViewButtonExists);
	});
});
