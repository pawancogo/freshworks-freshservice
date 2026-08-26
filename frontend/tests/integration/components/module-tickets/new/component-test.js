import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render, settled } from '@ember/test-helpers';

import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import NewTicket from 'freshservice/tests/pages/components/module-tickets/new-ticket';
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import { selectChoose } from 'ember-power-select/test-support';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import workspaceListData from 'freshservice/mirage/fixtures/workspaces/list';

module('Integration | Component | module-tickets/new', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(function() {
		this.store = this.owner.lookup('service:store');
		this.marketplaceAdapter = this.owner.lookup('service:marketplaceAdapter');
		this.sinon = getSinonContext();
		this.sinon.stub(this.marketplaceAdapter, 'initializeMarketplaceManager');
		stubCurrentUser({
			userData:{
				privileged_workspaces:{
					manage_tickets: [8, 2]
				}
			}
		});
	});

	function createApp(workspaceId) {
		return [
			{
				id: 1,
				displayName: 'dummy',
				location: 'new_ticket_sidebar',
				appInstance: {
					workspaceId: workspaceId,
				},
				element: {
					addEventListener: (_event, _listener) => { // eslint-disable-line
						
					},
					removeEventListener: (_event, _listner) => { // eslint-disable-line
						
					},
				},
				trigger: (_args) => {}, // eslint-disable-line
			},
		];
	}

	hooks.afterEach(function() {
		this.owner.destroy('service:marketplaceAdapter');
	});

	test('Should be able to render New ticket page elements', async function (assert) {
		this.sinon.stub(this.marketplaceAdapter, 'getApps').returns([]);
		await render(hbs`<ModuleTickets::New />`);

		assert.ok(NewTicket.hasBreadCrumbs, 'Breadcrumbs is visible');
		assert.ok(NewTicket.hasNewTicketsForm, 'New Ticket form is visible');
		assert.ok(NewTicket.hasRelatedArticlesSection, 'Related article sidebar is visible');
	});

	test('Should be able render the related articles when subject is filled', async function (assert) {
		this.sinon.stub(this.marketplaceAdapter, 'getApps').returns([]);
		await render(hbs`<ModuleTickets::New />`);

		assert.ok(NewTicket.isRelatedArticlesListEmpty, 'Empty State is visible');
		assert.ok(NewTicket.hasSubject);

		await NewTicket.fillSubject('Test'); // will return no more than 5 results

		assert.ok(NewTicket.hasRelatedArticlesList, 'Related Articles are visible');
		assert.notOk(NewTicket.hasRelatedArticlesShowAllLink, 'Show All results link not visible');

		await NewTicket.fillSubject('el'); // will return more than 5 results

		assert.ok(NewTicket.hasRelatedArticlesShowAllLink, 'Show All results link is visible');
	});

	test('Should not show apps pane when there are no market place apps installed', async function (assert) {
		this.sinon.stub(this.marketplaceAdapter, 'getApps').returns([]);
		await render(hbs`<ModuleTickets::New />`);

		assert.ok(NewTicket.hasRelatedArticlesSection, 'Related Articles are visible');
		assert.notOk(NewTicket.hasAppsIconPane, 'Apps pane is not visible');
		this.owner.destroy('service:marketplaceAdapter');
	});

	test('Should show related articles widget and show articles list on subject updated when related articles are rendered as widget', async function (assert) {
		this.sinon.stub(this.marketplaceAdapter, 'getApps').returns([{
			id:1,
			displayName: 'dummy',
			location: 'new_ticket_sidebar'
		}]);

		await render(hbs`<ModuleTickets::New />`);

		assert.ok(NewTicket.hasAppsIconPane, 'Apps pane is visible');
		assert.ok(NewTicket.isRelatedArticlesWidgetExpanded, 'Related Articles are visible as the widget will expanded by default');
		assert.notOk(NewTicket.hasRelatedArticlesList, 'No Related Articles are shown until subject is entered');

		await NewTicket.fillSubject('Test');

		assert.ok(NewTicket.hasRelatedArticlesList, 'Related Articles are visible');
	});

	test('Should expand related articles widget and show articles list on subject updated when related articles are rendered as widget and is collapsed', async function (assert) {
		this.sinon.stub(this.marketplaceAdapter, 'getApps').returns([{
			id:1,
			displayName: 'dummy',
			location: 'new_ticket_sidebar'
		}]);

		await render(hbs`<ModuleTickets::New />`);

		assert.ok(NewTicket.hasAppsIconPane, 'Apps pane is visible');
		assert.ok(NewTicket.isRelatedArticlesWidgetExpanded, 'Related Articles section is expanded by default');

		await NewTicket.toggleRelatedArticlesWidget(); // Collapsed
		assert.notOk(NewTicket.isRelatedArticlesWidgetExpanded, 'Related Articles are not visible as widged is collapsed');

		await NewTicket.fillSubject('Test');
		assert.ok(NewTicket.isRelatedArticlesWidgetExpanded, 'Related Articles are visible as widget is expanded when subject is changed');
		assert.ok(NewTicket.hasRelatedArticlesList, 'Related Articles are visible');
	});

	test('Should re init marketplace apps on template change', async function (assert) {
		stubCurrentAccount({
			features: ['form_templates']
		});
		stubCurrentUser({
			privileges: ['manage_tickets'],
			userData:{
				privileged_workspaces:{
					manage_tickets: [8]
				}
			}
		});
		this.sinon.stub(this.marketplaceAdapter, 'getApps').returns([{
			id:1,
			displayName: 'dummy',
			location: 'new_ticket_sidebar'
		}]);

		this.marketplaceAdapter.initializeMarketplaceManager.restore();
		const stub = this.sinon.stub(this.marketplaceAdapter, 'initializeMarketplaceManager')
		.callsFake(() => Promise.resolve());

		await render(hbs`<ModuleTickets::New />`);

		// select first option in select template dropdown
		await selectChoose('[data-test-field-name="template"] .ember-power-select-trigger', '.ember-power-select-option', '0');

		// stub first triggerd initially when component load, this time it retrigger when template change, hence count 2.
		assert.equal(stub.callCount, 2, 'marketplace re initialize');
	});

    test('Should be able to render New Major Incident ticket form', async function (assert) {
		this.sinon.stub(this.marketplaceAdapter, 'getApps').returns([]);
		await render(hbs`<ModuleTickets::New @majorIncidentModule = {{true}}/>`);

		assert.ok(NewTicket.hasBreadCrumbs, 'Breadcrumbs is visible');
		assert.ok(NewTicket.hasNewTicketsForm, 'New Ticket form is visible');
		assert.ok(NewTicket.hasRelatedArticlesSection, 'Related article sidebar is visible');
	});

	test('Should not render entity template in case of new major incident ticket form', async function (assert) {
		this.sinon.stub(this.marketplaceAdapter, 'getApps').returns([]);
		await render(hbs`<ModuleTickets::New @majorIncidentModule = {{true}}/>`);

		assert.notOk(NewTicket.hasEntityTemplateVisible);
	});

	test('Should show apps when there are market place apps installed and workspace is selected for multiworkspace mode', async function (assert) {
		stubCurrentUser({ isAgent: true, workspaceIds: [2, 8] });
		stubCurrentAccount({
			workspace_level_app_installation_enabled: true,
			isMultiWorkspaceMode: true,
			features: ['connector_apps'],
		});
		window.CONNECTOR_APPS_IDS = [448911];
		this.sinon
			.stub(this.marketplaceAdapter, 'getApps')
			.returns(Promise.resolve(createApp(8)));
		this.marketplaceAdapter.isMarketplaceScriptInitialized = true;

		await render(hbs`<ModuleTickets::New />`);
		await NewTicket.openWorkspaceDropdown();
		await selectChoose(
			'[data-test-field-name="workspaceId"] .ember-power-select-trigger',
			'.ember-power-select-option',
			'0'
		);
		assert
			.dom('.marketplace-app-container [data-test-id^="marketplace-app-"]')
			.exists({ count: 1 });
		assert.ok(
			NewTicket.hasRelatedArticlesSection,
			'Related Articles are visible'
		);
		assert.ok(NewTicket.hasAppsIconPane, 'Apps pane is visible');
		this.owner.destroy('service:marketplaceAdapter');
	});

	test('Should not show apps when there are market place apps installed and workspace is not selected for multiworkspace mode', async function (assert) {
		stubCurrentUser({ isAgent: true, workspaceIds: [2, 8] });
		stubCurrentAccount({
			workspace_level_app_installation_enabled: true,
			isMultiWorkspaceMode: true,
			features: ['connector_apps'],
		});
		window.CONNECTOR_APPS_IDS = [448911];
		this.sinon
			.stub(this.marketplaceAdapter, 'getApps')
			.returns(Promise.resolve(createApp(8)));
		this.marketplaceAdapter.isMarketplaceScriptInitialized = true;

		await render(hbs`<ModuleTickets::New />`);
		assert
			.dom('.marketplace-app-container [data-test-id^="marketplace-app-"]')
			.doesNotExist();
		this.owner.destroy('service:marketplaceAdapter');
	});

	test('Should show apps when there are market place apps installed and workspace is selected for multiworkspace mode after selecting different workspace app should not show', async function (assert) {
		stubCurrentUser({ isAgent: true, workspaceIds: [2, 8] });
		stubCurrentAccount({
			workspace_level_app_installation_enabled: true,
			isMultiWorkspaceMode: true,
			features: ['connector_apps'],
		});
		this.store.pushPayload({ workspace: workspaceListData.workspaces });
		window.CONNECTOR_APPS_IDS = [448911];
		this.sinon
			.stub(this.marketplaceAdapter, 'getApps')
			.callsFake(({ location }) => {
				if (location === 'new_ticket_description_editor') {
					return Promise.resolve([]);
				}
				return Promise.resolve(createApp(8));
			});

		this.marketplaceAdapter.isMarketplaceScriptInitialized = true;

		await render(hbs`<ModuleTickets::New />`);
		await NewTicket.openWorkspaceDropdown();
		await selectChoose(
			'[data-test-field-name="workspaceId"] .ember-power-select-trigger',
			'.ember-power-select-option',
			'0'
		);
		assert
			.dom('.marketplace-app-container [data-test-id^="marketplace-app-"]')
			.exists({ count: 1 });
		await NewTicket.openWorkspaceDropdown();
		await selectChoose(
			'[data-test-field-name="workspaceId"] .ember-power-select-trigger',
			'.ember-power-select-option',
			'1'
		);

		assert
			.dom('.marketplace-app-container [data-test-id^="marketplace-app-"]')
			.doesNotExist();
			this.owner.destroy('service:marketplaceAdapter');
	});

	

	test('Should show apps when there are market place apps installed for singleWorkspace', async function (assert) {
		stubCurrentUser({ isAgent: true, workspaceIds: [2] });
		stubCurrentAccount({
			workspace_level_app_installation_enabled: true,
			isMultiWorkspaceMode: false,
			isSingleWsMode: true,
			features: ['connector_apps'],
		});
		window.CONNECTOR_APPS_IDS = [448911];
		this.sinon
			.stub(this.marketplaceAdapter, 'getApps')
			.returns(Promise.resolve(createApp(2)));
		this.marketplaceAdapter.isMarketplaceScriptInitialized = true;

		await render(hbs`<ModuleTickets::New />`);
		assert
			.dom('.marketplace-app-container [data-test-id^="marketplace-app-"]')
			.exists({ count: 1 });
		assert.ok(
			NewTicket.hasRelatedArticlesSection,
			'Related Articles are visible'
		);
		assert.ok(NewTicket.hasAppsIconPane, 'Apps pane is visible');
		this.owner.destroy('service:marketplaceAdapter');
	});

	test('Should show app in sidebar on template change when workspace level app installation is enabled and there are marketplace apps available', async function (assert) {
        stubCurrentAccount({
            workspace_level_app_installation_enabled: true,
            isMultiWorkspaceMode: true,
            features: ['connector_apps', 'form_templates'],
        });

        stubCurrentUser({
            isAgent: true,
            workspaceIds: [2, 8],
            privileges: ['manage_tickets'],
            userData:{
                privileged_workspaces:{
                    manage_tickets: [2, 8]
                }
            }
        });
		
        this.store.pushPayload({ workspace: workspaceListData.workspaces });
        
        // Create template that sets workspace to 8
        const createdTemplate = this.server.create('ticket-template', {
            id: 1,
            name: 'Test Template',
            workspace_id: 8,
            template_data: {
                subject: 'Test template subject',
                workspace_id: 8,
            }
        });
        
        // Override the endpoint to return the created template
        this.server.get('/api/_/ticket-templates', () => ({
            ticket_templates: [{
                id: createdTemplate.id,
                name: createdTemplate.name,
                workspace_id: createdTemplate.workspace_id,
                type: 'shared'
            }],
            meta: { max_template_count: 0 }
        }));
        
        // Override the GET by id endpoint to return the created template's full data
        this.server.get('/api/_/ticket-templates/:id', (schema, request) => {
            if (request.params.id === createdTemplate.id) {
                return {
                    ticket_template: {
                        id: createdTemplate.id,
                        name: createdTemplate.name,
                        template_data: createdTemplate.template_data
                    }
                };
            }
        });
        
        window.CONNECTOR_APPS_IDS = [448911];
        this.sinon.stub(this.marketplaceAdapter, 'getApps').returns(Promise.resolve(createApp(null)));
        this.marketplaceAdapter.isMarketplaceScriptInitialized = true;
        await render(hbs`<ModuleTickets::New />`);
        
        // Initially, no workspace is selected, so no apps should be visible
        assert.notOk(NewTicket.hasAppsIconPane, 'Apps pane is not visible before template is applied');
        assert.dom('.marketplace-app-container [data-test-id^="marketplace-app-"]').doesNotExist('App is not visible before template is applied');
        
        // Apply template which sets workspace to 8
        await FormFields.selectSingle('template', '0');
        await settled();
        
        // After template is applied, workspace is set and apps should be visible
        assert.ok(NewTicket.hasAppsIconPane, 'Apps pane is visible after template is applied');
        assert.dom('.marketplace-app-container [data-test-id^="marketplace-app-"]').exists({ count: 1 }, 'App is visible in sidebar after template is applied');
        this.owner.destroy('service:marketplaceAdapter');
    });
	test('MSP_ENV: Should not pass privilege parameter in workspace autocomplete when msp_client_acl feature is enabled', async function (assert) {
		let workspaceAutocompleteApiCalled = false;
		let apiParams = {};

		// Mock the workspace autocomplete API to capture parameters
		this.server.get('/search/autocomplete/workspaces', (schema, request) => {
			workspaceAutocompleteApiCalled = true;
			apiParams = request.queryParams;
			return {
				results: [
					{ id: 1, name: 'Test Workspace', state: 'active' }
				]
			};
		});

		stubCurrentAccount({
			msp: true,
			temp_features: ['msp_client_acl'],
			isMultiWorkspaceMode: true
		});

		this.sinon.stub(this.marketplaceAdapter, 'getApps').returns([]);
		await render(hbs`<ModuleTickets::New />`);

		// Trigger workspace field search
		await FormFields.autocompleteSelectMultiple('workspaceId', 'Test', 0);

		assert.ok(workspaceAutocompleteApiCalled, 'Workspace autocomplete API should be called');
		assert.notOk(apiParams.privilege, 'privilege parameter should NOT be present when msp_client_acl feature is enabled');
		assert.equal(apiParams.state, 'active', 'state parameter should be present');
	});

	test('MSP_ENV: Should pass privilege parameter in workspace autocomplete when msp_client_acl feature is disabled', async function (assert) {
		let workspaceAutocompleteApiCalled = false;
		let apiParams = {};

		// Mock the workspace autocomplete API to capture parameters
		this.server.get('/search/autocomplete/workspaces', (schema, request) => {
			workspaceAutocompleteApiCalled = true;
			apiParams = request.queryParams;
			return {
				results: [
					{ id: 1, name: 'Test Workspace', state: 'active' }
				]
			};
		});

		stubCurrentAccount({
			msp: true,
			temp_features: [], // msp_client_acl is NOT enabled
			isMultiWorkspaceMode: true
		});

		this.sinon.stub(this.marketplaceAdapter, 'getApps').returns([]);
		await render(hbs`<ModuleTickets::New />`);

		// Trigger workspace field search
		await FormFields.autocompleteSelectMultiple('workspaceId', 'Test', 0);

		assert.ok(workspaceAutocompleteApiCalled, 'Workspace autocomplete API should be called');
		assert.equal(apiParams.privilege, 'manage_tickets', 'privilege parameter should be present when msp_client_acl feature is disabled');
		assert.equal(apiParams.state, 'active', 'state parameter should be present');
	});
});
