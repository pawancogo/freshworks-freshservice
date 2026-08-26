import { create, isVisible } from 'ember-cli-page-object';

const SELECTORS = {
  shimmer: '[data-test-id="advanced-time-entries-widget"] [data-test-id="react-time-entry-widget-shimmer"]',
  reactContainer: '#react-time-entries-widget'
}

export default create({
  SELECTORS: SELECTORS,
  shimmerPresent: isVisible(SELECTORS.shimmer),
  reactContainerPresent: isVisible(SELECTORS.reactContainer),
});
