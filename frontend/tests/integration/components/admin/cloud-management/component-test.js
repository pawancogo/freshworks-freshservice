import { module, test } from 'qunit';
import { render } from "@ember/test-helpers";
import { setupRenderingTest } from "ember-qunit";
import { setupMirage } from "ember-cli-mirage/test-support";
import { hbs } from "ember-cli-htmlbars";
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import sinon from "sinon";
import Service from '@ember/service';
import cloudManagement from 'freshservice/tests/pages/components/admin/cloud-management';

class MockMarketplaceAdapterService extends Service {
    marketplaceManager;
    static self;

    constructor() {
        super(...arguments);
        this.marketplaceManager = {
            getCollections: this.getCollections
        }
    }

    initializeMarketplaceManager() {
        return;
    }

    getCollections() {
        return {
            apps: self.server.db.marketplaceApps
        }
    }
}

module("Integration | Component | admin | cloud-management", function(hooks) {
    setupRenderingTest(hooks);
    setupMirage(hooks);
    setupTranslations(hooks);
    setupSinonSandbox(hooks);

    hooks.beforeEach(async function () {
		stubCurrentAccount({
			isSingleWsMode: false,
			currentWorkspaceId: 1
		});
        this.server.createList('marketplace-app', 10);
        this.owner.unregister('service:marketplaceAdapter');
        MockMarketplaceAdapterService.self = this;
        this.owner.register('service:marketplaceAdapter', MockMarketplaceAdapterService);
    });

    test("should be able to trigger install and toggle sidepane by clicking on the first app install btn", async function (assert) {
        const spy = sinon.spy();
        let mkpApp = this.server.db.marketplaceApps[0];
        mkpApp.logoImg = undefined;
        this.set('toggleMkpApp', (app, callback) => {
            spy(app);
            callback();
        });
        await render(hbs`<Admin::CloudManagement @toggleMkpApp={{toggleMkpApp}}/>`);
        await cloudManagement.installBtn(); // clicking install button on the first item in the gallery
        assert.ok(spy.calledOnceWith({ ...mkpApp, installed: true, enabled: true }), "Marketplace toggle app called");
        assert.ok(cloudManagement.isSidePaneVisible, "Sidepane should be visible");
    });

    test("should render all the apps items in the gallery list", async function (assert) {
        await render(hbs`<Admin::CloudManagement/>`);
        const noOfApps = this.server.db.marketplaceApps.length;
        assert.equal(noOfApps, cloudManagement.galleryAppListCont.objectAt(0).galleryItem.length, "Should render all the items under first category");
        assert.equal(noOfApps, cloudManagement.galleryAppListCont.objectAt(1).galleryItem.length, "Should render all the items under second category");
    });
})
