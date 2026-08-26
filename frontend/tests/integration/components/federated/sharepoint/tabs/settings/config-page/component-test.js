import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import SharepointPage from 'freshservice/tests/pages/components/federated/sharepoint';
module('Integration | Component | federated/sharepoint/tabs/settings/config-page', function(hooks) {
  setupRenderingTest(hooks);
	setupSinonSandbox(hooks);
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
		this.onSaveAndProceed = ()=>{/* do nothing*/};
		this.onCancelBtnClick = ()=>{/* do nothing*/};
		this.isSaveBtnDisabled = false;
		this.isSitesLoading = false;
		this.showCancelButton = false;
	})

  test('it renders', async function(assert) {

    await render(hbs`
      <Federated::Sharepoint::Tabs::Settings::ConfigPage
				@model={{this.model}}
				@isSitesLoading = {{this.isSitesLoading}}
				@sites={{this.sites}}
				@onSave = {{this.onSaveAndProceed}}
				@showCancelButton = {{this.showCancelButton}}
				@onCancel = {{this.onCancelBtnClick}}
				@isSaveBtnDisabled = {{this.isSaveBtnDisabled}}
			/>
    `);

		assert.ok(SharepointPage.configPage.isVisible, 'should render config page');
  });

  test('it should display loader if sites is being loaded', async function(assert) {
		this.isSitesLoading = true;

		await render(hbs`
      <Federated::Sharepoint::Tabs::Settings::ConfigPage
				@model={{this.model}}
				@isSitesLoading = {{this.isSitesLoading}}
				@sites={{this.sites}}
				@onSave = {{this.onSaveAndProceed}}
				@showCancelButton = {{this.showCancelButton}}
				@onCancel = {{this.onCancelBtnClick}}
				@isSaveBtnDisabled = {{this.isSaveBtnDisabled}}
			/>
    `);

		assert.ok(SharepointPage.configPage.isSitesLoaderVisible, 'should render loader');
  });

	test('it should display empty state if no sites list found', async function(assert) {
		this.sites = [];

		await render(hbs`
      <Federated::Sharepoint::Tabs::Settings::ConfigPage
				@model={{this.model}}
				@isSitesLoading = {{this.isSitesLoading}}
				@sites={{this.sites}}
				@onSave = {{this.onSaveAndProceed}}
				@showCancelButton = {{this.showCancelButton}}
				@onCancel = {{this.onCancelBtnClick}}
				@isSaveBtnDisabled = {{this.isSaveBtnDisabled}}
			/>
    `);
		assert.ok(SharepointPage.configPage.isEmptyStateVisible, 'should render empty state');
  });

	test('it should disable save button', async function(assert) {
		this.isSaveBtnDisabled = true;

		await render(hbs`
      <Federated::Sharepoint::Tabs::Settings::ConfigPage
				@model={{this.model}}
				@isSitesLoading = {{this.isSitesLoading}}
				@sites={{this.sites}}
				@onSave = {{this.onSaveAndProceed}}
				@showCancelButton = {{this.showCancelButton}}
				@onCancel = {{this.onCancelBtnClick}}
				@isSaveBtnDisabled = {{this.isSaveBtnDisabled}}
			/>
    `);
		assert.ok(SharepointPage.configPage.saveBtn.disabled, 'should disable save btn');
  });

	test('it should show cancel button', async function(assert) {
		this.showCancelButton = true;

		await render(hbs`
      <Federated::Sharepoint::Tabs::Settings::ConfigPage
				@model={{this.model}}
				@isSitesLoading = {{this.isSitesLoading}}
				@sites={{this.sites}}
				@onSave = {{this.onSaveAndProceed}}
				@showCancelButton = {{this.showCancelButton}}
				@onCancel = {{this.onCancelBtnClick}}
				@isSaveBtnDisabled = {{this.isSaveBtnDisabled}}
			/>
    `);
		assert.ok(SharepointPage.configPage.cancelBtn.isVisible, 'should show cancel btn');
  });

	test('it should focus inline error if selected more than max sites', async function(assert) {
		this.isSaveBtnDisabled = false;
		this.server.createList('site', 100);
		const res = this.server.schema.db.sites;
		this.store.pushPayload('site', {sites: res});
		const sitesModel = this.store.peekAll('site');
		this.sites = sitesModel;
		this.model.siteIds = [...this.model.siteIds, ...this.sites.toArray()]
		
		await render(hbs`
      <Federated::Sharepoint::Tabs::Settings::ConfigPage
				@model={{this.model}}
				@isSitesLoading = {{this.isSitesLoading}}
				@sites={{this.sites}}
				@onSave = {{this.onSaveAndProceed}}
				@showCancelButton = {{this.showCancelButton}}
				@onCancel = {{this.onCancelBtnClick}}
				@isSaveBtnDisabled = {{this.isSaveBtnDisabled}}
			/>
    `);
		
		await SharepointPage.configPage.saveBtn.click();

		assert.ok(SharepointPage.configPage.sitesExceededError.isVisible, 'should show site exceeded error message');
		assert.ok(SharepointPage.configPage.sitesExceededError.isFocussed, 'should focus site exceeded error message');
  });

	test('it should save on clicking save button', async function(assert) {
		this.isSaveBtnDisabled = false;
		const sinon = getSinonContext();
		const onSaveSpy = sinon.stub(this, 'onSaveAndProceed');

		await render(hbs`
      <Federated::Sharepoint::Tabs::Settings::ConfigPage
				@model={{this.model}}
				@isSitesLoading = {{this.isSitesLoading}}
				@sites={{this.sites}}
				@onSave = {{this.onSaveAndProceed}}
				@showCancelButton = {{this.showCancelButton}}
				@onCancel = {{this.onCancelBtnClick}}
				@isSaveBtnDisabled = {{this.isSaveBtnDisabled}}
			/>
    `);
		
		await SharepointPage.configPage.saveBtn.click();

		assert.ok(onSaveSpy.calledOnce, 'should invoke onSaveAndProceed method on save');
  });
});
