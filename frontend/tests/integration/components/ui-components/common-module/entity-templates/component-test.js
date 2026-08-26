import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { render, settled } from '@ember/test-helpers';
import { set, setProperties } from '@ember/object';
import { hbs } from 'ember-cli-htmlbars';
import EntityTemplates from 'freshservice/tests/pages/components/ui-components/common-module/entity-templates';
import { MODULE_CONFIG } from 'freshservice/constants/tickets/module-config';
import commonUtils from 'freshservice/utils/common';
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import templatesList from 'freshservice/mirage/fixtures/ticket-templates';
import ticketsFixture from 'freshservice/mirage/fixtures/tickets';
import workspaceList from 'freshservice/mirage/fixtures/workspaces/list';
import sinon from 'sinon';
import resetStorages from 'ember-local-storage/test-support/reset-storage';
import { selectChoose } from 'ember-power-select/test-support';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { GLOBAL_WORKSPACE_DISPLAY_ID, PRIMARY_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';

const MOCK_DATA = {
	emptyTicketTemplates: {
		ticket_templates: [],
		meta: { max_template_count: 0 }
	},
	invalidTemplate: {
		id: '35',
		name: 'template that does not exist'
	}
};

async function validateNewTemplateURL(assert, privilegedWS, currentWorkspaceId, urlWorkspaceId) {
	stubCurrentUser({
		privileges: ['manage_ticket_templates'],
		userData: { privileged_workspaces: { manage_ticket_templates: privilegedWS } }
	});
	setProperties(this, { currentWorkspaceId });

	const sinon = getSinonContext();
	const commonUtilsStub = sinon.stub(commonUtils, 'openUrl');
	this.server.get('/api/_/ticket-templates', () => MOCK_DATA.emptyTicketTemplates);
	await render(hbs`<UiComponents::CommonModule::EntityTemplates
		@module={{this.config.module}}
		@selectedTemplate={{this.selectedTemplate}}
		@onTemplateTaskInitiated={{this.onTemplateTaskInitiated}}
		@workspaceId={{currentWorkspaceId}}/>`);

	await FormFields.selectSingle('template', '0');
	const url = `/ws/${urlWorkspaceId}/admin/ticket_templates/new`;
	assert.ok(commonUtilsStub.calledWithMatch(url));
	commonUtilsStub.restore();
}

const TEMPLATE_MODEL_NAME = `${MODULE_CONFIG.module}-template`;

async function renderComponent() {
	await render(hbs`<UiComponents::CommonModule::EntityTemplates
			@module={{this.config.module}}
			@selectedTemplate={{this.selectedTemplate}}
			@onTemplateTaskInitiated={{this.onTemplateTaskInitiated}}/>`);
}


module('Integration | Component | ui-components/common-module/entity-templates', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(function () {
		stubCurrentAccount({
			isSingleWsMode: true,
			isMultiWorkspace: false
		});
		stubCurrentUser({
			privileges: ['manage_ticket_templates'],
			userData: { privileged_workspaces: { manage_ticket_templates: [8] } }
		});
		this.set('config', MODULE_CONFIG);
		this.set('selectedTemplate', null);
		this.set('onTemplateTaskInitiated', sinon.fake((task, selectedTemplate) => set(this, 'selectedTemplate', selectedTemplate)));
		window.localStorage.removeItem('storage:entity-templates');
		resetStorages();
	});

	test('Show render ticket templates component', async function (assert) {
		await renderComponent();
		assert.ok(EntityTemplates.isTemplatesRendered);
		assert.ok(EntityTemplates.hasTemplatesDropdown);
	});

	test('should not show clear button by default', async function (assert) {
		await renderComponent();
		assert.notOk(EntityTemplates.hasClearTemplatesBtn);
	});

	test('should be able to select from available list of template', async function (assert) {
		await renderComponent();
		await FormFields.selectSingle('template', '0');

		const templateField = await FormFields.getDataForField('template', true);
		assert.equal(templateField.selected, templatesList[0].name, '[Template] field is selected with first option value');
	});

	test('should call onTemplateTaskInitiated event when template is selected', async function (assert) {
		await renderComponent();
		await FormFields.selectSingle('template', '0');

		assert.true(this.onTemplateTaskInitiated.calledOnce);
	});

	test('should call onTemplateSelected event when template is fetched', async function (assert) {
		this.set('onTemplateSelected', sinon.spy());
		await render(hbs`<UiComponents::CommonModule::EntityTemplates
			@module={{this.config.module}}
			@selectedTemplate={{this.selectedTemplate}}
			@onTemplateTaskInitiated={{this.onTemplateTaskInitiated}}
			@onTemplateSelected={{this.onTemplateSelected}}/>`);
		await FormFields.selectSingle('template', '0');

		assert.true(this.onTemplateSelected.calledOnce);
	});

	test('should not show recent list if there are no items in cache', async function (assert) {
		await renderComponent();
		assert.notOk(EntityTemplates.haRecentTemplates);
	});

	test('should show recent list if there are items in cache', async function (assert) {
		const entityTemplates = this.owner.lookup('service:entity-templates');
		entityTemplates.addToRecentTemplates(TEMPLATE_MODEL_NAME, templatesList[0]);
		await renderComponent();

		assert.ok(EntityTemplates.haRecentTemplates);
	});

	test('should be able to select template from recent templates', async function (assert) {
		const entityTemplates = this.owner.lookup('service:entity-templates');
		entityTemplates.addToRecentTemplates(TEMPLATE_MODEL_NAME, templatesList[0]);
		await renderComponent();
		await EntityTemplates.applyRecentTemplate();

		const templateField = await FormFields.getDataForField('template', true);
		assert.equal(templateField.selected, templatesList[0].name, '[Template] field is selected with first option value');
	});

	test('should show create template button when there are no templates', async function (assert) {
		await renderComponent();

		await EntityTemplates.triggerTemplateDropdown();
		await EntityTemplates.searchTemplate(MOCK_DATA.invalidTemplate.name);

		assert.ok(EntityTemplates.hasCreateTemplateBtn);
	});

	test('should navigate to legacy create templates page when create template button is clicked', async function (assert) {
		const sinon = getSinonContext();
		const commonUtilsStub = sinon.stub(commonUtils, 'openUrl');
		await render(hbs`<UiComponents::CommonModule::EntityTemplates
			@module={{this.config.module}}
			@selectedTemplate={{this.selectedTemplate}}
			@onTemplateTaskInitiated={{this.onTemplateTaskInitiated}}/>`);

		await EntityTemplates.triggerTemplateDropdown();
		await EntityTemplates.searchTemplate(MOCK_DATA.invalidTemplate.name);
		await selectChoose(`[data-test-field-name='template']`, '.ember-power-select-option', '0');

		assert.ok(commonUtilsStub.calledWithMatch('/ws/2/admin/ticket_templates/new'));
		commonUtilsStub.restore();
	});

	test('should not show search option if templates list is empty', async function (assert) {
		this.server.get('/api/_/ticket-templates', () => MOCK_DATA.emptyTicketTemplates);
		await renderComponent();

		await EntityTemplates.triggerTemplateDropdown();
		assert.notOk(EntityTemplates.hasTemplateSearch);
	});

	test('should be able to create new template when templates list is empty', async function (assert) {
		const sinon = getSinonContext();
		const commonUtilsStub = sinon.stub(commonUtils, 'openUrl');
		this.server.get('/api/_/ticket-templates', () => MOCK_DATA.emptyTicketTemplates);
		await renderComponent();

		await EntityTemplates.triggerTemplateDropdown();
		await selectChoose(`[data-test-field-name='template']`, '.ember-power-select-option', '0');

		assert.ok(commonUtilsStub.calledWithMatch('/ws/2/admin/ticket_templates/new'));
		commonUtilsStub.restore();
	});

	test('should be able validate cache by removing invalid templates from cache', async function (assert) {
		const entityTemplates = this.owner.lookup('service:entity-templates');
		entityTemplates.addToRecentTemplates(TEMPLATE_MODEL_NAME, MOCK_DATA.invalidTemplate);
		await renderComponent();

		assert.notOk(EntityTemplates.haRecentTemplates);
	});

	test('should be able to clear template once applied', async function (assert) {
		await renderComponent();

		assert.notOk(EntityTemplates.hasClearTemplatesBtn);
		await FormFields.selectSingle('template', '0');

		assert.ok(EntityTemplates.hasClearTemplatesBtn);
		await EntityTemplates.clearAppliedTemplate();
		assert.notOk(EntityTemplates.hasClearTemplatesBtn);
		const templateField = await FormFields.getDataForField('template', true);
		assert.equal(templateField.selected, null, '[Template] field is empty');
	});

	test('should show flash message when getting template fails', async function (assert) {
		this.server.get(`/api/_/ticket-templates/${templatesList[0].id}`, { error: ['Error'] }, 500);
		const dangerFlashSpy = spyFlashMessage('danger');
		await renderComponent();

		await FormFields.selectSingle('template', '0');

		assert.ok(dangerFlashSpy.calledOnce);
	});

	test('When user has privilege for Global WS, New Template url should be based on current workspace', async function(assert) {
		assert.expect(1);
		const privilegedWS = [1];
		const currentWorkspaceId = 3;
		const urlWorkspaceId = currentWorkspaceId;
		await validateNewTemplateURL.call(this, assert, privilegedWS, currentWorkspaceId, urlWorkspaceId);
	});

	test('When user has privilege for current WS alone, New Template url should be based on current workspace', async function(assert) {
		assert.expect(1);
		const privilegedWS = [2, 4];
		const currentWorkspaceId = 4;
		const urlWorkspaceId = currentWorkspaceId;
		await validateNewTemplateURL.call(this, assert, privilegedWS, currentWorkspaceId, urlWorkspaceId);
	});

	test('When user has NO privilege for current WS, New Template url should be based on Primary workspace', async function(assert) {
		assert.expect(1);
		const privilegedWS = [2, 3];
		const currentWorkspaceId = 4;
		const urlWorkspaceId = PRIMARY_WORKSPACE_DISPLAY_ID;
		await validateNewTemplateURL.call(this, assert, privilegedWS, currentWorkspaceId, urlWorkspaceId);
	});

	test('When users current workspace is Global WS, New Template url should be based on Primary workspace', async function(assert) {
		assert.expect(1);
		const privilegedWS = [1];
		const currentWorkspaceId = GLOBAL_WORKSPACE_DISPLAY_ID;
		const urlWorkspaceId = PRIMARY_WORKSPACE_DISPLAY_ID;
		await validateNewTemplateURL.call(this, assert, privilegedWS, currentWorkspaceId, urlWorkspaceId);
	});

	test('ESM: On clear search input, reset the options if any', async function(assert) {
		this.owner.lookup('service:store').pushPayload({ 'workspace': workspaceList.workspaces });
		this.server.get('/api/_/ticket-templates', () => {
			const templates = templatesList.map((template) => ({
				...template,
				workspace_id: workspaceList.workspaces[0].id
			}));
			return {
				ticket_templates: templates,
				meta: { max_template_count: 0 }
			}
		});

		stubCurrentAccount({
			isSingleWsMode: false,
			isMultiWorkspaceMode: true
		});

		await renderComponent();

		await EntityTemplates.triggerTemplateDropdown();
		await EntityTemplates.searchTemplate(MOCK_DATA.invalidTemplate.name);

		assert.ok(EntityTemplates.hasCreateTemplateBtn);
		await EntityTemplates.searchTemplate("");
		assert.ok(EntityTemplates.hasWorkspaceLogoInDropdown);
	});

	test('MSP_ENV: should display Global Templates section with name in template dropdown', async function (assert) {
		// Setup global workspace templates
		const globalWorkspace = { id: 1, name: 'Global Workspace', isGlobal: true };
		this.owner.lookup('service:store').pushPayload({ 'workspace': [globalWorkspace, ...workspaceList.workspaces] });

		this.server.get('/api/_/ticket-templates', () => {
			const templates = [
				{ id: "1", name: 'Global Hardware Request', workspace_id: 1 },
				{ id: "2", name: 'Global Software Request', workspace_id: 1 },
				{ id: "3", name: 'Client Template', workspace_id: workspaceList.workspaces[0].id }
			];
			return {
				ticket_templates: templates,
				meta: { max_template_count: 3 }
			};
		});

		stubCurrentAccount({
			isMultiWorkspaceMode: true,
			isSingleWsMode: false
		});

		await renderComponent();
		await EntityTemplates.triggerTemplateDropdown();

		// Verify Global Templates section is shown with proper icon and title (MSP mode behavior)
		assert.equal(EntityTemplates.globalTemplateGroups.length, 1, 'Should show Global Templates section in MSP mode');
		assert.equal(EntityTemplates.globalTemplateGroups[0].groupName, 't:fs.templates.global_templates:()',
			'Should show "Global Templates" as section title');
		assert.equal(EntityTemplates.globalTemplateGroups[0].templates.length, 2, 'Should show 2 templates in Global Templates section');
		assert.equal(EntityTemplates.globalTemplateGroups[0].templates[0].text, 'Global Hardware Request',
			'Should show "Global Hardware Request" template');
		assert.equal(EntityTemplates.globalTemplateGroups[0].templates[1].text, 'Global Software Request',
			'Should show "Global Software Request" template');
	});

	test('MSP_ENV: should display non-global templates section with name in template dropdown', async function (assert) {
		// Setup global workspace templates
		const globalWorkspace = { id: 1, name: 'Global Workspace', isGlobal: true };
		this.owner.lookup('service:store').pushPayload({ 'workspace': [globalWorkspace, ...workspaceList.workspaces] });

		this.server.get('/api/_/ticket-templates', () => {
			const templates = [
				{ id: "1", name: 'Global Hardware Request', workspace_id: 1 },
				{ id: "2", name: 'Global Software Request', workspace_id: 1 },
				{ id: "3", name: 'Client Template', workspace_id: workspaceList.workspaces[0].id }
			];
			return {
				ticket_templates: templates,
				meta: { max_template_count: 3 }
			};
		});

		stubCurrentAccount({
			isMultiWorkspaceMode: true,
			isSingleWsMode: false
		});

		await renderComponent();
		await EntityTemplates.triggerTemplateDropdown();

		// Verify Global Templates section is shown with proper icon and title (MSP mode behavior)
		assert.equal(EntityTemplates.nonGlobalTemplateGroups.length, 1, 'Should show non-global templates section in MSP mode');
		assert.equal(EntityTemplates.nonGlobalTemplateGroups[0].groupName, workspaceList.workspaces[0].name,
			'Should show client name as section title');
		assert.equal(EntityTemplates.nonGlobalTemplateGroups[0].templates.length, 1, 'Should show 1 template in non-global templates section');
		assert.equal(EntityTemplates.nonGlobalTemplateGroups[0].templates[0].text, 'Client Template',
			'Should show "Client Template" template');
	});

	test('MSP_ENV: should search templates by client name and show all client templates', async function (assert) {
		// Setup multi-workspace templates with different clients
		this.owner.lookup('service:store').pushPayload({ 'workspace': workspaceList.workspaces });
		this.server.get('/api/_/ticket-templates', () => {
			const templates = [
				{ id: "1", name: 'Hardware Request', workspace_id: workspaceList.workspaces[0].id },
				{ id: "2", name: 'Software Request', workspace_id: workspaceList.workspaces[0].id },
				{ id: "3", name: 'Access Request', workspace_id: workspaceList.workspaces[1].id },
				{ id: "4", name: 'Network Setup', workspace_id: workspaceList.workspaces[1].id }
			];
			return {
				ticket_templates: templates,
				meta: { max_template_count: 4 }
			};
		});

		stubCurrentAccount({
			isMultiWorkspaceMode: true,
			isSingleWsMode: false
		});

		await renderComponent();
		await EntityTemplates.triggerTemplateDropdown();

		// Search by client name should show all templates for that client (MSP search behavior)
		await EntityTemplates.searchTemplate(workspaceList.workspaces[0].name);

		// In MSP mode, searching by client name should show ALL templates for that client
		assert.equal(EntityTemplates.templateGroups.length, 1,
			'Should show only the matching client group');
		assert.equal(EntityTemplates.templateGroups[0].groupName, workspaceList.workspaces[0].name,
			'Should show the searched client name in group header');
		assert.equal(EntityTemplates.templateGroups[0].templates[0].text, 'Hardware Request',
			'Should show first template of the client');
		assert.equal(EntityTemplates.templateGroups[0].templates[1].text, 'Software Request',
			'Should show second template of the client');
	});

	test('MSP_ENV: should search templates by template name across all clients', async function (assert) {
		// Setup multi-workspace templates
		this.owner.lookup('service:store').pushPayload({ 'workspace': workspaceList.workspaces });
		this.server.get('/api/_/ticket-templates', () => {
			const templates = [
				{ id: "1", name: 'Hardware Request', workspace_id: workspaceList.workspaces[0].id },
				{ id: "2", name: 'Software Request', workspace_id: workspaceList.workspaces[0].id },
				{ id: "3", name: 'Hardware Setup', workspace_id: workspaceList.workspaces[1].id },
				{ id: "4", name: 'Network Setup', workspace_id: workspaceList.workspaces[1].id }
			];
			return {
				ticket_templates: templates,
				meta: { max_template_count: 4 }
			};
		});

		stubCurrentAccount({
			isMultiWorkspaceMode: true,
			isSingleWsMode: false
		});

		await renderComponent();
		await EntityTemplates.triggerTemplateDropdown();

		// Search by template name should show matching templates across clients (MSP cross-client search)
		await EntityTemplates.searchTemplate('Hardware');

		// In MSP mode, searching by template name should show matching templates from all clients
		assert.equal(EntityTemplates.templateGroups.length, 2,
			'Should show groups from multiple clients with matching templates');
		assert.equal(EntityTemplates.templateGroups[0].groupName, workspaceList.workspaces[0].name,
			'Should show the first client name in group header');
		assert.equal(EntityTemplates.templateGroups[0].templates[0].text, 'Hardware Request',
			'Should show "Hardware Request" template from first client');
		assert.equal(EntityTemplates.templateGroups[1].templates[0].text, 'Hardware Setup',
			'Should show "Hardware Setup" template from second client');
	});

	test('MSP_ENV: should filter recent templates based on parent workspace id; show all if no parentWorkspaceId', async function(assert) {
		// Setup workspaces and templates
		const templates = [
			{ id: "1", name: 'Hardware Request', workspace_id: workspaceList.workspaces[0].id },
			{ id: "2", name: 'Software Request', workspace_id: workspaceList.workspaces[0].id },
			{ id: "3", name: 'Hardware Setup', workspace_id: workspaceList.workspaces[1].id },
			{ id: "4", name: 'Network Setup', workspace_id: workspaceList.workspaces[1].id }
		];
		this.owner.lookup('service:store').pushPayload({ 'workspace': workspaceList.workspaces });
		this.server.get('/api/_/ticket-templates', () => {

			return {
				ticket_templates: templates,
				meta: { max_template_count: 4 }
			};
		});

		stubCurrentAccount({
			isMultiWorkspaceMode: true,
			isSingleWsMode: false
		});

		// Simulate recent templates in local storage for both workspaces
		const entityTemplatesService = this.owner.lookup('service:entity-templates');
		const templateModelName = 'ticket-template';
		entityTemplatesService.addToRecentTemplates(templateModelName, templates[0]);
		entityTemplatesService.addToRecentTemplates(templateModelName, templates[3]);

		setProperties(this, {
			config: { module: 'ticket' },
			parentWorkspaceId: workspaceList.workspaces[0].id
		});
		await render(hbs`<UiComponents::CommonModule::EntityTemplates
			@module={{this.config.module}}
			@parentWorkspaceId={{this.parentWorkspaceId}}
			@selectedTemplate={{this.selectedTemplate}}
			@onTemplateTaskInitiated={{this.onTemplateTaskInitiated}}/>`);

		assert.true(EntityTemplates.haRecentTemplates, 'Recent templates section is visible');
		assert.equal(
			EntityTemplates.recentTemplates[0].templateName,
			'Hardware Request',
			'Shows Hardware Request in recent templates from the parent workspace'
		);
	});

	test('MSP_ENV: should call store.query with workspace_id when parentWorkspaceId is provided', async function(assert) {
		assert.expect(1);

		// Setup workspaces
		this.owner.lookup('service:store').pushPayload({ 'workspace': workspaceList.workspaces });

		// Spy on store.query method
		const store = this.owner.lookup('service:store');
		const storeQuerySpy = sinon.spy(store, 'query');

		stubCurrentAccount({
			isMultiWorkspaceMode: true,
			isSingleWsMode: false
		});

		setProperties(this, {
			config: { module: 'ticket' },
			parentWorkspaceId: workspaceList.workspaces[0].id
		});

		await render(hbs`<UiComponents::CommonModule::EntityTemplates
			@module={{this.config.module}}
			@parentWorkspaceId={{this.parentWorkspaceId}}
			@selectedTemplate={{this.selectedTemplate}}
			@onTemplateTaskInitiated={{this.onTemplateTaskInitiated}}/>`);

		// Check if store.query was called with workspace_id parameter
		assert.ok(storeQuerySpy.calledWith('ticket-template', { workspace_id: workspaceList.workspaces[0].id }),
			'store.query should be called with workspace_id parameter when parentWorkspaceId is provided');

		// Restore the original method
		storeQuerySpy.restore();
	});

	test('MSP_ENV: should not call store.query with workspace_id when parentWorkspaceId is not provided', async function(assert) {
		assert.expect(2);

		// Setup workspaces
		this.owner.lookup('service:store').pushPayload({ 'workspace': workspaceList.workspaces });

		// Spy on store.query method
		const store = this.owner.lookup('service:store');
		const storeQuerySpy = sinon.spy(store, 'query');

		stubCurrentAccount({
			isMultiWorkspaceMode: true,
			isSingleWsMode: false
		});

		await render(hbs`<UiComponents::CommonModule::EntityTemplates
			@module={{this.config.module}}
			@selectedTemplate={{this.selectedTemplate}}
			@onTemplateTaskInitiated={{this.onTemplateTaskInitiated}}/>`);

		// Check that store.query was called but NOT with workspace_id parameter
		assert.ok(storeQuerySpy.called, 'store.query should be called');
		assert.notOk(storeQuerySpy.calledWith('ticket-template', { workspace_id: sinon.match.any }),
			'store.query should not be called with workspace_id parameter when parentWorkspaceId is not provided');

		// Restore the original method
		storeQuerySpy.restore();
	});

	test('D42: when template has deviceIds/assetIds/resourceIds/businessappIds, fetches D42 CIs and sets entityData with transformed assets and IDs', async function (assert) {
		assert.expect(6);
		const sinon = getSinonContext();

		stubCurrentAccount({
			isSingleWsMode: true,
			isD42Enabled: true
		});

		// Override API: return template with template_data that includes D42 IDs so component enters D42 branch
		this.server.get('/api/_/ticket-templates/:id', (schema, request) => {
			const ticket = ticketsFixture.find((t) => t.subject === 'Test ticket (With all custom fields set)');
			const templatePayload = commonUtils.deepCloneNestedObject({
				...templatesList.find((item) => item.id === request.params.id),
				template_data: { ...ticket, workspace_id: 8, device_ids: [1], asset_ids: [2], resource_ids: [3], businessapp_ids: [4] }
			});
			delete templatePayload.template_data.id;
			delete templatePayload.template_data.requester;
			return { ticket_template: templatePayload };
		});

		const d42Response = {
			devices: [{ device_id: 1, name: 'Device 1' }],
			assets: [{ asset_id: 2, name: 'Asset 1' }],
			resources: [{ id: 3, resource_name: 'Resource 1' }],
			businessapps: [{ businessapp_id: 4, name: 'Service 1' }]
		};
		const fetchService = this.owner.lookup('service:fetch');
		sinon.stub(fetchService, 'request').resolves(d42Response);

		this.set('onTemplateSelected', sinon.spy());
		this.set('getWorkspaceFields', () => Promise.resolve([]));

		await render(hbs`<UiComponents::CommonModule::EntityTemplates
			@module={{this.config.module}}
			@selectedTemplate={{this.selectedTemplate}}
			@onTemplateTaskInitiated={{this.onTemplateTaskInitiated}}
			@onTemplateSelected={{this.onTemplateSelected}}
			@getWorkspaceFields={{this.getWorkspaceFields}}/>`);

		await FormFields.selectSingle('template', '0');
		await settled();

		assert.true(this.onTemplateSelected.calledOnce, 'onTemplateSelected should be called');
		const callArg = this.onTemplateSelected.firstCall.args[0];
		assert.ok(callArg.entityData, 'entityData should be set');
		const assets = callArg.entityData.assets;
		const isAssetsArrayLike = Array.isArray(assets) || (assets && typeof assets.toArray === 'function');
		assert.true(isAssetsArrayLike, 'entityData.assets should be array-like');
		const assetsArr = assets && typeof assets.toArray === 'function' ? assets.toArray() : (Array.isArray(assets) ? assets : []);
		assert.ok(assetsArr.length > 0, 'entityData.assets should contain transformed D42 items');
		const hasDeviceIds = Array.isArray(callArg.entityData.deviceIds) || (callArg.entityData.deviceIds && typeof callArg.entityData.deviceIds.toArray === 'function');
		assert.true(hasDeviceIds, 'entityData.deviceIds should be set');
		const hasAssetIds = Array.isArray(callArg.entityData.assetIds) || (callArg.entityData.assetIds && typeof callArg.entityData.assetIds.toArray === 'function');
		assert.true(hasAssetIds, 'entityData.assetIds should be set');
	});

	test('D42: when fetchD42Cis fails, shows danger flash and does not throw', async function (assert) {
		assert.expect(2);
		const sinon = getSinonContext();

		stubCurrentAccount({
			isSingleWsMode: true,
			isD42Enabled: true
		});

		// Override API: return template with template_data that includes D42 IDs (camelCase + snake_case) so component calls fetchD42Cis
		this.server.get('/api/_/ticket-templates/:id', (schema, request) => {
			const ticket = ticketsFixture.find((t) => t.subject === 'Test ticket (With all custom fields set)');
			const templatePayload = commonUtils.deepCloneNestedObject({
				...templatesList.find((item) => item.id === request.params.id),
				template_data: {
					...ticket,
					workspace_id: 8,
					device_ids: [1],
					asset_ids: [2]
				}
			});
			delete templatePayload.template_data.id;
			delete templatePayload.template_data.requester;
			return { ticket_template: templatePayload };
		});

		const fetchService = this.owner.lookup('service:fetch');
		sinon.stub(fetchService, 'request').rejects(new Error('D42 API error'));

		const flashMessages = this.owner.lookup('service:flash-messages');
		const dangerFlashSpy = sinon.spy(flashMessages, 'danger');

		this.set('getWorkspaceFields', () => Promise.resolve([]));
		this.set('onTemplateSelected', sinon.spy());

		await render(hbs`<UiComponents::CommonModule::EntityTemplates
			@module={{this.config.module}}
			@selectedTemplate={{this.selectedTemplate}}
			@onTemplateTaskInitiated={{this.onTemplateTaskInitiated}}
			@onTemplateSelected={{this.onTemplateSelected}}
			@getWorkspaceFields={{this.getWorkspaceFields}}/>`);

		await FormFields.selectSingle('template', '0');
		await settled();

		assert.true(dangerFlashSpy.calledOnce, 'flashMessages.danger should be called on fetch error');
		assert.true(this.onTemplateSelected.calledOnce, 'onTemplateSelected should still be called with entityData');
	});
});
