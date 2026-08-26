import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setProperties } from '@ember/object';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import SERVICE_ITEMS from "freshservice/mirage/fixtures/service-items";
import spyFlashMessage from "freshservice/tests/lib/spy-flash-message";
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { setupTranslations } from "freshservice/tests/lib/intl";

const TEST_USER = {
    privileges: ['edit_service_catalog'],
    userData: {
        privileged_workspaces: { edit_service_catalog: [8, 11, 9, 12, 23] }
    }
};

const TEST_ACCOUNT = {
    isMultiWorkspaceMode: true,
    features: ['service_catalog'],
    currentWorkspaceId: 8
};

module('Unit | Route | catalog/request-items/preview', function (hooks) {
    setupTest(hooks);
    setupMirage(hooks);
    setupSinonSandbox(hooks);
    setupTranslations(hooks)

    hooks.beforeEach(function () {
        setProperties(this, {
            route: this.owner.lookup('route:catalog/request-items/preview')
        });
        stubCurrentUser(TEST_USER);
        this.server.loadFixtures('service-items');
        this.sinon = getSinonContext();
        stubCurrentAccount(TEST_ACCOUNT)
    });

    test('it should show the proper item name when user try to access the page', async function (assert) {
        const params = { item_id: 1, preview: true, lang: 'ar' };
        const model = await this.route.model(params);
        const serviceItem = SERVICE_ITEMS.find(item => item.id === 1);
        assert.equal(model.item.name, serviceItem.name, "service item name should match for preview");
    });

    test('handle error if user try to access random item id', async function (assert) {
        let failureToastrSpy = spyFlashMessage("danger");
        let params = { item_id: 155555, preview: true, lang: 'ar' };
        let EXPECTED_TOASTR_MSG = this.intl.t("fs.errors.something_went_wrong");

        await this.route.model(params);
        assert.ok(failureToastrSpy.calledWith(EXPECTED_TOASTR_MSG), "Expected failure toastr is shown");
    });

});
