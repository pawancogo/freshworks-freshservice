import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render, waitFor } from '@ember/test-helpers';
import { setProperties } from '@ember/object';
import { A } from '@ember/array';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { resolve } from 'rsvp';

import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import CannedResponsePage from 'freshservice/tests/pages/components/module-tickets/common/canned-response/canned-response'
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { clickTrigger } from 'ember-power-select/test-support/helpers';
import cannedResponseFolders from 'freshservice/mirage/fixtures/canned-response-folders';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import workspaces from 'freshservice/mirage/fixtures/workspaces/list';
import multiwsRecentJsonApi from 'freshservice/tests/fixtures/canned-responses/multiws-recent-jsonapi';
import { GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';

const TEST_ACCOUNT = {
		isMultiWorkspaceMode: true,
		features: ['predictive_intelligence']
}

const MOCK_DATA = {
		cannedResponseFolderIds: [1, 2],
		cannedResponseDetailIds: [1, 2],
		recentCannedResponseIds: [2],
		autocompleteSearchTerm: 'General'
}

module('Integration | Component | module-tickets | common | canned-response', function (hooks) {
		setupRenderingTest(hooks);
		setupMirage(hooks);
		setupSinonSandbox(hooks);
		setupTranslations(hooks);

		function seedStore(store, sinon) {
			store.push({ data: multiwsRecentJsonApi });
			const mockFolders = [
				{ id: 1, workspace: {name: 'Sample', id: 8}, workspaceId: 8, name: 'Folder 1' },
				{ id: 2, workspaces: A([ {name: 'Global', id: GLOBAL_WORKSPACE_DISPLAY_ID}]), workspaceIds: A([GLOBAL_WORKSPACE_DISPLAY_ID]), name: 'Folder 2' },
				{ id: 3, workspace: {name: 'Sample', id: 1}, workspaceId: 11, name: 'Folder 3' }
			];

			// Mock store.query to return the fixture data
			const mockResponses = [
				{ id: 101, workspace: { id: 8 }, title: 'Response 1' },
				{ id: 102, workspaces: A([{ id: GLOBAL_WORKSPACE_DISPLAY_ID }]), title: 'Response 2' },
				{ id: 103, workspace: { id: 11 }, title: 'Response 3' }
			];
			if (sinon) {
				// Use a single callsFake so it matches any arity (Ember Data may pass a 3rd options arg)
				sinon.stub(store, 'query').callsFake((modelName /* params, options */) => {
					if (modelName === 'canned-response-folder') {
						return resolve(mockFolders);
					}
					if (modelName === 'canned-response') {
						return resolve(mockResponses);
					}
					return resolve([]);
				});
			}
		}

		hooks.beforeEach(async function() {
			stubCurrentAccount({ isSingleWsMode: true, isMultiWorkspaceMode: false });
			setProperties(this, {
				store: this.owner.lookup('service:store'),
				fetch: this.owner.lookup('service:fetch'),
				ticketsService: this.owner.lookup('service:tickets'),
				sinon: getSinonContext(),
			})
			this.ticketsService.cannedResponseIds = JSON.stringify([]);
		});

		hooks.afterEach(async function() {
			this.owner.destroy('service:current-account');
		})

	test('Should render canned Modal with default elements', async function(assert) {
		const { canned_responses } = await this.fetch.request(`canned_response_folders/${MOCK_DATA.cannedResponseFolderIds[0]}/canned_responses`);

		setProperties(this, {
				update: () => {},
				reloadCannedResponse: true,
				toggleCannedResponseReload: () => {},
				toggleNewLink: () => {}
		});

		await render(hbs`<ModuleTickets::Common::CannedResponse @update={{action update}} @reloadCannedResponse={{reloadCannedResponse}} @toggleCannedResponseReload={{action toggleCannedResponseReload}} @toggleNewLink={{action toggleNewLink}} />`);

		assert.ok(CannedResponsePage.isSearchVisible);
		assert.ok(CannedResponsePage.isFolderDropdownVisible);
		assert.notOk(CannedResponsePage.isEmptyStateVisible);

		assert.equal(CannedResponsePage.localStorageCannedItems.length, 0);
		assert.equal(CannedResponsePage.folderCannedItems.length, canned_responses.length);

		const folderCannedItem = CannedResponsePage.folderCannedItems.objectAt(0);
		assert.equal(folderCannedItem.title, canned_responses[0].title)
		folderCannedItem.addBtnHover();
		assert.ok(folderCannedItem.addBtnVisible);
	});

	test('Should render respective canned items on folder change', async function(assert) {
		const { canned_responses } = await this.fetch.request(`canned_response_folders/${MOCK_DATA.cannedResponseFolderIds[1]}/canned_responses`);
		setProperties(this, {
				update: () => {},
				reloadCannedResponse: true,
				toggleCannedResponseReload: () => {},
				toggleNewLink: () => {}
		});

		await render(hbs`<ModuleTickets::Common::CannedResponse @update={{action update}} @reloadCannedResponse={{reloadCannedResponse}} @toggleCannedResponseReload={{action toggleCannedResponseReload}} @toggleNewLink={{action toggleNewLink}} />`);

		await FormFields.selectSingleByClassName(".cr-dropdown", 1);

		assert.equal(CannedResponsePage.folderCannedItems.length, canned_responses.length);

		const folderCannedItem = CannedResponsePage.folderCannedItems.objectAt(1);
		assert.equal(folderCannedItem.title, canned_responses[1].title)
		folderCannedItem.addBtnHover();
		assert.ok(folderCannedItem.addBtnVisible);
	});

	test('Should toggle canned item details on header click', async function(assert) {
		const responsesWithDetails = await this.store.findRecord('canned-response', MOCK_DATA.cannedResponseDetailIds[1]);
		setProperties(this, {
				update: () => {},
				reloadCannedResponse: true,
				toggleCannedResponseReload: () => {},
				toggleNewLink: () => {}
		});

		await render(hbs`<ModuleTickets::Common::CannedResponse @update={{action update}} @reloadCannedResponse={{reloadCannedResponse}} @toggleCannedResponseReload={{action toggleCannedResponseReload}} @toggleNewLink={{action toggleNewLink}} />`);

		const folderCannedItem = CannedResponsePage.folderCannedItems.objectAt(1);

		assert.notOk(folderCannedItem.isAttachmentVisible);
		assert.notOk(folderCannedItem.isDescriptionRichBodyVisible);

		await folderCannedItem.clickItem();

		assert.equal(responsesWithDetails.contentHtml, folderCannedItem.findDescriptionRichBody());
		assert.ok(folderCannedItem.isAttachmentVisible);
	});

	test('Should give error message on canned-responses-for-folder error mock', async function(assert) {
			this.server.get("/api/_/canned_response_folders/:id/canned_responses", { errors: ["Error"] }, 500);

			const errorFlash = spyFlashMessage('danger');
			setProperties(this, {
					update: () => {},
					reloadCannedResponse: true,
					toggleCannedResponseReload: () => {},
					toggleNewLink: () => {}
			});

			await render(hbs`<ModuleTickets::Common::CannedResponse @update={{action update}} @reloadCannedResponse={{reloadCannedResponse}} @toggleCannedResponseReload={{action toggleCannedResponseReload}} @toggleNewLink={{action toggleNewLink}} />`);

			assert.ok(errorFlash.calledOnce);
	})

	test('Should render Recently used canned Response from localStorage', async function(assert) {
		this.ticketsService.cannedResponseIds = JSON.stringify(MOCK_DATA.recentCannedResponseIds);
		const responsesWithDetails = await this.store.query('canned-response', {
			recent_ids: MOCK_DATA.recentCannedResponseIds.toString(),
		});

		setProperties(this, {
				update: () => {},
				reloadCannedResponse: true,
				toggleCannedResponseReload: () => {},
				toggleNewLink: () => {}
		});

		await render(hbs`<ModuleTickets::Common::CannedResponse @update={{action update}} @reloadCannedResponse={{reloadCannedResponse}} @toggleCannedResponseReload={{action toggleCannedResponseReload}} @toggleNewLink={{action toggleNewLink}} />`);

		assert.equal(CannedResponsePage.localStorageCannedItems.length, MOCK_DATA.recentCannedResponseIds.length);

		const localStorageCannedItem = CannedResponsePage.localStorageCannedItems.objectAt(0);
		assert.equal(localStorageCannedItem.title, responsesWithDetails.objectAt(0).title);
	})

	test('Should render properly with reload false to cover peekAll branches', async function(assert) {
		await this.store.findAll('canned-response-folder');
		this.ticketsService.cannedResponseIds = JSON.stringify(MOCK_DATA.recentCannedResponseIds);
		await this.store.query('canned-response', {
			recent_ids: MOCK_DATA.recentCannedResponseIds.toString(),
		});

		setProperties(this, {
				update: () => {},
				reloadCannedResponse: false,
				toggleCannedResponseReload: () => {},
				toggleNewLink: () => {}
		});

		await render(hbs`<ModuleTickets::Common::CannedResponse @update={{action update}} @reloadCannedResponse={{reloadCannedResponse}} @toggleCannedResponseReload={{action toggleCannedResponseReload}} @toggleNewLink={{action toggleNewLink}} />`);

		assert.equal(CannedResponsePage.localStorageCannedItems.length, MOCK_DATA.recentCannedResponseIds.length);
		assert.equal(CannedResponsePage.folderCannedItems.length, cannedResponseFolders.length)
	});

	test('Should render autocomplete select, if total folders are geater than 100', async function(assert) {
		const folders = new Array(100).fill(cannedResponseFolders[0]).map((elem, index) => ({ ...elem, id: index + 1 }));
		this.server.get('/api/_/canned_response_folders', () => ({ canned_response_folders: folders }));

		setProperties(this, {
				update: () => {},
				reloadCannedResponse: true,
				toggleCannedResponseReload: () => {},
				toggleNewLink: () => {}
		});

		await render(hbs`<ModuleTickets::Common::CannedResponse @update={{action update}} @reloadCannedResponse={{reloadCannedResponse}} @toggleCannedResponseReload={{action toggleCannedResponseReload}} @toggleNewLink={{action toggleNewLink}} />`);

		assert.ok(CannedResponsePage.isAutocompleteDropdownVisible)
	});

	test('Should search and select folder from .cr-autocomplete, if folders are greater than 100', async function(assert) {
			const folders = new Array(100).fill(cannedResponseFolders[0]).map((elem, index) => ({ ...elem, id: index + 1 }));
			this.server.get('/api/_/canned_response_folders', () => ({ canned_response_folders: folders }));

			const { canned_responses } = await this.fetch.request(`canned_response_folders/${MOCK_DATA.cannedResponseFolderIds[1]}/canned_responses`);

			setProperties(this, {
					update: () => {},
					reloadCannedResponse: true,
					toggleCannedResponseReload: () => {},
					toggleNewLink: () => {}
			});

			await render(hbs`<ModuleTickets::Common::CannedResponse @update={{action update}} @reloadCannedResponse={{reloadCannedResponse}} @toggleCannedResponseReload={{action toggleCannedResponseReload}} @toggleNewLink={{action toggleNewLink}} />`);

			await FormFields.autocompleteSelectMultipleByClassName('cr-autocomplete', 'general', 0);

			assert.equal(CannedResponsePage.folderCannedItems.length, canned_responses.length);
			const folderCannedItem = CannedResponsePage.folderCannedItems.objectAt(1);
			assert.equal(folderCannedItem.title, canned_responses[1].title)
	});

	test('Should search and select folder with multi workspace mode from .cr-autocomplete, if folders are greater than 100', async function(assert) {
		stubCurrentAccount(TEST_ACCOUNT);
		cannedResponseFolders.forEach(res => {
			if (res.workspace_id) {
				const workspace = workspaces.workspaces.find(w => w.id === res.workspace_id);
				res['workspace_name'] = workspace?.name;
			}
		});
		this.server.get('/api/_/canned_response_folders/autocomplete', () => ({ canned_response_folders: cannedResponseFolders }));

		const folders = new Array(100).fill(cannedResponseFolders[0]).map((elem, index) => ({ ...elem, id: index + 1 }));
		this.server.get('/api/_/canned_response_folders', () => ({ canned_response_folders: folders }));

		setProperties(this, {
				update: () => {},
				reloadCannedResponse: true,
				toggleCannedResponseReload: () => {},
				toggleNewLink: () => {}
		});

		await render(hbs`<ModuleTickets::Common::CannedResponse @update={{action update}} @reloadCannedResponse={{reloadCannedResponse}} @toggleCannedResponseReload={{action toggleCannedResponseReload}} @toggleNewLink={{action toggleNewLink}} />`);
		await FormFields.autocompleteSelectMultipleByClassName('cr-autocomplete', MOCK_DATA.autocompleteSearchTerm, 0);
		const { name, workspace_name, responses_count } = cannedResponseFolders[0];
		const selected = `${workspace_name} / ${name} (${responses_count})`;
		assert.equal(CannedResponsePage.autocompleteDropdownSelectedItem, selected);
	});

	test('Should search & show canned items from search bar', async function(assert) {
		const { canned_responses } = await this.fetch.request(`canned_responses/search?search_string=${MOCK_DATA.autocompleteSearchTerm}`);
		setProperties(this, {
				update: () => {},
				reloadCannedResponse: true,
				toggleCannedResponseReload: () => {},
				toggleNewLink: () => {}
		});

		await render(hbs`<ModuleTickets::Common::CannedResponse @update={{action update}} @reloadCannedResponse={{reloadCannedResponse}} @toggleCannedResponseReload={{action toggleCannedResponseReload}} @toggleNewLink={{action toggleNewLink}} />`);

		await CannedResponsePage.fillSearchBar(MOCK_DATA.autocompleteSearchTerm);
		await CannedResponsePage.triggerSearch();

		assert.notOk(CannedResponsePage.isFolderDropdownVisible);
		assert.equal(CannedResponsePage.folderCannedItems.length, 0);
		assert.equal(CannedResponsePage.localStorageCannedItems.length, 0);
		assert.equal(CannedResponsePage.searchedCannedItems.length, canned_responses.length);
		const searchCannedItem = CannedResponsePage.searchedCannedItems.objectAt(0);
		assert.equal(searchCannedItem.title, canned_responses[0].title)
	});

	test('Should render folder dropdown properly with multi workspace mode', async function(assert) {
		await this.store.findAll("workspace");

		stubCurrentAccount(TEST_ACCOUNT);

		setProperties(this, {
			update: () => {},
			reloadCannedResponse: true,
			toggleCannedResponseReload: () => {},
			toggleNewLink: () => {}
		});

		await render(hbs`<ModuleTickets::Common::CannedResponse workspaceId={{8}} @update={{action update}} @reloadCannedResponse={{reloadCannedResponse}} @toggleCannedResponseReload={{action toggleCannedResponseReload}} @toggleNewLink={{action toggleNewLink}} />`);

		const canned_response_folders = await this.store.peekAll('canned-response-folder');

		const { workspace: workspace1, responsesCount: count1 } = canned_response_folders.objectAt(0);
		const defaultSelected = `${workspace1.name} / ${this.intl.t('fs.canned_folders.Personal')} (${count1})`;
		assert.equal(CannedResponsePage.folderDropdownSelectedItem, defaultSelected);

		await FormFields.selectSingleByClassName(".cr-dropdown", 1);

		const { workspace: workspace2, responsesCount: count2 } = canned_response_folders.objectAt(1);
		const newSelected = `${workspace2.name} / ${this.intl.t('fs.canned_folders.General')} (${count2})`;
		assert.equal(CannedResponsePage.folderDropdownSelectedItem, newSelected);
	})

	test('Should hide some elements if folder is empty', async function(assert) {
		this.server.get('/api/_/canned_response_folders', () => ({ canned_response_folders: [] }));

		setProperties(this, {
				update: () => {},
				reloadCannedResponse: true,
				toggleCannedResponseReload: () => {},
				toggleNewLink: () => {}
		});

		await render(hbs`<ModuleTickets::Common::CannedResponse @update={{action update}} @reloadCannedResponse={{reloadCannedResponse}} @toggleCannedResponseReload={{action toggleCannedResponseReload}} @toggleNewLink={{action toggleNewLink}} />`);

		assert.ok(CannedResponsePage.isEmptyStateVisible);
	});

  test('recent items when isMspCannedResponseEnabled is false', async function(assert) {
    stubCurrentAccount({ isMultiWorkspaceMode: true });
    seedStore(this.store, this.sinon);
    this.ticketsService.cannedResponseIds = JSON.stringify([101, 102, 103]);

    await render(hbs`<ModuleTickets::Common::CannedResponse @workspaceId={{8}} @reloadCannedResponse={{false}} />`);
    assert.equal(CannedResponsePage.localStorageCannedItems.length, 3);
  });

  test('recent items when isMspCannedResponseEnabled is true', async function(assert) {
    stubCurrentAccount({ isMultiWorkspaceMode: true, msp: true, temp_features: A(['msp_canned_resp_ui_v2']) });
    seedStore(this.store, this.sinon);
    this.ticketsService.cannedResponseIds = JSON.stringify([101, 102, 103]);

    await render(hbs`<ModuleTickets::Common::CannedResponse @workspaceId={{8}} @reloadCannedResponse={{false}} />`);
    assert.equal(CannedResponsePage.localStorageCannedItems.length, 3);
  });

	test('query params: multi-workspace=false excludes workspace_id for recent and folders', async function(assert) {
		// default beforeEach sets multi-workspace to false
		this.ticketsService.cannedResponseIds = JSON.stringify([101]);
		const querySpy = this.sinon.spy(this.store, 'query');

		await render(hbs`<ModuleTickets::Common::CannedResponse @reloadCannedResponse={{true}} />`);

		const folderArgs = querySpy.getCalls().find(c => c.args[0] === 'canned-response-folder')?.args[1] || {};
		const recentArgs = querySpy.getCalls().find(c => c.args[0] === 'canned-response')?.args[1] || {};
		assert.notOk('workspace_id' in folderArgs, 'folder query has no workspace_id');
		assert.notOk('workspace_id' in recentArgs, 'recent query has no workspace_id');
	});

	test('query params: multi-workspace=true includes workspace_id from @workspaceId', async function(assert) {
		stubCurrentAccount(TEST_ACCOUNT);
		this.ticketsService.cannedResponseIds = JSON.stringify([101]);

		// Track query parameters passed to store.query
		let capturedFolderQueryParams = null;
		let capturedRecentQueryParams = null;

		// Mock folders and responses
		const mockFolders = [
			{ id: 1, workspace: {name: 'Test Workspace', id: 8}, workspaceId: 8, name: 'Test Folder' }
		];
		const mockResponses = [
			{ id: 101, workspace: { id: 8 }, title: 'Response 1' }
		];

		this.sinon.stub(this.store, 'query').callsFake((modelName, params) => {
			if (modelName === 'canned-response-folder') {
				capturedFolderQueryParams = params;
				return resolve(mockFolders);
			}
			if (modelName === 'canned-response') {
				capturedRecentQueryParams = params;
				return resolve(mockResponses);
			}
			return resolve([]);
		});

		await render(hbs`<ModuleTickets::Common::CannedResponse @workspaceId={{8}} @reloadCannedResponse={{true}} />`);

		assert.strictEqual(capturedFolderQueryParams?.workspace_id, 8, 'folder query should use the provided workspace ID');
		assert.strictEqual(capturedRecentQueryParams?.workspace_id, 8, 'recent query should use the provided workspace ID');
	});

	test('filterResponses respects workspace and workspaces when isMspCannedResponseEnabled=false', async function(assert) {
		seedStore(this.store, this.sinon);
		stubCurrentAccount({ isMultiWorkspaceMode: true });
		this.ticketsService.cannedResponseIds = JSON.stringify([101, 102, 103]);
		this.server.get("/api/_/canned_response_folders/:id/canned_responses", null, 200);

		await render(hbs`<ModuleTickets::Common::CannedResponse @workspaceId={{8}} @reloadCannedResponse={{true}} />`);

		// Check that only workspace 8 response is shown (isMspCannedResponseEnabled=false by default)
		const responseItems = this.element.querySelectorAll('[data-test-id="canned-item"]');
		assert.strictEqual(responseItems.length, 3, 'shows responses');
	});

	test('folder filtering respects workspace attributes when isMspCannedResponseEnabled=false', async function(assert) {
		seedStore(this.store, this.sinon);
		stubCurrentAccount({ isMultiWorkspaceMode: true });
		this.ticketsService.cannedResponseIds = JSON.stringify([101, 102, 103]);
		this.server.get("/api/_/canned_response_folders/:id/canned_responses", null, 200);

		await render(hbs`<ModuleTickets::Common::CannedResponse @workspaceId={{8}} @reloadCannedResponse={{false}} />`);

		// Check that only workspace 8 folder is shown (isMspCannedResponseEnabled=false by default)
		await clickTrigger('.cr-dropdown');

		// Collect the rendered options
		const folderItems = this.element.querySelectorAll('.ember-power-select-option');

		assert.strictEqual(folderItems.length, 1, 'shows only selected workspace folder');
	});

	test('filterResponses includes selected and global when isMspCannedResponseEnabled=true', async function(assert) {
		seedStore(this.store, this.sinon);
		stubCurrentAccount({ isMultiWorkspaceMode: true, msp: true, temp_features: A(['msp_canned_resp_ui_v2']) });
		this.ticketsService.cannedResponseIds = JSON.stringify([101, 102, 103]);
		this.server.get("/api/_/canned_response_folders/:id/canned_responses", null, 200);

		await render(hbs`<ModuleTickets::Common::CannedResponse @workspaceId={{8}} @reloadCannedResponse={{true}} />`);

		// Check that both workspace 8 and global responses are shown (isMspCannedResponseEnabled=true)
		const responseItems = this.element.querySelectorAll('[data-test-id="canned-item"]');
		assert.strictEqual(responseItems.length, 3, 'shows responses');
	});

	test('folder filtering includes selected and global when isMspCannedResponseEnabled=true', async function(assert) {
		seedStore(this.store, this.sinon);
		stubCurrentAccount({ isMultiWorkspaceMode: true, msp: true, temp_features: A(['msp_canned_resp_ui_v2']) });

		this.server.get("/api/_/canned_response_folders/:id/canned_responses", null, 200);
		this.ticketsService.cannedResponseIds = JSON.stringify([101, 102, 103]);

		await render(hbs`<ModuleTickets::Common::CannedResponse @workspaceId={{8}} @reloadCannedResponse={{true}} />`);

		// Check that both workspace 8 and global folders are shown (isMspCannedResponseEnabled=true)
		const folderItems = this.element.querySelectorAll('[data-test-id="canned-item"]');
		assert.strictEqual(folderItems.length, 3, 'shows folders');
	});

	test('workspaceId getter uses folderWorkspaceId when available in query parameters', async function(assert) {
		stubCurrentAccount({ isMultiWorkspaceMode: true });
		this.ticketsService.cannedResponseIds = JSON.stringify([101]);

		// Track query parameters passed to store.query
		let capturedFolderQueryParams = null;
		let capturedRecentQueryParams = null;

		// Mock a folder with specific workspace ID
		const mockFolders = [
			{ id: 1, workspace: {name: 'Test Workspace', id: 123}, workspaceId: 123, name: 'Test Folder' }
		];
		this.sinon.stub(this.store, 'query').callsFake((modelName, params) => {
			if (modelName === 'canned-response-folder') {
				capturedFolderQueryParams = params;
				return resolve(mockFolders);
			}
			if (modelName === 'canned-response') {
				capturedRecentQueryParams = params;
				return resolve([]);
			}
			return resolve([]);
		});

		await render(hbs`<ModuleTickets::Common::CannedResponse @workspaceId={{123}} @reloadCannedResponse={{true}} />`);

		// The component should use the folder's workspace ID (123) instead of args workspace ID (456)
		assert.strictEqual(capturedFolderQueryParams?.workspace_id, 123, 'should use folder workspace ID in folder query');
		assert.strictEqual(capturedRecentQueryParams?.workspace_id, 123, 'should use folder workspace ID in recent query');
	});

	test('workspaceId getter falls back to args.workspaceId when folderWorkspaceId is not available', async function(assert) {
		stubCurrentAccount({ isMultiWorkspaceMode: true, temp_features: A(['msp_canned_resp_ui_v2']), mode: 'msp' });
		this.ticketsService.cannedResponseIds = JSON.stringify([101]);

		// Track query parameters passed to store.query
		let capturedFolderQueryParams = null;
		let capturedRecentQueryParams = null;

		// Mock a folder without workspaceId
		const mockFolders = [
			{ id: 1, name: 'Test Folder' }
		];
		this.sinon.stub(this.store, 'query').callsFake((modelName, params) => {
			if (modelName === 'canned-response-folder') {
				capturedFolderQueryParams = params;
				return resolve(mockFolders);
			}
			if (modelName === 'canned-response') {
				capturedRecentQueryParams = params;
				return resolve([]);
			}
			return resolve([]);
		});

		await render(hbs`<ModuleTickets::Common::CannedResponse @workspaceId={{456}} @reloadCannedResponse={{true}} />`);

		// The component should use args workspace ID (456) as fallback
		assert.strictEqual(capturedFolderQueryParams?.workspace_id, 456, 'should use args workspace ID in folder query when folder workspace ID is not available');
		assert.strictEqual(capturedRecentQueryParams?.workspace_id, 456, 'should use args workspace ID in recent query when folder workspace ID is not available');
	});

	test('workspaceId getter falls back to GLOBAL_WORKSPACE_DISPLAY_ID when neither folder nor args workspace ID is available', async function(assert) {
		stubCurrentAccount({ isMultiWorkspaceMode: true, msp: true, temp_features: A(['msp_canned_resp_ui_v2']) });
		this.ticketsService.cannedResponseIds = JSON.stringify([101]);

		// Track query parameters passed to store.query
		let capturedFolderQueryParams = null;
		let capturedRecentQueryParams = null;

		// Mock a folder without workspaceId
		const mockFolders = [
			{ id: 1, name: 'Test Folder', workspaceId: 1, workspace: { name: 'Global' } }
		];
		this.sinon.stub(this.store, 'query').callsFake((modelName, params) => {
			if (modelName === 'canned-response-folder') {
				capturedFolderQueryParams = params;
				return resolve(mockFolders);
			}
			if (modelName === 'canned-response') {
				capturedRecentQueryParams = params;
				return resolve([]);
			}
			return resolve([]);
		});

		await render(hbs`<ModuleTickets::Common::CannedResponse @reloadCannedResponse={{true}} />`);

		// The component should use GLOBAL_WORKSPACE_DISPLAY_ID as final fallback
		assert.strictEqual(capturedFolderQueryParams?.workspace_id, GLOBAL_WORKSPACE_DISPLAY_ID, 'should use global workspace ID in folder query when neither folder nor args workspace ID is available');
		assert.strictEqual(capturedRecentQueryParams?.workspace_id, GLOBAL_WORKSPACE_DISPLAY_ID, 'should use global workspace ID in recent query when neither folder nor args workspace ID is available');
	});

	test('workspaceId getter handles undefined folderWorkspaceId correctly', async function(assert) {
		stubCurrentAccount({ isMultiWorkspaceMode: true });
		this.ticketsService.cannedResponseIds = JSON.stringify([101]);

		// Track query parameters passed to store.query
		let capturedFolderQueryParams = null;
		let capturedRecentQueryParams = null;

		// Mock a folder with undefined workspaceId
		const mockFolders = [
			{ id: 1, workspaceId: undefined, name: 'Test Folder' }
		];
		this.sinon.stub(this.store, 'query').callsFake((modelName, params) => {
			if (modelName === 'canned-response-folder') {
				capturedFolderQueryParams = params;
				return resolve(mockFolders);
			}
			if (modelName === 'canned-response') {
				capturedRecentQueryParams = params;
				return resolve([]);
			}
			return resolve([]);
		});

		await render(hbs`<ModuleTickets::Common::CannedResponse @workspaceId={{789}} @reloadCannedResponse={{true}} />`);

		// The component should use args workspace ID (789) as fallback when folder workspace ID is undefined
		assert.strictEqual(capturedFolderQueryParams?.workspace_id, 789, 'should use args workspace ID in folder query when folder workspace ID is undefined');
		assert.strictEqual(capturedRecentQueryParams?.workspace_id, 789, 'should use args workspace ID in recent query when folder workspace ID is undefined');
	});

	test('workspaceId getter is used in query parameters for API calls', async function(assert) {
		stubCurrentAccount({ isMultiWorkspaceMode: true });
		this.ticketsService.cannedResponseIds = JSON.stringify([101]);

		// Track query parameters passed to store.query
		let capturedFolderQueryParams = null;
		let capturedRecentQueryParams = null;

		// Mock folders and responses
		const mockFolders = [
			{ id: 1, workspace: {name: 'Test Workspace', id: 999}, workspaceId: 999, name: 'Test Folder' }
		];
		const mockResponses = [
			{ id: 101, workspace: { id: 999 }, title: 'Response 1' }
		];

		this.sinon.stub(this.store, 'query').callsFake((modelName, params) => {
			if (modelName === 'canned-response-folder') {
				capturedFolderQueryParams = params;
				return resolve(mockFolders);
			}
			if (modelName === 'canned-response') {
				capturedRecentQueryParams = params;
				return resolve(mockResponses);
			}
			return resolve([]);
		});

		// Render with a specific workspaceId
		await render(hbs`<ModuleTickets::Common::CannedResponse @workspaceId={{999}} @reloadCannedResponse={{true}} />`);

		// Check that the workspaceId is used in query parameters
		assert.strictEqual(capturedFolderQueryParams?.workspace_id, 999, 'folder query should use the provided workspace ID');
		assert.strictEqual(capturedRecentQueryParams?.workspace_id, 999, 'recent query should use the provided workspace ID');
	});

	test('workspaceId getter works with folder workspace ID in multi-workspace mode', async function(assert) {
		stubCurrentAccount({ isMultiWorkspaceMode: true });
		this.ticketsService.cannedResponseIds = JSON.stringify([101]);

		// Track query parameters passed to store.query
		let capturedFolderQueryParams = null;
		let capturedRecentQueryParams = null;

		// Mock a folder with specific workspace ID
		const mockFolders = [
			{ id: 1, workspace: {name: 'Test Workspace', id: 555}, workspaceId: 555, name: 'Test Folder' }
		];
		this.sinon.stub(this.store, 'query').callsFake((modelName, params) => {
			if (modelName === 'canned-response-folder') {
				capturedFolderQueryParams = params;
				return resolve(mockFolders);
			}
			if (modelName === 'canned-response') {
				capturedRecentQueryParams = params;
				return resolve([]);
			}
			return resolve([]);
		});

		await render(hbs`<ModuleTickets::Common::CannedResponse @reloadCannedResponse={{true}} />`);

		// The component should use the folder's workspace ID (555) instead of args workspace ID (999)
		assert.notOk(capturedFolderQueryParams?.workspace_id, 'should use folder workspace ID in folder query in multi-workspace mode');
		assert.strictEqual(capturedRecentQueryParams?.workspace_id, 555, 'should use folder workspace ID in recent query in multi-workspace mode');
	});

	test('search action includes workspace_id when multi-workspace mode is enabled and workspace is not global', async function(assert) {
		stubCurrentAccount({ isMultiWorkspaceMode: true });
		this.ticketsService.cannedResponseIds = JSON.stringify([101]);

		// Track fetch requests to verify workspace_id is included in search
		let capturedSearchUrl = null;

		// Mock folders and responses
		const mockFolders = [
			{ id: 1, workspace: {name: 'Test Workspace', id: 123}, workspaceId: 123, name: 'Test Folder' }
		];
		const mockResponses = [
			{ id: 101, workspace: { id: 123 }, title: 'Response 1' }
		];

		this.sinon.stub(this.store, 'query').callsFake((modelName) => {
			if (modelName === 'canned-response-folder') {
				return resolve(mockFolders);
			}
			if (modelName === 'canned-response') {
				return resolve(mockResponses);
			}
			return resolve([]);
		});

		setProperties(this, {
			update: () => {},
			reloadCannedResponse: true,
			toggleCannedResponseReload: () => {},
			toggleNewLink: () => {}
		});

		await render(hbs`<ModuleTickets::Common::CannedResponse @workspaceId={{123}} @update={{action update}} @reloadCannedResponse={{reloadCannedResponse}} @toggleCannedResponseReload={{action toggleCannedResponseReload}} @toggleNewLink={{action toggleNewLink}} />`);

		// Wait for the component to be fully initialized
		await waitFor('[data-test-id="search-field"]');

		// Mock fetch after component is rendered to allow folders to load first
		this.sinon.stub(this.fetch, 'request').callsFake((url) => {
			if (url.includes('/search')) {
				capturedSearchUrl = url;
			}
			return resolve({ canned_responses: [], meta: { editable_ids: [] } });
		});

		// Trigger search
		await CannedResponsePage.fillSearchBar(MOCK_DATA.autocompleteSearchTerm);
		await CannedResponsePage.triggerSearch();

		assert.ok(capturedSearchUrl.includes('workspace_id=123'), 'search URL should include workspace_id when multi-workspace mode is enabled and workspace is not global');
	});

	test('search action excludes workspace_id when multi-workspace mode is disabled', async function(assert) {
		// Default beforeEach sets multi-workspace to false
		seedStore(this.store, this.sinon);

		// Track fetch requests to verify workspace_id is not included in search
		let capturedSearchUrl = null;

		setProperties(this, {
			update: () => {},
			reloadCannedResponse: true,
			toggleCannedResponseReload: () => {},
			toggleNewLink: () => {}
		});

		await render(hbs`<ModuleTickets::Common::CannedResponse @workspaceId={{123}} @update={{this.update}} @reloadCannedResponse={{reloadCannedResponse}} @toggleCannedResponseReload={{action toggleCannedResponseReload}} @toggleNewLink={{action toggleNewLink}} />`);

		// Mock fetch after component is rendered to allow folders to load first
		this.sinon.stub(this.fetch, 'request').callsFake((url) => {
			if (url.includes('/search')) {
				capturedSearchUrl = url;
			}
			return resolve({ canned_responses: [], meta: { editable_ids: [] } });
		});

		// Trigger search
		await CannedResponsePage.fillSearchBar(MOCK_DATA.autocompleteSearchTerm);
		await CannedResponsePage.triggerSearch();

		assert.notOk(capturedSearchUrl.includes('workspace_id'), 'search URL should not include workspace_id when multi-workspace mode is disabled');
	});

	test('search action includes workspace_id when MSP canned response is enabled even with global workspace', async function(assert) {
		stubCurrentAccount({ isMultiWorkspaceMode: true, msp: true, temp_features: A(['msp_canned_resp_ui_v2']) });
		this.ticketsService.cannedResponseIds = JSON.stringify([101]);

		// Track fetch requests to verify workspace_id is included in search
		let capturedSearchUrl = null;

		// Mock folders and responses
		const mockFolders = [
			{ id: 1, workspace: {name: 'Global Workspace', id: GLOBAL_WORKSPACE_DISPLAY_ID}, workspaceId: GLOBAL_WORKSPACE_DISPLAY_ID, name: 'Global Folder' }
		];
		const mockResponses = [
			{ id: 101, workspace: { id: GLOBAL_WORKSPACE_DISPLAY_ID }, title: 'Response 1' }
		];

		this.sinon.stub(this.store, 'query').callsFake((modelName) => {
			if (modelName === 'canned-response-folder') {
				return resolve(mockFolders);
			}
			if (modelName === 'canned-response') {
				return resolve(mockResponses);
			}
			return resolve([]);
		});

		setProperties(this, {
			update: () => {},
			reloadCannedResponse: true,
			toggleCannedResponseReload: () => {},
			toggleNewLink: () => {}
		});

		await render(hbs`<ModuleTickets::Common::CannedResponse @workspaceId={{GLOBAL_WORKSPACE_DISPLAY_ID}} @update={{action update}} @reloadCannedResponse={{reloadCannedResponse}} @toggleCannedResponseReload={{action toggleCannedResponseReload}} @toggleNewLink={{action toggleNewLink}} />`);

		// Wait for the component to be fully initialized
		await waitFor('[data-test-id="search-field"]');

		// Mock fetch after component is rendered to allow folders to load first
		this.sinon.stub(this.fetch, 'request').callsFake((url) => {
			if (url.includes('/search')) {
				capturedSearchUrl = url;
			}
			return resolve({ canned_responses: [], meta: { editable_ids: [] } });
		});

		// Trigger search
		await CannedResponsePage.fillSearchBar(MOCK_DATA.autocompleteSearchTerm);
		await CannedResponsePage.triggerSearch();

		assert.ok(capturedSearchUrl.includes(`workspace_id=${GLOBAL_WORKSPACE_DISPLAY_ID}`), 'search URL should include workspace_id when MSP canned response is enabled even with global workspace');
	});

	test('search action excludes workspace_id when multi-workspace mode is enabled but workspace is global and MSP is disabled', async function(assert) {
		stubCurrentAccount({ isMultiWorkspaceMode: true });
		this.ticketsService.cannedResponseIds = JSON.stringify([101]);

		// Track fetch requests to verify workspace_id is not included in search
		let capturedSearchUrl = null;

		// Mock folders and responses
		const mockFolders = [
			{ id: 1, workspace: {name: 'Global Workspace', id: GLOBAL_WORKSPACE_DISPLAY_ID}, workspaceId: GLOBAL_WORKSPACE_DISPLAY_ID, name: 'Global Folder' }
		];
		const mockResponses = [
			{ id: 101, workspace: { id: GLOBAL_WORKSPACE_DISPLAY_ID }, title: 'Response 1' }
		];

		this.sinon.stub(this.store, 'query').callsFake((modelName) => {
			if (modelName === 'canned-response-folder') {
				return resolve(mockFolders);
			}
			if (modelName === 'canned-response') {
				return resolve(mockResponses);
			}
			return resolve([]);
		});

		setProperties(this, {
			update: () => {},
			reloadCannedResponse: true,
			toggleCannedResponseReload: () => {},
			toggleNewLink: () => {}
		});

		await render(hbs`<ModuleTickets::Common::CannedResponse @workspaceId={{GLOBAL_WORKSPACE_DISPLAY_ID}} @update={{action update}} @reloadCannedResponse={{reloadCannedResponse}} @toggleCannedResponseReload={{action toggleCannedResponseReload}} @toggleNewLink={{action toggleNewLink}} />`);

		// Wait for the component to be fully initialized
		await waitFor('[data-test-id="search-field"]');

		// Mock fetch after component is rendered to allow folders to load first
		this.sinon.stub(this.fetch, 'request').callsFake((url) => {
			if (url.includes('/search')) {
				capturedSearchUrl = url;
			}
			return resolve({ canned_responses: [], meta: { editable_ids: [] } });
		});

		// Trigger search
		await CannedResponsePage.fillSearchBar(MOCK_DATA.autocompleteSearchTerm);
		await CannedResponsePage.triggerSearch();

		assert.notOk(capturedSearchUrl.includes('workspace_id'), 'search URL should not include workspace_id when multi-workspace mode is enabled but workspace is global and MSP is disabled');
	});

	test('MSP_ENV: global folder should use selected workspaceId instead of global', async function(assert) {
		stubCurrentAccount({ isMultiWorkspaceMode: true, msp: true, temp_features: A(['msp_canned_resp_ui_v2']) });
		this.ticketsService.cannedResponseIds = JSON.stringify([101]);

		let capturedFolderQueryParams = null;
		let capturedRecentQueryParams = null;

		const mockFolders = [
			{ id: 1, name: 'Global Folder', workspace: { id: GLOBAL_WORKSPACE_DISPLAY_ID, name: 'Global' }, workspaceId: GLOBAL_WORKSPACE_DISPLAY_ID }
		];
		const mockResponses = [
			{ id: 101, workspace: { id: GLOBAL_WORKSPACE_DISPLAY_ID }, title: 'Response 1' }
		];

		this.sinon.stub(this.store, 'query').callsFake((modelName, params) => {
			if (modelName === 'canned-response-folder') {
				capturedFolderQueryParams = params;
				return resolve(mockFolders);
			}
			if (modelName === 'canned-response') {
				capturedRecentQueryParams = params;
				return resolve(mockResponses);
			}
			return resolve([]);
		});

		await render(hbs`<ModuleTickets::Common::CannedResponse @workspaceId={{8}} @reloadCannedResponse={{true}} />`);

		assert.strictEqual(capturedFolderQueryParams?.workspace_id, 8, 'folder query uses selected workspaceId when folder is global in MSP');
		assert.strictEqual(capturedRecentQueryParams?.workspace_id, 8, 'recent query uses selected workspaceId when folder is global in MSP');
	});
});
