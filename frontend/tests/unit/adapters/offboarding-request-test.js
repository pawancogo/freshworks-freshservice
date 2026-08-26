import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { HTTP_STATUS_CODES } from 'freshservice/constants/http-status-codes';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirage } from 'ember-cli-mirage/test-support';

module('Unit | Adapter | Offboarding Request', function (hooks) {
	setupTest(hooks);
	setupTranslations(hooks);
	setupMirage(hooks);
	hooks.beforeEach(function () {
		this.adapter = this.owner.lookup('adapter:offboarding-request');
	});

	test('it exists', function (assert) {
		assert.ok(this.adapter);
	});

	test('handleResponse method with empty payload', async function (assert) {
		const response = await this.adapter.handleResponse(HTTP_STATUS_CODES.Forbidden);
		assert.ok(response.isAdapterError);
	});

	test('handleResponse method with payload', async function (assert) {
		const payload = {
			code: 403,
			message: 'Not Allowed to access'
		};
		const response = await this.adapter.handleResponse(HTTP_STATUS_CODES.Forbidden, {}, payload);
		assert.equal(response.errors[0].code, payload.code);
		assert.equal(response.errors[0].message, payload.message);
	});

	test('handleResponse method with error payload', async function (assert) {
		const payload = {
			message: 'Not Allowed to access',
			errors: [{
				code: 422,
				message: 'Request can not be processed'
			}]
		};
		const response = await this.adapter.handleResponse(HTTP_STATUS_CODES.UnprocessableEntity, {}, payload);
		assert.equal(response.errors[0].code, payload.errors[0].code);
		assert.equal(response.errors[0].message, payload.errors[0].message);
	});

	test('normalizeQueryResponse test', async function (assert) {
		let store = this.owner.lookup('service:store');
		assert.expect(1);
		let serializer = this.owner.lookup('serializer:offboarding-request');
		const PAYLOAD = {
				"offboarding_requests": [
						{
								"id": 1,
								"display_id": 1,
								"status": 3,
								"status_name": "Being Processed",
								"subject": "Hari balaji's Offboarding Request",
								"created_at": "2024-09-23T19:01:34+05:30",
								"stakeholders_info": [],
								"requester_id": 20,
								"initiator": {},
								"parent_ticket": {
										"id": 7,
										"display_id": 7,
										"human_display_id": "SR-7",
										"total_child_tickets": 6,
										"closed_child_tickets": 0
								},
								"custom_fields": {
										"cf_employee_name": "hari b",
										"cf_separation_type": "",
										"cf_mobile_phone_number": ""
								}
						}
				],
				"meta": {
						"offset": 0,
						"has_next": false
				}
		};
		serializer.normalizeQueryResponse(store, { modelName: 'offboarding-request' }, PAYLOAD, null, 'query' );
		assert.deepEqual(PAYLOAD.offboarding_requests[0].initiator, null, 'Empty initiator is nullified');
	})
});
