import { create, attribute, hasClass } from 'ember-cli-page-object';

export default create({
  scope: '.linked-associations-modal',
  header: {
    scope: '[data-test-id="linked-associations-header"]',
    link: {
      scope: '.link'
    },
    title: {
      scope: '.association-title'
    }
  },
  body: {
    scope: '[data-test-id="linked-associations-body"]',
    tabs: {
      scope: '.tabs',
      headers: {
        scope: '.tabs__items',
        ticket: {
          scope: '[data-test-id="ticket-tab"]',
          count: {
            scope: '.has-content-count',
            countValue: attribute('data-count')
          }
        },
        problem: {
          scope: '[data-test-id="problem-tab"]',
          count: {
            scope: '.has-content-count',
            countValue: attribute('data-count')
          }
        }
      },
      content: {
        scope: '.tabs__content',
        ticket: {
          scope: '.ticket.tabs__content__pane',
          isActive: hasClass('active')
        },
        problem: {
          scope: '.problem.tabs__content__pane',
          isActive: hasClass('active')
        }
      }
    }
  },
  footer: {
    scope: '.ember-modal-footer',
    close: {
      scope: '[data-test-id="linked-associations-close"]'
    }
  }
});