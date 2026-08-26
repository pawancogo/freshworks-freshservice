import { module, test } from 'qunit';
import { getUpdatedCustomFields } from 'freshservice/utils/sr-form-util';

const makeItem = (choices) => ({
  formId: 'sr-form-1',
  customFields: [{
    id: '10',
    name: 'category',
    field_options: { dependent: 'false' },
    choices,
    fields: []
  }]
});

module('Unit | Utility | sr-form-util', function() {

  test('TC-61828168 | TC-61828169 | unescapes HTML entities in choice labels so typeahead matches plain-text & input', function(assert) {
    const item = makeItem([
      { id: '1', label: 'Sales &amp; Operations', value: 'Sales &amp; Operations', dependent_ids: {} },
      { id: '2', label: 'Pricing &amp; Analytics', value: 'Pricing &amp; Analytics', dependent_ids: {} }
    ]);

    const choices = getUpdatedCustomFields(item)[0].choices;

    assert.strictEqual(choices[0].label, 'Sales & Operations',  'label unescaped — user typing or pasting & will match');
    assert.strictEqual(choices[1].label, 'Pricing & Analytics', 'label unescaped — second &amp; choice also decoded');
    assert.strictEqual(choices[0].value, 'Sales &amp; Operations', 'value stays encoded — existing SR save/restore round-trip is preserved');
  });

});
