import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setProperties } from '@ember/object';
import { INCIDENT_STATUSES_ID_DETAILS_MAP } from 'freshservice/constants/app-components/status-page';
import { SERVICE_INCIDENT_STATUS } from 'freshservice/constants/admin/status-page/common';

module('Unit | Model | status incident', function (hooks) {
	setupTest(hooks);

	hooks.beforeEach(function () {
		const store = this.owner.lookup('service:store');
		const mockModel = {
			createdAt: '2023-10-17T06:40:22Z',
			description: 'Sample Description',
			endedAt: null,
			externalDisplayId: 8,
			humanDisplayId: '#SPI-5',
			id: 5,
			impacted_services: [],
			startedAt: '2023-10-17T06:40:00Z',
			status: 1,
			title: 'Sample Title',
			updatedAt: '2023-10-17T06:40:22Z',
			userId: 1,
		};
		const model = store.createRecord('status-incident', mockModel);
		setProperties(this, {
			mockModel,
			model
		});
	});

	test('it exists', function (assert) {
		assert.deepEqual(this.mockModel.title, this.model.title, 'Incident model title should be matched');
		assert.deepEqual(this.mockModel.description, this.model.description, 'Incident model description should be matched');
		assert.deepEqual(this.mockModel.startedAt, this.model.startedAt, 'Incident model startedAt time should be matched');
		assert.deepEqual(this.mockModel.humanDisplayId, this.model.humanDisplayId, 'Incident model humanDisplayId should be matched');
	});

	test('statusDetails returns the correct status', function (assert) {
		const result = this.model.statusDetails;
		assert.equal(
			result,
			INCIDENT_STATUSES_ID_DETAILS_MAP[this.model.status],
			'It returns the correct incident status'
		);
	});

	test('isResolved method', function (assert) {
		this.model.setProperties({
			status: SERVICE_INCIDENT_STATUS.RESOLVED,
		});
		let isResolved = this.model.isResolved;
		// Assert
		assert.true(isResolved, 'isResolved is true');

		this.model.setProperties({
			status: SERVICE_INCIDENT_STATUS.ONGOING,
		});
		isResolved = this.model.isResolved;
		//Assert
		assert.false(isResolved, 'isResolved should be false');
	});
});
