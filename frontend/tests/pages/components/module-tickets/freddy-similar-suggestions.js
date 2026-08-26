import { create, collection, clickable } from 'ember-cli-page-object';

export default create({
  scope: '.freddy-banner-wrapper',
  similarTicketBanner: {
    scope: '[data-test-id="similar-tickets-banner"]',
    click: clickable()
  },
  title: {
    scope: '.freddy-suggestions-title'
  },
  details: collection('.freddy-similar-suggestion', {
    linkSection: {
      scope: '.link-section',
      count: {
        scope: '.number-pill-info'
      },
      linkText: {
        scope: '.link'
      }
    }
  }),

  speedUpResolutionCard: {
    scope: '#ticket-details-speed-up-resolution-card',
    resetScope: true,
  },
});