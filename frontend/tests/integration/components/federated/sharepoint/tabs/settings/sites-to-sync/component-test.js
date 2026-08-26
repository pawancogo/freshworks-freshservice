import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from 'ember-cli-mirage/test-support';
import SharepointPage from 'freshservice/tests/pages/components/federated/sharepoint';

module('Integration | Component | federated/sharepoint/tabs/settings/sites-to-sync', function(hooks) {
  setupRenderingTest(hooks);
	setupMirage(hooks);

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
		this.setInlineErrorElement = ()=>{/* do nothing*/};
	})

  test('it renders', async function(assert) {
    await render(hbs`
      <Federated::Sharepoint::Tabs::Settings::SitesToSync 
				@model={{this.model}}
				@sites={{this.sites}}
				@setInlineErrorElement = {{this.setInlineErrorElement}}
			/>
    `);
		assert.ok(SharepointPage.sitesToSync.isVisible, 'should render sites to sync component')
  });

	test('it should un-select all sites on select all checkbox toggle', async function(assert) {
    await render(hbs`
      <Federated::Sharepoint::Tabs::Settings::SitesToSync 
				@model={{this.model}}
				@sites={{this.sites}}
				@setInlineErrorElement = {{this.setInlineErrorElement}}
			/>
    `);
		
		
		await SharepointPage.sitesToSync.selectAllSites.click();
		await SharepointPage.sitesToSync.selectAllSites.click();
		const checkboxes = SharepointPage.sitesToSync.sitesCheckboxes;

		assert.equal(checkboxes.filterBy('isChecked').length,0, 'should unselect all sites')
  });

	test('it should select all sites', async function(assert) {
		this.model.sites = [];

    await render(hbs`
      <Federated::Sharepoint::Tabs::Settings::SitesToSync 
				@model={{this.model}}
				@sites={{this.sites}}
				@setInlineErrorElement = {{this.setInlineErrorElement}}
			/>
    `);

		await SharepointPage.sitesToSync.selectAllSites.click();
		
		const checkboxes = SharepointPage.sitesToSync.sitesCheckboxes;

		assert.equal(checkboxes.filterBy('isChecked').length,2, 'should select all sites')
  });

	test('it should select individual site checkbox', async function(assert) {
		this.model.sites = [];

    await render(hbs`
      <Federated::Sharepoint::Tabs::Settings::SitesToSync 
				@model={{this.model}}
				@sites={{this.sites}}
				@setInlineErrorElement = {{this.setInlineErrorElement}}
			/>
    `);
		
		const checkboxes = SharepointPage.sitesToSync.sitesCheckboxes;
		assert.equal(checkboxes.filterBy('isChecked').length,1, 'should select one site')
  });

	test('it should filter sites', async function(assert) {

    await render(hbs`
      <Federated::Sharepoint::Tabs::Settings::SitesToSync 
				@model={{this.model}}
				@sites={{this.sites}}
				@setInlineErrorElement = {{this.setInlineErrorElement}}
			/>
    `);
		
		const checkboxes = SharepointPage.sitesToSync.sitesCheckboxes;
		
		await SharepointPage.sitesToSync.searchInput.fill('analyst');
		await SharepointPage.sitesToSync.searchInput.triggerKeyUp();

		assert.equal(checkboxes.filterBy('isVisible').length,1, 'should filter to one site');
		assert.ok(SharepointPage.sitesToSync.clearSearchBtn.isVisible, 'should show clear button');
		
		await SharepointPage.sitesToSync.clearSearchBtn.click();

		assert.equal(checkboxes.filterBy('isVisible').length,2, 'should show all sites on clear');
  });

	test('it should trim whitespaces on search sites', async function(assert) {

    await render(hbs`
      <Federated::Sharepoint::Tabs::Settings::SitesToSync 
				@model={{this.model}}
				@sites={{this.sites}}
				@setInlineErrorElement = {{this.setInlineErrorElement}}
			/>
    `);
		
		const checkboxes = SharepointPage.sitesToSync.sitesCheckboxes;
		
		await SharepointPage.sitesToSync.searchInput.fill('  ');
		await SharepointPage.sitesToSync.searchInput.triggerKeyUp();

		assert.equal(checkboxes.filterBy('isVisible').length,2, 'should trim whitespaces');
  });

	test('it should show nearing max sites info', async function(assert) {
		this.model.sites = [];
		this.server.createList('site', 90);
		const res = this.server.schema.db.sites;
		this.store.pushPayload('site',{sites: res});
		const sitesModel = this.store.peekAll('site');
		this.sites = sitesModel;
		this.model.siteIds = [...this.model.siteIds, ...this.sites.toArray()]

		await render(hbs`
		<Federated::Sharepoint::Tabs::Settings::SitesToSync 
					@model={{this.model}}
					@sites={{this.sites}}
					@setInlineErrorElement = {{this.setInlineErrorElement}}
				/>
		`);
		
		assert.ok(SharepointPage.sitesToSync.sitesNearingInfo.isVisible, 'should show nearing max sites info');
		
		await SharepointPage.sitesToSync.sitesNearingInfo.closeBtn.click();

		assert.notOk(SharepointPage.sitesToSync.sitesNearingInfo.isVisible, 'should remove nearing max sites info on close');
  });
});
