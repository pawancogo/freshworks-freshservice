import { create, is } from 'ember-cli-page-object';
import SelectIncident from 'freshservice/tests/pages/components/app-components/select-incident';

export default create({
  scope: '.pir-create-modal',
  title: {
    scope: '.title'
  },
  content: {
    scope: '.ember-modal-body',
    selectMajorIncident : SelectIncident,
  },
  footer: {
    scope: '.ember-modal-footer',
    proceed: {
      scope: '[data-test-id="modal-submit"]',
      isDisabled: is('.disabled')
    },
    cancel: {
      scope: '[data-test-id="modal-cancel"]'
    }
  }
})