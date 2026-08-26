import {
	create,
	text,
  attribute
} from 'ember-cli-page-object';

const selectors = {
  emptyStateMsg: '[data-test-id="list-empty-state-msg"]',
  emptyStateAllLink: '[data-test-id="list-empty-state-link-all"]',
  emptyStateNewOpenLink: '[data-test-id="list-empty-state-link-new"]',
  newEntityLink: '[data-test-id="list-empty-state-link-create"]'
};

export default create({
  emptyState: {
    msg: text(selectors.emptyStateMsg),
    allEntitiesLink: attribute('href', selectors.emptyStateAllLink),
    allEntitiesText: text(selectors.emptyStateAllLink),
    newOpenLink: attribute('href', selectors.emptyStateNewOpenLink),
    newOpenText: text(selectors.emptyStateNewOpenLink),
    newEntityLink: attribute('href', selectors.newEntityLink),
    newEntityText: text(selectors.newEntityLink)
  }
  
});
