import { setProperties } from '@ember/object';
import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render } from '@ember/test-helpers';

import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";

import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import Article from 'freshservice/tests/pages/components/module-solutions/article';

const MULTILINGUAL_ACCOUNT = {
	features: ["kbase_multilingual"]
};

const PRIVILEGES = {
	scoped_privileges: { 0: ['view_solutions', 'manage_solutions', 'publish_solution', 'delete_solution'], 1: [], 2: [], 3: [] },
	privileges: ['view_solutions', 'manage_solutions', 'publish_solution', 'delete_solution'],
	userData: {
		privileged_workspaces: { publish_solution: [12] }
	},
}

module('Integration | Component | module-solutions/article-show/article-languages', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks, {
		fs: {
			solutions: {
				article: {
					outdated: 'Outdated'
				}
			},
			common: {
				published: 'Published',
				draft: 'Draft'
			}
		} 
  });

	hooks.beforeEach(async function() {
		this.server.loadFixtures('categories', 'folders', 'articles');
		this.store = this.owner.lookup('service:store');
		this.solutions = this.owner.lookup('service:solutions');
		this.article = await this.store.findRecord('article', 37);
		this.router = this.owner.lookup('service:router');
		this.childArticle = await this.store.findRecord('article', 38);
	});

	 async function renderComponent(){
		return render(hbs`
			<div id="outdate-update-container"></div>
			<ModuleSolutions::ArticleShow::ArticleLanguages
				@model={{model}}
				@parentArticle={{parentArticle}} 
			/>`);
	}

  test('Should render available languages in multilingual account', async function(assert) {
	stubCurrentAccount(MULTILINGUAL_ACCOUNT);
	stubCurrentUser(PRIVILEGES);

		setProperties(this,{
			model: this.article,
			parentArticle: this.childArticle,
			'solutions.supportedLang': ['fr', 'es'],
			'solutions.currentLang': 'en',
			'solutions.defaultLang': 'en'
		});

		await renderComponent();

		assert.ok(Article.articleLanguages.articleLanguagesDropdownExists, 'Should render article languages dropdown as expected');
		await Article.articleLanguages.clickArticleLanguagesDropdown();
		assert.equal(Article.articleLanguages.currentLangName, 'English', 'Should render current language as expected (English)');
	});

	test('Should redirect to the child article route when cliking the respective article', async function(assert) {
		stubCurrentAccount(MULTILINGUAL_ACCOUNT);
		stubCurrentUser(PRIVILEGES);

		const sinon = getSinonContext();
		this.router.transitionTo = ()=>{};
		sinon.stub(this.router, 'transitionTo');
		
		setProperties(this,{
			model: this.article,
			parentArticle: this.childArticle,
			'solutions.supportedLang': ['fr','es'],
			'solutions.currentLang': 'en',
			'solutions.defaultLang': 'en'
		});

		await renderComponent()

		await Article.articleLanguages.clickArticleLanguagesDropdown();
		await Article.articleLanguages.clickTranslatedArticle();
		assert.ok(this.router.transitionTo.calledOnce, 'Should hit the transitionTo function');
		assert.true(this.router.transitionTo.calledWithExactly('solutions.articles.show', 38, {
			queryParams:{
					language: 'fr',
			}

		}), 'Should hit the transitionTo function with expected params');	
	});

	test('Should redirect to the new article form route when click the transalte button', async function(assert) {
		stubCurrentAccount(MULTILINGUAL_ACCOUNT);
		stubCurrentUser(PRIVILEGES);
		
		const sinon = getSinonContext();
		this.router.transitionTo = ()=>{};
		sinon.stub(this.router, 'transitionTo');
		
		setProperties(this,{
			model: this.article,
			'model.translations': [
				{ "fr": null }
		  ],
			'solutions.supportedLang': ['fr','es'],
			'solutions.currentLang': 'en',
			'solutions.defaultLang': 'en'
		});

		await render(hbs`<ModuleSolutions::ArticleShow::ArticleLanguages @model={{model}}/>`);
		
		await Article.articleLanguages.clickArticleLanguagesDropdown();
		await Article.articleLanguages.clickTranslatedArticle();
		assert.ok(this.router.transitionTo.calledOnce, 'Should hit the transitionTo function');
		assert.true(this.router.transitionTo.calledWithExactly('solutions.articles.new', {
			queryParams:{
					language: 'fr',
					parentId: 37
			}
		}), 'Should hit the transitionTo function with expected params');	
	});

	test('Should change all child articles status to outdated when clicking the outdated button in parent route', async function(assert) {
		stubCurrentAccount(MULTILINGUAL_ACCOUNT);
		stubCurrentUser(PRIVILEGES);
		
		setProperties(this,{
			model: this.article,
			parentArticle: this.childArticle,
			'solutions.supportedLang': ['fr'],
			'solutions.currentLang': 'en',
			'solutions.defaultLang': 'en'
		});

		await renderComponent();
		await Article.articleLanguages.clickArticleLanguagesDropdown();
		assert.notOk(Article.articleLanguages.hasFrenchArticleOutdated, 'Should the Article status is not outdated');
		await Article.articleLanguages.markOutDatetedArticle();
		await Article.articleLanguages.clickArticleLanguagesDropdown();
		assert.ok(Article.articleLanguages.hasFrenchArticleOutdated, 'Should the article status is outdated');
	});

	test('Should change current child article to up to date when clicking the up to date button', async function(assert) {
		stubCurrentAccount(MULTILINGUAL_ACCOUNT);
		stubCurrentUser(PRIVILEGES);

		const childArticle = await this.store.findRecord('article', 39);
		const parentArticle = await this.store.findRecord('article', childArticle.parentId);

		setProperties(this,{
			model: childArticle,
			'model.outdated': true,
			parentArticle: parentArticle,
			'solutions.supportedLang': ['es','fr'],
			'solutions.currentLang': 'es',
			'solutions.defaultLang': 'en',
		});

		await renderComponent();
		await Article.articleLanguages.clickArticleLanguagesDropdown();
		assert.ok(Article.articleLanguages.hasSpanishArticleOutdated, 'Should the article status is outdated');
		await Article.articleLanguages.upToDateArticle();
		assert.notOk(Article.articleLanguages.hasSpanishArticleOutdated, 'Should the Article status is not outdated');
	});

	test('Should throw error when try to outdated all child articles', async function(assert) {
		stubCurrentAccount(MULTILINGUAL_ACCOUNT);
		stubCurrentUser(PRIVILEGES);
		
		let outdatedFailure = spyFlashMessage("danger");
		this.server.put('/api/_/solutions/articles/:id/outdate_child_articles', {}, 500);

		setProperties(this,{
			model: this.article,
			parentArticle: this.childArticle,
			'solutions.supportedLang': ['es','fr'],
			'solutions.currentLang': 'en',
			'solutions.defaultLang': 'en',
		});

		await renderComponent();
		await Article.articleLanguages.clickArticleLanguagesDropdown();
		await Article.articleLanguages.markOutDatetedArticle();
		assert.ok(
			outdatedFailure.calledWithExactly(this.intl.t("fs.errors.something_went_wrong")), 'Should throw the error as expected'
		);
	});
});