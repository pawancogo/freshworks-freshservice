import {
	clickable,
	create,
	isVisible,
	isPresent,
	text,
	value,
	fillable,
	attribute,
} from 'ember-cli-page-object';
import formFields from 'freshservice/tests/pages/components/utils/form-fields';
import SelectIncident from 'freshservice/tests/pages/components/app-components/select-incident';

const ASSOCIATE_INCIDENT_SELECTORS ={
  BTN_ASSOCIATE:'[data-test-id="existing-inc-save-btn"]',
  NEW_INC_RADIO:'#new-incident',
  NEW_INC_RADIO_DISABLED: '#new-incident.disabled-radio',
  INC_SUBJECT:'input[name="alert-ticket[subject]"]',
  INC_DESCRIPTION:'[data-test-field-name="description"]',
  FR_DESCRIPTION:'.fr-element.fr-view',
  BTN_ASSOCIATE_SUBMIT:'.form-button--submit',
	EXISTING_INCIDENT_ASSOCIATE: '[data-test-id="existing-inc-save-btn"]',
  SUBJECT_ERROR_MSG:'[data-test-field-name="subject"] .form-field--errors',
  DESCRIPTION_ERROR_MSG:'[data-test-field-name="description"] .form-field--errors',
	STATUS_DROPDOWN: '[data-test-field-name="status"]',
};



export default create({

  //TEXT
  newIncBtnText:text(ASSOCIATE_INCIDENT_SELECTORS.BTN_ASSOCIATE),
  descriptionText:text(ASSOCIATE_INCIDENT_SELECTORS.FR_DESCRIPTION),

  //fillables
  fillDescription:fillable(ASSOCIATE_INCIDENT_SELECTORS.FR_DESCRIPTION),
  //isVisible
	isNewIncAssociateBtnVisible: isVisible(ASSOCIATE_INCIDENT_SELECTORS.BTN_ASSOCIATE),
  isNewIncRadioVisible: isVisible(ASSOCIATE_INCIDENT_SELECTORS.NEW_INC_RADIO),


  // clickables
	clickNewIncRadio: clickable(ASSOCIATE_INCIDENT_SELECTORS.NEW_INC_RADIO),
  clickAssociateBtn: clickable(ASSOCIATE_INCIDENT_SELECTORS.BTN_ASSOCIATE_SUBMIT),

  //isPresent
  isSubjectPresent:isPresent(ASSOCIATE_INCIDENT_SELECTORS.INC_SUBJECT),
  isDescriptionPresent:isPresent(ASSOCIATE_INCIDENT_SELECTORS.INC_DESCRIPTION),
  isAssociateBtnPresent:isPresent(ASSOCIATE_INCIDENT_SELECTORS.BTN_ASSOCIATE_SUBMIT),
  isSubjectErrorMsgPresent: isPresent(ASSOCIATE_INCIDENT_SELECTORS.SUBJECT_ERROR_MSG),
  isDescriptionErrorMsgPresent: isPresent(ASSOCIATE_INCIDENT_SELECTORS.DESCRIPTION_ERROR_MSG),
  //Values
  incSubjectFieldValue: value(ASSOCIATE_INCIDENT_SELECTORS.INC_SUBJECT),
	// form fields
	formUtils: formFields,

	isNewIncRadioDisabled: isPresent(ASSOCIATE_INCIDENT_SELECTORS.NEW_INC_RADIO_DISABLED),

	existingIncidents: SelectIncident,
	clickExistingIncidentAssociateBtn: {
		scope: ASSOCIATE_INCIDENT_SELECTORS.EXISTING_INCIDENT_ASSOCIATE,
		isDisabled: attribute('disabled'),
		get isEnabled() {
				const disabled = this.isDisabled;
				return disabled === null || disabled === undefined;
		}
	},
	statusDropdown: {
		scope: ASSOCIATE_INCIDENT_SELECTORS.STATUS_DROPDOWN,
	}
});
