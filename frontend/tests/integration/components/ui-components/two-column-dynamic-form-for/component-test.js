import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { hasClass, notHasClass } from 'ember-cli-page-object';
import { setupTranslations } from "freshservice/tests/lib/intl";
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import JOURNEYS from "freshservice/mirage/fixtures/journeys";

module('Integration | Component | ui-components/two-column-dynamic-form-for', function(hooks) {
  setupRenderingTest(hooks);
  setupMirage(hooks);
  setupTranslations(hooks);
  setupSinonSandbox(hooks);

  hooks.beforeEach(function () {
    this.store = this.owner.lookup('service:store');
    this.server.loadFixtures('journeys');
    this.store.pushPayload({ 'journeys': JOURNEYS });
    this.dynamicFormService = this.owner.lookup("service:dynamic-form");
    stubCurrentUser();
  });

  hooks.afterEach(async function () {
    this.store.unloadAll('journeys');
    this.store.unloadAll('journey-requests');
    this.owner.destroy('service:dynamicForm');
    this.owner.destroy('service:store');
    this.owner.destroy('service:currentAccount');
  });

  async function renderComponent(_this) {
    const journey = _this.store.peekRecord('journey', 1);
    const journeyRequest = _this.store.createRecord('journey-request');
    const formKey = 'initiatorData';
    const schema = await _this.dynamicFormService.getSchema({ form: journey.initiatorConfig, model: journeyRequest, formKey, module: 'journey' });

    _this.setProperties({
      formSchema: {
        formOptions: {
          "reApplyValidations": true,
          "formId": "new-problem-form",
          "allowRenderLikeSIC": false
        },
        fields: schema.fieldsSchema
      },
      model: journeyRequest,
      save: () => { },
      customFieldPrefix: `${formKey}.customFields.`
    });


    await render(hbs`<UiComponents::TwoColumnDynamicFormFor
				@schema={{this.formSchema}}
				@model={{this.model}}
				@save={{this.save}}
				@class="ember-form journey-initiator-form two-column-layout" as |f| >
					<f.drawForm />
				</UiComponents::TwoColumnDynamicFormFor>`);
  }

  function getCustomFieldSelector(_this, fieldName) {
    return `[data-test-field-name="${_this.customFieldPrefix}${fieldName}"]`;
  }

  test('it adds classes in field configurations based on field width', async function(assert) {
    await renderComponent(this);

    assert.ok(hasClass('col-1', getCustomFieldSelector(this, 'cf_single_line_text')), 'First column css class is applied to field as expected');

    assert.ok(hasClass('col-2', getCustomFieldSelector(this, 'cf_decimal')), 'Second column css class is applied to field as expected');

    assert.ok(hasClass('single-field', getCustomFieldSelector(this, 'cf_paragraph')), 'Full width css class is applied to field if it spans across two columns');

  });

  test('it should not add classes to nested fields inside dependant field and dynamic section', async function (assert) {
    await renderComponent(this);

    const nestedDependantField = getCustomFieldSelector(this, 'cf_level_2');
    assert.ok(notHasClass('col-1', nestedDependantField), 'First column css class should not be present for nested field inside dependant field');

    assert.ok(notHasClass('col-2', nestedDependantField), 'Second column css class should not be present for nested field inside dependant field');

    assert.ok(notHasClass('single-field', nestedDependantField), 'Full width css class should not be present for nested field inside dependant field');

    const nestedFieldInsideDynamicSection = getCustomFieldSelector(this, 'cf_dynamic_text');
    assert.ok(notHasClass('col-1', nestedFieldInsideDynamicSection), 'First column css class should not be present for nested field inside dynamic section');

    assert.ok(notHasClass('col-2', nestedFieldInsideDynamicSection), 'Second column css class should not be present for nested field inside dynamic section');

    assert.ok(notHasClass('single-field', nestedFieldInsideDynamicSection), 'Full width css class should not be present for nested field inside dynamic section');

  });
});
