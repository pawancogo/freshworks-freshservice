import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, click, fillIn, blur, findAll } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import sinon from 'sinon';
import Service from '@ember/service';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from "freshservice/tests/lib/intl";
import Article from 'freshservice/tests/pages/components/module-solutions/article';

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

module('Integration | Component | module-solutions/article-versions/card', function (hooks) {
	setupRenderingTest(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);
	setupMirage(hooks);

	hooks.beforeEach(async function() {
		this.sinon = getSinonContext();
		this.server.serializerOrRegistry.included = () => [];
		this.flashMessages = this.owner.lookup('service:flashMessages');
		this.intl = this.owner.lookup('service:intl');
		this.store = this.owner.lookup('service:store');

		this.setCurrentVersionSpy = sinon.spy();
		this.owner.unregister('service:router');
		this.owner.register('service:router', RouterStub);
		this.set('router', this.owner.lookup('service:router'));
		this.toggleRestoreModal = this.sinon.stub();

		let article = await this.server.create('article', {
			id: 'article-1'
		});
		let parentUser = await this.server.create('user', {
			name: 'Test User',
			email: 'test@example.com',
		});
		let childUser = await this.server.create('user', {
			name: 'Child User',
			email: 'child@example.com',
		});
		let childVersion = await this.server.create('article-version', {
			id: 'child-version-1',
			name: 'Child Version 1',
			status: 'draft',
			isActive: false,
			createdAt: new Date('2023-01-02T12:00:00Z'),
			createdBy: childUser,
			article: article
		});

		this.mockVersion = await this.server.create('article-version', {
			id: '1',
			name: 'Test Version',
			status: 'draft',
			isActive: true,
			isPublished: true,
			createdAt: new Date('2023-01-01T12:00:00Z'),
			hasDirtyAttributes: false,
			article: article,
			childVersions: [childVersion],
			createdBy: parentUser
		});
		this.mockVersion.save = sinon.stub().resolves();
		this.mockVersion.restore = sinon.stub().resolves();
		this.mockVersion.validations = {
			attrs: {
				name: {
					isValid: true
				}
			}
		};
	});

	test('it renders the version card correctly', async function (assert) {
		this.set('version', this.mockVersion);
		this.set('setCurrentVersion', this.setCurrentVersionSpy);

		await render(hbs`<ModuleSolutions::ArticleVersions::Card 
				@version={{this.version}} 
				@setCurrentVersion={{this.setCurrentVersion}} 
				@toggleRestoreModal={{this.toggleRestoreModal}}
			/>
		`);

		assert.ok(Article.version.firstCardExists, 'Card with correct test ID renders');
		assert.strictEqual(Article.version.versionNameValue, 'Test Version', 'Version name is rendered correctly');
		assert.equal(Article.version.statusName, this.intl.t('fs.solutions.versions.card.status.current_draft'), 'Status name is rendered correctly');
		assert.equal(Article.version.name, 'Test User', 'User name is rendered correctly');
		assert.equal(Article.version.email, 'test@example.com', 'User email is rendered correctly');
		assert.ok(Article.version.childVersions, 'Child versions container exists for published version');
	});

	test('it applies active class when version is current', async function (assert) {
		this.set('version', this.mockVersion);
		this.set('setCurrentVersion', this.setCurrentVersionSpy);

		await render(hbs`<ModuleSolutions::ArticleVersions::Card 
				@version={{this.version}} 
				@setCurrentVersion={{this.setCurrentVersion}}
				@toggleRestoreModal={{this.toggleRestoreModal}} 
			/>
		`);

		assert.ok(Article.version.isActive, 'Active content class is applied when version is active');
	});

	test('it toggles child versions visibility on toggle button click', async function (assert) {
		this.set('version', this.mockVersion);
		this.set('setCurrentVersion', this.setCurrentVersionSpy);

		await render(hbs`<ModuleSolutions::ArticleVersions::Card 
				@version={{this.version}} 
				@setCurrentVersion={{this.setCurrentVersion}}
				@toggleRestoreModal={{this.toggleRestoreModal}} 
			/>
		`);

		assert.notOk(Article.version.childVersions.hasHideClass, 'Child versions are visible by default');

		await Article.version.clickDraftToggle();

		assert.ok(Article.version.childVersions.hasHideClass, 'Child versions container exists after toggle');

		await Article.version.clickDraftToggle();

		assert.notOk(Article.version.childVersions.hasHideClass, 'Child versions are visible by default');
	});

	test('clicking on version card updates route and calls setCurrentVersion', async function (assert) {
		this.set('version', this.mockVersion);
		this.set('setCurrentVersion', this.setCurrentVersionSpy);

		await render(hbs`<ModuleSolutions::ArticleVersions::Card 
				@version={{this.version}} 
				@setCurrentVersion={{this.setCurrentVersion}}
				@toggleRestoreModal={{this.toggleRestoreModal}} 
			/>
		`);

		await click('.version-card-content');

		assert.ok(this.setCurrentVersionSpy.calledWith(this.mockVersion), 'setCurrentVersion was called with correct version object');
	});

	test('version name updates correctly', async function (assert) {
		this.set('version', this.mockVersion);
		this.set('setCurrentVersion', this.setCurrentVersionSpy);

		await render(hbs`<ModuleSolutions::ArticleVersions::Card 
				@version={{this.version}} 
				@setCurrentVersion={{this.setCurrentVersion}}
				@toggleRestoreModal={{this.toggleRestoreModal}} 
			/>
		`);

		this.set('version.hasDirtyAttributes', true);

		await fillIn(Article.version.versionName, 'Updated Version Name');
		await blur(Article.version.versionName);

		assert.ok(this.mockVersion.save.calledOnce, 'Version save was called after name change');
	});

	test('rename menu functions work correctly', async function (assert) {
		this.set('version', this.mockVersion);
		this.set('setCurrentVersion', this.setCurrentVersionSpy);

		await render(hbs`<ModuleSolutions::ArticleVersions::Card 
				@version={{this.version}} 
				@setCurrentVersion={{this.setCurrentVersion}}
				@toggleRestoreModal={{this.toggleRestoreModal}} 
			/>
		`);
		
		await Article.version.clickDropdownTrigger();

		const focusSpy = sinon.spy(HTMLElement.prototype, 'focus');
		await click(findAll('.basic-dropdown-item')[1]);
		assert.ok(focusSpy.called, 'Focus was called on the input element');
		focusSpy.restore();
	});

	test('restore menu functions work correctly', async function (assert) {
		let article = this.server.create('article', {
			id: 'article-1'
		});
		let parentUser = this.server.create('user', {
			name: 'Test User',
			email: 'test@example.com',
		});
		let inactiveMockVersion = this.server.create('article-version', {
			id: '1',
			name: 'Test Version',
			status: 'draft',
			isActive: false,
			isPublished: true,
			createdAt: new Date('2023-01-01T12:00:00Z'),
			hasDirtyAttributes: false,
			article: article,
			childVersions: [],
			createdBy: parentUser
		});
		inactiveMockVersion.save = sinon.stub().resolves();
		inactiveMockVersion.restore = sinon.stub().resolves();

		this.set('version', inactiveMockVersion);
		this.set('setCurrentVersion', this.setCurrentVersionSpy);

		await render(hbs`<ModuleSolutions::ArticleVersions::Card 
				@version={{this.version}} 
				@setCurrentVersion={{this.setCurrentVersion}}
				@toggleRestoreModal={{this.toggleRestoreModal}} 
			/>
		`);

		await Article.version.clickDropdownTrigger();
		await click(findAll('.basic-dropdown-item')[0]);
		assert.ok(this.toggleRestoreModal.calledOnce, 'Restore version modal was opened');
	});

	test('it hides toggle button when no child versions exist', async function (assert) {
		const versionNoChildren = { ...this.mockVersion, childVersions: [] };

		this.set('version', versionNoChildren);
		this.set('setCurrentVersion', this.setCurrentVersionSpy);

		await render(hbs`<ModuleSolutions::ArticleVersions::Card 
				@version={{this.version.attrs}} 
				@setCurrentVersion={{this.setCurrentVersion}}
				@toggleRestoreModal={{this.toggleRestoreModal}} 
			/>
		`);

		assert.ok(Article.version.draftToggle.hasHideClass, 'Toggle button is hidden when no child versions exist');
	});

	test('it handles unpublished versions correctly', async function (assert) {
		let article = this.server.create('article', {
			id: 'article-1'
		});
		let parentUser = this.server.create('user', {
			name: 'Test User',
			email: 'test@example.com',
		});
		let childUser = this.server.create('user', {
			name: 'Child User',
			email: 'child@example.com',
		});
		let childVersion = this.server.create('article-version', {
			id: 'child-version-1',
			name: 'Child Version 1',
			status: 'draft',
			isActive: false,
			createdAt: new Date('2023-01-02T12:00:00Z'),
			createdBy: childUser,
			article: article
		});
		const unpublishedVersion = this.server.create('article-version', {
			id: '1',
			name: 'Test Version',
			status: 'draft',
			isActive: true,
			isPublished: false,
			createdAt: new Date('2023-01-01T12:00:00Z'),
			hasDirtyAttributes: false,
			article: article,
			childVersions: [childVersion],
			createdBy: parentUser
		});

		this.set('version', unpublishedVersion);
		this.set('setCurrentVersion', this.setCurrentVersionSpy);

		await render(hbs`<ModuleSolutions::ArticleVersions::Card 
				@version={{this.version.attrs}} 
				@setCurrentVersion={{this.setCurrentVersion}}
				@toggleRestoreModal={{this.toggleRestoreModal}} 
			/>
		`);

		assert.notOk(Article.version.childVersionsExists, 'Child versions container does not exist for unpublished version')
	});
});