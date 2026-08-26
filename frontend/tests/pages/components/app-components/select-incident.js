import { create, collection } from 'ember-cli-page-object';

export default create({
  scope: '.radio-list-field-wrapper',
  emptyState: {
    scope: '.empty-message'
  },
  searchInput: {
    scope: '[data-test-field-name="searchTerm"] > input'
  },
  items: collection('.list-item', {
    select: {
      scope: '.radio-field > input'
    },
    displayId: {
      scope: '.display-id'
    },
    link: {
      scope: 'a'
    },
    requesterName: {
      scope: '.user'
    },
    createdAt: {
      scope: 'created-at'
    }
  })
})