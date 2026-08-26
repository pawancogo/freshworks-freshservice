import { nonFormSchemaFields } from 'freshservice/constants/business-rule-executor';

//Fields that are not in form schema/non form schema fields/dynamic NFS fields for that page: Ex: Resolution notes in tkt list page
const OTHER_FIELD_TYPES = ['resolution_notes_data'];

// dynamicNFSFields state types which are defined as constant in frontend and not coming from backend
const DEFAULT_NFS_STATE_TYPES = ['problem-planning-field', 'problem-solution-field'];

export default function constructBusinessRuleErrorMessage(errorResponse, intl, formFieldHash, dynamicNFSFields = []) {
  let errorMsg = intl.t('fs.tickets.errors.violated_business_rules');
  let errorKey = Object.keys(errorResponse.description)[0];
  let errorValue = Object.values(errorResponse.description)[0];
  let errorField;
  if(errorKey === 'custom_validation') {
    errorMsg = errorValue;
  } else {
    if(formFieldHash) {
      errorField = (formFieldHash[errorValue] || formFieldHash[`cf_${errorValue}`]);
      errorField = errorField?.label;
    }
    if(!errorField && Object.prototype.hasOwnProperty.call(nonFormSchemaFields, errorValue)) {//field is not in form, but is mandated with system wide enforcement option
      errorField = intl.t(`fs.tickets.errors.non_form_schema_fields.${errorValue}`);
    }
    if(!errorField && Object.prototype.hasOwnProperty.call(dynamicNFSFields, errorValue)) {//field is a dynamic NFS field - resolution_notes in tkt, planning fields in change, etc
      errorField = DEFAULT_NFS_STATE_TYPES.includes(dynamicNFSFields[errorValue].stateType) ? intl.t(dynamicNFSFields[errorValue].title) : dynamicNFSFields[errorValue].title;
    }
    if(!errorField && OTHER_FIELD_TYPES.includes(errorValue)) {
      errorField = intl.t(`fs.tickets.errors.other_field_types.${errorValue}`);
    }

    errorMsg += intl.t(`fs.tickets.errors.business_rules_code.${errorKey}`, { label: errorField || errorValue });
  }
  return errorMsg;
}