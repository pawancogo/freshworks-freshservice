import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import SharepointPage from 'freshservice/tests/pages/components/federated/sharepoint';

module('Integration | Component | federated/sharepoint', function(hooks) {
  setupRenderingTest(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);
	setupMirage(hooks);

	const FETCH_SYNC_HISTORIES_MOCK_ERROR = ()=>{
		return new Promise((resolve, reject) => {
			reject(new Error("Something went wrong"));
		});
	};

	const EMPTY_SYNC_HISTORIES_MOCK = ()=>{
		return new Promise((resolve) => {
			resolve({sync_history: []});
		});
	}

	hooks.beforeEach(async function(){
		this.server.loadFixtures('sharepoint-connectors');
		this.server.loadFixtures('sites');
		this.store = this.owner.lookup('service:store');
		const connectorModel = await this.store.findAll('sharepoint-connector');
		this.model = connectorModel.firstObject;
	})

  test('it renders', async function(assert) {

		await render(hbs`
<Federated::Sharepoint @model={{this.model}} />`);

		assert.ok(SharepointPage.mainContent.isVisible, 'Should render main page content');
		assert.ok(SharepointPage.sidebarContent.isVisible, 'Should render sidebar page content');
		assert.ok(SharepointPage.mainContent.isBackBtnVisible, 'Should render back button');
		assert.ok(SharepointPage.syncStatusPage.isVisible, 'Should render sync status page');
  });


  test('it should show config page when unable to fetch sync-histories', async function(assert) {

		this.model.fetchSyncHistories = FETCH_SYNC_HISTORIES_MOCK_ERROR;

		await render(hbs`
<Federated::Sharepoint @model={{this.model}} />`);

		assert.ok(SharepointPage.configPage.isVisible, 'Should render config page');
  });

	test('it should show config page on edit', async function(assert) {

		await render(hbs`
<Federated::Sharepoint @model={{this.model}} />`);

		assert.ok(SharepointPage.syncStatusPage.editBtn.isVisible, 'should show edit button');
		await SharepointPage.syncStatusPage.editBtn.click();
		assert.ok(SharepointPage.configPage.isVisible, 'Should render config page');
  });

	test('it should show settings page when request is success but no sync-histories found', async function(assert) {

		this.model.fetchSyncHistories = EMPTY_SYNC_HISTORIES_MOCK;

		await render(hbs`<Federated::Sharepoint @model={{this.model}} />`);

		assert.ok(SharepointPage.configPage.isVisible, 'Should render config page');
  });

	test('it should show status page when request is success but no sync-histories found after save', async function(assert) {
		await render(hbs`<Federated::Sharepoint @model={{this.model}} />`);

		const infoFlash = spyFlashMessage('info');

		assert.ok(SharepointPage.syncStatusPage.isVisible, 'Should render status page initially as sync history will be present');

		await SharepointPage.syncStatusPage.editBtn.click();

		/**
		 * selecting second as first checkbox is already selected and
		 * is the only one selected so unselecting will disable the save button
		*/
		const checkboxes = SharepointPage.sitesToSync.sitesCheckboxes;
		const secondSiteCheckbox = checkboxes[1];
		await secondSiteCheckbox.click();
		
		//Mocking syncHistory api to return no history  
		this.model.fetchSyncHistories = EMPTY_SYNC_HISTORIES_MOCK;

		await SharepointPage.configPage.saveBtn.click();

		assert.ok(
			infoFlash.calledWith(this.intl.t('fs.federated.sharepoint.sync_started_try_reloading_msg')),
			'it should display info flash toast with respective message'
		);
  });

});
