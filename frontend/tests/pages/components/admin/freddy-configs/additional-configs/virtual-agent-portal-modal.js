import { create, isVisible, clickable } from 'ember-cli-page-object';

export default create({
  modal: {
    scope: '.freddy-virtual-agent-portal-confirmation-modal',
    isVisible: isVisible()
  },
  modalBackdrop: {
    scope: '.ember-modal-overlay',
    isVisible: isVisible(),
    click: clickable()
  },
  title: {
    scope: '.title',
    isVisible: isVisible()
  },
  description: {
    scope: '.description',
    isVisible: isVisible()
  },
  specificTestUsersButton: {
    scope: '[data-test-id="specific-test-users-btn"]',
    isVisible: isVisible(),
    click: clickable()
  },
  everyoneOrganizationButton: {
    scope: '[data-test-id="everyone-organization-btn"]',
    isVisible: isVisible(),
    click: clickable()
  },
  closeButton: {
    scope: '[data-test-id="fs-alert-close"]',
    isVisible: isVisible(),
    click: clickable()
  },
  supportPortalImage: {
    scope: 'img[src="/a/assets/images/freddy/support_portal.svg"]',
    isVisible: isVisible()
  }
});
