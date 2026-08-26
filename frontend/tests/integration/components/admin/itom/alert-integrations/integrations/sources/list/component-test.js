import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, triggerKeyEvent } from '@ember/test-helpers';
import { setProperties } from '@ember/object';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { hbs } from 'ember-cli-htmlbars';
import sinon from 'sinon';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import SourcesListPage, { SELECTORS } from 'freshservice/tests/pages/components/admin/itom/alert-integrations/integrations/sources/list'

module('Integration | Component | admin | itom | alert-integrations | integrations | sources | list', function (hooks) {
  setupRenderingTest(hooks);
  setupMirage(hooks);
  setupTranslations(hooks);
  setupSinonSandbox(hooks);
  const ROUTER_STUB = {
    queryParams: { service_id: 1 }
  };


  hooks.beforeEach(async function () {
    this.store = this.owner.lookup('service:store');
    this.router = this.owner.lookup('service:router');
		//eslint-disable-next-line
    let router = this.owner.lookup('router:main');
    router.currentRoute = ROUTER_STUB;
    router.setupRouter();
		this.server.loadFixtures('sources');
    setProperties(this, {
      navigateOnSuccess: sinon.stub(),
      navigateOnBack: sinon.stub()
    });
  });

	hooks.afterEach(function () {
		this.owner.destroy('service:store');
		this.owner.destroy('service:router');
		this.owner.destroy('router:main');
	});

  async function renderComponent() {
    await render(hbs`<Admin::Itom::AlertIntegrations::Integrations::Sources::List
    @navigateOnSuccess={{this.navigateOnSuccess}}
    @navigateOnBack={{this.navigateOnBack}}
    />`);
  }

  test('Should renders the component without errors', async function (assert) {
    await renderComponent();

    assert.equal(SourcesListPage.sourceTitle.title, this.intl.t('fs.ams.admin.integration.source_selection.title'), 'Component is rendered properly with page title')
    assert.equal(SourcesListPage.sourceCategoriesContainer. categories.length, 2, 'rendered initial integrations properly')
    assert.equal(SourcesListPage.sourceCategoriesContainer. categories.objectAt(0).sources.length, 12, 'rendered initial default integrations properly')
    assert.equal(SourcesListPage.sourceCategoriesContainer. categories.objectAt(1).sources.length, 2, 'rendered initial custom integrations properly')
  });

  // 2.Clicking on view more should show remaining sources
  test('Should renders all the default integrations', async function (assert) {
    await renderComponent();

    await SourcesListPage.viewMoreBtn.click()
    assert.equal(SourcesListPage.sourceCategoriesContainer. categories.objectAt(0).sources.length, 19, 'rendered all default integrations properly')
    await SourcesListPage.viewMoreBtn.click()
    assert.equal(SourcesListPage.sourceCategoriesContainer. categories.objectAt(0).sources.length, 12, 'revert back to normal view for all default integrations properly')
  });

  //3. Create Default Integration on clicking source item
  test('creating a default integration works', async function (assert) {
		this.sinon = getSinonContext();
    this.sinon.stub(this.router, 'transitionTo');
    const successFlashSpy = spyFlashMessage();
    await renderComponent();

    await SourcesListPage.sourceCategoriesContainer. categories.objectAt(0).sources.objectAt(0).click();
    assert.ok(await successFlashSpy.calledOnce, 'created default integration');
		const integrations = await this.store.findAll('integration');
		assert.equal(integrations.length, 1, 'created default integration');
		assert.ok(this.navigateOnSuccess.calledOnce, 'navigated to success page');
		assert.ok(this.navigateOnSuccess.calledWith(ROUTER_STUB.queryParams.service_id, integrations.objectAt(0)), 'navigated to success page');
  });

  //4. Create Integration on clicking source item
	test('custom integration creation success and failure scenarios', async function (assert) {
		const successFlashSpy = spyFlashMessage('success');
		const failureFlashSpy = spyFlashMessage('danger');
		await renderComponent();

		this.server.apiFailed = true;
		await SourcesListPage.sourceCategoriesContainer. categories.objectAt(1).sources.objectAt(1).click();
		assert.notOk(await failureFlashSpy.calledOnce, 'failed to create custom integration');

		this.server.apiFailed = false;
		await SourcesListPage.sourceCategoriesContainer. categories.objectAt(1).sources.objectAt(1).click();
		assert.ok(await successFlashSpy.calledOnce, 'successfully created custom integration');
	});

  //5.Search Integrations which has only one tool
  test('Search Integration that returns one default monitoring tool', async function (assert) {
    await renderComponent();

    await SourcesListPage.searchIntegrationBox.enterIntegrationInput('Amazon');
    await triggerKeyEvent(SELECTORS.SEARCH_INTEGRATION, 'keyup', 13)
    assert.equal(SourcesListPage.sourceCategoriesContainer. categories.objectAt(0).sources.length, 1, 'Search performed successfully')
  });

  //6.Search Integrations which has more than one tool
  test('Should search Integrations and return 3 default monitoring tools', async function (assert) {
    await renderComponent();

    await SourcesListPage.searchIntegrationBox.enterIntegrationInput('Ap');
    await triggerKeyEvent(SELECTORS.SEARCH_INTEGRATION, 'keyup', 13)
    assert.equal(SourcesListPage.sourceCategoriesContainer. categories.objectAt(0).sources.length, 3, 'Search performed successfully')
    await SourcesListPage.clearSearchBtn.click();
    assert.equal(SourcesListPage.sourceCategoriesContainer. categories.objectAt(0).sources.length, 12, 'Clear Search performed successfully')
  });

  //7.Should create a custom webhook and navigate to other route
  test('Should create a custom webhook and navigate to edit integration', async function (assert) {
    this.sinon = getSinonContext();
    this.sinon.stub(this.router, 'transitionTo');
    await renderComponent();

    await SourcesListPage.sourceCategoriesContainer. categories.objectAt(1).sources.objectAt(0).click();
		const integrations = await this.store.peekAll('integration');
		assert.equal(integrations.length, 1, 'created custom integration');
  });
  test('Back button should work', async function (assert) {
    await renderComponent();

    await SourcesListPage.backBtn.click();
    assert.ok(this.navigateOnBack.calledOnce,'back button is clicked and corresponding action has been called successfully')
    assert.ok(this.navigateOnBack.calledWith(ROUTER_STUB.queryParams.service_id),'back button is clicked and navigate to list page successfully')
  });

  test('search for non existed integration and click on "Integrate with Webhook" link',async function(assert){
    this.sinon = getSinonContext();
    this.sinon.stub(this.router, 'transitionTo');
    await renderComponent();

    await SourcesListPage.searchIntegrationBox.enterIntegrationInput('Ap123');
    await triggerKeyEvent(SELECTORS.SEARCH_INTEGRATION, 'keyup', 13)
    assert.equal(SourcesListPage.sourceCategoriesContainer. categories.objectAt(0).sources.length, 2, 'Search performed successfully')
  });

	test('Click on the "Integrate with Webhook" link, and verify that it navigates to the payload page after creating the webhook integration.',async function(assert){
		const TEST_ACCOUNT = {
			features: ["alert_management"],
			temp_features: []
		};
		stubCurrentAccount(TEST_ACCOUNT);
    await renderComponent();

    await SourcesListPage.searchIntegrationBox.enterIntegrationInput('Ap123');
    await triggerKeyEvent(SELECTORS.SEARCH_INTEGRATION, 'keyup', 13)
    assert.equal(SourcesListPage.sourceCategoriesContainer. categories.objectAt(0).sources.length, 2, 'Search performed successfully')
    await SourcesListPage.createNewIntegrationBtn.click();

		const integrations = await this.store.findAll('integration');

		assert.ok(this.navigateOnSuccess.calledOnce, 'navigated to payload page');
		assert.ok(this.navigateOnSuccess.calledWith(ROUTER_STUB.queryParams.service_id, integrations.objectAt(0)), 'navigated to payload page with serviceId and created Integration');
  });
});
