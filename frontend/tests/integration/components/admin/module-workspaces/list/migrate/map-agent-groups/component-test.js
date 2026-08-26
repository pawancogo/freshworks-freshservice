import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { stubRouter } from 'freshservice/tests/lib/stub-router';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import Migrate from 'freshservice/tests/pages/components/admin/module-workspaces/migrate';
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { set } from '@ember/object';
import workspace from "freshservice/utils/workspace";
import workspaceListData from "freshservice/mirage/fixtures/workspaces/list";

module('Integration | Component | module-workspaces/migrate/map-agent-groups', function (hooks) {
    const MIGRATION_MAPPINGS = [
        {
            id: 4,
            created_at: '2024-04-16T12:57:52.236Z',
            updated_at: '2024-04-16T12:57:52.236Z',
            source_workspace_id: 2,
            target_workspace_id: 12,
            group_mappings: [
                {
                    source_group_id: 24,
                    target_group_id: 13,
                },
            ],
        },
        {
            id: 5,
            created_at: '2024-04-16T12:57:52.236Z',
            updated_at: '2024-04-16T12:57:52.236Z',
            source_workspace_id: 2,
            target_workspace_id: 23,
            group_mappings: [
                {
                    source_group_id: 24,
                    target_group_id: 13,
                },
            ],
        }
    ]
    const ESM_TEST_USER = {
        isAdmin: true,
        isPlayGod: true,
        scopes: [],
        privileges: ['admin_tasks', 'manage_workspace'],
        userData: {
            privileged_workspaces: { view_admin: [8, 11, 9, 12, 2, 23, 30] }
        }
    };
    const ESM_TEST_ACCOUNT = {
        features: [],
        temp_features: ['ws_data_migration', 'esm_enhancements', 'ws_configs_migration'],
        is_single_ws_mode: false,
        isMultiWorkspaceMode: true,
        currentWorkspaceId: 1
    };

    setupRenderingTest(hooks);
    setupMirage(hooks);
    setupTranslations(hooks);
    setupSinonSandbox(hooks);

    hooks.beforeEach(async function () {
        stubCurrentUser(ESM_TEST_USER);
        stubCurrentAccount(ESM_TEST_ACCOUNT);
        stubRouter();

        set(this, 'store', this.owner.lookup('service:store'));
        await this.store.unloadAll('workspace');
        set(this, 'currentAccount', this.owner.lookup('service:current-account'));
        set(this, 'currentUser', this.owner.lookup('service:current-user'));
        this.router = this.owner.lookup('service:router');
        set(this, 'sinon', getSinonContext());
        this.sinon.stub(workspace, 'workspaceUrlPrefix').returns('ws/8');

        let ws = {
            id: 2,
            name: 'IT workspace test',
            description: 'Best for managing IT related issues and service requests',
            primary: true,
            state: 'active',
            "preferences": {
                "logo_id": 1
            },
            "template_type": "it",
            "workspace_logo": "http://localhost.freshservice-dev.com:3000/assets/logos/misc/workspace_logo.ico",
            "agent_ids": [14, 15, 17],
            "restricted": false,
            "deletable_workspace": true,
            "publishable_workspace": true
        };
        await this.store.pushPayload({ 'workspaces': [ws, ...workspaceListData.workspaces] });

        this.server.get('/api/_/data-migration-mappings', () => ({
            data_migration_mappings: [
                ...MIGRATION_MAPPINGS
            ],
        }));
    });

    hooks.after(async function () {
        this.owner.destroy("service:current-account");
        this.sinon.restore();
    });

    async function renderComponent() {
        await render(hbs`<Admin::ModuleWorkspaces::Migrate />`);
    }

    test('should render map agent groups - zero mappings', async function(assert) {
        this.server.get('/api/_/data-migration-mappings', () => ({
            data_migration_mappings: [],
        }));

        await renderComponent();

        assert.true(Migrate.tabs.objectAt(0).isActive, 'Map Agent Groups tab is active');

        assert.equal(Migrate.zeroMappingsMessage, [
            this.intl.t('fs.workspaces.migrate.map_agent_groups.zero_map_message.part1')
        ].join(' '), 'Zero mappings message is displayed');
    });

    test('should open add mapping modal on click add mapping button', async function (assert) {
        await renderComponent();

        await Migrate.clickAddMapping();

        assert.true(Migrate.addMappingModalVisible, 'Add Mapping modal is visible');
        assert.equal(Migrate.addMappingModal.title,
            this.intl.t('fs.common.add_mapping'), 'Add mapping title is displayed');

        assert.equal(Migrate.addMappingModal.subheading,
            this.intl.t('fs.workspaces.migrate.map_workspaces'), 'Add mapping subheading is displayed');
    })

    test('add mapping flow', async function (assert) {
        this.server.get('/api/_/data-migration-mappings', () => ({
            data_migration_mappings: [],
        }));
        let warningToastrSpy = spyFlashMessage('warning');

        await renderComponent();

        await Migrate.clickAddMapping();

        // primary should be selected by default
        const primaryWorkspace = this.store.peekRecord('workspace', 2);
        assert.equal(Migrate.addMappingModal.sourceWorkspaceName, primaryWorkspace.name, 'Primary workspace is selected by default');

        // check if add new mapping group btn is disabld by default
        assert.true(Migrate.addMappingModal.isAddNewAgentGroupMappingBtnDisabled, 'Add new mapping group button is disabled by default');

        // show mandatory fields warning
        await Migrate.addMappingModal.clickSaveMapping();
        assert.ok(warningToastrSpy.called, 'Warning toastr is called for mandatory fields');
        assert.equal(warningToastrSpy.firstCall.args[0], this.intl.t('collab_widget.email.mandatory_fields_cannot_be_blank'), 'Warning toastr message is displayed for mandatory fields');

        await FormFields.selectBasicDropdownByClassName('target-workspace-select', 'Legal Admin');
        assert.false(Migrate.addMappingModal.isAddNewAgentGroupMappingBtnDisabled, 'Add new mapping group button is enabled after selecting target workspace');

        await Migrate.addMappingModal.clickSaveMapping();

        // group mapping cannot be null - show warning
        assert.ok(warningToastrSpy.called, 'Warning toastr is displayed for group mapping');
        assert.equal(warningToastrSpy.lastCall.args[0], this.intl.t('fs.workspaces.migrate.atleast_one_mapping'), 'Warning toastr message is displayed for group mapping');

        await Migrate.addMappingModal.clickAddNewAgentGroupMappingBtn();

        // display empty field error
        await Migrate.addMappingModal.clickSaveMapping();
        assert.dom('.select-label.select-error:first-of-type .error-label').exists();
        assert.dom('.select-label.select-error:first-of-type .error-label').hasText('t:fs.validation.required:()', 'Empty field error displayed');

        await FormFields.selectBasicDropdownByClassName('mapped-group .source-group-select', 'Change Team');
        await FormFields.selectBasicDropdownByClassName('mapped-group .target-group-select', 'Legal - Change Team');

        await Migrate.addMappingModal.clickAddNewAgentGroupMappingBtn();

        await FormFields.selectBasicDropdownByClassName('mapped-group .source-group-select', 'Database Team');
        await FormFields.selectBasicDropdownByClassName('mapped-group .target-group-select', 'Legal - Change Team');

        await Migrate.addMappingModal.mappedGroups.objectAt(1).clickRemoveMappedGroup();

        this.server.get('/api/_/data-migration-mappings', () => ({
            data_migration_mappings: [
                MIGRATION_MAPPINGS[0]
            ],
        }));

        await Migrate.addMappingModal.clickSaveMapping();

        assert.equal(Migrate.migrationCards.length, 1, 'Mapping added successfully');

        // cancel add mapping modal
        await Migrate.clickAddMapping();
        await Migrate.addMappingModal.clickCancelMapping();
        assert.false(Migrate.addMappingModalVisible, 'Add Mapping modal is not visible');
    });

    test('edit a mapping', async function (assert) {
        await renderComponent();

        await Migrate.migrationCards.objectAt(0).editBtn();
        assert.equal(Migrate.addMappingModal.title,
            this.intl.t('fs.common.edit_mapping'), 'Edit mapping title is displayed');

        await Migrate.addMappingModal.clickCancelMapping();
    });

    test('delete a mapping', async function(assert) {
        await renderComponent();

        await Migrate.migrationCards.objectAt(1).deleteBtn();

        assert.equal(Migrate.confirmDeleteMappingTitle, this.intl.t('fs.workspaces.migrate.delete_mapping.delete_mapping_title'), 'Confirm delete title is displayed');
        assert.equal(Migrate.confirmDeleteMappingBody, this.intl.t('fs.workspaces.migrate.delete_mapping.confirm_delete_body', { to: "Test workspace" }), 'Confirm delete body is displayed');

        await Migrate.confirmDeleteMapping();

        assert.equal(Migrate.migrationCards.length, 1, 'Mapping deleted successfully');
    });
})