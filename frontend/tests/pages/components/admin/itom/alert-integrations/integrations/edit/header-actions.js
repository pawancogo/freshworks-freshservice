import { create, text, value, clickable, isPresent, fillable } from "ember-cli-page-object";
import formFields from 'freshservice/tests/pages/components/utils/form-fields';


// Selectors
export const SELECTORS = {
  MORE_ACTIONS_BTN: '[data-test-id="drop-down-btn-more-dots"]',
  EDIT_BTN: '[data-test-id="btn-edit-integration"]',
  MODAL_TITLE: '.title',
  INTEGRATION_NAME_INPUT: '.integration-name input',
  UPDATE_BTN: '[data-test-id="modal-submit"]',
  ADVANCE_SETTINGS_BTN: '[data-test-btn="advance-settings"]',
  ADVANCE_SETTINGS_MODAL_CONTAINER: '.ams-advance-settings-slider-modal',
	ADVANCE_SETTINGS_REOPEN_INTERVAL: '[data-test-field-name="reopen_interval"] input[type="number"]',
	ADVANCE_SETTINGS_SAVE_BTN: '[data-test-id="modal-submit"]',
  DELETE_INTEGRATION_MODAL_CONTAINER: '.ember-modal-dialog',
  DELETE_INTEGRATION_SUBMIT:'[data-test-id="modal-submit"]',
  DELETE_INTEGRATION_CANCEL:'[data-test-id="modal-cancel"]',
}

export default create({
  isMoreActionsBtnPresent: isPresent(SELECTORS.MORE_ACTIONS_BTN),
  isModalTitlePresent: isPresent(SELECTORS.MODAL_TITLE),
  isAdvanceSettingsModalOpened: isPresent(SELECTORS.ADVANCE_SETTINGS_MODAL_CONTAINER),
  isDeleteIntegrationModalOpened: isPresent(SELECTORS.DELETE_INTEGRATION_MODAL_CONTAINER),

	saveAdvancedSettingBtn: clickable(SELECTORS.ADVANCE_SETTINGS_SAVE_BTN),
	changeReopenInterval: fillable(SELECTORS.ADVANCE_SETTINGS_REOPEN_INTERVAL),

  clickUpdateBtn: clickable(SELECTORS.UPDATE_BTN),
  clickAdvanceSettingsBtn: clickable(SELECTORS.ADVANCE_SETTINGS_BTN),
  clickDeleteIntegrationSubmitBtn:clickable(SELECTORS.DELETE_INTEGRATION_SUBMIT),
  clickDeleteIntegrationCancelBtn:clickable(SELECTORS.DELETE_INTEGRATION_CANCEL),

  integrationNameText:value(SELECTORS.INTEGRATION_NAME_INPUT),

  editBtnText: text(SELECTORS.EDIT_BTN),
  modalTitleText:text(SELECTORS.MODAL_TITLE),

  setIntegrationName: fillable(SELECTORS.INTEGRATION_NAME_INPUT),

  formUtils: formFields
});
