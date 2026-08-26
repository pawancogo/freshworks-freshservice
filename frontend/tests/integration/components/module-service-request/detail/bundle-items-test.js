import { module, test, skip } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupTranslations } from "freshservice/tests/lib/intl";
import { setupMirage } from 'ember-cli-mirage/test-support';
import { render, settled } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { waitFor } from '@ember/test-helpers';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import sinon from "sinon";
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";

import CatalogDetail from 'freshservice/tests/pages/components/module-service-request/detail';
import CustomFields from 'freshservice/tests/pages/components/module-service-request/fields';
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import { setupDropbox } from 'freshservice/tests/lib/test-helpers/setup-dropbox';

import SERVICE_ITEMS from "freshservice/mirage/fixtures/service-items";
import { timeout } from 'ember-concurrency';


const ITEMS = {
  ALL_VISIBLE_ITEM: 10,
  SEC_FIELDS: 147,
  PARENT_FIELD: 117,
  LARGE_PARENT_ITEM_ID: 152,
  BR_BUNDLE_KIT: 73
}

const FILTERED_ITEMS = SERVICE_ITEMS.filter(item => Object.values(ITEMS).includes(item.id));

const TEST_USER = {
  userEmail: 'sample@freshservice.com'
}

const customFieldPrefix = 'customField.sr_';

const STUB_ACCOUNT = {
  features: ["business_rules"],
  temp_features: ['itsm_sr_item_attachment']
};

module('Integration | Component | module-service-request/detail | bundle-items', async function (hooks) {
  setupRenderingTest(hooks);
  setupMirage(hooks);
  setupTranslations(hooks);
  setupSinonSandbox(hooks);

  hooks.beforeEach(function () {
    this.store = this.owner.lookup('service:store');
    this.server.loadFixtures('service-items');
    this.store.pushPayload({ 'service-items': FILTERED_ITEMS });

    stubCurrentUser(TEST_USER);
  });

  hooks.afterEach(async function () {
    await this.store.unloadAll();

    this.owner.destroy('service:store');
  });

  async function renderComponent(testInstance, itemId = ITEMS.ALL_VISIBLE_ITEM) {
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
  test('it should not validate the child field if the parent field value is not selected', async function (assert) {
    let saveCallbackSpy = sinon.spy();
    this.set('onModelSaveCallback', saveCallbackSpy);

    await renderComponent(this, ITEMS.SEC_FIELDS);
    await waitFor('.custom-fields');
    await CustomFields.placeReq();

    assert.equal(CustomFields.errorFields.length, 0, 'No field shows error');
    assert.ok(saveCallbackSpy.calledOnce, 'Service Request Placed');
  });

  // 2.
  test('it should validate the child field only if the parent field value is selected', async function (assert) {
    let saveCallbackSpy = sinon.spy();
    this.set('onModelSaveCallback', saveCallbackSpy);

    await renderComponent(this, ITEMS.SEC_FIELDS);
    await waitFor('.custom-fields');

    await FormFields.selectSingle(`${customFieldPrefix}dynamic_parent`, 1);
    await CustomFields.placeReq();

    assert.equal(CustomFields.errorFields.length, 1, 'Number of error fields match');
    assert.equal(CustomFields.errorFields[0].errorFieldName, `${customFieldPrefix}necessary_one`, 'Child field should throw manadatory validation error');

    await FormFields.selectSingle(`${customFieldPrefix}dynamic_parent`, 0);
    await CustomFields.placeReq();
    assert.equal(CustomFields.errorFields.length, 0, 'No field shows error');
    assert.ok(saveCallbackSpy.calledOnce, 'Service Request Placed');
  });

  // 3.
  test('it should retain the fields and values on toggling the accordions', async function (assert) {
    await renderComponent(this, ITEMS.PARENT_FIELD);
    await waitFor('.custom-fields');

    let childItem = CatalogDetail.additionalItems.items[0];

    await childItem.toggleAccordion();
    await childItem.selectItem();

    let additionalItemFieldsLength = childItem.customFields.length;
    assert.ok(additionalItemFieldsLength > 0, 'Fields are available inside additional items');

    await childItem.toggleAccordion();
    additionalItemFieldsLength = childItem.customFields.length;
    assert.ok(additionalItemFieldsLength === 0, 'Fields are hidden');

    await childItem.toggleAccordion();
    additionalItemFieldsLength = childItem.customFields.length;
    assert.ok(additionalItemFieldsLength > 0, 'Fields are available inside additional items');
  });

  // 4.
  // TODO: Move to acceptance test once ticket details page issues are fixed
  skip('it should fill the values in the additional items properly', async function (assert) {
    let saveCallbackSpy = sinon.spy();
    this.set('onModelSaveCallback', saveCallbackSpy);

    await renderComponent(this, ITEMS.PARENT_FIELD);
    await waitFor('.custom-fields');

    let childItem = CatalogDetail.additionalItems.items[0];

    await childItem.toggleAccordion();
    await childItem.selectItem();

    await CustomFields.fillChildPrefixField('Ms.');
    await FormFields.selectSingle('pronoun', 1);
    await CustomFields.fillNameField('Hermoine Granger');
    await CustomFields.fillChildNameField('Hermoine Granger');
    await CustomFields.fillChildBioField('Minister of Magic.\nHonorable member of Gryffindor house.');
    await CustomFields.toggleChildTermsField();
    await CustomFields.fillChildDecimalField('349.99');
    await CustomFields.fillChildAgeField('40');
    await FormFields.selectSingle('detectives', 0);
    await FormFields.autocompleteSelectMultipleWithoutSearch('choose_friends', 0);
    await FormFields.autocompleteSelectMultipleWithoutSearch('choose_friends', 1);
    // await FormFields.calendarSelectSingleDate(`${customFieldPrefix}today`, nextDay);
    // await FormFields.calendarSelectSingleDate(`${customFieldPrefix}now`, nextDay);
    await FormFields.selectSingle('cat', 0);
    await FormFields.selectSingle('cd_04_sub', 0);
    await FormFields.selectSingle('cd_03_last', 1);
    await CustomFields.fillLinkField('https://en.wikipedia.org/wiki/Hermione_Granger');
    await CustomFields.fillChildProfileLinkField('https://en.wikipedia.org/wiki/Hermione_Granger');
    await FormFields.autocompleteSelectMultiple('agents', 'test', 0);
    await FormFields.autocompleteSelectMultiple('users', 'andrea', 0);
    await FormFields.autocompleteSelectMultiple('requester', 'jerry', 0);
    await FormFields.autocompleteSelectMultiple('departs', 'sales', 0);

    await CustomFields.placeReq();
    assert.ok(saveCallbackSpy.calledOnce, 'Service Request Placed');
  });

  // 5.
  // TODO: Move to acceptance test once ticket details page issues are fixed
  skip('it should save the quantity in the additional items', async function (assert) {
    let saveCallbackSpy = sinon.spy();
    this.set('onModelSaveCallback', saveCallbackSpy);

    await renderComponent(this, ITEMS.PARENT_FIELD);
    await waitFor('.custom-fields');

    let childItem = CatalogDetail.additionalItems.items[0];

    await childItem.toggleAccordion();
    await childItem.selectItem();

    // Filling Mandatory child items
    await CustomFields.fillNameField('Hermoine Granger');
    await CustomFields.fillChildNameField('Hermoine Granger');
    await CustomFields.fillLinkField('https://en.wikipedia.org/wiki/Hermione_Granger');
    await CustomFields.fillChildProfileLinkField('https://en.wikipedia.org/wiki/Hermione_Granger');
    await CustomFields.fillChildDecimalField('349.99');
    await CustomFields.fillChildAgeField('40');
    await CustomFields.fillChildItemQuantity(3);
    await CustomFields.placeReq();
    assert.ok(saveCallbackSpy.calledOnce, 'Service Request Placed');
  });

  // 6.
  test('it should open the additional item when validation fails for the item fields', async function (assert) {
    await renderComponent(this, ITEMS.PARENT_FIELD);
    await waitFor('.custom-fields');

    let childItem = CatalogDetail.additionalItems.items[0];
    await childItem.selectItem();
    assert.notOk(childItem.panelVisible, 'Child Item panel should be hidden');

    await CustomFields.placeReq();
    assert.ok(childItem.panelVisible, 'Child item panel should be visible');
  });

  // 7.
  test('it should error message if the mandatory child items is missing', async function (assert) {
    const warningFlashSpy = spyFlashMessage('warning');

    await renderComponent(this, ITEMS.LARGE_PARENT_ITEM_ID);
    await waitFor('.custom-fields');

    await CustomFields.placeReq();
    assert.ok(warningFlashSpy.calledOnce, 'Mandatory error message is displayed');
  });

  // Copy Field cases
  // 8.
  test('it should copy parent fields values to child fields', async function (assert) {

    const moment = this.owner.lookup('service:moment');
    const day = moment.moment(new Date()).add(1, "days");
    const nextDay = day.format('YYYY-MM-DD');

    await renderComponent(this, ITEMS.PARENT_FIELD);
    await waitFor('.custom-fields');

    await CustomFields.fillPrefixField('Ms.');
    await FormFields.selectSingle(`${customFieldPrefix}pronoun`, 1);
    await CustomFields.fillNameField('Hermoine Granger');
    await CustomFields.fillBioField('Minister of Magic.\nHonorable member of Gryffindor house.');
    await CustomFields.toggleTermsField();
    await CustomFields.fillDecimalField('349.99');
    await CustomFields.fillAgeField('40');
    await FormFields.selectSingle(`${customFieldPrefix}detectives`, 0);
    await FormFields.autocompleteSelectMultipleWithoutSearch(`${customFieldPrefix}choose`, 0);
    await FormFields.autocompleteSelectMultipleWithoutSearch(`${customFieldPrefix}choose`, 1);
    await FormFields.calendarSelectSingleDate(`${customFieldPrefix}today`, nextDay);
    await FormFields.calendarSelectSingleDate(`${customFieldPrefix}now`, nextDay);
    await FormFields.selectSingle(`${customFieldPrefix}cat`, 0);
    await FormFields.selectSingle(`${customFieldPrefix}cd_04_sub`, 0);
    await FormFields.selectSingle(`${customFieldPrefix}cd_03_last`, 1);
    await CustomFields.fillLinkField('https://en.wikipedia.org/wiki/Hermione_Granger');

		// Wait for additional items to be available
		await waitFor('[data-test-id="child-items-container"]');
		await waitFor('.accordion-item button.accordion-trigger');
		assert.ok(CatalogDetail.additionalItems.items.length > 0, 'Additional items should be available');
		await CatalogDetail.additionalItems.items[0].toggleAccordion();
		await CatalogDetail.additionalItems.items[0].selectItem();
		await settled(); // Wait for level 3 nested field to propagate
    assert.equal(CustomFields.inputValue('prefix', true), CustomFields.inputValue('prefix'), 'Text input Value matches');
    assert.notEqual(CustomFields.inputValue('name', true), CustomFields.inputValue('name'), 'name Value should not match');
    assert.equal(CustomFields.textAreaValue('bio', true), CustomFields.textAreaValue('bio'), 'bio Value matches');
    assert.equal(CustomFields.isChecked('terms', true), CustomFields.isChecked('terms'), 'terms Value matches');
    assert.equal(CustomFields.inputValue('decimal', true), CustomFields.inputValue('decimal'), 'decimal Value matches');
    assert.equal(CustomFields.inputValue('age', true), CustomFields.inputValue('age'), 'age Value matches');
    assert.equal(CustomFields.inputValue('link', true), CustomFields.inputValue('profile_link'), 'link Value matches');
    let parentPronoun = await FormFields.getDataForField(`${customFieldPrefix}pronoun`, true);
    let childPronoun = await FormFields.getDataForField('sr_pronoun', true);
    assert.equal(parentPronoun.selected, childPronoun.selected, 'Pronoun field match');

    let parentDetectives = await FormFields.getDataForField(`${customFieldPrefix}detectives`, true);
    let childDetectives = await FormFields.getDataForField('sr_detectives', true);
    assert.notEqual(parentDetectives.selected, childDetectives.selected, 'Detectives field should not match');

    let parentToday = await FormFields.getDataForField(`${customFieldPrefix}today`, true);
    let childToday = await FormFields.getDataForField('sr_today', true);
    assert.equal(parentToday.selected, childToday.selected, 'Date field should match');

    let parentNow = await FormFields.getDataForField(`${customFieldPrefix}now`, true);
    let childNow = await FormFields.getDataForField('sr_now', true);
    assert.deepEqual(parentNow.selected, childNow.selected, 'Date time field should match');

    let parentCategory = await FormFields.getDataForField(`${customFieldPrefix}cat`, true);
    let childCategory = await FormFields.getDataForField('sr_cat', true);
    assert.equal(parentCategory.selected, childCategory.selected, 'Category field should match');

    let parentSubCategory = await FormFields.getDataForField(`${customFieldPrefix}cd_04_sub`, true);
    let childSubCategory = await FormFields.getDataForField('sr_cd_04_sub', true);
    assert.equal(parentSubCategory.selected, childSubCategory.selected, 'Sub category (level 2) field should match');

    let parentLastLevel = await FormFields.getDataForField(`${customFieldPrefix}cd_03_last`, true);
    let childLastLevel = await FormFields.getDataForField('sr_cd_03_last', true);
    assert.equal(parentLastLevel.selected, childLastLevel.selected, 'Last level (level 3) nested field should match');

    assert.ok(CustomFields.isSubCategoryVisible, 'Child Sub category should be visible');
  });

  // 9.
  test('it should not copy parent fields values to child fields', async function (assert) {
    const moment = this.owner.lookup('service:moment');
    const day = moment.moment(new Date()).add(1, "days");
    const nextDay = day.format('YYYY-MM-DD');

    await renderComponent(this, ITEMS.PARENT_FIELD);
    await waitFor('.custom-fields');

    await CatalogDetail.additionalItems.items[0].toggleAccordion();

    await CustomFields.fillPrefixField('Ms.');
    await FormFields.selectSingle(`${customFieldPrefix}pronoun`, 1);
    await CustomFields.fillNameField('Hermoine Granger');
    await CustomFields.fillBioField('Minister of Magic.\nHonorable member of Gryffindor house.');
    await CustomFields.toggleTermsField();
    await CustomFields.fillDecimalField('349.99');
    await CustomFields.fillAgeField('40');
    await FormFields.selectSingle(`${customFieldPrefix}detectives`, 0);
    await FormFields.autocompleteSelectMultipleWithoutSearch(`${customFieldPrefix}choose`, 0);
    await FormFields.autocompleteSelectMultipleWithoutSearch(`${customFieldPrefix}choose`, 1);
    await FormFields.calendarSelectSingleDate(`${customFieldPrefix}today`, nextDay);
    await FormFields.calendarSelectSingleDate(`${customFieldPrefix}now`, nextDay);
    await FormFields.selectSingle(`${customFieldPrefix}cat`, 0);
    await FormFields.selectSingle(`${customFieldPrefix}cd_04_sub`, 0);
    await FormFields.selectSingle(`${customFieldPrefix}cd_03_last`, 1);
    await CustomFields.fillLinkField('https://en.wikipedia.org/wiki/Hermione_Granger');

    assert.equal(CustomFields.inputValue('prefix'), '', 'Text input should be empty');
    assert.equal(CustomFields.inputValue('name'), '', 'name Value should be empty');
    assert.equal(CustomFields.textAreaValue('bio'), '', 'bio Value should be empty');
    assert.notOk(CustomFields.isChecked('terms'), 'terms checkbox should not be selected');
    assert.equal(CustomFields.inputValue('decimal'), '', 'decimal Value should be empty');
    assert.equal(CustomFields.inputValue('age'), '', 'age Value should be empty');
    assert.equal(CustomFields.inputValue('profile_link'), '', 'link Value should be empty');

    let childPronoun = await FormFields.getDataForField('sr_pronoun', true);
    assert.equal(childPronoun.selected, null, 'Pronoun field shoule be empty');

    let childDetectives = await FormFields.getDataForField('sr_detectives', true);
    assert.equal(childDetectives.selected, null, 'Detectives field should be empty');

    let childToday = await FormFields.getDataForField('sr_today', true);
    assert.equal(childToday.selected, "", 'Date field should be empty');

    let childNow = await FormFields.getDataForField('sr_now', true);
    assert.equal(childNow.selected[0], "", 'Date time field - date should be empty');
    assert.equal(childNow.selected[1], undefined, 'Date time field - time should be empty');

    let childCategory = await FormFields.getDataForField('sr_cat', true);
    assert.equal(childCategory.selected, null, 'Category field should be empty');

    assert.notOk(CustomFields.isSubCategoryVisible, 'Child Sub category should be hidden');
  });

  // 10.
  test('it should copy parent fields values only after selecting the child items and adding attachment in child item', async function (assert) {

    let stubAccount = {
      ...STUB_ACCOUNT,
      installedApps: {
        dropbox: '12345'
      }
    }
    stubCurrentAccount(stubAccount);
    let saveCallbackSpy = sinon.spy();
    this.set('onModelSaveCallback', saveCallbackSpy);
    const moment = this.owner.lookup('service:moment');
    const day = moment.moment(new Date()).add(1, "days");
    const nextDay = day.format('YYYY-MM-DD');

    await renderComponent(this, ITEMS.PARENT_FIELD);
    await waitFor('.custom-fields');

    await CatalogDetail.additionalItems.items[0].toggleAccordion();

    await CustomFields.fillPrefixField('Ms.');
    await FormFields.selectSingle(`${customFieldPrefix}pronoun`, 1);
    await CustomFields.fillNameField('Hermoine Granger');
    await CustomFields.fillBioField('Minister of Magic.\nHonorable member of Gryffindor house.');
    await CustomFields.toggleTermsField();
    await CustomFields.fillDecimalField('349.99');
    await CustomFields.fillAgeField('40');
    await FormFields.selectSingle(`${customFieldPrefix}detectives`, 0);
    await FormFields.autocompleteSelectMultipleWithoutSearch(`${customFieldPrefix}choose`, 0);
    await FormFields.autocompleteSelectMultipleWithoutSearch(`${customFieldPrefix}choose`, 1);
    await FormFields.calendarSelectSingleDate(`${customFieldPrefix}today`, nextDay);
    await FormFields.calendarSelectSingleDate(`${customFieldPrefix}now`, nextDay);
    await FormFields.selectSingle(`${customFieldPrefix}cat`, 0);
    await FormFields.selectSingle(`${customFieldPrefix}cd_04_sub`, 0);
    await FormFields.selectSingle(`${customFieldPrefix}cd_03_last`, 1);
    await CustomFields.fillLinkField('https://en.wikipedia.org/wiki/Hermione_Granger');

    assert.equal(CustomFields.inputValue('prefix'), '', 'Text input should be empty');
    assert.equal(CustomFields.inputValue('name'), '', 'name Value should be empty');
    assert.equal(CustomFields.textAreaValue('bio'), '', 'bio Value should be empty');
    assert.notOk(CustomFields.isChecked('terms'), 'terms Value should be empty');
    assert.equal(CustomFields.inputValue('decimal'), '', 'decimal Value should be empty');
    assert.equal(CustomFields.inputValue('age'), '', 'age Value should be empty');
    assert.equal(CustomFields.inputValue('profile_link'), '', 'link Value should be empty');

    let childPronoun = await FormFields.getDataForField('sr_pronoun', true);
    assert.equal(childPronoun.selected, null, 'Pronoun field shoule be empty');

    let childDetectives = await FormFields.getDataForField('sr_detectives', true);
    assert.equal(childDetectives.selected, null, 'Detectives field should be empty');

    await CatalogDetail.additionalItems.items[0].selectItem();

    assert.equal(CustomFields.inputValue('prefix', true), CustomFields.inputValue('prefix'), 'Text input Value matches');
    assert.notEqual(CustomFields.inputValue('name', true), CustomFields.inputValue('name'), 'name Value should not match');
    assert.equal(CustomFields.textAreaValue('bio', true), CustomFields.textAreaValue('bio'), 'bio Value matches');
    assert.equal(CustomFields.isChecked('terms', true), CustomFields.isChecked('terms'), 'terms Value matches');
    assert.equal(CustomFields.inputValue('decimal', true), CustomFields.inputValue('decimal'), 'decimal Value matches');
    assert.equal(CustomFields.inputValue('age', true), CustomFields.inputValue('age'), 'age Value matches');
    assert.equal(CustomFields.inputValue('link', true), CustomFields.inputValue('profile_link'), 'link Value matches');

    let parentPronoun = await FormFields.getDataForField(`${customFieldPrefix}pronoun`, true);
    childPronoun = await FormFields.getDataForField('sr_pronoun', true);
    assert.equal(parentPronoun.selected, childPronoun.selected, 'Pronoun field match');

    let parentDetectives = await FormFields.getDataForField(`${customFieldPrefix}detectives`, true);
    childDetectives = await FormFields.getDataForField('sr_detectives', true);
    assert.notEqual(parentDetectives.selected, childDetectives.selected, 'Detectives field should not match');

    let parentToday = await FormFields.getDataForField(`${customFieldPrefix}today`, true);
    let childToday = await FormFields.getDataForField('sr_today', true);
    assert.equal(parentToday.selected, childToday.selected, 'Date field should match');

    let parentNow = await FormFields.getDataForField(`${customFieldPrefix}now`, true);
    let childNow = await FormFields.getDataForField('sr_now', true);
    assert.deepEqual(parentNow.selected, childNow.selected, 'Date time field should match');

    let parentCategory = await FormFields.getDataForField(`${customFieldPrefix}cat`, true);
    let childCategory = await FormFields.getDataForField('sr_cat', true);
    assert.equal(parentCategory.selected, childCategory.selected, 'Category field should match');

    assert.ok(CustomFields.isSubCategoryVisible, 'Child Sub category should be visible');
    await CustomFields.fillChildNameField('Hermoine Granger');
    await CustomFields.placeReq();
    assert.equal(CustomFields.attachmentErrorMessage, this.intl.t("fs.validation.attachment_required"), 'Attachment is mandatory for child item to plae request');

    setupDropbox([{ name: 'Test.jpg', link: 'www.dropbox.com/test.jpg' }]);
    await FormFields.addDropboxAttachment();
    await CatalogDetail.additionalItems.addChildAttachment({ files: [new File(['MandatoryUrl'], 'MandatoryUrl.txt', {
			type: 'text/plain'
		})]
	});
    await timeout(100);
    await CustomFields.placeReq();
    assert.ok(saveCallbackSpy.calledOnce, 'Service Request Placed');
  });

  test('bundled item attachment add and delete scenio', async function (assert) {
    stubCurrentAccount(STUB_ACCOUNT);
    await renderComponent(this, ITEMS.PARENT_FIELD);
    await waitFor('.custom-fields');
    await CatalogDetail.additionalItems.items[0].toggleAccordion();
    await CatalogDetail.additionalItems.items[0].selectItem();
    await CatalogDetail.additionalItems.addChildAttachment({ files: [new File(['MandatoryUrl'], 'MandatoryUrl.txt', {
            type: 'text/plain'
        })]
    });
    assert.equal(CatalogDetail.additionalItems.attachmentsCount, 1, 'Attachment added successfully');
    await CatalogDetail.additionalItems.triggerDeleteAttachment();
    assert.equal(CatalogDetail.additionalItems.attachmentsCount, 0, 'Attachment deleted successfully');
  });

  skip('bundled item add attachment without custom fields', async function (assert) {
    stubCurrentAccount(STUB_ACCOUNT);
    let saveCallbackSpy = sinon.spy();
    this.set('onModelSaveCallback', saveCallbackSpy);
    await renderComponent(this, ITEMS.BR_BUNDLE_KIT);
    await waitFor('.custom-fields');
    await CatalogDetail.additionalItems.items[0].toggleAccordion();
    await CatalogDetail.additionalItems.items[0].selectItem();
    await CatalogDetail.additionalItems.addChildAttachment({ files: [new File(['MandatoryUrl'], 'MandatoryUrl.txt', {
			type: 'text/plain'
		})] });
    assert.equal(CatalogDetail.additionalItems.attachmentsCount, 1, 'Attachment added successfully');
    await CustomFields.placeReq();
    assert.ok(saveCallbackSpy.calledOnce, 'Service Request Placed');
  });
});


