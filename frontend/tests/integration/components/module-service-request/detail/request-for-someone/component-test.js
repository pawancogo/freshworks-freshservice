import { assert, module, test } from 'qunit';
import sinon from "sinon";

import { setupRenderingTest } from 'ember-qunit';
import { setupTranslations } from "freshservice/tests/lib/intl";
import { setupMirage } from 'ember-cli-mirage/test-support';
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';

import { render, waitFor } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';

import CatalogDetail from 'freshservice/tests/pages/components/module-service-request/detail';
import SERVICE_ITEMS from 'freshservice/mirage/fixtures/service-items';


const ITEMS = SERVICE_ITEMS.find(item => item.id === 10);

const TEST_USER = {
	userEmail: 'sample@freshservice.com'
}

module('Integration | Component | module-service-request/detail/requester-info', function(hooks) {
  setupRenderingTest(hooks);
  setupMirage(hooks);
  setupTranslations(hooks);
  setupSinonSandbox(hooks);

  hooks.beforeEach(function () {
    this.store = this.owner.lookup('service:store');
		this.server.loadFixtures('service-items');
		this.store.pushPayload({'service-items': ITEMS});
		let model = this.store.peekRecord('service-item', 10);
		this.set('model', model);
		stubCurrentUser(TEST_USER);
  });

  hooks.afterEach(async function() {
		await this.store.unloadAll();

		this.owner.destroy('service:store');
	});

  test('it should validate requested for field', async function(assert) {
		await render(hbs`
			<div id="new-sr-sidebar"></div>
			<ModuleServiceRequest::Detail 
				@item={{this.model}}
        @wormholeQtyTo="new-sr-sidebar"
				@wormholeBtnsTo="sr-btn-container" />
			<section class="btn-container flex" id="sr-btn-container"></section>
		`);

		await CatalogDetail.reqInfo.clickReqForCheckbox();
		assert.ok(CatalogDetail.reqInfo.reqForFieldVisible);
		await CatalogDetail.placeReq();

		await waitFor('.form-field--errors');
		assert.ok(CatalogDetail.errors.reqForErrorVisible, 'Requested For Error Visible');
	});

  test('it should hide the requester for info when unselected', async function() {
    let saveCallbackSpy = sinon.spy();
    this.set('onModelSaveCallback', saveCallbackSpy);

    await render(hbs`
			<div id="new-sr-sidebar"></div>
			<ModuleServiceRequest::Detail 
				@item={{this.model}}
        @onModelSaveCallback={{this.onModelSaveCallback}}
        @wormholeQtyTo="new-sr-sidebar"
				@wormholeBtnsTo="sr-btn-container" />
			<section class="btn-container flex" id="sr-btn-container"></section>
		`);

    await CatalogDetail.reqInfo.clickReqForCheckbox();
    assert.ok(CatalogDetail.reqInfo.reqForFieldVisible);

    await CatalogDetail.reqInfo.clickReqForCheckbox();
		assert.notOk(CatalogDetail.reqInfo.reqForFieldVisible);

    await CatalogDetail.placeReq();
    assert.ok(saveCallbackSpy.calledOnce, 'Able to place request');
  });

});
