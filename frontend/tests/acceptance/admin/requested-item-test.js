import { module, test } from 'qunit';
import { visit, waitFor } from '@ember/test-helpers';
import { setupApplicationTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import requestedItem from 'freshservice/tests/pages/components/module-tickets/requested-item';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';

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

module('Acceptance | admin | requested-items | preview', function (hooks) {
    setupApplicationTest(hooks);
    setupMirage(hooks);
    setupSinonSandbox(hooks);

    hooks.beforeEach(async function () {
        this.store = this.owner.lookup('service:store');
        this.server.loadFixtures('service-items');
    });

    test('it should not allow to preview the service item if no permission', async function (assert) {
        stubCurrentUser(TEST_USER);
        stubCurrentAccount({...TEST_ACCOUNT, features:[]});

        let queryParams = '?preview=true&lang=ar';
        assert.expect(1);
        try {
            await visit(`/catalog/request-items/1/preview${queryParams}`);
        } catch (e) {
            assert.equal(e.message, 'TransitionAborted');
        }
    })

    test('it should allow to preview the service item', async function (assert) {
        stubCurrentUser(TEST_USER);
        stubCurrentAccount(TEST_ACCOUNT);
        let queryParams = '?preview=true&lang=ar';
        this.sinon = getSinonContext();
        let closeWindowStub = this.sinon.stub(window, "close");

        await visit(`/catalog/request-items/1/preview${queryParams}`);
        await waitFor('.service-request-custom-fields-form');

        assert.ok(requestedItem.placeAddItemRequestBtnDisabled, 'submit btn will be disabled');
        await requestedItem.reqItemCancelBtnClick()
        assert.ok(closeWindowStub.calledOnce, 'when close btn is clicked, window tab should be closed');
    })

});
