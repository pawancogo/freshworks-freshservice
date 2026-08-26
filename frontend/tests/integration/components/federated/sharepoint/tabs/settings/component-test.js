import { module, test, skip } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { waitUntil} from '@ember/test-helpers';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import SharepointPage from 'freshservice/tests/pages/components/federated/sharepoint';
module('Integration | Component | federated/sharepoint/tabs/settings', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	const MOCK_SYNC_HISTORIES={ 
		sync_history: [{
		"status": "SUCCEEDED",
		"start_time": "2024-02-08T08:31:20.282+00:00",
		"end_time": "2024-01-14T15:26:44.962Z",
		"docs_added": 1
		}],
		meta: {
			last_sync: {
				"status": "SUCCEEDED",
				"start_time": "2024-02-08T08:31:20.282+00:00",
				"end_time": "2024-01-14T15:26:44.962Z",
				"docs_added": 1
			}
		}
	};

	const MOCK_API_ERROR = ()=>{
		return new Promise((resolve, reject) => {
			reject(new Error("Something went wrong"));
		});
	}

	hooks.beforeEach(async function(){
		this.server.loadFixtures('sharepoint-connectors');
		this.server.loadFixtures('sites');
		this.store = this.owner.lookup('service:store');
		const connectorModel = await this.store.findAll('sharepoint-connector');
		this.model = connectorModel.firstObject;
		this.fetchSyncHistories = {perform: ()=>{/* do nothing */}};
		this.updateSettingsPage = ()=>{/* do nothing*/};
		this.syncHistories = MOCK_SYNC_HISTORIES.sync_history;
		this.lastSyncInfo = MOCK_SYNC_HISTORIES.meta.last_sync;
	})

	test('it renders config page', async function(assert) {

		await render(hbs`
<Federated::Sharepoint::Tabs::Settings
	@model							= {{this.model}}
	@fetchSyncHistories = {{this.fetchSyncHistories}}
	@updateSettingsPage = {{this.updateSettingsPage}}
	@syncHistories			= {{this.syncHistories}}
	@lastSyncInfo = {{this.lastSyncInfo}}
	@showConfigPage 		= {{true}}
	/>`
		);

		assert.ok(SharepointPage.configPage.isVisible, 'it should render config page')
	});

	test('it renders sync status page', async function(assert) {

		await render(hbs`
<Federated::Sharepoint::Tabs::Settings
	@model							= {{this.model}}
	@fetchSyncHistories = {{this.fetchSyncHistories}}
	@updateSettingsPage = {{this.updateSettingsPage}}
	@syncHistories			= {{this.syncHistories}}
	@lastSyncInfo = {{this.lastSyncInfo}}
/>`
		);

		assert.ok(SharepointPage.syncStatusPage.isVisible, 'it should render sync status page')
	});

	test('it should render loader if sync histories are being fetched', async function(assert) {
		this.fetchSyncHistories = {isRunning: true};

		await render(hbs`
<Federated::Sharepoint::Tabs::Settings
	@model							= {{this.model}}
	@fetchSyncHistories = {{this.fetchSyncHistories}}
	@updateSettingsPage = {{this.updateSettingsPage}}
	@syncHistories 				= {{this.syncHistories}}
	@lastSyncInfo = {{this.lastSyncInfo}}
/>`
		);

		assert.ok(SharepointPage.isSettingsLoaderVisible, 'it should render loader if sync histories are being fetched')
	});

	test('it should not render cancel button if sync history not present', async function(assert) {

		await render(hbs`
<Federated::Sharepoint::Tabs::Settings
	@model							= {{this.model}}
	@fetchSyncHistories = {{this.fetchSyncHistories}}
	@updateSettingsPage = {{this.updateSettingsPage}}
	@showConfigPage 		= {{true}}
/>`
		);
		assert.ok(SharepointPage.configPage.isVisible, 'it should render config page');

		assert.notOk(SharepointPage.configPage.cancelBtn.isVisible, 'it should not render cancel button')
	});

	test('it should render cancel button if sync history present', async function(assert) {

		await render(hbs`
<Federated::Sharepoint::Tabs::Settings
	@model							= {{this.model}}
	@fetchSyncHistories = {{this.fetchSyncHistories}}
	@updateSettingsPage = {{this.updateSettingsPage}}
	@showConfigPage 		= {{true}}
	@syncHistories 				= {{this.syncHistories}}
	@lastSyncInfo = {{this.lastSyncInfo}}
/>`
		);
		assert.ok(SharepointPage.configPage.isVisible, 'it should render config page');

		assert.ok(SharepointPage.configPage.cancelBtn.isVisible, 'it should render cancel button')
	});

	test('it should invoke updateSettingsPage on clicking cancel', async function(assert) {
		const sinon = getSinonContext();
		const updateSettingsPageSpy = sinon.stub(this, 'updateSettingsPage');
		await render(hbs`
<Federated::Sharepoint::Tabs::Settings
	@model							= {{this.model}}
	@fetchSyncHistories = {{this.fetchSyncHistories}}
	@updateSettingsPage = {{this.updateSettingsPage}}
	@showConfigPage 		= {{true}}
	@syncHistories 			= {{this.syncHistories}}
	@lastSyncInfo = {{this.lastSyncInfo}}
/>`
		);
		assert.ok(SharepointPage.configPage.isVisible, 'it should render config page');

		assert.ok(SharepointPage.configPage.cancelBtn.isVisible, 'it should render cancel button')

		await SharepointPage.configPage.cancelBtn.click();

		assert.ok(updateSettingsPageSpy.calledOnceWith(false), 'should call updateSettingsPageMethod');
	});

	test('it should invoke updateSettingsPage on clicking edit button', async function(assert) {
		const sinon = getSinonContext();
		const updateSettingsPageSpy = sinon.stub(this, 'updateSettingsPage');
		await render(hbs`
<Federated::Sharepoint::Tabs::Settings
	@model							= {{this.model}}
	@fetchSyncHistories = {{this.fetchSyncHistories}}
	@updateSettingsPage = {{this.updateSettingsPage}}
	@showConfigPage 		= {{false}}
	@syncHistories 			= {{this.syncHistories}}
	@lastSyncInfo = {{this.lastSyncInfo}}
/>`
		);
		assert.ok(SharepointPage.syncStatusPage.isVisible, 'it should render syncStatus page');

		assert.ok(SharepointPage.syncStatusPage.editBtn.isVisible, 'it should render edit button')

		await SharepointPage.syncStatusPage.editBtn.click();

		assert.ok(updateSettingsPageSpy.calledOnceWith(true), 'should call updateSettingsPage method');
	});

	test('it should invoke updateSettingsPage if unable to fetch sites', async function(assert) {
		this.server.get('/api/_/sharepoint-connectors/:id/sites', {}, 500);		
		const sinon = getSinonContext();
		const updateSettingsPageSpy = sinon.stub(this, 'updateSettingsPage');

		await render(hbs`
<Federated::Sharepoint::Tabs::Settings
	@model							= {{this.model}}
	@fetchSyncHistories = {{this.fetchSyncHistories}}
	@updateSettingsPage = {{this.updateSettingsPage}}
	@showConfigPage 		= {{false}}
	@syncHistories 			= {{this.syncHistories}}
	@lastSyncInfo = {{this.lastSyncInfo}}
/>`
		);

		assert.ok(updateSettingsPageSpy.calledOnceWith(true), 'should call updateSettingsPage method');
	});


	test('it should display danger toast message if unnable to save', async function(assert) {
		
		this.model.save = MOCK_API_ERROR;
		const dangerFlash = spyFlashMessage('danger');

		await render(hbs`
<Federated::Sharepoint::Tabs::Settings
	@model							= {{this.model}}
	@fetchSyncHistories = {{this.fetchSyncHistories}}
	@updateSettingsPage = {{this.updateSettingsPage}}
	@showConfigPage 		= {{true}}
	@syncHistories 			= {{this.syncHistories}}
	@lastSyncInfo = {{this.lastSyncInfo}}
/>`
		);

		const checkboxes = SharepointPage.sitesToSync.sitesCheckboxes;
		const firstSiteCheckbox = checkboxes[0];
		await firstSiteCheckbox.click();
		await firstSiteCheckbox.click();

		await SharepointPage.configPage.saveBtn.click();

		assert.ok(dangerFlash.calledWith(this.intl.t('fs.errors.something_went_wrong')), 'it should display "something went wrong" toast message');
	});

	test('it should save sites and fetch sync-histories', async function(assert) {
		
		const sinon = getSinonContext();
		const fetchSyncHistoriesSpy = sinon.stub(this.fetchSyncHistories, 'perform');

		await render(hbs`
<Federated::Sharepoint::Tabs::Settings
	@model							= {{this.model}}
	@fetchSyncHistories = {{this.fetchSyncHistories}}
	@updateSettingsPage = {{this.updateSettingsPage}}
	@showConfigPage 		= {{true}}
	@syncHistories 			= {{this.syncHistories}}
	@lastSyncInfo = {{this.lastSyncInfo}}
/>`
		);

		const checkboxes = SharepointPage.sitesToSync.sitesCheckboxes;
		const firstSiteCheckbox = checkboxes[0];
		await firstSiteCheckbox.click();
		await firstSiteCheckbox.click();
		await SharepointPage.configPage.saveBtn.click();
		assert.ok(fetchSyncHistoriesSpy.calledOnce, 'should invoke fetch sync-histories after save');
		assert.ok(SharepointPage.configPage.isVisible, 'should display config page');
	});

	test('it should continue loading if response has skip_token but no sites', async function(assert) {
		
		this.model.sites = [];
		this.server.createList('site', 90);
		await render(hbs`
			<Federated::Sharepoint::Tabs::Settings
				@model							= {{this.model}}
				@fetchSyncHistories = {{this.fetchSyncHistories}}
				@updateSettingsPage = {{this.updateSettingsPage}}
				@showConfigPage 		= {{true}}
				@syncHistories 			= {{this.syncHistories}}
				@lastSyncInfo = {{this.lastSyncInfo}}
			/>`
		);
		
		const sitesModel = this.store.peekAll('site');
		this.sites = sitesModel;
		let container = document.getElementById('ember-testing-container');
		container.scrollTop = container.scrollHeight;
		await waitUntil(() => {
			return this.sites.length === 2 * 30;
		}, { timeout: 2000 });

		assert.equal(this.sites.length, 60, 'sites fetched expected number of sites');

	});
});
