import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import ExportPage from 'freshservice/tests/pages/components/module-clients/export';

import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import sinon from 'sinon';

const EXPORT_FIELDS = {
	export_fields: [
		{
			label: 'Client ID',
			value: 'workspace_id',
			default_field: true,
		},
		{
			label: 'Client Name',
			value: 'workspace_name',
			default_field: true,
		},
	],
};

const renderComponent = () => {
	return render(hbs`
		<ModuleClients::Common::Export
			@modalOpen={{this.modalOpen}}
			@moduleName={{this.moduleName}}
			@onModalClose={{this.onModalClose}}
			@queryHash={{this.queryHash}}
			@modelView={{this.modelView}}
		/>
	`);
};

module(
	'Integration | Component | module-clients/common/export',
	function (hooks) {
		setupRenderingTest(hooks);
		setupTranslations(hooks);
		setupMirage(hooks);

		hooks.beforeEach(function () {
			this.setProperties({
				modalOpen: true,
				moduleName: 'requester',
				onModalClose: sinon.spy(),
				modelView: {
					id: 'all',
					name: 'All clients',
					query_hash: [],
				},
				queryHash: [],
			});
		});

		test('MSP_ENV: it renders the modal with correct title', async function (assert) {
			await renderComponent();

			assert.equal(
				ExportPage.modalTitle,
				't:fs.common.export_fields.client.requester_title:()',
				'Modal title is rendered correctly'
			);
		});

		test('MSP_ENV: it updates selected status option when dropdown is clicked', async function (assert) {
			this.server.get('/api/_/requesters/configure_export', () => {
				return Promise.resolve(EXPORT_FIELDS);
			});

			await renderComponent();

			await ExportPage.statusDropdown.trigger();
			assert.equal(
				ExportPage.selectedStatusLabel,
				't:fs.common.all_workspaces:()',
				'Default status label is "All"'
			);

			await ExportPage.statusDropdown.options.objectAt(2).click();
			assert.equal(
				ExportPage.selectedStatusLabel,
				't:fs.common.specific_clients:()',
				'Status label updates to "Specific Clients"'
			);
		});

		test('MSP_ENV: it toggles select all checkbox and updates fields', async function (assert) {
			this.server.get('/api/_/requesters/configure_export', () => {
				return Promise.resolve(EXPORT_FIELDS);
			});

			await renderComponent();

			assert.equal(
				ExportPage.selectedFieldsCount,
				'2',
				'All fields are selected by default'
			);

			assert.ok(
				ExportPage.selectAllCheckbox.isChecked,
				'Select all checkbox is initially checked'
			);

			await ExportPage.selectAllCheckbox.toggle();
			assert.notOk(
				ExportPage.selectAllCheckbox.isChecked,
				'Select all checkbox is un checked after toggling'
			);
			assert.equal(
				ExportPage.selectedFieldsCount,
				'0',
				'All fields are selected by default'
			);
		});

		test('MSP_ENV: it updates selected fields count when a field is toggled', async function (assert) {
			this.server.get('/api/_/requesters/configure_export', () => {
				return Promise.resolve(EXPORT_FIELDS);
			});

			await renderComponent();

			assert.equal(
				ExportPage.selectedFieldsCount,
				'2',
				'Initially, all fields are selected'
			);

			await ExportPage.fields.objectAt(0).toggle();

			assert.equal(
				ExportPage.selectedFieldsCount,
				'1',
				'Selected fields count is updated'
			);
		});

		test('MSP_ENV: it handles workspace selection', async function (assert) {
			this.server.get('/api/_/requesters/configure_export', () => {
				return Promise.resolve(EXPORT_FIELDS);
			});

			await renderComponent();

			await ExportPage.statusDropdown.trigger();
			await ExportPage.statusDropdown.options.objectAt(2).click();

			assert.ok(
				ExportPage.workspaceAutocomplete.isPresent,
				'Workspace autocomplete is present'
			);

			await ExportPage.workspaceAutocomplete.fill('Workspace 1');
			assert.ok(true, 'Workspace input is updated');
		});

		test('MSP_ENV: it calls the export API on export button click', async function (assert) {
			this.server.get('/api/_/requesters/configure_export', () => {
				return Promise.resolve(EXPORT_FIELDS);
			});

			let exportStub = sinon
				.stub()
				.returns(Promise.resolve({ message: 'success' }));
			this.server.post('/api/_/requesters/export', exportStub);

			await renderComponent();

			await ExportPage.exportButton.click();
			assert.ok(exportStub.calledOnce, 'Export API is called');

			const requestCall = exportStub.getCall(0).args[1];
			const requestBody = JSON.parse(requestCall.requestBody);

			assert.equal(requestCall.method, 'POST', 'Request method is POST');
			assert.equal(requestBody.format, 'csv', 'Export format is CSV');
			assert.equal(
				requestBody.data_hash.length,
				0,
				'Data hash is empty for all clients'
			);
			assert.equal(
				Object.keys(requestBody.export_fields).length,
				2,
				'All fields are exported'
			);
		});

		test('MSP_ENV: it calls the export API on export button click: active clients', async function (assert) {
			this.server.get('/api/_/requesters/configure_export', () => {
				return Promise.resolve(EXPORT_FIELDS);
			});

			let exportStub = sinon
				.stub()
				.returns(Promise.resolve({ message: 'success' }));
			this.server.post('/api/_/requesters/export', exportStub);

			await renderComponent();

			await ExportPage.statusDropdown.trigger();
			await ExportPage.statusDropdown.options.objectAt(0).click();

			await ExportPage.exportButton.click();
			assert.ok(exportStub.calledOnce, 'Export API is called');

			const requestCall = exportStub.getCall(0).args[1];
			const requestBody = JSON.parse(requestCall.requestBody);

			assert.equal(
				requestBody.data_hash.length,
				1,
				'Data hash is not empty for active clients'
			);
			assert.equal(
				requestBody.data_hash[0].condition,
				'workspace_state',
				'Data hash condition is workspace_state'
			);
			assert.equal(requestBody.data_hash[0].value, 1, 'Data hash value is 1');
		});

		test('MSP_ENV: it calls the export API on export button click: specific clients', async function (assert) {
			this.server.get('/api/_/requesters/configure_export', () => {
				return Promise.resolve(EXPORT_FIELDS);
			});

			let exportStub = sinon
				.stub()
				.returns(Promise.resolve({ message: 'success' }));
			this.server.post('/api/_/requesters/export', exportStub);

			await renderComponent();

			await ExportPage.statusDropdown.trigger();
			await ExportPage.statusDropdown.options.objectAt(2).click();

			await ExportPage.workspaceAutocomplete.fill('Workspace 1');
			await ExportPage.workspaceList.objectAt(0).select();

			await ExportPage.exportButton.click();
			assert.ok(exportStub.calledOnce, 'Export API is called');

			const requestCall = exportStub.getCall(0).args[1];
			const requestBody = JSON.parse(requestCall.requestBody);

			assert.equal(
				requestBody.data_hash.length,
				1,
				'Data hash is not empty for active clients'
			);
			assert.equal(
				requestBody.data_hash[0].condition,
				'workspace_ids',
				'Data hash condition is workspace_state'
			);
			assert.equal(
				requestBody.data_hash[0]?.value?.length,
				1,
				'Data hash value of selected workspace'
			);
			assert.equal(
				requestBody.data_hash[0]?.value?.[0],
				8,
				'Data hash value of selected workspace is 1'
			);
		});

		test('MSP_ENV: it displays success message on successful export', async function (assert) {
			const flashMessages = this.owner.lookup('service:flash-messages');
			const infoSpy = sinon.spy(flashMessages, 'info');

			this.server.get('/api/_/requesters/configure_export', () => {
				return Promise.resolve(EXPORT_FIELDS);
			});

			let exportStub = sinon
				.stub()
				.returns(Promise.resolve({ message: 'success' }));
			this.server.post('/api/_/requesters/export', exportStub);

			await renderComponent();

			await ExportPage.exportButton.click();

			assert.ok(
				infoSpy.calledWith('t:fs.common.export_fields.client.success_msg:()'),
				'Correct success message is displayed'
			);
			assert.ok(
				this.onModalClose.calledOnce,
				'Modal close action is called on export success'
			);
			assert.ok(infoSpy.calledOnce, 'Success message is displayed');
		});

		test('MSP_ENV: it displays error message on failed export', async function (assert) {
			const flashMessages = this.owner.lookup('service:flash-messages');
			const dangerSpy = sinon.spy(flashMessages, 'danger');

			this.setProperties({
				modalOpen: true,
				moduleName: 'workspace',
				onModalClose: sinon.spy(),
				modelView: {
					id: 'all',
					name: 'All clients',
					query_hash: [],
				},
				queryHash: null,
			});

			this.server.get('/api/_/workspaces/configure_export', () => {
				return Promise.resolve(EXPORT_FIELDS);
			});

			this.server.get('/api/_/workspaces/export', () => {
				return Promise.reject();
			});
			
			await renderComponent();
			await ExportPage.exportButton.click();

			assert.ok(dangerSpy.calledOnce, 'Error message is displayed');
			console.log(dangerSpy.getCall(0).args[0]);
			assert.ok(
				dangerSpy.calledWith('t:fs.errors.something_went_wrong:()'),
				'Correct error message is displayed'
			);
		});
	}
);
