import { module, test, skip } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { render, waitFor } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user"; 
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import sinon from "sinon";
import { setupTranslations } from "freshservice/tests/lib/intl";

import CatalogDetail from 'freshservice/tests/pages/components/module-service-request/detail';
import CustomFields from 'freshservice/tests/pages/components/module-service-request/fields';
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';

import SERVICE_ITEMS from "freshservice/mirage/fixtures/service-items";

const TEST_USER = {
  userEmail: 'sample@freshservice.com'
}

const TEST_ACCOUNT = {
  temp_features: ['api_requested_for_lookup']
}

module('Integration | Component | module-service-request/detail | requested-for-lookup', async function (hooks) {
  setupRenderingTest(hooks);
  setupMirage(hooks);
  setupSinonSandbox(hooks);
  setupTranslations(hooks);

  hooks.beforeEach(function () {
    this.store = this.owner.lookup('service:store');
    this.server.loadFixtures('service-items');
    this.server.loadFixtures('requesters');
    this.store.pushPayload({ 'service-items': SERVICE_ITEMS.filter(item => item.id === 10) });

    stubCurrentUser(TEST_USER);
    stubCurrentAccount(TEST_ACCOUNT);
  });

  hooks.afterEach(async function () {
    await this.store.unloadAll();

    this.owner.destroy('service:store');
  });

  async function renderComponent(testInstance, itemId = 10) {
    let model = testInstance.store.peekRecord('service-item', itemId)
    testInstance.set('model', model);

    await render(hbs`
			<div id="new-sr-sidebar"></div>
			<ModuleServiceRequest::Detail 
				@item={{this.model}}
				@onModelSaveCallback={{this.onModelSaveCallback}}
				@wormholeQtyTo="new-sr-sidebar"
				@wormholeBtnsTo="sr-btn-container" />
			<section class="btn-container flex" id="sr-btn-container"></section>
		`);
  }

  // 1.
  skip('it should show requester for field search based on the API Config', async function (assert) {
    let saveCallbackSpy = sinon.spy();
    this.set('onModelSaveCallback', saveCallbackSpy);

    await renderComponent(this);

    await waitFor('[name="service-request[showRequestFor]"]');
    await CatalogDetail.reqInfo.clickReqForCheckbox();
    await FormFields.autocompleteSelectMultiple('requestedFor', 'and', 0);

    await CustomFields.placeReq();

    assert.ok(saveCallbackSpy.calledOnce, 'Service Request Placed');
    assert.equal(saveCallbackSpy.args[0][0].requestedFor.id, '4', 'The Requested For is updated as per the config');
  });

  // 2.
  test('it should not select requester if the requester is not available in FS System', async function (assert) {

    await renderComponent(this);

    await waitFor('[name="service-request[showRequestFor]"]');
    await CatalogDetail.reqInfo.clickReqForCheckbox();
    await FormFields.autocompleteSelectMultiple('requestedFor', 'roh', 0);

    await CustomFields.placeReq();

    assert.equal(CustomFields.errorFields.length, 1, 'No of error fields match');
    assert.equal(CustomFields.errorFields[0].errorFieldName, 'requestedFor', 'requested for email field should throw validation error');
  });
});

