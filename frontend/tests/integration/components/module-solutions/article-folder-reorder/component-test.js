import { module, test, skip } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { set, setProperties } from '@ember/object';
import { render, waitUntil } from '@ember/test-helpers';

import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';

import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import Article from 'freshservice/tests/pages/components/module-solutions/article';

const MULTILINGUAL_ACCOUNT = {
	features: ['kbase_multilingual']
};

module('Integration | Component | module-solutions/article-folder-reorder', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(async function() {
		this.server.loadFixtures('articles');
		this.server.loadFixtures('folders');
		this.server.loadFixtures('categories');
		set(this, 'store', this.owner.lookup('service:store'));
		set(this, 'solutions', this.owner.lookup('service:solutions'));
	});

	test('Should render article reorder component with articles, perform reorder and save reordered positions', async function(assert) {
		this.server.createList('article', 100, { folder_id: 1, category_id: 2 });

		const successFlash = spyFlashMessage('success');
		const folder = await this.store.findRecord('folder', 1);

		setProperties(this, {
			reorderModal: true,
			folder,
			updateModal: (...params) => set(this, params[0], params[1]),
		});

		await render(hbs`<ModuleSolutions::ArticleFolderReorder @toggleModal={{reorderModal}} @folderModel={{folder}} @updateModal={{updateModal}} @reorderModelName="article" @isArticleModal={{true}}/>`);

		const indexArticleText = Article.reordering.list.objectAt(0).text;

		await Article.reordering.lib.sort(0, 3, false);

		assert.equal(Article.reordering.lib.items().count, 30);
		assert.notEqual(Article.reordering.list.objectAt(0).text, indexArticleText);
		assert.equal(Article.reordering.list.objectAt(3).text, indexArticleText);

		await Article.reordering.submit();
		assert.ok(successFlash.calledOnce);
	});

	test('Should render folder reorder component with articles, perform reorder and save reordered positions', async function(assert) {
		this.server.createList('folder', 100, { category_id: 2, name: 'Test', description: 'Test', parent_id: 1 });


		const successFlash = spyFlashMessage('success');
		const folder = await this.store.findRecord('folder', 1);
		await this.store.findRecord('category', folder.categoryId);

		setProperties(this, {
			reorderModal: true,
			folder,
			updateModal: (...params) => set(this, params[0], params[1]),
		});

		await render(hbs`<ModuleSolutions::ArticleFolderReorder @toggleModal={{reorderModal}} @folderModel={{folder}} @updateModal={{updateModal}} @reorderModelName="folder"/>`);

		const indexArticleText = Article.reordering.list.objectAt(0).text;

		await Article.reordering.lib.sort(0, 3, false);

		//For folder reorder the per_page in queryParam is 100
		assert.equal(Article.reordering.lib.items().count, 100);
		assert.notEqual(Article.reordering.list.objectAt(0).text, indexArticleText);
		assert.equal(Article.reordering.list.objectAt(3).text, indexArticleText);

		await Article.reordering.submit();
		assert.ok(successFlash.calledOnce);
	});

	skip('Should load more articles on scroll', async function(assert) {
		this.server.createList('article', 100, { folder_id: 1, category_id: 2, title: 'Test', description: 'Test' });

		const folder = await this.store.findRecord('folder', 1);
		setProperties(this, {
			reorderModal: true,
			isArticleModal: true,
			folder,
			updateModal: (...params) => set(this, params[0], params[1]),
		});

		await render(hbs`<ModuleSolutions::ArticleFolderReorder @toggleModal={{reorderModal}} @folderModel={{folder}} @updateModal={{action updateModal}} @isArticleModal={{isArticleModal}} @reorderModelName="article"/>`);

		await Article.reordering.scrollList();

		await waitUntil(() => Article.reordering.listCount === 60, { timeout: 5000 });

		assert.equal(Article.reordering.listCount, 60);
	});

	skip('Should load more folders on scroll', async function(assert) {
		this.server.createList('folder', 100, { folder_id: 1, category_id: 2, name: 'Test', description: 'Test' });

		const folder = await this.store.findRecord('folder', 1);
		await this.store.findRecord('category', folder.categoryId);

		setProperties(this, {
			reorderModal: true,
			folder,
			updateModal: (...params) => set(this, params[0], params[1]),
		});

		await render(hbs`<ModuleSolutions::ArticleFolderReorder @toggleModal={{reorderModal}} @folderModel={{folder}} @updateModal={{action updateModal}} @reorderModelName="folder"/>`);

		await Article.reordering.scrollList();

		await waitUntil(() => Article.reordering.listCount === 60, { timeout: 5000 });

		assert.equal(Article.reordering.listCount, 60);
	});

	test('Should throw 500 error when reordering', async function(assert) {
		const dangerFlash = spyFlashMessage('danger');
		const folder = await this.store.findRecord('folder', 2);

		setProperties(this, {
			reorderModal: true,
			folder,
			updateModal: (...params) => set(this, params[0], params[1]),
		});

		await render(hbs`<ModuleSolutions::ArticleFolderReorder @toggleModal={{reorderModal}} @folderModel={{folder}} @updateModal={{action updateModal}} @reorderModelName="article" @isArticleModal={{true}}/>`);

		await Article.reordering.lib.sort(0, 1, false);
		await Article.reordering.submit();

		assert.ok(dangerFlash.calledOnce);
	});

	test('Should render article reorder component in MULTILINGUAL_ACCOUNT', async function(assert) {
		this.server.createList('article', 100, { folder_id: 1, category_id: 2, title: 'Test', description: 'Test' });
		stubCurrentAccount(MULTILINGUAL_ACCOUNT);

		const folder = await this.store.findRecord('folder', 1);

		setProperties(this, {
			reorderModal: true,
			folder,
			updateModal: (...params) => set(this, params[0], params[1]),
			'solutions.currentLang': 'es',
			'solutions.defaultLang': 'en',
			'solutions.supportedLang': true
		});

		await render(hbs`<ModuleSolutions::ArticleFolderReorder @toggleModal={{reorderModal}} @folderModel={{folder}} @updateModal={{updateModal}} @reorderModelName="article" @isArticleModal={{true}}/>`);
		
		assert.ok(Article.reordering.articleFolderReorderModal, 'Should render Article folder reorder modal correctly');
	});
});
