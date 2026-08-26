import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { run } from '@ember/runloop';
import Service from '@ember/service';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';

class RouterStub extends Service {
	urlFor(routeName, articleId, options) {
		return `/a/solutions/articles/${articleId}/versions?${new URLSearchParams(options.queryParams).toString()}`;
	}
}

module('Unit | Model | article-version', function (hooks) {
	setupTest(hooks);

	test('it exists', function (assert) {
		let store = this.owner.lookup('service:store');
		let model = run(() => store.createRecord('article-version'));

		assert.ok(model, 'The model exists');
	});

	test('it has the correct attributes', function (assert) {
		let store = this.owner.lookup('service:store');
		let model = run(() => store.createRecord('article-version', {
			name: 'Version 1',
			title: 'Article Title',
			description: 'Article Description',
			status: 'draft',
			createdAt: new Date()
		}));

		assert.strictEqual(model.name, 'Version 1', 'Name is correct');
		assert.strictEqual(model.title, 'Article Title', 'Title is correct');
		assert.strictEqual(model.description, 'Article Description', 'Description is correct');
		assert.strictEqual(model.status, 'draft', 'Status is correct');
		assert.strictEqual(model.restoredFrom, null, 'RestoredFrom is correct');
		assert.ok(model.createdAt instanceof Date, 'CreatedAt is a date');
	});

	test('name validations', async function (assert) {
		let store = this.owner.lookup('service:store');
		let model = run(() => store.createRecord('article-version'));

		await model.validate();
		assert.false(model.validations.isValid, 'Model is invalid when name is empty');
		assert.true(model.validations.attrs.name.isInvalid, 'Name validation fails when empty');

		model.name = 'ab';
		await model.validate();
		assert.false(model.validations.isValid, 'Model is invalid when name is too short');
		assert.true(model.validations.attrs.name.isInvalid, 'Name validation fails when too short');

		model.name = 'a'.repeat(61);
		await model.validate();
		assert.false(model.validations.isValid, 'Model is invalid when name is too long');
		assert.true(model.validations.attrs.name.isInvalid, 'Name validation fails when too long');

		model.name = 'Valid Name';
		await model.validate();
		assert.true(model.validations.isValid, 'Model is valid with proper name');
		assert.true(model.validations.attrs.name.isValid, 'Name validation passes with proper length');
	});

	test('computed property: versionUrl, single language', function (assert) {
		let store = this.owner.lookup('service:store');

		this.owner.unregister('service:router');
		this.owner.register('service:router', RouterStub);

		let article = run(() => store.createRecord('article', {
			id: '123',
			language: 'en'
		}));
		let model = run(() => store.createRecord('article-version', {
			id: '456',
			article
		}));

		const expectedUrl = `${window.location.origin}/a/solutions/articles/123/versions?version_id=456`;
		assert.strictEqual(model.versionUrl, expectedUrl, 'versionUrl is correctly formatted');
	});

	test('computed property: versionUrl, multi language', function (assert) {
		let store = this.owner.lookup('service:store');
		stubCurrentAccount({
			features: ['kbase_multilingual'],
		})
		this.solutions = this.owner.lookup('service:solutions');
		this.solutions.supportedLang = ['en', 'fr'];
		
		this.owner.unregister('service:router');
		this.owner.register('service:router', RouterStub);

		let article = run(() => store.createRecord('article', {
			id: '123',
			language: 'en'
		}));
		let model = run(() => store.createRecord('article-version', {
			id: '456',
			article
		}));

		const expectedUrl = `${window.location.origin}/a/solutions/articles/123/versions?version_id=456&language=en`;
		assert.strictEqual(model.versionUrl, expectedUrl, 'versionUrl is correctly formatted');
	});

	test('it has the correct relationships', function (assert) {
		let store = this.owner.lookup('service:store');
		let model = run(() => store.createRecord('article-version'));

		assert.strictEqual(model.belongsTo('article').id(), null, 'Belongs to article');
		assert.strictEqual(model.hasMany('attachments').ids().length, 0, 'Has many attachments');
		assert.strictEqual(model.hasMany('cloudFiles').ids().length, 0, 'Has many cloudFiles');
		assert.strictEqual(model.belongsTo('parentVersion').id(), null, 'Belongs to parentVersion');
		assert.strictEqual(model.hasMany('childVersions').ids().length, 0, 'Has many childVersions');
		assert.strictEqual(model.belongsTo('updatedBy').id(), null, 'Belongs to updatedBy');
		assert.strictEqual(model.belongsTo('createdBy').id(), null, 'Belongs to createdBy');
	});

	test('computed property: isActive', function (assert) {
		let store = this.owner.lookup('service:store');
		let article = run(() => store.createRecord('article', { version: { id: 1 } }));
		let model = run(() => store.createRecord('article-version', { id: 1, article }));

		assert.ok(model.isActive, 'isActive is true when article version matches');
	});

	test('computed property: isDraft', function (assert) {
		let store = this.owner.lookup('service:store');
		let model = run(() => store.createRecord('article-version', { status: 'draft' }));

		assert.ok(model.isDraft, 'isDraft is true when status is draft');
	});

	test('computed property: isPublished', function (assert) {
		let store = this.owner.lookup('service:store');
		let model = run(() => store.createRecord('article-version', { status: 'published' }));

		assert.ok(model.isPublished, 'isPublished is true when status is published');
	});

	test('computed property: hasParent', function (assert) {
		let store = this.owner.lookup('service:store');
		let parentVersion = run(() => store.createRecord('article-version'));
		let model = run(() => store.createRecord('article-version', { parentVersion }));

		assert.ok(model.hasParent, 'hasParent is true when parentVersion exists');
	});
});