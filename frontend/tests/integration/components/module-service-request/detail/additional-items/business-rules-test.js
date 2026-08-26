import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { waitFor } from '@ember/test-helpers';

import CatalogDetail from 'freshservice/tests/pages/components/module-service-request/detail';
import CustomFields from 'freshservice/tests/pages/components/module-service-request/fields';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { decodeJWT }  from 'freshservice/tests/helpers/decode-jwt';
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import sinon from 'sinon';

import SERVICE_ITEMS from 'freshservice/mirage/fixtures/service-items';
import { setupTranslations } from 'freshservice/tests/lib/intl';

const additionalItemsPO = CatalogDetail.additionalItems;

const ITEMS = {
	BR_BUNDLE_KIT	: 73,
	NO_CUSTOM_FIELD_KIT: 4
}

const FILTERED_ITEMS = SERVICE_ITEMS.filter(item => Object.values(ITEMS).includes(item.id));

module('Integration | Component | module-service-request| detail | Addn Items - Business rules', async function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(function () {
		this.store = this.owner.lookup('service:store');
		this.server.loadFixtures('service-items');
		this.store.pushPayload({'service-items': FILTERED_ITEMS});

		const TEST_ACCOUNT = {
			features: ['business_rules'],
			temp_features: ['itsm_sr_item_attachment']
		};
		stubCurrentAccount(TEST_ACCOUNT);
	});

	hooks.afterEach(async function() {
		await this.store.unloadAll();

		this.owner.destroy('service:store');
		this.owner.destroy('service:current-account');
	});

	async function renderComponent(testInstance, itemId = 73) {
		let model = testInstance.store.peekRecord('service-item', itemId);
		testInstance.set('model', model);

		await render(hbs`
			<div id='new-sr-sidebar'></div>
			<ModuleServiceRequest::Detail
				@item={{this.model}}
				@onModelSaveCallback={{this.onModelSaveCallback}}
				@wormholeQtyTo='new-sr-sidebar'
				@wormholeBtnsTo='sr-btn-container' />
			<section class='btn-container flex' id='sr-btn-container'></section>
		`);
	}

    //1
    test('BR on Bundle Item - Mandating/Disabling/Hiding addn items', async function (assert) {
        await renderComponent(this);

        assert.ok(additionalItemsPO.items.length === 4, 'No of visible additional items are 4');
        assert.ok(additionalItemsPO.hiddenItems.length === 0, 'No of hidden additional items on load is 0');

        assert.ok(CustomFields.AICCChildItemVisible, 'Adobe Illustrator CC is visible');
        assert.ok(CustomFields.AIChildItemVisible, 'Adobe Indesign is visible');
        assert.ok(CustomFields.APCSChildItemVisible, 'Adobe Photoshop CS6 is visible');
        assert.ok(CustomFields.APPChildItemVisible, 'Adobe Premiere Pro CC is visible');

        assert.notOk(CustomFields.AICCChildItemIsChecked, 'Adobe Illustrator CC is not checked');
        assert.notOk(CustomFields.AIChildItemIsChecked, 'Adobe Indesign is not checked');
        assert.notOk(CustomFields.APPChildItemIsChecked, 'Adobe Premiere Pro is not checked');

        assert.notOk(CustomFields.AICCChildItemIsDisabled, 'Adobe Illustrator CC checkbox is not disabled');
        assert.notOk(CustomFields.AIChildItemIsDisabled, 'Adobe Indesign checkbox is not disabled');
        assert.notOk(CustomFields.APPChildItemIsDisabled, 'Adobe Premiere Pro checkbox is not disabled');

        await CustomFields.fillBrBundleQty(3);//tests if quantity component works fine on filling the input field directly

        assert.ok(additionalItemsPO.hiddenItems.length === 1, 'No of hidden additional items after BR is 1');

        assert.ok(CustomFields.AICCChildItemVisible, 'Adobe Illustrator CC is visible');
        assert.ok(CustomFields.AIChildItemVisible, 'Adobe Indesign is visible');
        assert.notOk(CustomFields.APCSChildItemVisible, 'Adobe Photoshop CS6 is not visible');
        assert.ok(CustomFields.APPChildItemVisible, 'Adobe Premiere Pro CC is visible');

        assert.ok(CustomFields.AICCChildItemIsChecked, 'Adobe Illustrator CC is checked');
        assert.ok(CustomFields.AIChildItemIsChecked, 'Adobe Indesign is checked');
        assert.notOk(CustomFields.APPChildItemIsChecked, 'Adobe Premiere Pro is not checked');

        assert.ok(CustomFields.AICCChildItemIsDisabled, 'Adobe Illustrator CC checkbox is not disabled');
        assert.ok(CustomFields.AIChildItemIsDisabled, 'Adobe Indesign is checkbox is not disabled');
        assert.ok(CustomFields.APPChildItemIsDisabled, 'Adobe Premiere Pro is disabled');
    });

    //2
    test('BR on Bundle Item - Copy child triggering child BR', async function (assert) {
        await renderComponent(this);

        await CustomFields.ChildAIExpand();
        await CustomFields.ChildAICheckboxClick();

        await waitFor('[data-test-id="child-item-accordion-item-74"] .custom-fields');

        assert.notOk(CustomFields.ChildAICstmChckboxChecked, 'Child item custom checkbox is not checked on load');
        assert.ok(CustomFields.ChildAICstmTxtFieldIsVisible, 'Child item custom text box field is visible');

        await CustomFields.toggleSRParentChckBox();

        assert.ok(CustomFields.ChildAICstmChckboxChecked, 'Child item custom checkbox is checked via copy fields from parent');
        assert.notOk(CustomFields.ChildAICstmTxtFieldIsVisible, 'Child item custom text box field is hidden due to child BR');
    });

    //3
    test('BR on Bundle Item - child BR excludes work as indented', async function (assert) {
        const CURRENT_USER = {
			userName: 'Support',
			userEmail: 'sample@freshservice.com',
			language: 'en'
		};

		stubCurrentUser(CURRENT_USER);
		let saveCallbackSpy = sinon.spy();
    	this.set('onModelSaveCallback', saveCallbackSpy);

        await renderComponent(this);

        await CustomFields.ChildAIExpand();
        await CustomFields.ChildAICheckboxClick();

        await waitFor('[data-test-id="child-item-accordion-item-74"] .custom-fields');

        assert.ok(CustomFields.ChildAICstmTxtFieldIsVisible, 'Child item custom text box field is visible on load');
        assert.ok(CustomFields.ChildAICstmTxtFieldIsMandatory, 'Child item custom text box field is mandatory on load');

        await CustomFields.toggleChildAIChckBox();

        assert.notOk(CustomFields.ChildAICstmTxtFieldIsVisible, 'Child item custom text box field is hidden due to child BR');

        let BRExcludesToken = '';
		this.server.post('/api/_/catalog/service-items/:id/place-request', (schema, request) => {
			BRExcludesToken = JSON.parse(request.requestBody).br_validation_excludes;
			let response = {
				service_request: {}
			};
			response.service_request.id = 30;
			return response
		});
        await FormFields.selectSingle('sr_adobe_custom_dropdown', 0);//Selecting mandatory field
        await CatalogDetail.placeReq();

        let BR_excludes_obj = await decodeJWT(BRExcludesToken);
		assert.ok(BR_excludes_obj[74].optional.includes('cf_adobe_indesign_custom_text_1'), 'child item text field is excluded from being mandated during save');
    });

    //4
    test('BR on Bundle Item - child BR set/remove options of lookup fields', async function (assert) {
        await renderComponent(this);

        await CustomFields.ChildAIExpand();
        await CustomFields.ChildAICheckboxClick();

        await waitFor('[data-test-id="child-item-accordion-item-74"] .custom-fields');

        //single dropdown - lookup
		assert.ok(await FormFields.checkIfOptionExists('sr_department_lookup_dd', 'Customer Support', 'Customer'), 'Customer Support exists under dept lookup dd on load');
        assert.ok(await FormFields.checkIfOptionExists('sr_department_lookup_dd', 'HR', 'HR'), 'HR Team exists under dept lookup dd on load');

        //multi dropdown - lookup
		assert.ok(await FormFields.checkIfOptionExists('sr_location_lookup_multi_dropdown', 'China'), 'China exists under location lookup multi dd on load');
        assert.ok(await FormFields.checkIfOptionExists('sr_location_lookup_multi_dropdown', 'India'), 'India exists under location lookup multi dd on load');

        await CustomFields.toggleChildAIChckBox();

        //single dropdown - lookup
		assert.notOk(await FormFields.checkIfOptionExists('sr_department_lookup_dd', 'Customer Support', 'Customer'), 'Customer Support does not exists under dept lookup dd after BR set options');
        assert.ok(await FormFields.checkIfOptionExists('sr_department_lookup_dd', 'HR', 'HR'), 'HR Team exists under dept lookup dd after BR set options');
        //multi dropdown - lookup
        assert.notOk(await FormFields.checkIfOptionExists('sr_location_lookup_multi_dropdown', 'China'), 'China does not exist under location lookup multi dd after BR set/remove options');
        assert.ok(await FormFields.checkIfOptionExists('sr_location_lookup_multi_dropdown', 'India'), 'India exists under location lookup multi dd after BR set/remove options');
    });

    test('BR on Bundle Item - verify business rules not executed when no fields and no allow attachments', async function (assert) {
		let model = this.store.peekRecord('service-item', ITEMS.NO_CUSTOM_FIELD_KIT);
		this.set('model', model);
		//we are passing one more params @isAddItemRequest which passed in add item in ticket details
		await render(hbs`
			<div id='new-sr-sidebar'></div>
			<ModuleServiceRequest::Detail
				@item={{this.model}}
				@onModelSaveCallback={{this.onModelSaveCallback}}
				@wormholeQtyTo='new-sr-sidebar'
				@isAddItemRequest={{true}}
				@wormholeBtnsTo='sr-btn-container' />
			<section class='btn-container flex' id='sr-btn-container'></section>
		`);
		assert.strictEqual(additionalItemsPO.items.length, 0, 'Since it is not bundle item, zero child item should be there');
    })
});
