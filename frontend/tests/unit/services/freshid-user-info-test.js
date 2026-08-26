import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import sinon from 'sinon';

module('Unit | Service | freshid-user-info', function (hooks) {
	setupTest(hooks);

	hooks.beforeEach(function () {
		this.freshIDUserInfoservice = this.owner.lookup('service:freshid-user-info');
	});

	test('it exists', function (assert) {
		assert.ok(this.freshIDUserInfoservice);
	});

	test('getUserInfo task calls fetch.request with correct URL', async function (assert) {
		let fetchStub = sinon.stub(this.freshIDUserInfoservice.fetch, 'request').resolves({});

		await this.freshIDUserInfoservice.getUserInfo.perform('new@example.com', 'old@example.com');

		assert.ok(fetchStub.calledOnce, 'fetch.request was called once');
		assert.ok(
			fetchStub.calledWith(
				'freshid/user_info?new_email=new@example.com&old_email=old@example.com'
			),
			'fetch.request was called with correct URL'
		);

		fetchStub.restore();
	});

	test('changeFieldEditableValue updates formSchema fields correctly', function (assert) {
		let formSchema = {
			fields: [
				{ name: 'primaryEmail', editable: false },
				{ name: 'workspaceId', editable: false },
				{ name: 'departmentId', editable: false },
				{ name: 'otherField', editable: false },
			],
		};

		this.freshIDUserInfoservice.changeFieldEditableValue(formSchema, true, false, true);

		assert.notOk(
			formSchema.fields[0].editable,
			'primaryEmail field is not editable'
		);
		assert.ok(formSchema.fields[1].editable, 'workspaceId field is editable');
		assert.ok(formSchema.fields[2].editable, 'departmentId field is editable');
		assert.ok(formSchema.fields[3].editable, 'otherField is editable');
	});

	test('changeFieldEditableValue updates formSchema fields correctly for org user', function (assert) {
		let formSchema = {
			fields: [
				{ name: 'primaryEmail', editable: false },
				{ name: 'workspaceId', editable: false },
				{ name: 'departmentId', editable: false },
				{ name: 'otherField', editable: false },
			],
		};

		this.freshIDUserInfoservice.changeFieldEditableValue(formSchema, false, true, true);

		assert.notOk(
			formSchema.fields[0].editable,
			'primaryEmail field is not editable'
		);
		assert.ok(formSchema.fields[1].editable, 'workspaceId field is editable');
		assert.ok(formSchema.fields[2].editable, 'departmentId field is editable');
		assert.ok(formSchema.fields[3].editable, 'otherField is editable');
	});

	test('changeFieldEditableValue updates formSchema fields correctly for editable fields', function (assert) {
		let formSchema = {
			fields: [
				{ name: 'primaryEmail', editable: false },
				{ name: 'workspaceId', editable: false },
				{ name: 'departmentId', editable: false },
				{ name: 'otherField', editable: false },
			],
		};

		this.freshIDUserInfoservice.changeFieldEditableValue(formSchema, false, false, true);

		assert.notOk(
			formSchema.fields[0].editable,
			'primaryEmail field is not editable'
		);
		assert.ok(formSchema.fields[1].editable, 'workspaceId field is editable');
		assert.ok(formSchema.fields[2].editable, 'departmentId field is editable');
		assert.ok(formSchema.fields[3].editable, 'otherField is editable');
	});

	test('setModelProperties sets modelSchema properties correctly', function (assert) {
		let modelSchema = {};
		let userData = {
			first_name: 'John',
			last_name: 'Doe',
			mobile: '1234567890',
			phone: '0987654321',
		};

		this.freshIDUserInfoservice.setModelProperties(modelSchema, userData);

		assert.equal(modelSchema.firstName, 'John', 'firstName is set correctly');
		assert.equal(modelSchema.lastName, 'Doe', 'lastName is set correctly');
		assert.equal(
			modelSchema.mobilePhoneNumber,
			'1234567890',
			'mobilePhoneNumber is set correctly'
		);
		assert.equal(
			modelSchema.workPhoneNumber,
			'0987654321',
			'workPhoneNumber is set correctly'
		);
	});

	test('getFieldValue returns correct value', function (assert) {
		let userData = {
			first_name: 'John',
			last_name: 'Doe',
		};

		assert.equal(
			this.freshIDUserInfoservice.getFieldValue(userData, 'first_name'),
			'John',
			'getFieldValue returns correct value for first_name'
		);
		assert.equal(
			this.freshIDUserInfoservice.getFieldValue(userData, 'last_name'),
			'Doe',
			'getFieldValue returns correct value for last_name'
		);
		assert.equal(
			this.freshIDUserInfoservice.getFieldValue(userData, 'mobile'),
			undefined,
			'getFieldValue returns undefined for non-existent field'
		);
	});

	test('MSP_ENV: changeFieldEditableValue updates formSchema fields correctly', function (assert) {
		let formSchema = {
			fields: [
				{ name: 'primaryEmail', editable: false },
				{ name: 'workspaceId', editable: false },
				{ name: 'departmentId', editable: false },
				{ name: 'otherField', editable: false },
			],
		};

		this.freshIDUserInfoservice.changeFieldEditableValue(formSchema, true, false, true);

		assert.notOk(
			formSchema.fields[0].editable,
			'primaryEmail field is not editable'
		);
		assert.notOk(
			formSchema.fields[1].editable,
			'workspaceId field is not editable'
		);
		assert.ok(formSchema.fields[2].editable, 'departmentId field is editable');
		assert.ok(formSchema.fields[3].editable, 'otherField is editable');
	});

	test('MSP_ENV: changeFieldEditableValue updates formSchema fields correctly for org user', function (assert) {
		let formSchema = {
			fields: [
				{ name: 'primaryEmail', editable: false },
				{ name: 'workspaceId', editable: false },
				{ name: 'departmentId', editable: false },
				{ name: 'otherField', editable: false },
			],
		};

		this.freshIDUserInfoservice.changeFieldEditableValue(formSchema, false, true, true);

		assert.notOk(
			formSchema.fields[0].editable,
			'primaryEmail field is not editable'
		);
		assert.notOk(
			formSchema.fields[1].editable,
			'workspaceId field is not editable'
		);
		assert.ok(formSchema.fields[2].editable, 'departmentId field is editable');
		assert.ok(formSchema.fields[3].editable, 'otherField is editable');
	});

	test('MSP_ENV: changeFieldEditableValue updates formSchema fields correctly for editable fields', function (assert) {
		let formSchema = {
			fields: [
				{ name: 'primaryEmail', editable: false },
				{ name: 'workspaceId', editable: false },
				{ name: 'departmentId', editable: false },
				{ name: 'otherField', editable: false },
			],
		};

		this.freshIDUserInfoservice.changeFieldEditableValue(formSchema, false, false, true);

		assert.notOk(
			formSchema.fields[0].editable,
			'primaryEmail field is not editable'
		);
		assert.notOk(
			formSchema.fields[1].editable,
			'workspaceId field is not editable'
		);
		assert.ok(formSchema.fields[2].editable, 'departmentId field is editable');
		assert.ok(formSchema.fields[3].editable, 'otherField is editable');
	});
});
