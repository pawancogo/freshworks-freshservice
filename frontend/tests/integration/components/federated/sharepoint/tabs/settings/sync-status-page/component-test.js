import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from 'ember-cli-mirage/test-support';
import SharepointPage from 'freshservice/tests/pages/components/federated/sharepoint';

module('Integration | Component | federated/sharepoint/tabs/settings/sync-status-page', function(hooks) {
  setupRenderingTest(hooks);
	setupMirage(hooks);

	const SYNC_HISTORY = {
		"status": "SUCCEEDED",
		"start_time": "2024-02-08T08:31:20.282+00:00",
		"end_time": "2024-01-14T15:26:44.962Z",
		"docs_added": 1
	};

	hooks.beforeEach(async function(){
		this.server.loadFixtures('sharepoint-connectors');
		this.server.loadFixtures('sites');
		this.store = this.owner.lookup('service:store');
		const connectorModel = await this.store.findAll('sharepoint-connector');
		this.model = connectorModel.firstObject;
		const res = this.server.schema.db.sites;
		this.store.pushPayload('site', {sites: res});
		const sitesModel = this.store.peekAll('site');
		this.sites = sitesModel;
		this.onEditSettingsClick = ()=>{/* do nothing*/};
		this.syncHistory = SYNC_HISTORY;
	})

  test('it renders', async function(assert) {

    await render(hbs `
			<Federated::Sharepoint::Tabs::Settings::SyncStatusPage
				@model = {{this.model}}
				@sites={{this.sites}}
				@syncHistory = {{this.syncHistory}}
				@isSitesLoading = {{false}}
				@onEditSettingsClick = {{this.onEditSettingsClick}}
		/>`);
		assert.ok(SharepointPage.syncStatusPage.isVisible, 'should render sync status page');
  });

	test('it should render selected sites list & edit button on sync success', async function(assert) {

    await render(hbs `
			<Federated::Sharepoint::Tabs::Settings::SyncStatusPage
				@model = {{this.model}}
				@sites={{this.sites}}
				@syncHistory = {{this.syncHistory}}
				@isSitesLoading = {{false}}
				@onEditSettingsClick = {{this.onEditSettingsClick}}
		/>`);
		assert.ok(SharepointPage.syncStatusPage.isPrimaryStatusBadgeVisible, 'should render respective status badge');
		assert.notOk(SharepointPage.syncStatusPage.isInlineErrorVisible, 'should render inline eror');
		assert.notOk(SharepointPage.syncStatusPage.isInlineErrorVisible, 'should render inline eror');
		assert.ok(SharepointPage.syncStatusPage.editBtn.isVisible, 'should render edit button');
		assert.ok(SharepointPage.syncStatusPage.sitesList.isVisible, 'should render sites list');
  });

	test('it should render loader if sites list is being fetched', async function(assert) {

    await render(hbs `
			<Federated::Sharepoint::Tabs::Settings::SyncStatusPage
				@model = {{this.model}}
				@sites={{this.sites}}
				@syncHistory = {{this.syncHistory}}
				@isSitesLoading = {{true}}
				@onEditSettingsClick = {{this.onEditSettingsClick}}
		/>`);
		assert.ok(SharepointPage.syncStatusPage.isSitesLoaderVisible, 'should render sites list loader');
  });

	test('it should render inline error message & edit button on failure', async function(assert) {
		this.syncHistory.status = "FAILED"
    await render(hbs `
			<Federated::Sharepoint::Tabs::Settings::SyncStatusPage
				@model = {{this.model}}
				@sites={{this.sites}}
				@syncHistory = {{this.syncHistory}}
				@isSitesLoading = {{true}}
				@onEditSettingsClick = {{this.onEditSettingsClick}}
		/>`);
		assert.ok(SharepointPage.syncStatusPage.isPrimaryStatusBadgeVisible, 'should render respective status badge');
		assert.notOk(SharepointPage.syncStatusPage.isSitesContainerVisible, 'should not render sites list container on failure');
		assert.ok(SharepointPage.syncStatusPage.editBtn.isVisible, 'should render edit button');
		assert.ok(SharepointPage.syncStatusPage.isInlineErrorVisible, 'should render inline eror');
  });

	test('it should not render edit button & sites-list on in-progress', async function(assert) {
		this.syncHistory.status = "SYNCING"
    await render(hbs `
			<Federated::Sharepoint::Tabs::Settings::SyncStatusPage
				@model = {{this.model}}
				@sites={{this.sites}}
				@syncHistory = {{this.syncHistory}}
				@isSitesLoading = {{true}}
				@onEditSettingsClick = {{this.onEditSettingsClick}}
		/>`);
		assert.ok(SharepointPage.syncStatusPage.isPrimaryStatusBadgeVisible, 'should render respective status badge');
		assert.notOk(SharepointPage.syncStatusPage.isInlineErrorVisible, 'should render inline eror');
		assert.notOk(SharepointPage.syncStatusPage.isSitesContainerVisible, 'should not render sites list container on syncing');
		assert.notOk(SharepointPage.syncStatusPage.editBtn.isVisible, 'should not render edit button');
  });
});
