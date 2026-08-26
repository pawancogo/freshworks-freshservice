import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';

import TicketTemplateSerializer from 'freshservice/serializers/ticket-template';

module('Unit | Serializer | ticket-template', function (hooks) {
	setupTest(hooks);

	// Stub the parent (super) `normalizeFindRecordResponse` so the unit test
	// only exercises the mutations performed by `TicketTemplateSerializer`
	// and is not coupled to EmbeddedRecordsMixin / ticket-model normalization.
	hooks.beforeEach(function () {
		this.parentProto = Object.getPrototypeOf(TicketTemplateSerializer.prototype);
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
		const serializer = store.serializerFor('ticket-template');
		const modelClass = store.modelFor('ticket-template');
		serializer.normalizeFindRecordResponse(
			store,
			modelClass,
			payload,
			payload.ticket_template?.id ?? '1',
			'findRecord'
		);
		return payload;
	}

	test('assigns a string uuid id to template_data when present', function (assert) {
		const result = runNormalize(this, {
			ticket_template: {
				id: '1',
				name: 'tmpl',
				template_data: { subject: 'Hello' }
			}
		});

		const td = result.ticket_template.template_data;
		assert.ok(td.id, 'id is assigned');
		assert.strictEqual(typeof td.id, 'string', 'id is a string');
	});

	test('converts tags array of strings to array of {name} objects', function (assert) {
		const result = runNormalize(this, {
			ticket_template: {
				id: '1',
				name: 'tmpl',
				template_data: { subject: 'Hello', tags: ['urgent', 'billing'] }
			}
		});

		assert.deepEqual(
			result.ticket_template.template_data.tags,
			[{ name: 'urgent' }, { name: 'billing' }],
			'tags are wrapped into name-object form'
		);
	});

	test('[test-id: 61827544] removes description when it is visually empty Froala HTML', function (assert) {
		const result = runNormalize(this, {
			ticket_template: {
				id: '1',
				name: 'tmpl',
				template_data: { subject: 'Hello', description: '<p><br></p>' }
			}
		});

		assert.notOk(
			'description' in result.ticket_template.template_data,
			'visually empty description is removed'
		);
	});

	test('preserves description when it has visible content', function (assert) {
		const result = runNormalize(this, {
			ticket_template: {
				id: '1',
				name: 'tmpl',
				template_data: { subject: 'Hello', description: '<p>Hello</p>' }
			}
		});

		assert.strictEqual(
			result.ticket_template.template_data.description,
			'<p>Hello</p>',
			'non-empty description is preserved'
		);
	});

	test('defaults an empty type to "Incident"', function (assert) {
		const result = runNormalize(this, {
			ticket_template: {
				id: '1',
				name: 'tmpl',
				template_data: { subject: 'Hello', type: '' }
			}
		});

		assert.strictEqual(
			result.ticket_template.template_data.type,
			'Incident',
			'empty type defaults to Incident'
		);
	});

	test('preserves a non-empty type', function (assert) {
		const result = runNormalize(this, {
			ticket_template: {
				id: '1',
				name: 'tmpl',
				template_data: { subject: 'Hello', type: 'Service Request' }
			}
		});

		assert.strictEqual(
			result.ticket_template.template_data.type,
			'Service Request',
			'non-empty type is preserved'
		);
	});

	test('strips empty fields other than type', function (assert) {
		const result = runNormalize(this, {
			ticket_template: {
				id: '1',
				name: 'tmpl',
				template_data: {
					subject: 'Hello',
					priority: null,
					group: '',
					status: 'Open'
				}
			}
		});

		const td = result.ticket_template.template_data;
		assert.notOk('priority' in td, 'null fields are removed');
		assert.notOk('group' in td, 'empty-string fields are removed');
		assert.strictEqual(td.status, 'Open', 'non-empty fields are kept');
		assert.strictEqual(td.subject, 'Hello', 'non-empty subject is kept');
	});

	test('does not modify the payload when template_data is absent', function (assert) {
		const payload = {
			ticket_template: { id: '1', name: 'tmpl' }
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
