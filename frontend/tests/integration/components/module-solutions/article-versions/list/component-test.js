import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { A } from '@ember/array';
import sinon from 'sinon';
import { task } from 'ember-concurrency';
import EmberObject, { defineProperty } from '@ember/object';
import Service from '@ember/service';
import { ExtendedInfinityModel } from 'freshservice/components/module-solutions/article-versions/list/component';
import Article from 'freshservice/tests/pages/components/module-solutions/article';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';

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
	replaceWith() { }
}

module('Integration | Component | article-versions/list', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(async function () {
		this.store = this.owner.lookup('service:store');
		this.infinity = this.owner.lookup('service:infinity');
		this.intl = this.owner.lookup('service:intl');
		this.owner.unregister('service:router');
		this.owner.register('service:router', RouterStub);
		this.set('router', this.owner.lookup('service:router'));
		this.toggelRestoreModal = sinon.spy();

		this.server.loadFixtures('articles');
		this.article = await this.store.findRecord('article', 1);

		defineProperty(this, 'setCurrentVersion', task(function* (version) {
			return yield version;
		}).drop());

		this.server.createList('article-version', 20, {
			articleId: 1,
			isPublished: true,
			hasParent: false,
			status: 'draft'
		});

		this.server.createList('article-version', 20, {
			articleId: 1,
			isPublished: false,
			hasParent: false,
			status: 'draft'
		});

		this.store.pushPayload({
			'article-versions': this.server.db.articleVersions.map(version => ({
				id: version.id,
				type: 'article-version',
				attributes: {
					articleId: version.articleId,
					isPublished: version.isPublished,
					hasParent: version.hasParent,
					status: version.status
				}
			}))
		});

		const mockVersions = A(this.server.db.articleVersions.map(version => {
			return EmberObject.create({
					...version,
					publishedVersion: version.id == 12 ? EmberObject.create({ id: '1' }) : null,
				})
			}
		));
		
		mockVersions.canLoadPrevPage = false;

		this.extendedModel = ExtendedInfinityModel.create({
			content: mockVersions
		});

		this.extendedModel.meta = { total_entries: this.server.db.articleVersions.length, total_pages: 2, current_page: 1 };
		this.extendedModel.store = this.store;

		this.infinity.model = () => Promise.resolve(this.extendedModel);
	});

	test('it renders list of versions when loaded', async function (assert) {
		await render(hbs`<ModuleSolutions::ArticleVersions::List 
			@article={{this.article}} 
			@setCurrentVersion={{this.setCurrentVersion}} 
			@toggleRestoreModal={{this.toggelRestoreModal}}
			@currentVersionId={{this.router.currentRoute.queryParams.version_id}}
		/>`);

		assert.ok(Article.version.listHeaderExists, 'Shows the header');
		assert.dom('ul').exists('Shows the versions list');
		await Article.version.clickThirdVersion();
		assert.ok(Article.version.listItems, 'show list of cards');
	});

	test('it re-renders when currentVersionId changes', async function (assert) {
		const reloadSpy = sinon.spy(this.store, 'unloadAll');

		await render(hbs`<ModuleSolutions::ArticleVersions::List 
			@article={{this.article}} 
			@setCurrentVersion={{this.setCurrentVersion}} 
			@toggleRestoreModal={{this.toggelRestoreModal}}
			@currentVersionId={{this.router.currentRoute.queryParams.version_id}}
		/>`);

		assert.ok(Article.version.listHeaderExists, 'Shows the header initially');

		this.set('router.currentRoute.queryParams.version_id', null);
		assert.ok(reloadSpy.calledWith('article-version'), 'Store unloadAll was called when version_id changed to null');

		this.set('router.currentRoute.queryParams.version_id', 2);
		assert.notOk(reloadSpy.calledTwice, 'Store unloadAll was not called when version_id is present');
	});

	test('buildParams - first request with versionId removes page param', function (assert) {
		const model = this.extendedModel;

		model.extraParams = {
			_requestCount: 0,
			adapterOptions: {
				articleId: 'article-123'
			},
			version_id: 'version-456',
			per_page: 30
		};

		model._requestCount = 0;
		assert.equal(model._requestCount, 0, 'Request count should start at 0');
		this.extendedModel.afterInfinityModel();

		const result = model.buildParams();

		assert.equal(model._requestCount, 1, 'Request count should increment to 1');
		assert.notOk(result.page, 'Page param should be removed for first request with versionId');
		assert.equal(result.version_id, 'version-456', 'VersionId should be preserved');
		assert.equal(result.adapterOptions.articleId, 'article-123', 'ArticleId should be preserved');
		assert.equal(result.per_page, 30, 'Other params should be preserved');

		model._requestCount = 1;
		assert.equal(model._requestCount, 1, 'Request count should start at 1');

		model.extraParams = {
			_requestCount: 0,
			adapterOptions: {
				articleId: 'article-123'
			},
			per_page: 30
		};

		const result2 = model.buildParams();

		assert.equal(model._requestCount, 2, 'Request count should increment to 2');
		assert.notOk(result2.adapterOptions.versionId, 'VersionId should not be present for subsequent requests without versionId');
	});
});