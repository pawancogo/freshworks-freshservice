import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { setProperties } from '@ember/object';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from "ember-cli-mirage/test-support";
import TabbedTextAreaInputs from 'freshservice/tests/pages/components/ui-components/tabbed-text-area-inputs';

const fieldsArray = {
  fieldOptions: {
    customFieldOptions: {
      label: "Body",
      required: true,
      fields: [
        {
          name: "bodyText",
          label: "Text",
          placeholder: "Paste or type",
          editable: true,
          required: true,
          autocomplete: "off"
        },
        {
          name: "bodyHtml",
          label: "HTML code",
          placeholder: "Paste or type",
          editable: true,
          required: true,
          autocomplete: "off"
        }
      ]
    }
  }
};

module('Integration | Component | ui-components | tabbed-text-area-inputs', function(hooks) {
  setupRenderingTest(hooks);
  setupMirage(hooks);

  hooks.beforeEach(function () {
    this.store = this.owner.lookup('service:store');
    this.server.create('integration', 'withEmailPayload')
  });
  
  const formScope = { showErrorMessage: false }
  const tabs = fieldsArray.fieldOptions.customFieldOptions.fields;
  const tabsCount = tabs.length;
  test('it renders', async function(assert) {
    const integration = await this.store.findRecord('integration',1);
    setProperties(this, {
      model: integration,
      schema:fieldsArray,
      formScope:formScope,
    })
    await render(hbs`
    <UiComponents::TabbedTextAreaInputs 
      @schema ={{this.schema}}
      @formScope ={{this.formScope}}
      @propertyName= "body"
      @model = {{this.model.emailSamplePayload}}
      />`);

    assert.equal(TabbedTextAreaInputs.tabsList.length,tabsCount,"Render the component properly with given fields");
    assert.equal(TabbedTextAreaInputs.tabsList.objectAt(0).text, tabs[0].label , "Render the first tab title properly");
    assert.equal(TabbedTextAreaInputs.tabsContentList.objectAt(0).tabContent,integration.emailSamplePayload.body_text, 'tabbed input is rendered the vale as expected fot tab 1')
    await TabbedTextAreaInputs.tabsList.objectAt(1).click();

    assert.equal(TabbedTextAreaInputs.tabsList.objectAt(1).text, tabs[1].label , "Render the second tab title properly");
    assert.equal(TabbedTextAreaInputs.tabsContentList.objectAt(1).tabContent,integration.emailSamplePayload.body_html, 'tabbed input is rendered the vale as expected fot tab 1')

  });
});