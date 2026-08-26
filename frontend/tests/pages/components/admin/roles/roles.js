import {
  create,
  clickable,
  collection,
  text,
  hasClass
} from 'ember-cli-page-object';

export default create({
  roles: collection('[data-test-id^=role-list-item-]', {
    name: text('.name'),
    description: text('.desc'),
    agentsCount: text('.count'),
    clickAgentsCount: clickable('.count button'),
    actions: collection('.action'),
    isAdminRole: hasClass('admin-role', ''),
  }),
  deleteModal: {
    scope: '.role-delete-confirmation-modal',
    confirmDelete: clickable('[data-test-id="modal-submit"]')
  },
  agentsListModal: {
    scope: '.role-agents-modal',
    title: text('#modal-title'),
    roleName: text('[data-test-id="role-name"]'),
    agents: collection('[data-test-id^=agent-name-]'),
  }
});
