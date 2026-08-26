import { create, collection, text, attribute, isVisible, clickable } from 'ember-cli-page-object';

export default create({
  scope: '.attachment-carousel-modal-overlay',

  images: collection('.attachment-content img', {
    src: attribute('src')
  }),

  attachmentCount: text('.attachment-carousel-count'),

  isVisible: isVisible(),

  nextButton: {
    scope: '.item-nav-btn.next-item',
    click: clickable()
  },

  prevButton: {
    scope: '.item-nav-btn.prev-item',
    click: clickable()
  },

  closeButton: {
    scope: '.btn.attachment-carousel-close-button',
    click: clickable()
  }
});
