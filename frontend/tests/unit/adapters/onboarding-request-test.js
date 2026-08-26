import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { HTTP_STATUS_CODES } from 'freshservice/constants/http-status-codes';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirage } from 'ember-cli-mirage/test-support';

module('Unit | Adapter | Onboarding Request', function (hooks) {
	setupTest(hooks);
	setupTranslations(hooks);
	setupMirage(hooks);

	hooks.beforeEach(function () {
		this.adapter = this.owner.lookup('adapter:onboarding-request');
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
			"onboarding_requests": [
					{
							"id": 2,
							"display_id": 2,
							"status": 3,
							"status_name": "Being Processed",
							"subject": "Elena Fisher's onboarding request",
							"created_at": "2024-10-03T15:59:14+05:30",
							"stakeholders_info": [],
							"requester_id": 22,
							"initiator": {},
							"parent_ticket": {
									"id": 17,
									"display_id": 17,
									"human_display_id": "SR-17",
									"total_child_tickets": 2,
									"closed_child_tickets": 0
							},
							"custom_fields": {
									"cf_employee_name": "Elena Fisher",
									"cf_job_title": "Journalist",
									"cf_date_of_joining": "18-10-2024"
							}
					}
			],
			"meta": {
					"offset": 0,
					"has_next": false
			}
		};
		serializer.normalizeQueryResponse(store, { modelName: 'onboarding-request' }, PAYLOAD, null, 'query' );
		assert.deepEqual(PAYLOAD.onboarding_requests[0].initiator, null, 'Empty initiator is nullified');
	})
});
