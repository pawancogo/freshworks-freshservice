import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render } from '@ember/test-helpers';
import { set, setProperties } from '@ember/object';

import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';

import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';

import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';

import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import Article from 'freshservice/tests/pages/components/module-solutions/article';

const MOCK_DATA = {
	newArticle: {
		title: 'External',
		url: 'https://www.google.com/',
		author: 'Support',
		tags: 'External',
		keywords: 'External'
	},
	errorArticle: {
		title: 'malware',
		url: 'http://www.malware.com',
		categoryId: '2'
	},
	invalidArticle: {
		title: 'invalid folder',
		url: 'http://www.invalid.com',
		categoryId: '2'
	},
	updateArticle: {
		title: 'Update article'
	}
};
const FOLDER_HIERARCHY_ACCOUNT = {
	isSolutionFolderHierarchyAllowed: true
}

module('Integration | Component | module-solutions/article-from-external-url/form', function(hooks) {

	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function(){
		this.server.loadFixtures('categories');
		this.server.loadFixtures('folders');

		set(this, 'store', this.owner.lookup('service:store'));
		await this.store.findAll('category');

		this.owner.lookup('router:main').setupRouter();
	});

	test('Should render new external article form with fields', async function(assert) {
		setProperties(this, {
			newArticleFromExternalURLModal: true,
			updateModal: (...params) => set(this, params[0], params[1])
		});

		await render(hbs`<ModuleSolutions::ArticleFromExternalUrl::Form @toggleModal={{newArticleFromExternalURLModal}} @newArticle={{true}} @updateModal={{action updateModal}} />`);

		assert.ok(Article.externalNewForm.exists);
		assert.ok(Article.externalNewForm.hasFieldTitle);
		assert.ok(Article.externalNewForm.hasFieldUrl);
		assert.ok(Article.externalNewForm.hasFieldCategoryId);
		assert.ok(Article.externalNewForm.hasFieldFolderId);
		assert.ok(Article.externalNewForm.hasFieldAuthor);
		assert.ok(Article.externalNewForm.hasFieldTags);
		assert.ok(Article.externalNewForm.hasFieldKeywords);
		assert.notOk(Article.externalNewForm.hasFolderForm);
	});

	test('Should show folder location field for folder hierarchy accounts', async function(assert) {
		stubCurrentAccount(FOLDER_HIERARCHY_ACCOUNT);
		setProperties(this, {
			newArticleFromExternalURLModal: true,
			updateModal: (...params) => set(this, params[0], params[1])
		});

		await render(hbs`<ModuleSolutions::ArticleFromExternalUrl::Form @toggleModal={{newArticleFromExternalURLModal}} @newArticle={{true}} @updateModal={{action updateModal}} />`);
		assert.notOk(Article.externalNewForm.hasFieldCategoryId, 'It does not have category field for folder hierarchy enabled accounts');
		assert.notOk(Article.externalNewForm.hasFieldFolderId, 'It does not have folder field for folder hierarchy enabled accounts');
		assert.ok(Article.externalNewForm.hasFolderForm, 'It has folder location field for folder hierarchy enabled accounts');
	});

	test('Should not show default category for folder hierarchy accounts', async function(assert) {
		stubCurrentAccount(FOLDER_HIERARCHY_ACCOUNT);
		setProperties(this, {
			newArticleFromExternalURLModal: true,
			updateModal: (...params) => set(this, params[0], params[1])
		});

		await render(hbs`<ModuleSolutions::ArticleFromExternalUrl::Form @toggleModal={{newArticleFromExternalURLModal}} @newArticle={{true}} @updateModal={{action updateModal}} />`);

		await Article.externalNewForm.clickFolderLocation();
		var defaultCategoryId = this.store.peekAll('category').findBy('name', 'Default Category').id;
		var renderedFirstCategoryId = document.getElementsByClassName('folder-tile')[0].id.split('-').pop();
		assert.notEqual(defaultCategoryId, renderedFirstCategoryId, 'Default category is not listed in the folder location form');
	});

	test('Should render errors when submitted without data', async function(assert) {
		setProperties(this, {
			newArticleFromExternalURLModal: true,
			updateModal: (...params) => set(this, params[0], params[1])
		});

		await render(hbs`<ModuleSolutions::ArticleFromExternalUrl::Form @toggleModal={{newArticleFromExternalURLModal}} @newArticle={{true}} @updateModal={{action updateModal}} />`);

		await Article.externalNewForm.save();
		assert.ok(Article.externalNewForm.hasErrorTitle);
		assert.ok(Article.externalNewForm.hasErrorUrl);
		assert.ok(Article.externalNewForm.hasErrorCategoryId);
		assert.ok(Article.externalNewForm.hasErrorFolderId);
	});

	test('Should close modal on cancel', async function(assert) {
		setProperties(this, {
			newArticleFromExternalURLModal: true,
			updateModal: (...params) => set(this, params[0], params[1])
		});

		await render(hbs`<ModuleSolutions::ArticleFromExternalUrl::Form @toggleModal={{newArticleFromExternalURLModal}} @newArticle={{true}} @updateModal={{action updateModal}} />`);

		await Article.externalNewForm.cancel();
		assert.notOk(Article.externalNewForm.exists);
	});

	test('Should save new external article form with fields', async function(assert) {
		const successFlash = spyFlashMessage('success');

		setProperties(this, {
			newArticleFromExternalURLModal: true,
			updateModal: (...params) => set(this, params[0], params[1])
		});

		await render(hbs`<ModuleSolutions::ArticleFromExternalUrl::Form @toggleModal={{newArticleFromExternalURLModal}} @newArticle={{true}} @updateModal={{action updateModal}} />`);

		await Article.externalNewForm.fillTitle(MOCK_DATA.newArticle.title).fillUrl(MOCK_DATA.newArticle.url);
		await FormFields.selectSingle('categoryId', '0');
		await FormFields.selectSingle('folderId', '0');
		await FormFields.autocompleteSelectMultiple('author', MOCK_DATA.newArticle.author, '0');
		await FormFields.autocompleteSelectMultiple('tags', MOCK_DATA.newArticle.tags, '0');
		await FormFields.autocompleteSelectMultiple('keywords', MOCK_DATA.newArticle.keywords, '0');

		await Article.externalNewForm.save();
		assert.ok(successFlash.calledOnce);
	});

	test('Should throw 500', async function(assert) {
		const dangerFlash = spyFlashMessage('danger');

		setProperties(this, {
			newArticleFromExternalURLModal: true,
			updateModal: (...params) => set(this, params[0], params[1])
		});

		await render(hbs`<ModuleSolutions::ArticleFromExternalUrl::Form @toggleModal={{newArticleFromExternalURLModal}} @newArticle={{true}} @updateModal={{action updateModal}} />`);

		await Article.externalNewForm.fillTitle(MOCK_DATA.errorArticle.title).fillUrl(MOCK_DATA.errorArticle.url);
		await FormFields.selectSingle('categoryId', '0');
		await FormFields.selectSingle('folderId', '0');

		await Article.externalNewForm.save();
		assert.ok(dangerFlash.calledOnce);
	});

	test('Should throw 500 for no access folder', async function(assert) {
		const dangerFlash = spyFlashMessage('danger');

		setProperties(this, {
			newArticleFromExternalURLModal: true,
			updateModal: (...params) => set(this, params[0], params[1])
		});

		await render(hbs`<ModuleSolutions::ArticleFromExternalUrl::Form @toggleModal={{newArticleFromExternalURLModal}} @newArticle={{true}} @updateModal={{action updateModal}} />`);

		await Article.externalNewForm.fillTitle(MOCK_DATA.errorArticle.title).fillUrl(MOCK_DATA.errorArticle.url);
		await FormFields.selectSingle('categoryId', MOCK_DATA.errorArticle.categoryId);
		await FormFields.selectSingle('folderId', '0');

		await Article.externalNewForm.save();
		assert.ok(dangerFlash.calledOnce);
	});

	test('Should load an article and update', async function(assert) {
		this.server.loadFixtures('articles');

		const successFlash = spyFlashMessage('success');
		const store = this.owner.lookup('service:store');
		const model = await store.findRecord('article', 2);

		setProperties(this, {
			model,
			editShowArticleModal: true,
			updateModal: (...params) => set(this, params[0], params[1])
		});

		await render(hbs`<ModuleSolutions::ArticleFromExternalUrl::Form @formModel={{model}} @toggleModal={{editShowArticleModal}} @newArticle={{false}} @updateModal={{action updateModal}} />`);

		await Article.externalNewForm.fillTitle(MOCK_DATA.updateArticle.title).save();
		assert.ok(successFlash.calledOnce);
	});

});
