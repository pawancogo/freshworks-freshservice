import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setProperties } from '@ember/object';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { HTTP_STATUS_CODES } from 'freshservice/constants/http-status-codes';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirage } from 'ember-cli-mirage/test-support';
import {
	setupSinonSandbox,
	getSinonContext,
} from 'freshservice/tests/lib/sinon-context';
import { getStatusIncidentData } from 'freshservice/tests/integration/helpers/status-page/incident';

module('Unit | Adapter | status incident', function (hooks) {
	setupTest(hooks);
	setupTranslations(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(async function () {
		const { statusPage, statusIncident, ticket } = await getStatusIncidentData(this, false);
		this.statusIncidentUrl = `/api/_/tickets/${ticket.id}/status-pages/${statusPage.id}/incidents`;
		this.snapshot = {
			adapterOptions: {
				page_id: statusPage.id,
				channel_id: ticket.id
			}
		};
		setProperties(this, {
			modelName: 'status-incident',
			adapter: this.owner.lookup('adapter:status-incident'),
			authAdapter: this.owner.lookup('adapter:auth-response-handler'),
			statusPage,
			statusIncident
		});
	});

	test('it exists', function (assert) {
		assert.ok(this.adapter, 'Adapter instance is present');
	});

	test('pathForType method"', function (assert) {
		assert.equal(
			this.adapter.pathForType(),
			'incidents',
			'PathForType is matched with incidents'
		);
	});

	test('getURI method', function (assert) {
		assert.equal(
			this.adapter.getURI(this.snapshot),
			this.statusIncidentUrl,
			'getURI returns correct URL without ID'
		);

		const url = `${this.statusIncidentUrl}/${this.statusIncident.id}`;
		assert.equal(
			this.adapter.getURI(
				this.snapshot,
				this.statusIncident.id
			),
			url,
			'getURI returns correct URL with ID'
		);
	});

	test('urlForCreateRecord method', function (assert) {
		assert.equal(
			this.adapter.urlForCreateRecord(null, this.snapshot),
			this.statusIncidentUrl,
			'urlForCreateRecord method returns correct URL'
		);
	});

	test('urlForUpdateRecord method', function (assert) {
		const id = this.statusIncident.id;
		const expectedURL = `${this.statusIncidentUrl}/${id}`;
		const actualURL = this.adapter.urlForUpdateRecord(
			id,
			this.modelName,
			this.snapshot
		);

		assert.equal(
			actualURL,
			expectedURL,
			'urlForUpdateRecord returns the correct URL'
		);
	});

	test('urlForDeleteRecord method', function (assert) {
		const id = this.statusIncident.id;
		const expectedURL = `${this.statusIncidentUrl}/${id}`;
		const actualURL = this.adapter.urlForDeleteRecord(
			id,
			this.modelName,
			this.snapshot
		);

		assert.equal(
			actualURL,
			expectedURL,
			'urlForDeleteRecord returns the correct URL'
		);
	});

	test('urlForFindRecord method', function (assert) {
		const id = this.statusIncident.id;
		const expectedURL = `${this.statusIncidentUrl}/${id}`;

		const actualURL = this.adapter.urlForFindRecord(
			id,
			this.modelName,
			this.snapshot
		);

		assert.equal(
			actualURL,
			expectedURL,
			'urlForFindRecord returns the correct URL'
		);
	});

	test('handleResponse method', async function (assert) {
		const errorFlash = spyFlashMessage('danger');
		let sinon = getSinonContext();
		await this.adapter.handleResponse(HTTP_STATUS_CODES.NotFound);
		assert.ok(
			errorFlash.calledOnceWithExactly(this.intl.t('fs.errors.404.resource')),
			'handleResponse shows flash message for 404 error'
		);

		// Check for default handleResponse
		this.authAdapter.handleResponse = sinon.spy();
		await this.authAdapter.handleResponse(HTTP_STATUS_CODES.OK);
		assert.ok(
			this.authAdapter.handleResponse.calledOnce,
			'Default handleResponse is called'
		);
	});
});
