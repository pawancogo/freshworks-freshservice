import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setProperties } from '@ember/object';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from "freshservice/tests/lib/intl";
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import Article from 'freshservice/tests/pages/components/module-solutions/article';

const ROUTER_STUB = {
  queryParams: {
    version_id: 1
  },
  name: "solutions.articles.versions",
  params: {
    article_id: 1
  }
};

module('Integration | Component | module-solutions/article-versions/header', function (hooks) {
  setupRenderingTest(hooks);
  setupSinonSandbox(hooks);
  setupTranslations(hooks);
  setupMirage(hooks);

  hooks.beforeEach(async function () {
    this.sinon = getSinonContext();
    this.server.serializerOrRegistry.included = () => [];
    this.solutions = this.owner.lookup('service:solutions');
    this.intl = this.owner.lookup('service:intl');
    this.flashMessages = this.owner.lookup('service:flash-messages');

    // eslint-disable-next-line ember/no-private-routing-service
    this.router = this.owner.lookup('router:main');
    this.router.currentRoute = ROUTER_STUB;
    this.router.on = this.sinon.stub();
    this.router.setupRouter();
    this.updateCurrentUrl = this.sinon.stub();
    this.toggleRestoreModal = this.sinon.stub();

    this.router.transitionTo = async (routeName, options = {}) => {
      this.router.currentRoute = {
        ...this.router.currentRoute,
        name: routeName,
        queryParams: options.queryParams || {}
      };
      this.router.trigger('routeDidChange', this.router.currentRoute);
    };

    this.mockArticle = this.server.create('article', {
      id: 'article-1'
    });
    let parentUser = this.server.create('user', {
      name: 'Test User',
      email: 'test@example.com',
    });
    this.mockVersion = this.server.create('article-version', {
      id: '1',
      name: 'Test Version',
      status: 'draft',
      isActive: true,
      isPublished: true,
      createdAt: new Date('2023-01-01T12:00:00Z'),
      hasDirtyAttributes: false,
      article: this.mockArticle,
      childVersions: [],
      createdBy: parentUser
    });
    this.mockVersion.save = this.sinon.stub().resolves();
    this.mockVersion.restore = this.sinon.stub().resolves();
  })

  test('it renders the back button with the correct link', async function (assert) {
    await render(hbs`<ModuleSolutions::ArticleVersions::Header @article={{this.mockArticle}} @currentVersion={{this.mockVersion}} @toggleRestoreModal={{this.toggleRestoreModal}} />`);

    assert.equal(Article.version.backBtn, this.intl.t('fs.common.back'), 'The back button displays the correct text.')
  });

  test('it displays language info when multilingual support is enabled', async function (assert) {
    stubCurrentAccount({
      features: ['kbase_multilingual'],
    })

    setProperties(this, {
      'solutions.supportedLang': ['fr', 'es'],
      'solutions.currentLang': 'en',
      'solutions.defaultLang': 'en',
    });

    await render(hbs`<ModuleSolutions::ArticleVersions::Header @article={{this.mockArticle}} @currentVersion={{this.mockVersion}} @toggleRestoreModal={{this.toggleRestoreModal}}/>`);

    assert.ok(Article.version.languageContainerExists, 'Language info container exists.');
    assert.ok(Article.version.languageContainerWithlangExists, 'The correct language flag is displayed.');
    assert.equal(Article.version.languageText, 'EN', 'The correct language name is displayed.');
  });

  test('it does not display language info when multilingual support is disabled', async function (assert) {
    await render(hbs`<ModuleSolutions::ArticleVersions::Header @article={{this.mockArticle}}  @currentVersion={{this.mockVersion}} @toggleRestoreModal={{this.toggleRestoreModal}}/>`);

    assert.notOk(Article.version.languageContainerExists, 'Language info container exists.');
  });
});