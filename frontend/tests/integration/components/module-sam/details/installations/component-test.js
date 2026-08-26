import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { set } from '@ember/object';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import sinon from 'sinon';
import hbs from 'htmlbars-inline-precompile';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';

// pages
import installationTab from 'freshservice/tests/pages/components/module-sam/sam-installations';

// fixtures
import sams from 'freshservice/mirage/fixtures/sams';
import installations from 'freshservice/mirage/fixtures/application-installations';
import moduleSamData from 'freshservice/mirage/constants/module-sam';
import PLAY_GOD_USER from 'freshservice/tests/constants/play-god-user';

// Freshservice details from sams fixture is used here
let FRESHSERVICE = sams.find((app) => app.id === 2);
let MACBOOK = installations.find((inst) => inst.id === 1);
let LAPTOP_ASSET = installations.find((inst) => inst.id === 2);

let FIRST_INSTALLATION = 'Apple macbook';
let LAST_INSTALLATION = 'Zen Laptop';

async function renderComponent() {
	await render(hbs`<ModuleSam::Details::Installations
			@model = {{this.model}}
			@refreshSummary	= {{this.refreshSummary}}
	/>`);
}

module('Integration | Component | module-sam | details | installations', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(async function() {
		stubCurrentAccount({temp_features: []});
		stubCurrentUser(PLAY_GOD_USER);
		this.store = this.owner.lookup('service:store');
		let storeRecord = this.store.createRecord('sam', FRESHSERVICE);
		let model = {
			sam: storeRecord
		};
		let refreshSummary = () => {};

		this.set('model', model);
		this.set('refreshSummary', refreshSummary);
		let workspace = await this.store.findRecord('workspace', 8);
		set(this, 'model.sam.workspace', workspace);
	});

	test('add installation button should be shown only if user has manage_ci permission', async function(assert) {

		// Arrange-Only view_ci, no manage_ci permission
		let curUser = {
			privileges: ['view_ci']
		};

		stubCurrentUser(curUser);

		// Act
		await renderComponent();

		assert.notOk(installationTab.isAddInstallationVisible);
	});

	test('clicking on the name header should sort the table based on installaiton name', async function(assert) {
		// Arrange
		this.server.loadFixtures('applicationInstallations');

		// Act
		await renderComponent();

		await installationTab.sortByName();
		// Assert - name sorted in asc order
		assert.equal(installationTab.tableRows.objectAt(0).name, FIRST_INSTALLATION);

		await installationTab.sortByName();
		// Assert - name sorted in desc order
		assert.equal(installationTab.tableRows.objectAt(0).name, LAST_INSTALLATION);

	});

	test('next and prev button in the pagination should render respective pages', async function(assert) {
		// Arrange
		this.server.loadFixtures('applicationInstallations');

		// Act
		await renderComponent();

		await installationTab.navigateToNext();
		// Assert
		assert.equal(installationTab.pageInfo, this.intl.t('fs.common.paginate_showing_x_to_y_of_z', {"end":22,"start":21,"total":22}));

		await installationTab.navigateToPrev();

		// Assert
		assert.equal(installationTab.pageInfo, this.intl.t('fs.common.paginate_showing_x_to_y_of_z', {"end":20,"start":1,"total":22}));

	});

	test('adding an installation should show success message, list the installation in the table and refresh the summary', async function(assert) {
		// Arrange
		let successFlashSpy = spyFlashMessage();
		let spy = sinon.spy();

		this.set('refreshSummary', spy);

		// Act
		await render(hbs`<ModuleSam::Details::Installations
			@model = {{this.model}}
			@refreshSummary = {{this.refreshSummary}}
		/>`);

		await installationTab.addInstallation();
		await installationTab.formUtils.autocompleteSelectMultiple('deviceId', FIRST_INSTALLATION, 1);
		await installationTab.confirmSubmit();

		// Assert
		assert.ok(await successFlashSpy.calledOnce);
		assert.ok(await spy.calledOnce);
		assert.equal(installationTab.tableRows.objectAt(0).name, FIRST_INSTALLATION);

	});

	test('adding an existing installation should throw error message', async function(assert) {
		// Arrange
		let errorFlashSpy = spyFlashMessage('danger');

		// Mocking the api to throw error
		this.server.post('/api/_/applications/:id/installations', () => {

			return {
				errors: [{
					message: 'Installation already present',
					detail: {
						code: 'application_installation_present'
					}
				}]
			};

		}, 500);

		// Act
		await renderComponent();

		await installationTab.addInstallation();
		await installationTab.formUtils.autocompleteSelectMultiple('deviceId', FIRST_INSTALLATION, 1);
		await installationTab.confirmSubmit();

		// Assert
		assert.ok(await errorFlashSpy.calledOnce);

	});

	test('deleting an installation should show success message, remove the installation from the table and refresh the summary', async function(assert) {
		// Arrange
		let successFlashSpy = spyFlashMessage();
		let spy = sinon.spy();
		this.server.create('applicationInstallation', MACBOOK);
		this.set('refreshSummary', spy);

		// Act
		await render(hbs`<ModuleSam::Details::Installations
			@model = {{this.model}}
			@refreshSummary = {{this.refreshSummary}}
		/>`);

		await installationTab.selectRows()
			.deleteInstallations()
			.confirmSubmit();

		// Assert
		assert.ok(await successFlashSpy.calledOnce);
		assert.ok(installationTab.isTableEmpty);
		assert.ok(await spy.calledOnce);

	});

	test('deleting an installation should show error toaster if the api throws error', async function(assert) {
		// Arrange
		let errorFlashSpy = spyFlashMessage('danger');
		this.server.create('applicationInstallation', MACBOOK);

		// Mocking the api to throw error
		this.server.delete('/api/_/applications/:id/installations', () => {

			return {
				errors: [{
					message: 'Installation cannot be deleted'
				}]
			};

		}, 500);

		// Act
		await  renderComponent();

		await installationTab.selectRows()
			.deleteInstallations()
			.confirmSubmit();

		// Assert
		assert.ok(await errorFlashSpy.calledOnce);

	});

	test('clicking on the select all button should select all the rows', async function(assert) {
		// Arrange
		this.server.create('applicationInstallation', MACBOOK);
		this.server.create('applicationInstallation', LAPTOP_ASSET);

		// Act
		await  renderComponent();

		await installationTab.selectAll();

		// Assert
		installationTab.tableRows.forEach(function(row) {
			assert.ok(row.isSelected);
		});
	});

	test('it doesn`t have remove device without manage_ci privilege and esm_enhancements flag', async function(assert) {
		stubCurrentUser(moduleSamData.VIEW_CI_STUB_USER);
		this.server.create('applicationInstallation', MACBOOK);

		await  renderComponent();
	  assert.dom('.check-box-cell').doesNotExist();
	});

	test('it has remove device with manage_ci privilege and without esm_enhancements flag', async function(assert) {
		stubCurrentUser(moduleSamData.MANAGE_CI_STUB_USER);
		this.server.create('applicationInstallation', MACBOOK);

		await  renderComponent();
	  assert.dom('.check-box-cell').exists();
	});

	test('it has remove device checkbox with manage_ci and esm_enhancements flag', async function(assert) {
		stubCurrentUser(moduleSamData.PRIVILEGED_WORKSPACE_STUB_USER);
		stubCurrentAccount({temp_features: []});
		this.server.create('applicationInstallation', MACBOOK);

		await  renderComponent();
	  assert.dom('.check-box-cell').exists();
	});

	test('it has export button when export privilege is present', async function(assert) {
		stubCurrentUser(moduleSamData.PRIVILEGED_WORKSPACE_STUB_USER);
		this.server.create('applicationInstallation', MACBOOK);

		await  renderComponent();
	    assert.ok(installationTab.isExportVisible, 'Export button is visible');
	});

	test('it has export button when view privilege is present', async function(assert) {
		stubCurrentUser(moduleSamData.PRIVILEGED_WORKSPACE_STUB_USER);
		stubCurrentAccount({temp_features: []});
		this.server.create('applicationInstallation', MACBOOK);

		await  renderComponent();
	    assert.ok(installationTab.isExportVisible, 'Export button is visible');
	});
});
