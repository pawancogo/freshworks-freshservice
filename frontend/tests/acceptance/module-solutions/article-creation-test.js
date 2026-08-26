import { module, test } from 'qunit';
import { currentURL, waitUntil, waitFor } from '@ember/test-helpers';

import { setupApplicationTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';

import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';

import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';

import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import Solutions from 'freshservice/tests/pages/components/module-solutions/common';
import Folder from 'freshservice/tests/pages/components/module-solutions/folder';
import Article from 'freshservice/tests/pages/components/module-solutions/article';
import Category from 'freshservice/tests/pages/components/module-solutions/category';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupFroalaEditor } from 'freshservice/tests/lib/test-helpers/setup-froala-editor';


const MOCK_DATA = {
	category: { title: 'Approval Category' },
	folder: {
		title: 'Approval Folder',
		approver: 'Support'
	},
	article: {
		title: 'Approval Article',
		description: 'Approval Article'
	},
	addComments: 'Improve',
	newArticle: {
		title: 'External',
		url: 'https://www.google.com/',
		author: 'Support',
		tags: 'External',
		keywords: 'External'
	}
};

const SELECT = {
	moduleCategory: 'fs.common.category',
	moduleFolder: 'fs.common.folder',
	moduleArticle: 'fs.common.article',
	editsRequired: 'fs.common.approval.process.edits_required',
	approve: 'fs.common.approval.status.approve',
	approveAndPublish: 'fs.common.approval.status.approve_and_publish',
	edit: 'fs.common.edit',
	delete: 'fs.form.button.delete',
	deleteFolder: 'fs.solutions.actions.delete.folder',
	category: 'Test Category',
	moduleExternalArticle:'fs.solutions.actions.create.article_from_external_url'
};

const PRIVILEGES = {
	scoped_privileges: { 0: ['view_solutions', 'manage_solutions', 'publish_solution', 'delete_solution'], 1: [], 2: [], 3: [] },
	privileges: ['view_solutions', 'manage_solutions', 'publish_solution', 'delete_solution'],
	userData: {
		privileged_workspaces: {
			publish_solution: [8]
		}
	}
}

module('Acceptance | module-solutions/article-creation', function(hooks) {
	setupApplicationTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);
	setupFroalaEditor(hooks);

	hooks.beforeEach(async function() {
		this.store = this.owner.lookup('service:store');
		await this.store.findAll('workspace');
		this.server.loadFixtures('agents');
		this.server.loadFixtures('categories');
		this.server.loadFixtures('folders');
	});

	test('Should create article with approval process', async function(assert) {
		const successFlash = spyFlashMessage('success');

		stubCurrentAccount({ features: ['solution_approvals'] });
		stubCurrentUser(PRIVILEGES);

		await Solutions.allArticles.visitPage();

		assert.equal(currentURL(), Solutions.url.allArticles, 'landed in all articles page');

		// create category
		await FormFields.selectBasicDropdown('module-entities', SELECT.moduleCategory);
		await Category.newForm.fillName(MOCK_DATA.category.title).save();

		await waitUntil(async function() {
			// hack to show newly created category in list
			await FormFields.selectBasicDropdown('module-entities', SELECT.moduleCategory);
			await Category.newForm.cancel();
		});

		const categories = Solutions.sidebar.categories;
		await categories.objectAt(0).click();
		assert.equal(Solutions.sidebar.activeCategory, MOCK_DATA.category.title, 'category title should match created category');

		// create folder
		await FormFields.selectBasicDropdown('module-entities', this.intl.t(SELECT.moduleFolder));
		await Folder.newForm.fillName(MOCK_DATA.folder.title).addApproval().selectApprovalTypeAny();
		await FormFields.autocompleteSelectMultiple('approvalSettings.approverIds', MOCK_DATA.folder.approver, '0')
		await Folder.newForm.save();

		const { folders } = categories.objectAt(0).getFolders();
		await folders.objectAt(0).click();

		assert.equal(Solutions.sidebar.activeFolder, MOCK_DATA.folder.title, 'folder title should match created folder');

		// perform category sorting
		await Category.reordering.lib.sort(0, 3, false);
		assert.equal(Category.reordering.lib.items().count, this.server.db.categories.length, 'number of categories is same, before and after sorting');

		// go to new article page and create article
		await FormFields.selectBasicDropdown('module-entities', this.intl.t(SELECT.moduleArticle), true);

		await waitUntil(function() {
			return Article.newForm.exists;
		});

		assert.equal(currentURL(), Solutions.url.newArticle, 'landed in new article page, with selected folder and category');

		await waitFor('.froala-editor-container .fr-element');
		await Article.newForm.fillTitle(MOCK_DATA.article.title).fillDescription(MOCK_DATA.article.description).save();

		// goes to created article show page
		assert.equal(currentURL(), Solutions.url.showPage(1), 'go to article show page after creating article');

		// send for approval
		assert.ok(Article.showPage.sendForApprovalExists, 'send the article for approval');
		await Article.showPage.sendForApproval();

		assert.ok(successFlash.called, 'article was successfully sent for approval');
		assert.ok(Article.showPage.approvalActionsExists, 'article approval actions exists');

		// reject article
		await Article.showPage.clickApprovalActions();
		await FormFields.selectBasicDropdown('article-approval-actions', this.intl.t(SELECT.editsRequired), true);

		await Article.showPage.addEditsToArticle();
		await waitFor('.article-reject-modal');
		assert.ok(Article.showPage.addEditsModal, 'reject article modal should be shown');

		await Article.showPage.submitEdits();
		assert.ok(Article.showPage.addEditsError, 'show validation errors when submitted without comments');

		await Article.showPage.addEdits(MOCK_DATA.addComments);
		await Article.showPage.submitEdits();
		assert.notOk(Article.showPage.approvalActionsExists, 'approval actions doesn\'t exists once article is rejected');

		// send for approval
		assert.ok(Article.showPage.sendForApprovalExists, 'send for approval button is visible after article rejection');
		await Article.showPage.sendForApproval();

		assert.ok(successFlash.called, 'article was successfully sent for re-approval after rejection');
		assert.ok(Article.showPage.approvalActionsExists, 'article approval actions exists');

		// approve article
		await Article.showPage.clickApprovalActions();
		await FormFields.selectBasicDropdown('article-approval-actions', this.intl.t(SELECT.approve), true, '.ember-basic-dropdown-content');

		await waitUntil(function() {
			return !Article.showPage.approvalActionsExists;
		});

		assert.notOk(Article.showPage.approvalActionsExists, 'article approval actions is not visible after article is approved');

		// publish article
		await Article.showPage.publishArticle();
		assert.notOk(Article.showPage.publishArticleExists, 'publish button is shown after article is approved');

		// edit article (2nd round)
		await Article.showPage.clickArticleActions();
		await FormFields.selectBasicDropdown('article-actions', this.intl.t(SELECT.edit));
		assert.equal(currentURL(), Solutions.url.editPage(1), 'go to edit page and update article');
		await Article.newForm.fillTitle(MOCK_DATA.article.title);
		await Article.newForm.save();

		assert.equal(currentURL(), Solutions.url.showPage(1), 'after update of article, should land in show page');

		// send for approval (updated article)
		assert.ok(Article.showPage.sendForApprovalExists, 'updated article, should be sent for re-approval, send for approval button is shown');
		await Article.showPage.sendForApproval();

		// reject article (cancel scenario)
		await Article.showPage.clickApprovalActions();
		await FormFields.selectBasicDropdown('article-approval-actions', this.intl.t(SELECT.editsRequired), true);
		await waitFor('.article-reject-modal');
		await Article.showPage.cancelEdits();

		// approve and publish
		await Article.showPage.clickApprovalActions();
		await FormFields.selectBasicDropdown('article-approval-actions', this.intl.t(SELECT.approveAndPublish), true, '.ember-basic-dropdown-content');
		assert.ok(successFlash.called, 'updated article is approved and published in single action');

		await waitUntil(function() {
			return !Article.showPage.approvalActionsExists;
		});

		// delete article
		await Article.showPage.clickArticleActions();
		await FormFields.selectBasicDropdown('article-actions', this.intl.t(SELECT.delete));
		await waitFor('.article-delete-confirm-modal');
		await Article.showPage.deleteArticleModalConfirm();
		assert.equal(currentURL(), Solutions.url.categoryFolderIndex(5, 14), 'should land in selected folder and category of the article, once the article is deleted');
		assert.ok(successFlash.called, 'article was successfully deleted');

		// delete folder
		await FormFields.selectBasicDropdown('folder-options', this.intl.t(SELECT.deleteFolder));
		await Folder.actions.deleteModal.confirmName(MOCK_DATA.folder.title).submit();
		assert.equal(currentURL(), Solutions.url.categoryIndex(5), 'should land in selected category, once folder under the category is deleted');
		assert.ok(successFlash.called, 'folder was deleted successfully');

		// delete category
		await Category.actions.clickDelete();
		await Category.actions.deleteModal.confirmName(MOCK_DATA.category.title);
		await Category.actions.deleteModal.submit();
		assert.equal(currentURL(), Solutions.url.allArticles, 'should land in all articles page, once the selected category was deleted');
		assert.ok(successFlash.called, 'category was deleted successfully');
	});

	test('Should create external article', async function(assert) {
		stubCurrentAccount();
		stubCurrentUser(PRIVILEGES);
		const successFlash = spyFlashMessage('success');

		await Solutions.allArticles.visitPage();

		await FormFields.selectBasicDropdown('module-entities', this.intl.t(SELECT.moduleExternalArticle), true);
		await waitFor('.external-article-create-modal');

		await Article.externalNewForm.fillTitle(MOCK_DATA.newArticle.title).fillUrl(MOCK_DATA.newArticle.url);
		await FormFields.selectSingle('categoryId', '0');
		await FormFields.selectSingle('folderId', '0');
		await FormFields.autocompleteSelectMultiple('author', MOCK_DATA.newArticle.author, '0');
		await FormFields.autocompleteSelectMultiple('tags', MOCK_DATA.newArticle.tags, '0');
		await FormFields.autocompleteSelectMultiple('keywords', MOCK_DATA.newArticle.keywords, '0');

		await Article.externalNewForm.save();
		assert.ok(successFlash.calledOnce);
	});

});
