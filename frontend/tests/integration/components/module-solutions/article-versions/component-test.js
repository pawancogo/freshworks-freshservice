import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { A } from '@ember/array';
import sinon from 'sinon';
import { task } from 'ember-concurrency';
import { defineProperty } from '@ember/object';
import Service from '@ember/service';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { setupTranslations } from "freshservice/tests/lib/intl";
import { ExtendedInfinityModel } from 'freshservice/components/module-solutions/article-versions/list/component';
import Article from 'freshservice/tests/pages/components/module-solutions/article';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';

class RouterStub extends Service {
  currentRoute = { 
    queryParams: { 
      version_id: 1 
    }, 
    name: "solutions.articles.versions", 
    params: { 
      article_id: 1 
    } 
  };
  transitionTo(queryParams) {
    this.queryParams = queryParams;
  }
  replaceWith() {}
  on() {}
  off() {}
}

module('Integration | Component | article-versions', function(hooks) {
	setupRenderingTest(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);
	setupMirage(hooks);

  hooks.beforeEach(async function() {
    this.sinon = getSinonContext();
    this.store = this.owner.lookup('service:store');
    this.infinity = this.owner.lookup('service:infinity');
    this.intl = this.owner.lookup('service:intl');
    this.owner.unregister('service:router');
    this.owner.register('service:router', RouterStub);
    this.set('router', this.owner.lookup('service:router'));

    this.server.loadFixtures('articles');
    this.server.loadFixtures('folders');
    this.server.loadFixtures('categories');
    this.article = await this.store.findRecord('article', 38);
    this.folder = await this.store.findRecord('folder', 3);
    this.categories = await this.store.findAll('category');

    defineProperty(this, 'setCurrentVersion', task(function* (version) {
      return yield version;
    }).drop());

    this.server.createList('article-version', 5, {
      articleId: 38,
      isPublished: true,
      hasParent: false,
      status: 'draft',
      restore: () => this.sinon.stub().resolves()
    });

    this.server.createList('article-version', 3, {
      articleId: 38,
      isPublished: false,
      hasParent: false,
      status: 'draft',
      restore: () => this.sinon.stub().resolves()
    });

    let articleVersions = this.server.db.articleVersions;
    
    sinon.stub(this.store, 'findRecord').callsFake((modelName, id) => {
      if (modelName === 'article-version') {
        const version = articleVersions.findBy({id});
        return Promise.resolve(version);
      }
      if (modelName === 'folder' && id === 3) {
        return Promise.resolve(this.folder);
      }
    });

    const mockVersions = A(articleVersions.map(version => ({...version, 'set': sinon.spy()})));
    mockVersions.canLoadPrevPage = false;
    const extendedModel = ExtendedInfinityModel.create({ 
      content: mockVersions
    });

    extendedModel.meta = { total_entries: articleVersions.length };
    extendedModel.store = this.store;

    this.infinity.model = () => Promise.resolve(extendedModel);
  });

  test('it renders the component with default version', async function(assert) {
    await render(hbs`<ModuleSolutions::ArticleVersions @article={{this.article}} />`);

    await Article.version.clickFirstVersion();
    await Article.version.clickSecondVersion();
    assert.ok(Article.version.listHeaderExists, 'Header component is rendered');
    assert.ok(Article.version.listContainerExists, 'Versions list is rendered');
    assert.ok(Article.version.articleContentExists, 'Article content is rendered');
  }); 

  test('it calls the restore flow when a verison is restored', async function(assert) {
    let successMessage = spyFlashMessage('success');
    this.sinon.stub(this.router, 'transitionTo');
    await render(hbs`<ModuleSolutions::ArticleVersions @article={{this.article}} />`);

    await Article.version.clickSecondVersion();
    await Article.version.clickRestoreBtn();
    await Article.version.clickVersionRestoreModalSubmit();
    
    assert.ok(successMessage.calledOnce, 'Success message shown after restore');
    assert.ok(this.router.transitionTo.calledOnce, 'route transition is called');
  }); 
});