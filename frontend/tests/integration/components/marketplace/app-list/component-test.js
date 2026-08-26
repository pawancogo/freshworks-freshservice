import { module, test, assert } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { click, render, settled, waitUntil, findAll } from '@ember/test-helpers';
import { setupRenderingTest } from 'ember-qunit';
import sinon from 'sinon';
import Service from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { t } from 'ember-intl/test-support';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import marketplaceApp from 'freshservice/tests/pages/components/marketplace/marketplace-app';
import marketplaceAppList from 'freshservice/tests/pages/components/marketplace/app-list';
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";

class MarketplaceAdapterCloseStub extends Service{
  @tracked showModal = true;
	@tracked modalData = {
    element:{},
    title:'modal title',
    message: 'sample message',
    width: 30
  };
  publishEvent( event ){
    assert.equal(event.type,'ticket.mkpModalClosed');
  }
}

const PLACEHOLDERS = [
  {
    name: "ticket_sidebar",
    page: "ticket"
  },
  {
    name: "change_sidebar",
    page: "change"
  },
  {
    name: "new_ticket_sidebar",
    page: "newTicket"
  },
  {
    name: "new_change_sidebar",
    page: "newChange"
  },
  {
    name: "new_service_request_sidebar",
    page: "newSR"
  },
  {
    name: "contact_sidebar",
    page: "contact"
  }
]

function createApp({ displayName, id, workspaceId = null }) {

   return { trigger: (args) => {
      if(args.type == 'app.deactivated') return 'deactivated';
    },
    element: {
      addEventListener: (event, listner) => {// eslint-disable-line
        assert.equal(event, 'load');
      },
      removeEventListener: (event, listner) => {// eslint-disable-line

      }
    },
    displayName: displayName,
    id: id,
    activated: false,
    parentWidgetId: {},
    appInstance: {
      workspaceId: workspaceId,
    }
  }
}

function createApps(workspaceId = null) {
  return Promise.resolve([
    createApp({ displayName: 'Workday Connector', id: 448911, workspaceId: null }),
    createApp({ displayName: 'testApp1', id: 123456, workspaceId }),
    createApp({ displayName: 'testApp2', id: 789012, workspaceId: null }),
    createApp({ displayName: 'testApp3', id: 789019, workspaceId: 2 }),
  ]);
}

const testCurrentAccount = {
	features: ['connector_apps']
};
const STUB_USER = {
  isAgent: true,
  workspaceIds: [2, 8]
};

module('Integration | Component | marketplace-app-list', function (hooks) {
  setupRenderingTest(hooks);
	setupTranslations(hooks);

  hooks.beforeEach(function() {
    window.CONNECTOR_APPS_IDS = [448911];
  });

  test('load background app list when marketplace ready triggered', async function (assert) {
    assert.expect(3);
    this.marketplaceAdapter = this.owner.lookup('service:marketplace-adapter');
    sinon.stub(this.marketplaceAdapter, 'getApps').returns(createApps());
    await render(hbs`<Marketplace::AppList @mkpPlaceholder = 'ticket_background' @page = 'ticket'/>`);
    this.marketplaceAdapter.trigger('marketplaceReady');
    await settled();
    this.owner.destroy('service:marketplaceAdapter');
  });

  test('load background app list when marketplace ready triggered with connecter apps feature', async function (assert) {
    stubCurrentAccount(testCurrentAccount);
    assert.expect(4);
    this.marketplaceAdapter = this.owner.lookup('service:marketplace-adapter');
    sinon.stub(this.marketplaceAdapter, 'getApps').returns(createApps());
    this.marketplaceAdapter.isMarketplaceScriptInitialized = true;
    await render(hbs`<Marketplace::AppList @mkpPlaceholder = 'ticket_background' @page = 'ticket' />`);
    this.marketplaceAdapter.trigger('marketplaceReady');
    await settled();
    this.owner.destroy('service:marketplaceAdapter');
  });

  test('show modal and click cancel', async function (assert) {
		this.interfaceApi = this.owner.lookup('service:marketplace-interface-api');
    assert.expect(10);
    this.interfaceApi.showConfirm({options: {message: 'Sample message', saveLabel: 'Save', cancelLabel: 'Cancel'}}).catch((err) => {
      assert.equal(err.message, 'Cancel');
    });
    await render(hbs`<Marketplace::AppList @mkpPlaceholder = 'ticket_background' @page = 'ticket' />`);

    //Check if the modal is displayed
    assert.ok(marketplaceApp.showConfirmExists);
    assert.ok(marketplaceApp.uiModalBodyExists);
    assert.equal(marketplaceApp.uiModalBodyText, 'Sample message');
    assert.ok(marketplaceApp.cancelButtonExists);
    assert.ok(marketplaceApp.submitButtonExists);

    //Click on the cancel button
    await click('[data-test-id="modal-cancel"]');
    assert.notOk(marketplaceApp.cancelButtonExists);
    assert.notOk(marketplaceApp.submitButtonExists);

    //Click on the submit button
    this.interfaceApi.showConfirm({options: {message: 'Sample message', saveLabel: 'Save', cancelLabel: 'Cancel'}});
    await render(hbs`<Marketplace::AppList @mkpPlaceholder = 'ticket_background' @page = 'ticket' />`);

    await click('[data-test-id="modal-submit"]');
    assert.notOk(marketplaceApp.cancelButtonExists);
    assert.notOk(marketplaceApp.submitButtonExists);

		this.owner.destroy('service:marketplace-interface-api');
  });

  test('show and close side modal', async function (assert) {
		this.interfaceApi = this.owner.lookup('service:marketplace-interface-api');

    this.interfaceApi.showModal({options: {width: '20%'}, instance: {element: 'Body tag is displayed here'}});
    await render(hbs`<Marketplace::AppList @mkpPlaceholder = 'ticket_background' @page = 'ticket'  />`);
    assert.ok(marketplaceApp.showModalExists, 'Modal is displayed');
    assert.equal(marketplaceApp.uiModalBodyText, 'Body tag is displayed here', 'Modal body text is displayed');

    this.interfaceApi.closeInstance({}, 'ticket');
    await render(hbs`<Marketplace::AppList @mkpPlaceholder = 'ticket_background' @page = 'ticket' />`);
    assert.notOk(marketplaceApp.showModalExists, 'Modal is closed');

		this.owner.destroy('service:marketplace-interface-api');
  });

  test('show modal with close click', async function (assert) {
    assert.expect(3);
    this.owner.register('service:marketplace-adapter', MarketplaceAdapterCloseStub);
    await render(hbs`<Marketplace::AppList @mkpPlaceholder = 'ticket_background' @page = 'ticket'  />`);
    assert.ok(marketplaceApp.modalCloseExists);
    await click('[data-test-id="ember-modal-close"]');
    assert.notOk(marketplaceApp.modalCloseExists);
  });

  module('showModal options', function (hooks) {
		hooks.beforeEach(function() {
			this.interfaceApi = this.owner.lookup('service:marketplace-interface-api');
		});

		hooks.afterEach(function() {
			this.owner.destroy('service:marketplace-interface-api');
		});

    test('Modal title is not shown when skipTitle is true', async function (assert) {
      this.interfaceApi.showModal({
        options: { skipTitle: true, width: '20%' },
        instance: { element: 'Body without title' }
      });
      await render(hbs`<Marketplace::AppList @mkpPlaceholder="ticket_background" @page="ticket" />`);

			assert.dom(marketplaceAppList.showModalAction.modal.header.title.scope).doesNotExist('Modal title is not shown when skipTitle is true');
    });

		test('Modal title is shown with default title when skipTitle is false', async function (assert) {
			// Show modal with default title
			this.interfaceApi.showModal({
				instance: { element: 'Body with title' }
			});
			await render(hbs`<Marketplace::AppList @mkpPlaceholder="ticket_background" @page="ticket" />`);

			assert.equal(marketplaceAppList.showModalAction.modal.header.title.text, t('fs.marketplace.default_modal_title'));

			this.interfaceApi.closeInstance({}, 'ticket');

			// Show modal with custom title
			const ModalTitle = 'App Title';

			this.interfaceApi.showModal({
				options: {title: ModalTitle },
				instance: { element: 'Body with title' }
			});
			await render(hbs`<Marketplace::AppList @mkpPlaceholder="ticket_background" @page="ticket" />`);

			assert.equal(marketplaceAppList.showModalAction.modal.header.title.text, ModalTitle);
		});

    test('fullHeight option works as expected', async function (assert) {
			// Rendering modal with fullHeight true
      this.interfaceApi.showModal({
        options: { fullHeight: true },
        instance: { element: 'Full height body' }
      });
      await render(hbs`<Marketplace::AppList @mkpPlaceholder="ticket_background" @page="ticket" />`);

      assert.ok(marketplaceAppList.showModalAction.modal.isFullHeight);

			this.interfaceApi.closeInstance({}, 'ticket');

			// Rendering modal without fullHeight
			this.interfaceApi.showModal({
				instance: { element: 'Standard height body' }
			});
			await render(hbs`<Marketplace::AppList @mkpPlaceholder="ticket_background" @page="ticket" />`);

			assert.notOk(marketplaceAppList.showModalAction.modal.isFullHeight);
    });
  });

  module('transformApps', function (hooks) {
		hooks.beforeEach(function () {
			stubCurrentAccount(testCurrentAccount);
			window.CONNECTOR_APPS_IDS = [448911];
			this.marketplaceAdapter = this.owner.lookup('service:marketplace-adapter');
			sinon.stub(this.marketplaceAdapter, 'getApps').returns(createApps());
			this.marketplaceAdapter.isMarketplaceScriptInitialized = true;
		});

		hooks.afterEach(function () {
			this.owner.destroy('service:marketplace-adapter');
		});

		test('applies transform and renders fewer marketplace app roots', async function (assert) {
			this.set('transformApps', (apps) => apps.slice(0, 2));

			await render(hbs`<Marketplace::AppList
				@mkpPlaceholder="ticket_sidebar"
				@page="ticket"
				@transformApps={{this.transformApps}}
			/>`);
			await waitUntil(
				() => findAll('.marketplace-app-container [data-test-id^="marketplace-app-"]').length === 2
			);

			assert
				.dom('.marketplace-app-container [data-test-id^="marketplace-app-"]')
				.exists({ count: 2 });
		});

		test('renders no app slots when transform returns an empty list', async function (assert) {
			this.set('transformApps', () => []);

			await render(hbs`<Marketplace::AppList
				@mkpPlaceholder="ticket_sidebar"
				@page="ticket"
				@transformApps={{this.transformApps}}
			/>`);
			await waitUntil(() => !document.querySelector('.marketplace-app-container'));

			assert.dom('.marketplace-app-container').doesNotExist();
		});

		test('falls back to filtered apps when transform returns undefined', async function (assert) {
			this.set('transformApps', () => undefined);

			await render(hbs`<Marketplace::AppList
				@mkpPlaceholder="ticket_sidebar"
				@page="ticket"
				@transformApps={{this.transformApps}}
			/>`);
			await waitUntil(
				() => findAll('.marketplace-app-container [data-test-id^="marketplace-app-"]').length === 4
			);

			assert
				.dom('.marketplace-app-container [data-test-id^="marketplace-app-"]')
				.exists({ count: 4 });
		});
  });

  PLACEHOLDERS.forEach((placeholder) => {

    this.placeholderName = placeholder.name;
    this.placeholderPage = placeholder.page;

    test(`renders both global and workspace apps in ${this.placeholderName}  when workspace ID is sent and flag is enabled`, async function (assert) {
      stubCurrentAccount({ workspace_level_app_installation_enabled: true, isMultiWorkspaceMode: true, features: ['connector_apps'] });
      assert.expect(4);
      stubCurrentUser(STUB_USER);
      this.marketplaceAdapter = this.owner.lookup('service:marketplace-adapter');
      sinon.stub(this.marketplaceAdapter, 'getApps').returns(createApps(8));

      await render(hbs`
       <Marketplace::AppList
         @mkpPlaceholder={{this.placeholderName}}
         @page={{this.placeholderPage}}
         @workspaceId={{8}}
       />
      `);

      this.marketplaceAdapter.trigger('marketplaceReady');
      await settled();

      assert.ok(marketplaceApp.mkpAppListExists, `${this.placeholderName} app list container is displayed`);
      assert.dom('[data-test-id="marketplace-app-123456"]').exists();
      assert.dom('[data-test-id="marketplace-app-789012"]').exists();
      assert.dom('[data-test-id="marketplace-app-789019"]').doesNotExist();

      this.owner.destroy('service:marketplaceAdapter');
    });

    test(`does not render workspace level app in ${this.placeholderName} when flag is true but no workspace ID provided`, async function (assert) {
      stubCurrentAccount({ workspace_level_app_installation_enabled: true, isMultiWorkspaceMode: true, features: ['connector_apps'] });
      stubCurrentUser(STUB_USER);
      assert.expect(4);

      this.marketplaceAdapter = this.owner.lookup('service:marketplace-adapter');
      sinon.stub(this.marketplaceAdapter, 'getApps').returns(createApps(8));

      await render(hbs`
       <Marketplace::AppList
         @mkpPlaceholder={{this.placeholderName}}
         @page={{this.placeholderPage}}
       />
      `);

      this.marketplaceAdapter.trigger('marketplaceReady');
      await settled();

      assert.ok(marketplaceApp.mkpAppListExists, `${this.placeholderName} app list container is not displayed`);
      assert.dom('[data-test-id="marketplace-app-123456"]').doesNotExist();
      assert.dom('[data-test-id="marketplace-app-789012"]').exists();
      assert.dom('[data-test-id="marketplace-app-789019"]').doesNotExist();

      this.owner.destroy('service:marketplaceAdapter');
    });

    test(`renders only global apps in ${this.placeholderName} when flag enabled, workspaceId is provided but app list doesn't contain app with provided workspaceId`, async function (assert) {
      stubCurrentAccount({ workspace_level_app_installation_enabled: true });
      stubCurrentUser(STUB_USER);
      assert.expect(2);

      this.marketplaceAdapter = this.owner.lookup('service:marketplace-adapter');
      sinon.stub(this.marketplaceAdapter, 'getApps').returns(createApps());

      await render(hbs`
       <Marketplace::AppList
         @mkpPlaceholder={{this.placeholderName}}
         @page={{this.placeholderPage}}
         @workspaceId={{8}}
       />
      `);

      this.marketplaceAdapter.trigger('marketplaceReady');
      await settled();

      assert.ok(marketplaceApp.mkpAppListExists, `${this.placeholderName} app list container is displayed`);
      assert.dom('.marketplace-app-container [data-test-id^="marketplace-"]').exists({ count: 2 });

      this.owner.destroy('service:marketplaceAdapter');
    });
  });

});
