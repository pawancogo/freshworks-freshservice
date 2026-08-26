import { create, isVisible, clickable, attribute } from 'ember-cli-page-object';

export default create({
    pagerdutyAccordianBtn: clickable('[data-test-id="ui-accordion-trigger"]'),
    isPagerdutyVisible: isVisible('[data-test-id="pagerduty"]'),
    pagedutyLink: attribute('href', '[data-test-id="pagerduty_link"]'),
    isPdEmptyStateVisible: isVisible('[data-test-id="pagerduty-empty-state"]'),
});