import { module, test } from 'qunit';
import { render, triggerEvent, find } from '@ember/test-helpers';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { hbs } from 'ember-cli-htmlbars';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import sinon from "sinon";
import Service from '@ember/service';
import errorResponses from 'freshservice/tests/lib/error-responses';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { HTTP_STATUS_CODES } from 'freshservice/constants/http-status-codes';
import devopsTools from 'freshservice/tests/pages/components/admin/devops-tools';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";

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
        return {
            getApps: () => {}
        };
    }

    getCollections() {
        return {
            apps: self.server.db.marketplaceApps
        }
    }
}

class MockDevpsService extends Service {
    static self;
    constructor() {
        super(...arguments);
        this.devopsApps = self.server.db.marketplaceApps
    }
}

module("Integration | Component | admin | devops-tools", function (hooks) {
    setupRenderingTest(hooks);
    setupMirage(hooks);
    setupTranslations(hooks);
    setupSinonSandbox(hooks);

    hooks.beforeEach(async function () {
        this.owner.unregister('service:marketplaceAdapter');
        MockMarketplaceAdapterService.self = this;
        MockDevpsService.self = this;
        this.owner.register('service:devops', MockDevpsService);
        this.owner.register('service:marketplaceAdapter', MockMarketplaceAdapterService);
				stubCurrentAccount({
					isSingleWsMode: false,
					currentWorkspaceId: 1
				});
    });

    test('should render all the basic app info', async function (assert) {
        assert.expect(7);
        this.server.createList('marketplace-app', 1);
        await render(hbs`<Admin::DevopsTools::List />`);
        assert.equal(devopsTools.landingTitle, this.intl.t("fs.devops.main_title"));
        devopsTools.landingSubTitle.forEach((item, i) => {
            assert.equal(item.content, this.intl.t(`fs.devops.sub_content_${i + 1}`));
        });
        assert.equal(devopsTools.integrationHelpLink, this.intl.t("fs.devops.devops_tool_integrate_page"));
        assert.equal(devopsTools.integrationListTitle, this.intl.t("fs.devops.devops_tools_list_sub_title"));
    })

    test("should be able to trigger install and toggle sidepane by clicking on the first app install btn", async function (assert) {
        this.server.createList('marketplace-app', 1, {configs: null});
        let mkpApp = this.server.db.marketplaceApps[0];
        mkpApp.logoImg = undefined;
        await render(hbs`<Admin::DevopsTools::List @toggleMkpApp={{toggleMkpApp}}/>`);
        await devopsTools.galleryItem(); // clicking card on the first item in the gallery
        assert.ok(devopsTools.isSidePaneVisible);
    });

    test("should be able to call update toggleMkpApp method", async function (assert) {
        const router = this.owner.lookup('service:router');
        this.sinon = getSinonContext();
		this.sinon.stub(router, 'transitionTo');
        this.server.createList('marketplace-app', 1, {configs: null, update_url: 'www.test.com', name: 'azure_devops_connector'});
        const spy = sinon.spy((app, callback) => {
            callback();
        });
        let mkpApp = this.server.db.marketplaceApps[0];
        mkpApp.logoImg = undefined;
        this.set('toggleMkpApp', spy);
        await render(hbs`<Admin::DevopsTools::List @toggleMkpApp={{toggleMkpApp}}/>`);
        await devopsTools.galleryItem(); // clicking card on the first item in the gallery
        assert.ok(router.transitionTo.calledOnce);
    });

    test("should be able to call update toggleMkpApp method in error handling", async function (assert) {
        const router = this.owner.lookup('service:router');
        const failureToastrSpy = spyFlashMessage('danger');
        const ERROR_TYPE = HTTP_STATUS_CODES.InternalServerError;
        const EXPECTED_TOASTR_MSG = this.intl.t('fs.errors.something_went_wrong');
        this.sinon = getSinonContext();
		this.sinon.stub(router, 'transitionTo');
        this.server.createList('marketplace-app', 1, {configs: null, update_url: 'www.test.com', name: 'azure_devops_connector'});
        const spy = sinon.spy((app, callback) => {
            callback();
        });
        this.server.get('/api/_/devops-platform/applications/installed', errorResponses[ERROR_TYPE], +ERROR_TYPE);
        let mkpApp = this.server.db.marketplaceApps[0];
        mkpApp.logoImg = undefined;
        this.set('toggleMkpApp', spy);
        await render(hbs`<Admin::DevopsTools::List @toggleMkpApp={{toggleMkpApp}}/>`);
        await devopsTools.galleryItem(); // clicking card on the first item in the gallery
        assert.ok(
            failureToastrSpy.calledOnceWithExactly(EXPECTED_TOASTR_MSG),
            'Expected failure toastr is shown'
        );
    });

    test("should render all the apps items in the gallery list", async function (assert) {
        await render(hbs`<Admin::DevopsTools::List/>`);
        const noOfApps = this.server.db.marketplaceApps.length;
        assert.equal(noOfApps, devopsTools.galleryAppListCont.objectAt(0).galleryItem.length, "Should render all the items under first category");
    });

    test("rendering new landing page when devops improvement flag is enabled", async function (assert) {
        this.server.createList('marketplace-app', 1, {installed: true, name: 'jira_connector'});
        this.server.createList('marketplace-app', 2, {installed: false});
        let mkpApp = this.server.db.marketplaceApps[0];
        mkpApp.logoImg = undefined;

        stubCurrentAccount({
            isSingleWsMode: false,
            currentWorkspaceId: 1,
            temp_features: ['devops_platform']
        });
        await render(hbs`<Admin::DevopsTools::List @toggleMkpApp={{toggleMkpApp}}/>`);
        assert.ok(devopsTools.isGoToDashboardBtnVisible);
    });

    // Tooltip test cases
    test("should show max recipe tooltip when recipes count is greater than 20", async function (assert) {
        this.server.createList('marketplace-app', 1, {installed: true, name: 'jira_connector'});
        let mkpApp = this.server.db.marketplaceApps[0];
        mkpApp.logoImg = undefined;

        this.server.post('/api/_/devops-platform/applications/details', () => {
            return [
                {
                    installed_application_id: mkpApp.id,
                    name: mkpApp.name,
                    connections_count: 1,
                    recipes_count: 20
                }
            ];
        });

        stubCurrentAccount({
            isSingleWsMode: false,
            currentWorkspaceId: 1,
            temp_features: ['devops_platform']
        });
        await render(hbs`<Admin::DevopsTools::List @toggleMkpApp={{toggleMkpApp}}/>`);
        
        // Find the disabled recipe button and trigger tooltip
        const disabledRecipeBtn = await find('#disabled-create-recipe-0');
        assert.ok(disabledRecipeBtn, 'Disabled recipe button should be present');
        
        await triggerEvent(disabledRecipeBtn, 'mouseenter');
        
        // Check tooltip content
        const tippyInstance = document.querySelector('.tippy-box');
        assert.ok(tippyInstance, 'Tooltip should be shown');
        assert.equal(
            tippyInstance.querySelector('.tippy-content').textContent.trim(),
            this.intl.t('fs.devops.reached_max_recipe', { limit: 20 }),
            'Tooltip should show max recipe limit message'
        );

        this.server.post('/api/_/devops-platform/applications/details', () => {
            return [
                {
                    installed_application_id: mkpApp.id,
                    name: mkpApp.name,
                    connections_count: 0,
                    recipes_count: 0,
                }
            ];
        });

        await render(hbs`<Admin::DevopsTools::List @toggleMkpApp={{toggleMkpApp}}/>`);
        const disabledRecipeBtnWithoutConnection = await find('#disabled-create-recipe-0');
        assert.ok(disabledRecipeBtnWithoutConnection, 'Disabled recipe button should be present');
        await triggerEvent(disabledRecipeBtnWithoutConnection, 'mouseenter');

        const tippyInstanceWithoutConnection = document.querySelector('.tippy-box');
        assert.ok(tippyInstanceWithoutConnection, 'Tooltip should be shown');
        assert.equal(
            tippyInstanceWithoutConnection.querySelector('.tippy-content').textContent.trim(),
            this.intl.t('fs.devops.create_recipe_empty_connection_tooltip'),
            'Tooltip should show empty connection message'
        );

        this.server.post('/api/_/devops-platform/applications/details', () => {
            return [
                {
                    installed_application_id: mkpApp.id,
                    name: mkpApp.name,
                    connections_count: 10,
                    recipes_count: 0,
                }
            ];
        });

        await render(hbs`<Admin::DevopsTools::List @toggleMkpApp={{toggleMkpApp}}/>`);
        const disabledConnectionBtn = await find('#disabled-create-connection');
        assert.ok(disabledConnectionBtn, 'Disabled connection button should be present');
        await triggerEvent(disabledConnectionBtn, 'mouseenter');

        const tippyInstanceWithConnectionLimit = document.querySelector('.tippy-box');
        assert.ok(tippyInstanceWithConnectionLimit, 'Tooltip should be shown');
        assert.equal(
            tippyInstanceWithConnectionLimit.querySelector('.tippy-content').textContent.trim(),
            this.intl.t('fs.devops.reached_max'),
            'Tooltip should show max connection limit message'
        );
    });
});
