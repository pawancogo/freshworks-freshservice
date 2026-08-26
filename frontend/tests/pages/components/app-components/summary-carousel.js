import { create, attribute } from 'ember-cli-page-object';

export default create({
  scope: '.summary-carousel-sidemodal',
  container: {
    scope: '.summary-carousel-container',
    header: {
      scope: '.summary-header',
      titleSection: {
        scope: '.title-section',
        detailsLink: {
          scope: '.details-link',
          href: attribute('href')
        },
        title: {
          scope: '.title'
        }
      },
      carouselSection: {
        scope: '.btn-group',
        nextBtn: {
          scope: '.next',
          isDisabled: attribute('disabled')
        },
        prevBtn: {
          scope: '.previous',
          isDisabled: attribute('disabled')
        }
      }
    }
  },
  footer: {
    scope: '.ember-modal-footer',
    cancelBtn: {
      scope: '[data-test-id="cancel-btn"]'
    },
    submitBtn: {
      scope: '[data-test-id="submit-btn"]'
    }
  }
});