import { module, test } from "qunit";
import { setupTest } from "ember-qunit";
import ENV from "freshservice/config/environment";
import sinon from 'sinon';
import Service from '@ember/service';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';

const dataApi = Service.extend({
  getData(attribute, page, context) {
    if(attribute === 'domainName') return { module: page, field: attribute, displayId: context };
    else return {error: 'not a valid attribute'};
  }
});

const interfaceApi = Service.extend({
  hideElement(options, page) { // eslint-disable-line
    return Promise.resolve({message:'ok'});
  },
  showElement(options, page) { // eslint-disable-line
    return Promise.reject({error: 'error'});
  },

  showNotify() {
    return { error: 'Something went wrong' };
  },

  defaultApps() {
    return { message: 'resolved' };
  }
});

const intl = Service.extend({
  t(input) {
    if(input === 'fs.marketplace.errors.invalidModule') return 'invalidModule';
    if(input === 'fs.marketplace.errors.invalidAttr') return 'invalidAttribute';
  }
});

module("Unit | Service | Marketplace", function (hooks) {
  setupTest(hooks);

  hooks.beforeEach(function(){
    this.service = this.owner.lookup('service:marketplace-adapter');
  });

  // Replace this with your real tests.
  test('it exists', function (assert) {
    assert.ok(this.service);
  });

  test('get Domain for dev', function (assert) {
    let service = this.owner.lookup('service:marketplace-adapter');
    ENV.environment = 'development';
    assert.equal(service.domain, `http://${service.currentAccount.full_domain}:4000`);
    ENV.environment = 'test';
  });

  test('get Domain for prod', function (assert) {
    let service = this.owner.lookup('service:marketplace-adapter');

    assert.equal(service.domain, `https://${service.currentAccount.full_domain}`)
  });

  test('Inject freshparent', function (assert) {
    assert.equal(this.service._injectFreshParent() instanceof Promise, true)
  });

  test('On _onScriptLoadError', function (assert) {
    let errorLogged = {}
    let logger = sinon.stub(window.console, 'log');
    this.service._onScriptLoadError(errorLogged);
    assert.ok(logger.calledOnce);
    logger.restore();
  });

  test('On _initializeMarketplace error', function (assert) {
    window.MarketplaceManager = () => {
      throw new Error();
    };
    this.service._initializeMarketplace({});
    assert.equal(this.service.isMarketplaceScriptInitialized, false);
  });

  test('On _initializeMarketplace success', function (assert) {
    window.MarketplaceManager = function () { };
    this.service._initializeMarketplace({});
    let apps = [];
    this.service.marketplaceManager = {
      getApps: () => apps
    };
    assert.equal(this.service.isMarketplaceScriptInitialized, true);
  });

  test('_initializeMarketplace sets workspaceIds in adapter when workspace level app installation flag is enabled', function (assert) {
    window.MarketplaceManager = function (mkpAdapter) {
      this.adapter = mkpAdapter;
    };
    stubCurrentAccount({ workspace_level_app_installation_enabled: true });
    stubCurrentUser({ workspaceIds: [4, 5, 6] });
    let markerplaceManager = this.service._initializeMarketplace({});
    assert.deepEqual(markerplaceManager.adapter.workspaceIds, [4, 5, 6]);
  });

  test('_initializeMarketplace sets workspaceIds in adapter as empty array when workspace level app installation flag is enabled and workspaceIds is not present for current user', function (assert) {
    window.MarketplaceManager = function (mkpAdapter) {
      this.adapter = mkpAdapter;
    };
    stubCurrentAccount({ workspace_level_app_installation_enabled: true });
    let markerplaceManager = this.service._initializeMarketplace({});
    assert.deepEqual(markerplaceManager.adapter.workspaceIds, []);
  });

  test('_initializeMarketplace does not set workspaceIds in adapter when workspace level app installation flag is disabled', function (assert) {
    window.MarketplaceManager = function (mkpAdapter) {
      this.adapter = mkpAdapter;
    };
    stubCurrentAccount({ workspace_level_app_installation_enabled: false });
    stubCurrentUser({ workspaceIds: [4, 5, 6] });
    let markerplaceManager = this.service._initializeMarketplace({});
    assert.equal(markerplaceManager.adapter.workspaceIds, undefined);
  });

  test('On getApps', function (assert) {
    let apps = [];
    this.service.marketplaceManager = {
      getApps: () => apps
    };
    assert.equal(this.service.getApps(), apps);
  });

  test('On get Gallery Method', function (assert) {
    let galleryParams = '';
    this.service.marketplaceManager = {
      getGallery: (params) => galleryParams = params
    };
    this.service.getGallery()
    assert.equal(galleryParams.initialRoute, 'installed_apps');
  });

  test('On initializeFreshParent Method', function (assert) {
    let logger = sinon.stub(window.console, 'log');
    this.service._injectFreshParent = () => Promise.reject({});

    this.service.initializeFreshParent().then(() => {
      assert.ok(logger.calledOnce);
      logger.restore();
    });

  });

  test('On initializeMarketplaceManager', function (assert) {
    window.marketplaceUniqueManager = {};
    window.MarketplaceManager = function () { };
    this.service.initializeMarketplaceManager({
      page: 'ticket'
    }).then((res) => { // eslint-disable-line
      assert.equal(this.service.isMarketplaceScriptInitialized, true);
    });
  });

  test('On publishEvent method', function (assert) {
    this.service.marketplaceManager = {
      trigger: (event) => event
    };
    let event = {};
    let res = this.service.publishEvent(event);
    assert.equal(event, res);
  });

  test('On triggerAction method', function (assert) {
    this.service.triggerAction('ticket', 'hide', { field: 'priority' });
    assert.equal(this.service.interfaceFormProperties['ticket']['priority-hidden'], true);
    this.service.triggerAction('ticket', 'setValue', { field: 'forward', subField: 'from', fieldValue: 'dummy' });
    assert.equal(this.service.interfaceFormProperties['ticket']['forward-from-value'], 'dummy');
    this.service.triggerAction('ticket', 'setOptions', { field: 'priority', fieldValue: '1' });
    assert.equal(this.service.interfaceFormProperties['ticket']['priority-setOption'], '1');
    this.service.triggerAction('ticket', 'disable', { field: 'ticketCreateOption', fieldValue: 'dummy' });
    assert.equal(this.service.interfaceFormProperties['ticket']['ticketCreateOption-editable'], 'dummy');
  });

  test('On dataService method', function (assert) {
    this.owner.register('service:marketplace-data-api', dataApi);
    this.service.pageContext = { context: 1, page: 'ticket' };
    let res = this.service._dataService('domainName');
    res.then(data => {
      assert.equal(data.module, 'ticket');
      assert.equal(data.field, 'domainName');
    });
    res = this.service._dataService('dummy');
    res.catch(err =>{
      assert.equal(err.message, 'not a valid attribute');
    });
  });

  test('On interfaceService method', async function (assert){
    this.owner.register('service:marketplace-interface-api', interfaceApi);
    this.owner.register('service:intl', intl);
    this.service.pageContext = {page:'dummy'};
    let res = {};
    await this.service._interfaceService({}).catch(err => res=err);
    assert.equal(res.error, 'invalidModule');
    this.service.pageContext = {page:'ticket'};
    await this.service._interfaceService({method:'dummy'}).catch(err => res=err);
    assert.equal(res.error, 'invalidAttribute');
    await this.service._interfaceService({method: 'hideElement'}).then(data => res=data);
    assert.equal(res.message, 'ok');
    await this.service._interfaceService({method: 'showElement'}).catch(err => res=err);
    assert.equal(res.error, 'error');
    let result = await this.service._interfaceService({method: 'hideAssociateAssetOption'});
    assert.equal(JSON.stringify(result), JSON.stringify({}));
    await this.service._interfaceService({method: 'showNotify'}).catch(data => res=data);
    assert.equal(res.error, 'Something went wrong');
    await this.service._interfaceService({method: 'defaultApps'}).then(data => res=data);
    assert.equal(res.message, 'resolved');
  });

  test('On clearMkpAdaterProperties method', function (assert) {
    this.service.pageContext = { context: 1, page: 'ticket' };
    this.service.clearMkpAdaterProperties();
    assert.equal(this.service.pageContext, null);
  });

  test('On getMarketplaceSku method with d42 flag disabled for ITSM Accounts', function (assert) {
    stubCurrentAccount({ 
      cloudType: { name: 'itsm' },
      hasTempFeature: () => false 
    });
    assert.equal(this.service.getMarketplaceSku(), 'freshservice_itsm');
  });

  test('On getMarketplaceSku method with d42 flag disabled for MSP Accounts', function (assert) {
    stubCurrentAccount({ 
      cloudType: { name: 'msp' },
      hasTempFeature: () => false 
    });
    assert.equal(this.service.getMarketplaceSku(), 'freshservice_msp');
  });

  test('On getMarketplaceSku method with d42 flag enabled for ITSM Accounts', function (assert) {
    stubCurrentAccount({ 
      cloudType: { name: 'itsm' },
      hasTempFeature: (feature) => feature === 'itam_powered_from_device42' 
    }); 
    assert.equal(this.service.getMarketplaceSku(), 'freshservice_itsm_d42');
  });

  test('On getMarketplaceSku method with d42 flag enabled for MSP Accounts', function (assert) {
    stubCurrentAccount({ 
      cloudType: { name: 'msp' },
      hasTempFeature: (feature) => feature === 'itam_powered_from_device42' 
    });
    assert.equal(this.service.getMarketplaceSku(), 'freshservice_msp');
  });
  test('On getMarketplaceSku method with d42 flag enabled for ESM Accounts', function (assert) {
    stubCurrentAccount({ 
      cloudType: { name: 'esm' },
      hasTempFeature: (feature) => feature === 'itam_powered_from_device42' 
    });
    assert.equal(this.service.getMarketplaceSku(), 'freshservice_esm');
  });
  test('On getMarketplaceSku method with d42 flag disabled for ESM Accounts', function (assert) {
    stubCurrentAccount({ 
      cloudType: { name: 'esm' },
      hasTempFeature: () => false 
    });
    assert.equal(this.service.getMarketplaceSku(), 'freshservice_esm');
  });
});

