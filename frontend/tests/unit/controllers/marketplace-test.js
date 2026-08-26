import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import {
	NATIVE_APP_INSTALL,
	NATIVE_APP_UNINSTALL,
	NATIVE_APP_UPDATE
} from "freshservice/constants/admin/marketplace";
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import sinon from 'sinon';
import { setProperties } from '@ember/object';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupSinonSandbox, getSinonContext } from "freshservice/tests/lib/sinon-context";

const TEST_ROUTE = 'app';
const TEST_QUERY_PARAMS_CONSTANT = {
  id: '1234',
  name: 'google-calendar',
  category: 'testCategory',
  module: 'testModule',
  type: 'testType',
  search: 'testSearch',
  utmSource: 'neobar',
  utmContent: 'marketplace-apps-section-within-neobar',
  utmCampaign: 'TIA',
  section: 'testSection'
};

module('Unit | Controller | Marketplace', function(hooks) {

  setupTest(hooks);
  setupMirage(hooks);
  setupSinonSandbox(hooks);

  hooks.beforeEach(function() {
    window.CONNECTOR_APPS_IDS = [448911];
    this.controller = this.owner.lookup('controller:admin/marketplace/apps');
    this.marketplaceAdapter = this.owner.lookup('service:marketplace-adapter');
  });

  hooks.afterEach(function() {
    this.owner.destroy('controller:admin/marketplace/apps');
    this.owner.destroy('service:marketplace-adapter');
  });

  function mkpGalleryObj(redirectUrl = '', contentWindow = '', id = null) {
    return {
      redirectUrl: redirectUrl,
      iframeElement: {
        id: id,
        src:'',
        contentWindow: contentWindow,
        document: {
          addEventListener: () => {}
        }
      }
    }
  }

  test('it exists', function(assert) {
    assert.ok(this.controller);
  });

  test('it Initialize beforeGalleryLoad', function(assert) {
		this.marketplaceAdapter.getGallery = () => {
      return mkpGalleryObj();
    }
    this.controller.beforeGalleryLoad();
    assert.true(!!this.controller.isLoadingFrame, true);
  });

  test('Sending expected queryParams to getGallery method, uses redirect function when redirecting with gallery', function(assert) {
    assert.expect(4);

    let getGalleryCalled = false;
    let redirectCalled = false;

    this.marketplaceAdapter.getGallery = function(route, option) {
      getGalleryCalled = true;
      assert.equal(route, TEST_ROUTE, 'getGallery called with correct route');
      assert.deepEqual(option, TEST_QUERY_PARAMS_CONSTANT, 'getGallery called with correct option');
      return {...mkpGalleryObj(), ...{redirect: () => { redirectCalled = true; }}};
    };

    this.controller.route = TEST_ROUTE;
    setProperties(this.controller, TEST_QUERY_PARAMS_CONSTANT);
    this.controller.initializeGalleryView();
    assert.ok(getGalleryCalled, 'initializeGalleryView called getGallery');
    this.controller.triggerRedirectInsideGallery();
    assert.ok(redirectCalled, 'redirect from gallery called');
  });

  test('it iframeElement load', function(assert) {
    let mkpManager = {
        setupChannel: () => {}
    }
    window.MarketplaceManager = function () {
      return mkpManager;
    };

		this.marketplaceAdapter.getGallery = () => {
      return mkpGalleryObj();
    }
    this.controller.beforeGalleryLoad();
    this.controller.galleryInstance.iframeElement.onload();
    assert.equal(this.controller.marketplaceEventManager, mkpManager);
  });

  test('it getHeaders', function(assert) {
    const headers = this.controller.getHeaders();
    assert.equal(headers['Content-Type'], "application/json");
  });

  test('it _marketplaceEventHandler', function(assert) {
    const fetchReq = sinon.stub(this.controller.fetch, 'request');
    this.controller._marketplaceEventHandler({
        event_type: NATIVE_APP_INSTALL,
        extension_name: 'jira',
        extension_id: 1,
        extension_type: 1,
        version_id: 1
    });
    assert.ok(fetchReq.calledOnce);
    fetchReq.restore();
  });

  test('it _nativeAppInstallHandler success', function(assert) {
    const fetchReq = sinon.stub(window, 'fetch').returns(Promise.resolve({}));
    this.controller._marketplaceEventHandler({
        event_type: NATIVE_APP_INSTALL,
        extension_name: 'jira-freshservice',
        extension_id: 1,
        extension_type: 1,
        version_id: 1
    });
    assert.ok(fetchReq.calledOnce);
    fetchReq.restore();
  });

  test('it _nativeAppInstallHandler failure', function(assert) {
    const rejectedPromise = Promise.reject({
        message: 'Error'
    });
    const fetchReq = sinon.stub(window, 'fetch').returns(rejectedPromise);
    this.controller._marketplaceEventHandler({
        event_type: NATIVE_APP_INSTALL,
        extension_name: 'jira-freshservice',
        extension_id: 1,
        extension_type: 1,
        version_id: 1
    });
    assert.ok(fetchReq.calledOnce);
    fetchReq.restore();
  });

  test('it _nativeAppUninstallHandler success', function(assert) {
    const fetchReq = sinon.stub(window, 'fetch').returns(Promise.resolve({}));
    this.controller._marketplaceEventHandler({
        event_type: NATIVE_APP_UNINSTALL,
        extension_name: 'jira-freshservice',
        extension_id: 1,
        extension_type: 1,
        version_id: 1
    });
    assert.ok(fetchReq.calledOnce);
    fetchReq.restore();
  });
  test('it _nativeAppUninstallHandler failure', function(assert) {
    const fetchReq = sinon.stub(window, 'fetch').returns(Promise.reject({}));
    this.controller._marketplaceEventHandler({
        event_type: NATIVE_APP_UNINSTALL,
        extension_name: 'jira-freshservice',
        extension_id: 1,
        extension_type: 1,
        version_id: 1
    });
    assert.ok(fetchReq.calledOnce);
    fetchReq.restore();
  });

  test('it _nativeAppUpdateHandler success', function(assert) {
    const fetchReq = sinon.stub(window, 'fetch').returns(Promise.resolve({}));
    this.controller._marketplaceEventHandler({
        event_type: NATIVE_APP_UPDATE,
        extension_name: 'jira-freshservice',
        extension_id: 1,
        extension_type: 1,
        version_id: 1
    });
    assert.ok(fetchReq.calledOnce);
    fetchReq.restore();
  });

  test('it _nativeAppUpdateHandler failure', function(assert) {
    const fetchReq = sinon.stub(window, 'fetch').returns(Promise.reject({}));
    this.controller._marketplaceEventHandler({
        event_type: NATIVE_APP_UPDATE,
        extension_name: 'jira-freshservice',
        extension_id: 1,
        extension_type: 1,
        version_id: 1
    });
    assert.ok(fetchReq.calledOnce);
    fetchReq.restore();
  });

  test('it remove Listner ', function(assert) {
    const listner = sinon.stub(window, 'removeEventListener');
    this.controller.removeListners();
    assert.ok(listner.calledOnce);
    listner.restore();
  });

  test('Direct app install click should open iframe', function(assert) {
    this.controller.refreshRoute = () => {};
    const refreshRoute = sinon.stub(this.controller, 'refreshRoute');
    this.controller._handleAppInstallEditProcess({});
    assert.ok(refreshRoute.calledOnce, 'Route is refreshed when no other action is called');
    const reloadFrame = sinon.stub(this.controller, '_reloadFrame');
    this.controller._handleAppInstallEditProcess({
      url: 'https://freshservice-dev.com',
      action: 'direct_app_install'
    });
    assert.ok(reloadFrame.calledOnce, 'When we click direct app install, iframe is opened');
  })

  test('Loading state should be shown only during iframe load', function(assert) {
    let iframeWindow = {
      document: document.createElement('div')
    };
    this.marketplaceAdapter.getGallery = () => {
      return mkpGalleryObj('https://freshservice-dev.com', iframeWindow, null);
    };

    const newElement = document.createElement('div');
    newElement.id = 'gallery-view';
    document.body.appendChild(newElement);

    this.controller.frameUrl = "https://freshworld-hydra6.freshgenie.com/a/admin/marketplace/gallery/rd/integations/new/slack";
    this.controller.setupGalleryView();
    assert.true(this.controller.isLoadingFrame, 'Loading state is shown during frame load');

    this.controller.galleryInstance.iframeElement.onload();
    assert.false(this.controller.isLoadingFrame, 'Loading state is not shown during after frame load');
    assert.equal(this.controller.frameUrl, null, 'Frame url is set to null once gallery view is set');
  });

  test('it showFlashMessage Listner ', function(assert) {
    const listner = sinon.stub(this.controller.flashMessages, 'danger');
    this.controller.showFlashMessage({
        adminFlashes: [{
            'type': 'danger',
            'message':'my message'
        }]
    });
    assert.ok(listner.calledOnce);
    listner.restore();
  });

  test('When app is deleted flashmessage should be shown on success', function(assert) {
    const successFlash = spyFlashMessage('success');
    this.controller.marketplaceData = {
      extension_name: 'extent'
    };
    this.controller.galleryInstance = mkpGalleryObj('https://freshservice-dev.com', '', 1);
    this.controller._handleAppDeletionSuccess();
    assert.ok(successFlash.calledOnce, "App deletion success message is displayed");
  });

  test('it _peformMarketplaceAction ', function(assert) {
    this.marketplaceAdapter.getGallery = () => {
      return mkpGalleryObj();
    };
    this.controller._peformMarketplaceAction({action: "view_loading", value: true});
    assert.true(this.controller.isLoadingFrame, "Given value is set during view loading action");
    const listner = sinon.stub(this.controller, 'initializeGalleryView');
    this.controller._peformMarketplaceAction({action: "load_marketplace_gallery", value: true});
    assert.ok(listner.calledOnce, "If load marketplace gallery is called initializeGalleryView function is getting called");
  });

  test('routeChange param from marketplace is captured on changing route inside gallery iframe and query params in freshservice url are updated', async function(assert) {
    this.server.put(`api/_/gallery_v2_prerequisites/update_cache`, {}, 200);

    // eslint-disable-next-line ember/no-private-routing-service
    const router = this.owner.lookup("router:main");
    router.location = {
      "implementation": "auto",
      replaceURL: () => {},
      onUpdateURL : () => {}
    }
    router.setupRouter();

    // mocking params sent by mkp for route change inside iframe
    this.controller._marketplaceEventHandler({
      'routechange' : {
        "new": {
            "route": "app",
            "id": "1758",
            "utmCampaign": "REC_EXIST_CUST"
        },
        "old": {
            "route": "home"
        }
      }
    });

    let getGalleryCalled = false;
    this.marketplaceAdapter.getGallery = () => {
      getGalleryCalled = true;
      return mkpGalleryObj();
    };

    this.controller.initializeGalleryView();

    assert.ok(getGalleryCalled, 'initializeGalleryView called getGallery');
    this.owner.destroy('router:main');
  });

  test('send analytics data to marketplace', function(assert) {
    this.sinon = getSinonContext();
    window.MarketplaceManager = function () {
			return {
        postEventToAnalytics: (payload) => {
          return payload;
        }
      }
		};
    const mkpAdapter = this.owner.lookup('service:marketplace-adapter');
    mkpAdapter._initializeMarketplace({});
    const isFuncCalled = this.sinon.stub(mkpAdapter.marketplaceManager, 'postEventToAnalytics');
    this.controller._peformMarketplaceAction({action: "send_analytics_data", analyticsData: {app_name: 'Native App', event: 'install_app'}});
    assert.ok(isFuncCalled.calledOnce, 'When native app is installed, analytics data is sent to marketplace');
  });
});
