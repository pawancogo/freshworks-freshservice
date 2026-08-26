import { collection, create, text } from 'ember-cli-page-object';

const triggerSectionHeading = '[data-test-id="trigger-sub-section-heading"]';
const triggerInfo = '[data-test-id="trigger-info"]';
const conditionsSectionHeading = '[data-test-id="conditions-sub-section-heading"]';
const condition = '.condition';
const conditionType = '.condition-type';
const conditionTitle = '.condition-title';
const conditionOperator = '.operator';
const conditionValue = '.field-value';

export default create({
  triggerSectionHeading: text(triggerSectionHeading),
  triggerInfo: text(triggerInfo),
  conditionsSectionHeading: text(conditionsSectionHeading),
  conditions: collection(condition, {
    type: text(conditionType),
    title: text(conditionTitle),
    operator: text(conditionOperator),
    value: collection(conditionValue),
    valueText: text(conditionValue)
  })
});
