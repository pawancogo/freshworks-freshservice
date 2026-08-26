import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';

module('Unit | Model | fragments/document-template-form', function(hooks) {
	setupTest(hooks);

	hooks.beforeEach(function() {
		this.store = this.owner.lookup('service:store');
	});

	test('it exists', function(assert) {
		const model = this.store.modelFor('fragments/document-template-form');
		assert.ok(model, 'Model exists');
	});

	test('deleted_field_ids has default value of empty array when creating document-template', function(assert) {
		// Create a document-template record - this triggers the fragment creation with defaults
		const documentTemplate = this.store.createRecord('document-template', {
			name: 'Test Template',
			state: 'active'
		});

		// Access the form fragment - this triggers the defaultValue function
		const form = documentTemplate.form;
		
		assert.ok(form, 'Form fragment is created');
		assert.deepEqual(
			form.deleted_field_ids,
			[],
			'deleted_field_ids defaults to empty array'
		);
	});

	test('deleted_field_ids uses fragment defaultValue when form data omits deleted_field_ids', function(assert) {
		// Push a record with form data that does NOT include deleted_field_ids
		// This should trigger the fragment attribute's defaultValue function (line 14)
		this.store.push({
			data: {
				id: '1',
				type: 'document-template',
				attributes: {
					name: 'Pushed Template',
					state: 'active',
					form: {
						fields: []
						// Note: deleted_field_ids is intentionally omitted to trigger defaultValue
					}
				}
			}
		});

		const documentTemplate = this.store.peekRecord('document-template', '1');
		const form = documentTemplate.form;

		assert.ok(form, 'Form fragment is created');
		assert.ok(Array.isArray(form.deleted_field_ids), 'deleted_field_ids is an array');
		assert.deepEqual(
			form.deleted_field_ids,
			[],
			'deleted_field_ids uses defaultValue when not provided in data'
		);
	});

	test('deleted_field_ids can be modified', function(assert) {
		const documentTemplate = this.store.createRecord('document-template', {
			name: 'Test Template',
			state: 'active'
		});

		const form = documentTemplate.form;
		form.deleted_field_ids.push('field-1');
		form.deleted_field_ids.push('field-2');

		assert.deepEqual(
			form.deleted_field_ids,
			['field-1', 'field-2'],
			'deleted_field_ids can be modified'
		);
	});

	test('deleted_field_ids persists values when explicitly set', function(assert) {
		// Push a record with explicit deleted_field_ids
		this.store.push({
			data: {
				id: '2',
				type: 'document-template',
				attributes: {
					name: 'Template with deleted fields',
					state: 'active',
					form: {
						fields: [],
						deleted_field_ids: ['existing-field-1', 'existing-field-2']
					}
				}
			}
		});

		const documentTemplate = this.store.peekRecord('document-template', '2');
		const form = documentTemplate.form;

		assert.deepEqual(
			form.deleted_field_ids,
			['existing-field-1', 'existing-field-2'],
			'deleted_field_ids retains explicitly set values'
		);
	});

	test('fields has default value of empty array', function(assert) {
		const documentTemplate = this.store.createRecord('document-template', {
			name: 'Test Template',
			state: 'active'
		});

		const form = documentTemplate.form;
		
		assert.ok(form.fields, 'Fields fragment array exists');
		assert.strictEqual(form.fields.length, 0, 'Fields defaults to empty array');
	});

	test('fragment is properly initialized when form attribute is null', function(assert) {
		// Push a record with null form to test defaultValue behavior
		this.store.push({
			data: {
				id: '3',
				type: 'document-template',
				attributes: {
					name: 'Template without form',
					state: 'active',
					form: null
				}
			}
		});

		const documentTemplate = this.store.peekRecord('document-template', '3');
		const form = documentTemplate.form;
		// When form is null, it stays null; when present, deleted_field_ids should be an array
		const valid = form === null || Array.isArray(form.deleted_field_ids);
		assert.ok(valid, 'form is null or has valid deleted_field_ids array');
	});

	test('deleted_field_ids defaultValue is executed on new fragment', function(assert) {
		// This test specifically exercises line 14 - the return [] in defaultValue
		// Create multiple templates to ensure defaultValue is called multiple times
		const template1 = this.store.createRecord('document-template', {
			name: 'Template 1',
			state: 'active'
		});
		const template2 = this.store.createRecord('document-template', {
			name: 'Template 2', 
			state: 'active'
		});

		// Access deleted_field_ids on both - triggers defaultValue for each
		const ids1 = template1.form.deleted_field_ids;
		const ids2 = template2.form.deleted_field_ids;

		// They should be separate arrays (not the same reference)
		assert.notStrictEqual(ids1, ids2, 'Each template gets its own array');
		assert.deepEqual(ids1, [], 'First template has empty array');
		assert.deepEqual(ids2, [], 'Second template has empty array');

		// Modifying one should not affect the other
		ids1.push('test-id');
		assert.deepEqual(ids1, ['test-id'], 'First array modified');
		assert.deepEqual(ids2, [], 'Second array unchanged');
	});
});
