import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render } from '@ember/test-helpers';
import { set, setProperties } from '@ember/object';

import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';

import Article from 'freshservice/tests/pages/components/module-solutions/article';

const PRIVILEGES = {
	scoped_privileges: { 0: ['view_solutions', 'manage_solutions', 'publish_solution', 'delete_solution'], 1: [], 2: [], 3: [] },
	privileges: ['view_solutions', 'manage_solutions', 'publish_solution', 'delete_solution']
}
const FOLDER_HIERARCHY_ACCOUNT = {
	isSolutionFolderHierarchyAllowed: true
}

module('Integration | Component | module-solutions/article-from-external-url/show', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function(){
		stubCurrentUser(PRIVILEGES);
		this.server.loadFixtures('articles');
		this.server.loadFixtures('folders');
		this.server.loadFixtures('categories');

		set(this, 'store', this.owner.lookup('service:store'));
	});

	test('Should render new external article show page with data', async function(assert) {
		const model = await this.store.findRecord('article', 2);

		setProperties(this, {
			editShowArticleModal: true,
			model,
			updateModal: (...params) => {
				set(this, params[0], params[1]);
			}
		});

		await render(hbs`<ModuleSolutions::ArticleFromExternalUrl::Show @toggleModal={{editShowArticleModal}} @formModel={{model}} @updateModal={{action updateModal}} />`);

		assert.ok(Article.externalShowPage.exists);
		assert.equal(Article.externalShowPage.titleText, model.title);
		assert.equal(Article.externalShowPage.urlText, model.url);
		assert.equal(Article.externalShowPage.categoryText, model.category.get('name'));
		assert.equal(Article.externalShowPage.folderText, model.folder.get('name'));
		assert.equal(Article.externalShowPage.authorText, model.author.name);
		assert.equal(Article.externalShowPage.tagsText, model.tags.map(tag => tag.value).join(' '));
		assert.equal(Article.externalShowPage.keywordsText, model.keywords.map(tag => tag.value).join(' '));
	});

	test('Should show folder location field for folder hierarchy accounts', async function(assert) {
		const model = await this.store.findRecord('article', 2);
		stubCurrentAccount(FOLDER_HIERARCHY_ACCOUNT);

		setProperties(this, {
			editShowArticleModal: true,
			model,
			updateModal: (...params) => {
				set(this, params[0], params[1]);
			}
		});

		await render(hbs`<ModuleSolutions::ArticleFromExternalUrl::Show @toggleModal={{editShowArticleModal}} @formModel={{model}} @updateModal={{action updateModal}} />`);
		assert.equal(Article.externalShowPage.folderLocationText, model.folder.get('name'));
	});

	test('Should render elements for sub actions inside show article', async function(assert) {
		const model = await this.store.findRecord('article', 2);

		setProperties(this, {
			editShowArticleModal: true,
			model,
			updateModal: (...params) => {
				set(this, params[0], params[1]);
			}
		});

		await render(hbs`<ModuleSolutions::ArticleFromExternalUrl::Show @toggleModal={{editShowArticleModal}} @formModel={{model}} @updateModal={{action updateModal}} />`);

		assert.ok(Article.externalShowPage.exists);
		assert.ok(Article.externalShowPage.hasExternaLink);
		assert.ok(Article.externalShowPage.hasDeleteButton);
		assert.ok(Article.externalShowPage.hasEditButton);
	});

});
