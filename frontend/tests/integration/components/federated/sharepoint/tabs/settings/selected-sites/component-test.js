import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from 'ember-cli-mirage/test-support';
import SharepointPage from 'freshservice/tests/pages/components/federated/sharepoint';

module('Integration | Component | federated/sharepoint/tabs/settings/selected-sites', function(hooks) {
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
		this.sites = sitesModel
		this.model.siteIds = [...this.model.siteIds, ...this.sites.toArray()]
	})

  test('it renders', async function(assert) {
    
    await render(hbs`
      <Federated::Sharepoint::Tabs::Settings::SelectedSites 
				@model = {{this.model}}
				@sites={{this.sites}}
			/>
    `);
		
		assert.ok(SharepointPage.selectedSitesList.isVisible, 'should render selected sites list');
  });

	test('it should display show more button', async function(assert) {
    this.model.sites = [];
		this.server.createList('site', 10);
		const res = this.server.schema.db.sites;
		this.store.pushPayload('site', {sites: res});
		const sitesModel = this.store.peekAll('site');
		this.sites = sitesModel
		this.model.siteIds = [...this.model.siteIds, ...this.sites.toArray()]
    
		await render(hbs`
      <Federated::Sharepoint::Tabs::Settings::SelectedSites 
				@model = {{this.model}}
				@sites={{this.sites}}
			/>
    `);
		
		assert.ok(SharepointPage.selectedSitesList.showMoreSitesBtn.isVisible, 'should display show more button');
		
		await SharepointPage.selectedSitesList.showMoreSitesBtn.click();

		const sitePills = SharepointPage.selectedSitesList.sitePills;
		assert.equal(sitePills.filterBy('isVisible').length, 1, 'shows all site pills')
  });
});
