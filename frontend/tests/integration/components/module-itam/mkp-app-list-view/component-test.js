import { module, test } from 'qunit';
import { render } from '@ember/test-helpers';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { hbs } from 'ember-cli-htmlbars';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupWindowMock } from 'ember-window-mock';
import { getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import Service from '@ember/service';
import MkpAppListView from 'freshservice/tests/pages/components/module-itam/mkp-app-list-view';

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


const renderComponent = () => render(hbs `
    <ModuleItam::Common::MkpAppListView
        @mkpApps		=	{{this.mkpApps}}
        @isLoadingFrame =	{{false}}
        @toggleMkpApp	=	{{this.toggleMkpApp}}
        @descLimit		=	{{100}} />`
);

module('Integration | Component | module-itam | mkp-app-list-view', function (hooks) {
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
        this.set('isLoadingFrame', false);
	});

	hooks.afterEach(async function() {
		this.owner.unregister('service:marketplaceAdapter');
	});

    test('should be able to open a marketplace app in sidepane if update_url is not present', async function (assert) {
        const toggleMkpApp = sinon.spy();
		let mkpApp = this.server.db.marketplaceApps[0];
		mkpApp.logoImg = undefined;
        this.set('mkpApps', this.server.db.marketplaceApps);
		this.set('toggleMkpApp', toggleMkpApp);

        await renderComponent();
        await MkpAppListView.installBtn();
        assert.ok(MkpAppListView.isSidePaneVisible, 'Side pane should be visible on install');
    });


    test('should be able to call toggleMkpApp in marketplace if update_url is present', async function (assert) {
        const toggleMkpAppStub = sinon.stub().callsFake((_, onAppInstall) => {
            // Simulate the returned function from toggleMkpApp
            return onAppInstall();
        })
        this.set('toggleMkpApp', toggleMkpAppStub);
		let mkpApp = this.server.db.marketplaceApps[0];
        mkpApp.update_url = true;
		mkpApp.logoImg = undefined;
        this.set('mkpApps', this.server.db.marketplaceApps);

        await renderComponent();
        await MkpAppListView.installBtn();
        assert.ok(toggleMkpAppStub.calledOnce);
    });
});

