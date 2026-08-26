import { set, setProperties } from '@ember/object';
import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render } from '@ember/test-helpers';

import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import Response from "ember-cli-mirage/response";
import { setupTranslations } from 'freshservice/tests/lib/intl';

import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';

import Solutions from 'freshservice/tests/pages/components/module-solutions/common';
import workspaceListResponse from 'freshservice/mirage/fixtures/workspaces/list';
import resetStorages from 'ember-local-storage/test-support/reset-storage';

const PRIVILEGES = {
	scoped_privileges: { 0: ['view_solutions', 'manage_solutions', 'publish_solution', 'delete_solution'], 1: [], 2: [], 3: [] },
	privileges: ['view_solutions', 'manage_solutions', 'publish_solution', 'delete_solution']
}

const FOLDER_HIERARCHY_ACCOUNT = {
	isSolutionFolderHierarchyAllowed: true
}

const FolderMeta = Solutions.table.folderMeta;
const draftWSInfoBanner = Solutions.table.draftWSInfoBanner;


module('Integration | Component | module-solutions/article-table/table-header', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(function() {
		stubCurrentUser(PRIVILEGES);
		this.store = this.owner.lookup('service:store');

		this.server.loadFixtures('categories');
		this.server.loadFixtures('folders');
		this.server.loadFixtures('articles');
		this.server.loadFixtures('workspaces');

		const sinon = getSinonContext();
		const router = this.owner.lookup('service:router');
		sinon.stub(router, 'currentRoute').get(() => ({
			queryParams: {},
			params: { filter_type: 'all_articles' }
		}));

		this.server.get('/api/_/workspaces', () => workspaceListResponse);
	});

	test('should fetch workspaceListItems when multiple_portals_itsm feature is enabled', async function(assert) {
		assert.expect(1);
		stubCurrentAccount({
			features: ['multiple_portals_itsm'],
			temp_features: ['esm_multiple_portals_itsm'],
			isSolutionFolderHierarchyAllowed: true,
			msp: false
		});

		let workspacesRequested = false;
		this.server.get('/api/_/workspaces', () => {
			workspacesRequested = true;
			return {
				workspaces: [{
					id: 8,
					name: 'HR Admin',
					state: 'active',
					template_type: 'hr',
					support_portals: [
						{ id: 1, name: 'Main Portal', logo: null }
					]
				}]
			};
		});

		const folderId = 1;
		const folder = await this.store.findRecord('folder', folderId);
		const entities = await this.store.query('entity', { folder_id: folderId });

		setProperties(this, {
			model: { entities, folder },
			meta: entities.meta,
			type: 'folder'
		});

		await render(hbs`
			<ModuleSolutions::ArticleTable::TableHeader
				@model={{this.model}}
				@type={{this.type}}
				@meta={{this.meta}} />`);

		assert.ok(workspacesRequested, 'workspaces API should be called when multiple_portals_itsm is enabled');
	});

	test('should show flash error when fetchWorkspaceListItems fails', async function(assert) {
		assert.expect(1);
		const errorFlash = spyFlashMessage('danger');

		stubCurrentAccount({
			features: ['multiple_portals_itsm'],
			temp_features: ['esm_multiple_portals_itsm'],
			msp: false
		});

		this.server.get('/api/_/workspaces', () => {
			return new Response(500, {}, {});
		});

		const folderId = 1;
		const folder = await this.store.findRecord('folder', folderId);
		const articles = await this.store.query('article', { folder_id: folderId });

		setProperties(this, {
			model: { articles, folder },
			meta: articles.meta,
			type: 'folder'
		});

		await render(hbs`
			<ModuleSolutions::ArticleTable::TableHeader
				@model={{this.model}}
				@type={{this.type}}
				@meta={{this.meta}} />`);

		assert.ok(errorFlash.calledOnce, 'should show danger flash message when workspace fetch fails');
	});

	test('Should display basic folder info for non-folder hierarchy accounts', async function(assert) {

		const folderId = 1;

		const folder = await this.store.findRecord('folder', folderId);
		const articles = await this.store.query('article', { folder_id: folderId });

		const model = {
			articles, folder
		}

		setProperties(this, {
			'model': model,
			'meta': articles.meta,
			'type': 'folder'
		})

		await render(hbs`
			<ModuleSolutions::ArticleTable::TableHeader
				@model={{this.model}}
				@type={{this.type}}
				@meta={{this.meta}} />`);

		assert.ok(FolderMeta.isCountNextToNameExist, 'Should display folder name with the count of articles next to it inside paranthesis');
		assert.ok(FolderMeta.withoutFHFeature.visibilityVisible, 'Should display Visibility in the next line when the FH feature is not available in the account');
		assert.ok(FolderMeta.withoutFHFeature.managedByVisible, 'Should display Managed By in the next line when the FH feature is not available in the account');

		assert.notOk(FolderMeta.isMetaContainerExist, 'Should not display meta Data container');
		assert.notOk(FolderMeta.withFHFeature.articleCountExist, 'Should not display the Articles count in the folder, below the folder name');
		assert.notOk(FolderMeta.withFHFeature.folderCountExist, 'Should not display the Child Folders count in the folder, below the folder name');
		assert.notOk(FolderMeta.withFHFeature.visibilityExist, 'Should not display the Visibility Info next to the other meta content');
		assert.notOk(FolderMeta.withFHFeature.managedByExist, 'Should not display the managed by info next to the other meta content');

	});

	test('Should display the Draft Workspace Info Banner', async function(assert) {
		window.localStorage?.removeItem('storage:solutions/article-generation');
		resetStorages();

		stubCurrentAccount({
			isMultiWorkspaceMode: false
		});
		const folderId = 1;

		const folder = await this.store.findRecord('folder', folderId);
		const articles = await this.store.query('article', { folder_id: folderId });
		const workspaces = await this.store.findAll('workspace');
		const draftWorkspace = workspaces.findBy('state', 'draft');
		set(folder, 'workspaceId', draftWorkspace.id); // Draft WS

		const model = {
			articles, folder
		}

		setProperties(this, {
			'model': model,
			'meta': articles.meta,
			'type': 'folder'
		});

		await render(hbs`
			<ModuleSolutions::ArticleTable::TableHeader
				@model={{this.model}}
				@type={{this.type}}
				@meta={{this.meta}} />`);

		assert.ok(draftWSInfoBanner.infoBanner, 'Should display the Draft Workspace Info Banner');
		assert.equal(draftWSInfoBanner.infoBannerText, "t:fs.solutions.article.draft_ws_info:(\"language\":\"\")", 'Should display the Draft Workspace Info Banner text');
		await draftWSInfoBanner.closeBanner();
		assert.notOk(draftWSInfoBanner.infoBanner, 'Should close the Draft Workspace Info Banner');
		window.localStorage?.removeItem('storage:solutions/article-generation');
		resetStorages();
	});

	test('Should display basic folder info for folder hierarchy accounts', async function(assert) {
		stubCurrentAccount(FOLDER_HIERARCHY_ACCOUNT);

		const folderId = 1;

		const folder = await this.store.findRecord('folder', folderId);
		const entities = await this.store.query('entity', { folder_id: folderId });

		const model = {
			entities, folder
		}

		set(this, 'model', model);
		set(this, 'meta', entities.meta);
		set(this, 'type', 'folder');

		await render(hbs`
			<ModuleSolutions::ArticleTable::TableHeader
				@model={{this.model}}
				@type={{this.type}}
				@meta={{this.meta}} />`);

		assert.notOk(FolderMeta.isCountNextToNameExist, 'Should display folder name without the count of articles');
		assert.notOk(FolderMeta.withoutFHFeature.visibilityVisible, 'Should not display the visibility option from the non FH accounts');
		assert.notOk(FolderMeta.withoutFHFeature.managedByVisible, 'Should not display the managed by content from the non FH accounts');

		assert.ok(FolderMeta.isMetaContainerExist, 'Meta Data container should be visible');
		assert.ok(FolderMeta.withFHFeature.articleCountExist, 'Should display the Articles count in the folder, below the folder name');
		assert.ok(FolderMeta.withFHFeature.folderCountExist, 'Should display the Child Folders count in the folder, below the folder name');
		assert.ok(FolderMeta.withFHFeature.visibilityExist, 'Should display the Visibility Info next to the other meta content');
		assert.ok(FolderMeta.withFHFeature.managedByExist, 'Should display the managed by info next to the other meta content');

		assert.equal(FolderMeta.articleCount, entities.meta.articles_count, 'Should match the article count in the meta data');
		assert.equal(FolderMeta.folderCount, entities.meta.folders_count, 'Should match the article count in the meta data');
		assert.equal(FolderMeta.visibilityData, this.intl.t('fs.common.all'), 'Should match the article count in the meta data');
		assert.equal(FolderMeta.managedByData, 'Support Team', 'Should match the article count in the meta data');

	});


	test('Should display folder name and description from the trasnlated content', async function(assert) {
		this.solutions = this.owner.lookup('service:solutions');

		this.solutions.set('currentLang', 'es');

		const folderId = 1;
		const folder = await this.store.findRecord('folder', folderId);
		const entities = await this.store.query('entity', { folder_id: folderId });

		const model = {
			entities, folder
		}

		set(this, 'model', model);
		set(this, 'meta', entities.meta);
		set(this, 'type', 'folder');

		await render(hbs`
			<ModuleSolutions::ArticleTable::TableHeader
				@model={{this.model}}
				@type={{this.type}}
				@meta={{this.meta}} />`);

		assert.equal(FolderMeta.name, folder.translations.es.name, 'Should display the current Language translated name as the folder name');
		assert.equal(FolderMeta.description, folder.translations.es.description, 'Should display the current Language translated description as the folder description');

		this.solutions.set('currentLang', 'ar');

		await render(hbs`
			<ModuleSolutions::ArticleTable::TableHeader
				@model={{this.model}}
				@type={{this.type}}
				@meta={{this.meta}} />`);

		assert.equal(FolderMeta.name, folder.name, 'Should display the default name as the folder name when there is no translation available for the current language');
		assert.equal(FolderMeta.description, folder.description, 'Should display the default description as the folder description when there is not translation available for the current language');

	});

	test('Should show multilingual filter dropdown title when solutions.hasMultiLingual is true and type is article', async function(assert) {
		const sinon = getSinonContext();
		const appliedFilter = 'drafts';
		const languageName = 'Español';

		const router = this.owner.lookup('service:router');
		sinon.stub(router, 'currentRoute').get(() => ({
			queryParams: {},
			params: { filter_type: appliedFilter }
		}));

		this.solutions = this.owner.lookup('service:solutions');
		sinon.stub(this.solutions, 'hasMultiLingual').get(() => true);
		sinon.stub(this.solutions, 'currentLanguage').get(() => ({ id: 2, name: languageName }));

		const intl = this.owner.lookup('service:intl');
		const intlTSpy = sinon.spy(intl, 't');

		const folderId = 1;
		const folder = await this.store.findRecord('folder', folderId);
		const articles = await this.store.query('article', { folder_id: folderId });

		const model = {
			articles, folder
		}

		setProperties(this, {
			'model': model,
			'meta': articles.meta,
			'type': 'article'
		});

		await render(hbs`
			<ModuleSolutions::ArticleTable::TableHeader
				@model={{this.model}}
				@type={{this.type}}
				@meta={{this.meta}} />`);

		const expectedKey = `fs.solutions.article.filters.${appliedFilter}`;
		const expectedTitle = this.intl.t(expectedKey, { language: languageName });

		assert.dom('.articles-filter-dropdown-title span').exists({ count: 2 });
		assert.dom('.articles-filter-dropdown-title span:first-of-type').hasText(expectedTitle);
		assert.ok(intlTSpy.calledWith(expectedKey, sinon.match({ language: languageName })));
	});

});
