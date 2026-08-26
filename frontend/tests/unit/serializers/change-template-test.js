import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';

import ChangeTemplateSerializer from 'freshservice/serializers/change-template';

module('Unit | Serializer | change-template', function (hooks) {
	setupTest(hooks);

	hooks.beforeEach(function () {
		this.parentProto = Object.getPrototypeOf(ChangeTemplateSerializer.prototype);
		this.hadOwnSuper = Object.prototype.hasOwnProperty.call(
			this.parentProto,
			'normalizeFindRecordResponse'
		);
		this.originalSuper = this.parentProto.normalizeFindRecordResponse;
		this.parentProto.normalizeFindRecordResponse = function () {
			return { _stubbedSuper: true };
		};
	});

	hooks.afterEach(function () {
		if (this.hadOwnSuper) {
			this.parentProto.normalizeFindRecordResponse = this.originalSuper;
		} else {
			delete this.parentProto.normalizeFindRecordResponse;
		}
	});

	function runNormalize(testContext, payload) {
		const store = testContext.owner.lookup('service:store');
		const serializer = store.serializerFor('change-template');
		const modelClass = store.modelFor('change-template');
		serializer.normalizeFindRecordResponse(
			store,
			modelClass,
			payload,
			payload.change_template?.id ?? '1',
			'findRecord'
		);
		return payload;
	}

	test('assigns a string uuid id to template_data when present', function (assert) {
		const result = runNormalize(this, {
			change_template: {
				id: '1',
				name: 'tmpl',
				template_data: { subject: 'Hello' }
			}
		});

		const td = result.change_template.template_data;
		assert.ok(td.id, 'id is assigned');
		assert.strictEqual(typeof td.id, 'string', 'id is a string');
	});

	test('converts tags array of strings to array of {value} objects', function (assert) {
		const result = runNormalize(this, {
			change_template: {
				id: '1',
				name: 'tmpl',
				template_data: { subject: 'Hello', tags: ['urgent', 'billing'] }
			}
		});

		assert.deepEqual(
			result.change_template.template_data.tags,
			[{ value: 'urgent' }, { value: 'billing' }],
			'tags are wrapped into value-object form'
		);
	});

	test('removes description when it is visually empty Froala HTML', function (assert) {
		const result = runNormalize(this, {
			change_template: {
				id: '1',
				name: 'tmpl',
				template_data: { subject: 'Hello', description: '<p><br></p>' }
			}
		});

		assert.notOk(
			'description' in result.change_template.template_data,
			'visually empty description is removed'
		);
	});

	test('preserves description when it has visible content', function (assert) {
		const result = runNormalize(this, {
			change_template: {
				id: '1',
				name: 'tmpl',
				template_data: { subject: 'Hello', description: '<p>Hello</p>' }
			}
		});

		assert.strictEqual(
			result.change_template.template_data.description,
			'<p>Hello</p>',
			'non-empty description is preserved'
		);
	});

	test('strips empty fields', function (assert) {
		const result = runNormalize(this, {
			change_template: {
				id: '1',
				name: 'tmpl',
				template_data: {
					subject: 'Hello',
					type: '',
					priority: null,
					group: '',
					status: 'Open'
				}
			}
		});

		const td = result.change_template.template_data;
		assert.notOk('type' in td, 'empty type is removed (unlike ticket-template, no Incident default)');
		assert.notOk('priority' in td, 'null fields are removed');
		assert.notOk('group' in td, 'empty-string fields are removed');
		assert.strictEqual(td.status, 'Open', 'non-empty fields are kept');
		assert.strictEqual(td.subject, 'Hello', 'non-empty subject is kept');
	});

	test('preserves a non-empty type', function (assert) {
		const result = runNormalize(this, {
			change_template: {
				id: '1',
				name: 'tmpl',
				template_data: { subject: 'Hello', type: 'Standard' }
			}
		});

		assert.strictEqual(
			result.change_template.template_data.type,
			'Standard',
			'non-empty type is preserved'
		);
	});

	test('does not modify the payload when template_data is absent', function (assert) {
		const payload = {
			change_template: { id: '1', name: 'tmpl' }
		};
		const before = JSON.stringify(payload);
		runNormalize(this, payload);
		assert.strictEqual(
			JSON.stringify(payload),
			before,
			'payload is unchanged when template_data is absent'
		);
	});
});
