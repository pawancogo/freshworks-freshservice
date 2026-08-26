import { module, test } from 'qunit';
import { waitFor } from '@ember/test-helpers';

import { setupApplicationTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';

import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';

import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';

import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import Solutions from 'freshservice/tests/pages/components/module-solutions/common';
import Article from 'freshservice/tests/pages/components/module-solutions/article';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import PLAY_GOD_USER from 'freshservice/tests/constants/play-god-user';

const MOCK_DATA = {
	folder: { title: 'Test Folder' },
	article: { title: 'Sample Text' }
};

const SELECT = {
	filters: {
		allArticles: 'All Articles',
		drafts: 'fs.common.drafts',
		published: 'fs.common.published'
	},
	category: 'External Articles Category',
	folder: 'External Articles Folder'
};

const IS_FOLDER = {
	departments: 'Move Folder & Folder with visibility Departments',
	agentGroups: 'Folder with visibility Agent Groups',
	requesterGroups: 'Folder with visibility Requester Groups'
}

const PRIVILEGES = {
	scoped_privileges: { 0: ['view_solutions', 'manage_solutions', 'publish_solution', 'delete_solution'], 1: [], 2: [], 3: [] },
	privileges: ['view_solutions', 'manage_solutions', 'publish_solution', 'delete_solution']
}


module('Acceptance | module-solutions/article-table', function(hooks) {
	setupApplicationTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(function() {
		stubCurrentUser(PLAY_GOD_USER);
		stubCurrentAccount({
			isSingleWsMode: true,
			isMultiWorkspaceMode: false
		});
		this.server.loadFixtures('categories');
		this.server.loadFixtures('folders');
		this.server.loadFixtures('articles');
		this.server.loadFixtures('approvals');
		this.server.loadFixtures('users');
		this.server.loadFixtures('agents');
	});

	test('Visit all articles page check if sorting and pagination works', async function(assert) {
		const articles = this.server.db.articles; // 37 articles

		await Solutions.allArticles.visitPage();

		assert.equal(Solutions.table.filterHeader.objectAt(0).text, this.intl.t('fs.common.all_articles'));
		assert.equal(Solutions.table.filterHeader.objectAt(1).text, `(${articles.length})`);

		/*
			Once the all articles table is loaded click on the View column to check sorting is happening in DESC and ASC
		*/
		const viewsRange = Solutions.getRange(articles, 'views');

		await Solutions.table.clickViewColumn(); // DESC

		assert.equal(Solutions.table.columns.objectAt(0).views, String(viewsRange.min));

		await Solutions.table.clickViewColumn(); // ASC
		assert.equal(Solutions.table.columns.objectAt(0).views, String(viewsRange.max));

		// Check current page contains pagination and loaded items
		assert.equal(Solutions.table.paginationExists, 1);
		assert.equal(Solutions.table.articlesCount, 30);

		// go to next page, will be loaded with current page articles
		await Solutions.table.clickNextPage();
		assert.equal(Solutions.table.articlesCount, Solutions.table.currentPageCount(articles, 2)); // current_page=2
	});

	test('Visit all articles page check if draft and published article filter works', async function(assert) {
		const articles = this.server.db.articles;

		await Solutions.allArticles.visitPage();

		const draftArticles = articles.filter(article => article.status === 1);
		const publishedArticles = articles.filter(article => article.status === 2);

		// select draft articles
		await FormFields.selectBasicDropdown('article-types', this.intl.t(SELECT.filters.drafts));
		assert.equal(Solutions.table.articlesCount, draftArticles.length);
		assert.equal(Solutions.table.paginationExists, 0);
		assert.equal(Solutions.table.filterHeader.objectAt(0).text, this.intl.t(SELECT.filters.drafts));
		assert.equal(Solutions.table.filterHeader.objectAt(1).text, `(${draftArticles.length})`);

		// select published articles
		await FormFields.selectBasicDropdown('article-types', this.intl.t(SELECT.filters.published));
		assert.equal(Solutions.table.articlesCount, publishedArticles.length);
		assert.equal(Solutions.table.paginationExists, 0);
		assert.equal(Solutions.table.filterHeader.objectAt(0).text, this.intl.t(SELECT.filters.published));
		assert.equal(Solutions.table.filterHeader.objectAt(1).text, `(${publishedArticles.length})`);
	});

	test('Visit external aticle and perform update and delete operation', async function(assert) {
		stubCurrentUser(PRIVILEGES);
		const successFlash = spyFlashMessage('success');

		await Solutions.allArticles.visitPage();

		const categories = Solutions.sidebar.categories;
		await categories.objectAt(3).click();

		assert.ok(Solutions.categoryTableExists);
		assert.equal(Solutions.table.header.objectAt(0).text, SELECT.category);

		const { folders } = categories.objectAt(3).getFolders();
		await folders.objectAt(0).click();

		assert.ok(Solutions.folderTableExists);
		assert.equal(Solutions.table.header.objectAt(0).text, SELECT.folder);

		await Solutions.table.clickFirstExternalArticle();
		await waitFor('.external-article-show-modal');

		assert.ok(Article.externalShowPage.exists);

		await Article.externalShowPage.clickEdit();
		await Article.externalNewForm.fillTitle(MOCK_DATA.article.title).save();

		await Solutions.table.clickFirstExternalArticle();
		await waitFor('.external-article-show-modal');

		await Article.externalShowPage.clickDelete();

		assert.ok(Article.externalShowPage.confirmDeleteModal.exists);

		await Article.externalShowPage.confirmDeleteModal.submit();
		assert.ok(successFlash.calledTwice);
	});

	test('Visit category and folder and check its details', async function(assert) {
		await Solutions.allArticles.visitPage();

		const categories = Solutions.sidebar.categories;
		await categories.objectAt(1).click();
		const { folders } = categories.objectAt(1).getFolders();
		await folders.objectAt(0).click();

		assert.equal(Solutions.sidebar.activeFolder, MOCK_DATA.folder.title);

		assert.equal(Solutions.table.header.objectAt(0).text, MOCK_DATA.folder.title);
		assert.equal(Solutions.table.header.objectAt(1).text, `(${this.server.db.articles.where({ folder_id: 1 }).length})`);
	});

	test('Visit folders with different visibility and verify folder visibility descriptions', async function(assert) {
		stubCurrentAccount({ features: ['solution_approvals'] });
		stubCurrentUser({ privileges: ['view_solutions', 'manage_solutions', 'publish_solution', 'delete_solution'], scopes: ['all_solutions'] });

		await Solutions.allArticles.visitPage();

		const categories = Solutions.sidebar.categories;
		await categories.objectAt(1).click();

		const { folders } = categories.objectAt(1).getFolders();

		let viewsRange = Solutions.getRange(this.server.db.articles.where({ category_id: 2 }), 'views');

		await Solutions.table.clickViewColumn(); // DESC
		assert.equal(Solutions.table.columns.objectAt(0).views, String(viewsRange.min));

		await Solutions.table.clickViewColumn(); // ASC
		assert.equal(Solutions.table.columns.objectAt(0).views, String(viewsRange.max));

		// check if sorting is working in loaded articles in folder
		await folders.objectAt(1).click();

		viewsRange = Solutions.getRange(this.server.db.articles.where({ folder_id: 3 }), 'views');

		await Solutions.table.clickViewColumn(); // DESC
		assert.equal(Solutions.table.columns.objectAt(0).views, String(viewsRange.min));

		await Solutions.table.clickViewColumn(); // ASC
		assert.equal(Solutions.table.columns.objectAt(0).views, String(viewsRange.max));

		// visiting folders with different visibility
		assert.equal(Solutions.table.header.objectAt(0).text, IS_FOLDER.departments);

		await folders.objectAt(2).click();
		assert.equal(Solutions.table.header.objectAt(0).text, IS_FOLDER.agentGroups);

		await folders.objectAt(3).click();
		assert.equal(Solutions.table.header.objectAt(0).text, IS_FOLDER.requesterGroups);
	});

	test('Should refresh table after bulk delete action on one article (success)', async function(assert) {
		const successFlash = spyFlashMessage('success');

		await Solutions.allArticles.visitPage();

		const initialCount = Solutions.table.filterHeader.objectAt(1).text;

		await Solutions.table.articles.objectAt(0).checkBox();
		await Solutions.table.bulkActions.clickBulkDelete();
		await waitFor('.solution-delete-confirm-modal');
		await Solutions.table.bulkActions.confirmBulkDelete();

		const finalCount = Solutions.table.filterHeader.objectAt(1).text;

		assert.ok(successFlash.calledOnce);
		assert.notEqual(initialCount, finalCount);
	});
});
