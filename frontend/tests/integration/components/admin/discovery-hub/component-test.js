import { module, test } from 'qunit';
import { render } from '@ember/test-helpers';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { hbs } from 'ember-cli-htmlbars';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { setupWindowMock } from 'ember-window-mock';
import { getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import Service from '@ember/service';
import discoveryHub from 'freshservice/tests/pages/components/admin/discovery-hub';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';

class MockMarketplaceAdapterService extends Service {
	marketplaceManager;
	static self;

	constructor() {
		super(...arguments);
		this.marketplaceManager = {
			getCollections: this.getCollections,
		};
	}

	initializeMarketplaceManager() {
		return;
	}

	getCollections() {
		return {
			apps: self.server.db.marketplaceApps,
		};
	}
}


const renderComponent = () => render(hbs `<div class="header-page-title-container"></div><Admin::DiscoveryHub @currentStep={{this.currentStep}} @isLoadingFrame = {{this.isLoadingFrame}} @toggleMkpApp	=	{{this.toggleMkpApp}} /> `);

module('Integration | Component | admin | discovery-hub', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);
	setupWindowMock(hooks);

	let sinon;

	hooks.beforeEach(async function () {
		sinon = getSinonContext();
		this.intl = this.owner.lookup('service:intl');
		this.server.createList('marketplace-app', 10);
		MockMarketplaceAdapterService.self = this;
		this.owner.register(
			'service:marketplaceAdapter',
			MockMarketplaceAdapterService
		);
		const toggleMkpApp = sinon.spy();
		let mkpApp = this.server.db.marketplaceApps[0];
		mkpApp.logoImg = undefined;
		this.set('toggleMkpApp', toggleMkpApp);
		this.set('isLoadingFrame', false);
		this.set('currentStep', 0);
	});

	hooks.afterEach(async function() {
		this.owner.unregister('service:marketplaceAdapter');
	});

	test('should display the correct CTA for existing itam advanced user', async function (assert) {
		stubCurrentAccount({
			isSingleWsMode: false,
			currentWorkspaceId: 1,
			temp_features: ['itam_advanced']
		});
		await renderComponent();
		assert.equal(discoveryHub.advancedCardConfigureBtnTxt, this.intl.t('fs.discovery_hub.take_me_there'), 'should display take me there for existing advanced customeer');
		await discoveryHub.advancedCardConfigureBtn();
		assert.ok(discoveryHub.stepsToConfigure.isVisible, 'steps to configure modal is visible');
		assert.ok(discoveryHub.stepsToConfigure.stepperProgress.objectAt(3).isCurrentInProgressStep, 'should jump to the last step');
	});


	test('should display the correct CTA for new itam customer', async function (assert) {
		const windowOpenStub = sinon.stub(window, 'open');
		const failureToastrSpy = spyFlashMessage('danger');
		stubCurrentAccount({
			isSingleWsMode: false,
			currentWorkspaceId: 1,
			subscription: { account_in_trail: true }
		});
		await renderComponent();
		assert.equal(discoveryHub.advancedCardConfigureBtnTxt, this.intl.t('fs.discovery_hub.advanced.steps_to_configure'), 'should display steps to configure trial for new itam customer');
		await discoveryHub.advancedCardConfigureBtn();
		assert.ok(discoveryHub.stepsToConfigure.isVisible, 'steps to configure modal is visible');
		assert.ok(discoveryHub.stepsToConfigure.stepperProgress.objectAt(0).isCurrentInProgressStep, 'should display the first stepper');

		// download first option which is available
		await FormFields.selectSingleByClassName('.select-platform-dropdown', 1);
		await discoveryHub.stepsToConfigure.download();
		assert.ok(windowOpenStub.calledOnce, 'Download is triggered in new tab');

		// should throw an error - since option 2 is not available
		await FormFields.selectSingleByClassName('.select-platform-dropdown', 2);
		await discoveryHub.stepsToConfigure.download();
		assert.ok(failureToastrSpy.calledWith(this.intl.t('fs.discovery_hub.steps_configure.unable_to_download')), 'Unable to download option not available');

		await discoveryHub.stepsToConfigure.nextPage();
		await discoveryHub.stepsToConfigure.nextPage();
		await discoveryHub.stepsToConfigure.prevPage();
		
		assert.ok(discoveryHub.stepsToConfigure.stepperProgress.objectAt(1).isCurrentCompletedStep, 'should display the second stepper');
		
		// download license key
		await discoveryHub.stepsToConfigure.download();
		assert.ok(failureToastrSpy.calledWith(this.intl.t('fs.discovery_hub.steps_configure.unable_to_download')), 'Unable to download license key');

		await discoveryHub.stepsToConfigure.close();
		await discoveryHub.advancedCardConfigureBtn();
		assert.ok(discoveryHub.stepsToConfigure.stepperProgress.objectAt(0).isCurrentInProgressStep, 'should display the first stepper after opening the modal again');
	});

	test('should be able to download license key', async function(assert) {
		stubCurrentAccount({
			isSingleWsMode: false,
			currentWorkspaceId: 1,
			subscription: { account_in_trail: true }
		});
		this.server.get('/api/_/cmdb/device42/proxy/download', sinon.stub().returns(({
			lic_key: 'license_key'
		})));
		await renderComponent();
		await discoveryHub.advancedCardConfigureBtn();
		await discoveryHub.stepsToConfigure.nextPage();
		const downloadLicKeyClickSpy = sinon.stub(document.getElementById('download-lic-key'), 'click');
		await discoveryHub.stepsToConfigure.download();
		assert.ok(downloadLicKeyClickSpy.calledOnce, 'download is triggered for license');
	});

	test('should display only connect with specialist for basic customer', async function (assert) {
		const getInTouchSpy = sinon.spy();
		const failureToastrSpy = spyFlashMessage('danger');
		this.server.post('/api/_/cmdb/device42/proxy/get-in-touch', getInTouchSpy);

		stubCurrentAccount({
			isSingleWsMode: false,
			currentWorkspaceId: 1,
			subscription: { account_in_trail: false }
		});
		await renderComponent();
		assert.equal(discoveryHub.advancedCardConfigureBtnTxt, this.intl.t('fs.discovery_hub.advanced.connect_specialist'), 'should display connect with specialist for basic customer');
		await discoveryHub.advancedCardConfigureBtn();
		assert.ok(discoveryHub.getInTouch.isVisible, 'should display get in touch modal on connect with specialist');
		await discoveryHub.getInTouch.fillData('Can you help me configure D42');
		await discoveryHub.getInTouch.submitResponse();
		assert.ok(getInTouchSpy.calledOnce, 'API call should be triggered');

		this.server.post('/api/_/cmdb/device42/proxy/get-in-touch', sinon.stub().throws(new Error('Something went wrong')));
		await discoveryHub.advancedCardConfigureBtn();
		await discoveryHub.getInTouch.fillData('Can you help me configure D42');
		await discoveryHub.getInTouch.submitResponse();
		assert.ok(failureToastrSpy.calledWith(this.intl.t('fs.discovery_hub.unable_to_reach')), 'Expected failure toastr is shown');
	});

	test('should not display tags in plan cards for hybrid customer', async function (assert) {
		stubCurrentAccount({
			isSingleWsMode: false,
			currentWorkspaceId: 1,
			subscription: { account_in_trail: false },
			temp_features: ['itam_hybrid_discovery']
		});
		await renderComponent();
		assert.notOk(discoveryHub.isBasicCardBadgeVisible, 'should not display tag in basic card');
		assert.notOk(discoveryHub.isAdvancedCardBadgeVisible, 'should not display tag in advanced card');
	});

	test('should throw appropriate error toastrs on API errors', async function (assert) {
		const failureToastrSpy = spyFlashMessage('danger');
		stubCurrentAccount({
			isSingleWsMode: false,
			currentWorkspaceId: 1,
			subscription: { account_in_trail: true }
		});
		this.server.get('/api/_/cmdb/device42/proxy/download', sinon.stub().throws(new Error('Something went wrong')));
		await renderComponent();
		await discoveryHub.advancedCardConfigureBtn();
		await FormFields.selectSingleByClassName('.select-platform-dropdown', 1);
		await discoveryHub.stepsToConfigure.download();
		assert.ok(failureToastrSpy.calledWith(this.intl.t('fs.errors.something_went_wrong')),'Expected failure toastr is shown');
	});

	test('should be able to load category on tab navigation', async function (assert) {
		stubCurrentAccount({
			isSingleWsMode: false,
			currentWorkspaceId: 1,
			subscription: { account_in_trail: true }
		});
		await renderComponent();
		const marketplaceService = this.owner.lookup('service:marketplaceAdapter');
		const getCollectionStub = sinon.stub(marketplaceService.marketplaceManager, 'getCollections');
		getCollectionStub.returns({ apps: this.server.db.marketplaceApps });
		await discoveryHub.navToCloudDiscoveryTab();
		await discoveryHub.navTosaasDiscoveryTab();
		assert.equal(getCollectionStub.callCount, 3, 'API call should be triggered only three times');
	});

	test('should be able to jump to a prev completed step', async function(assert) {
		stubCurrentAccount({
			isSingleWsMode: false,
			currentWorkspaceId: 1,
			subscription: { account_in_trail: true }
		});
		await renderComponent();
		await discoveryHub.advancedCardConfigureBtn();
		assert.ok(discoveryHub.stepsToConfigure.isVisible, 'steps to configure modal is visible');
		assert.ok(discoveryHub.stepsToConfigure.stepperProgress.objectAt(0).isCurrentInProgressStep, 'should display the first stepper');
		await discoveryHub.stepsToConfigure.stepperProgress.objectAt(1).clickOn();
		await discoveryHub.stepsToConfigure.nextPage();
		await discoveryHub.stepsToConfigure.nextPage();
		await discoveryHub.stepsToConfigure.nextPage();
		await discoveryHub.stepsToConfigure.stepperProgress.objectAt(1).clickOn();
		assert.equal(discoveryHub.stepsToConfigure.textStepperTitle, this.intl.t('fs.discovery_hub.steps_configure.get_license.name') ,'should be able to jump to the second stepper');
	})
});
