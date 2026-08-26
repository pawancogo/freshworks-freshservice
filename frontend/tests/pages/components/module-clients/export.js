import { create, clickable, collection, fillable, text, isPresent } from 'ember-cli-page-object';

const exportNotification = '.export-notification';
const exportModalClose = '[data-test-id="modal-cancel"]';

export default create({
  scope: '.client-module-export-modal',

  isVisible: isPresent(),
  modalTitle: text('.title'),
  shimmerLoader: collection('.shimmer'),
  statusDropdown: {
    scope: '[data-test-id="status-dropdown"]',
    trigger: clickable('.dd-trigger-status'),
    options: collection('.basic-dropdown .btn-list-item', {
      click: clickable(),
      isActive: isPresent('.active'),
      text: text(),
    }),
  },
  selectedStatusLabel: text('.dd-trigger-status span'),

  selectAllCheckbox: {
    scope: '[data-test-id="select-all-fields"]',
    toggle: clickable('input[type="checkbox"]'),
    isChecked: isPresent('input[type="checkbox"]:checked'),
  },

  selectedFieldsCount: text('[data-test-id="selected-count"]'),

  exportButton: {
    scope: '[data-test-id="export-form-submit"]',
    click: clickable(),
    isDisabled: isPresent('[disabled]'),
  },
  closeExportModal: clickable(exportModalClose),
  workspaceAutocomplete: {
    scope: '.specific-clients-filter',
    fill: fillable('input'),
    isPresent: isPresent(),
  },

  fields: collection('.export-module-fields .export-fields', {
    toggle: clickable('input[type="checkbox"]'),
    isChecked: isPresent('input[type="checkbox"]:checked'),
  }),

  workspaceList: collection('.ember-power-select-options', {
    select: clickable('li'),
    isSelected: isPresent('li.selected'),
  }),
  exportNotification: {
    scope: exportNotification,
    isPresent: isPresent(),
    message: text('.alert-content'),
    click: clickable('.export-path-info a')
  }
});
