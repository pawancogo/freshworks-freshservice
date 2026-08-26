import { create, fillable, triggerable, collection, isVisible,
	text, clickable, attribute, value, property } from 'ember-cli-page-object';

const customFieldPrefix = 'customField.sr_';

const FIELD_SELECTOR = (name, customField = true) => {
  return `[formserv-field-name="${customField ? customFieldPrefix : 'sr_'}${name}"]`;
};

const FIELD_INPUT = (name, customField = true, inputType = 'input', childItemId = null) => {
  return (childItemId ? `[data-test-id="child-item-accordion-item-${childItemId}"] ` : '') + `${FIELD_SELECTOR(name, customField)} ${inputType}`;
};

// const QTY_SELECTOR = (itemId) => {
//   return `[data-test-id="qty-item-row-${itemId}"] input.inp-qty`;
// };

const SELECTORS = {
  LBL_DYNAMIC_PARENT    : '[formserv-field-name="customField.sr_dynamic_parent"] label',
  LBL_CHILD_1           : '[formserv-field-name="customField.sr_child_1"] label',
  LBL_CHILD_2_MANDATORY : '[formserv-field-name="customField.sr_necessary_one"] label',
  LBL_CHILD_2_DEPT      : '[formserv-field-name="customField.sr_dept"] label',
  LOCATION_FIELD        : '[formserv-field-name="customField.sr_location_lookup"].autocomplete-field',
  LBL_SUB_CAT           : '[formserv-field-name="sr_cd_04_sub"] label',

  ERROR_FIELDS          : '.form-field--has-errors',
  ERROR_MSG             : '.form-field--errors',
  ATTACHMENT_ERROR_MSG  : '.attach-files .field-required-error',
  ERROR_INPUT           : 'input',

  PLACE_REQUEST         : '[data-test-id="place-req"]', 

  PARENT_ITEM_QTY       : '[data-test-id="qty-item-row-117"] input.inp-qty',
  CHILD_ITEM_QTY        : '[data-test-id="qty-item-row-153"] input.inp-qty',
  ATTACHMENT_STAR       : '#frm-new-service-request .attachments .attach-helptext .star',

  CONTENT_FIELD         : '[data-test-field-name="sr-form"] .static-rich-text-field',
  INC_QTY               : '[data-test-id="inc-qty',

  CUSTOM_FIELDS         : '[formserv-field-name^="customField."]',
  CSTM_CHCKBOX          : 'custom_checkbox',
  BR_HW_ITEM: {
    CSTM_TEXT_FIELD               : 'custom_text_field',
    CSTM_TEXT_AREA_FIELD          : 'custom_paragraph_field',
    CSTM_CHCK_BOX_FIELD           : 'custom_checkbox_field',
    CSTM_NUM_FIELD                : 'custom_number_field',
    CSTM_DD_FIELD                 : 'custom_dropdown_field_with_choices',
    CSTM_DECI_FIELD               : 'custom_decimal_field',
    CSTM_URL_FIELD                : 'custom_url_field',
    CSTM_DATE_TIME_FIELD          : 'custom_date_amp_time_field',
    CSTM_MAND_TXT_FIELD           : 'custom_mandatory_text_field',
    CSTM_MAND_DATE_TIME_FIELD     : 'custom_mandatory_date_time_field',
    CSTM_DY_SEC_CHCK_BOX_FIELD    : 'dynamic_section_checkbox_field_1',
    CSTM_DY_SEC_PARA_FIELD        : 'dynamic_section_paragraph_field_1',
    CSTM_DY_SEC_DATE_FIELD        : 'dynamic_section_date_only_field_1',
    CSTM_DY_SEC_DATE_TIME_FIELD   : 'dynamic_section_date_amp_time_field_1',
    CSTM_DD_LOC_LOOKUP_FIELD      : 'custom_dropdown_field_with_locations_lookup',
    CSTM_MULTI_DD_FIELD           : 'custom_multi_dropdown_field_with_choices',
    CSTM_NESTED_LVL_1_FIELD       : 'country',
    CSTM_NESTED_LVL_2_FIELD       : 'cd_04_state',
    CSTM_NESTED_LVL_3_FIELD       : 'cd_03_city',
    CSTM_2_LVL_NESTED_LVL_1_FIELD : 'transport_ways',
    CSTM_2_LVL_NESTED_LVL_2_FIELD : 'cd_08_sub_category_ways',
    ATTACHMENTS                   : '.attachments .attach-files.br-field',
    QTY                           : '[data-test-id="qty-item-row-500"] input.inp-qty'
  },
  ADDN_ITEM: {
    PARENT_QTY          : '[data-test-id="qty-item-row-73"] input.inp-qty',
    CHILD_AI_DD         : 'adobe_custom_dropdown',
    CHILD_AI_CSTM_TEXT  : 'adobe_indesign_custom_text',
    AI_CC_CHILD         : '[data-test-id="child-item-accordion-item-30"]',
    AI_CHILD            : '[data-test-id="child-item-accordion-item-74"]',
    APCS_CHILD          : '[data-test-id="child-item-accordion-item-564"]',
    APP_CHILD           : '[data-test-id="child-item-accordion-item-32"]'
  },
  BR_FORMULA_ITEM: {
    SIMPLE_CONCAT_FORMULA    : '[formserv-field-name="customField.cf_simple_concat_formula"]',
    CUSTOM_RTE               : '[formserv-field-name="customField.sr_custom_rte"]',
    CUSTOM_ATTACHMENT        : '[formserv-field-name="customField.sr_custom_attachment"]',
    SINGLE_TEXT_CUSTOM_FIELD : '[formserv-field-name="customField.sr_single_text_custom_field"]'
  },
  CUSTOM_ATTACHEMENTS : {
		FILE_FIELD: '.file-field.form-field',
		FILE_INPUT : 'input.input-file-upload',
		LIST_ITEM: '.uploaded-file-list .list-file-item',
		ATTACHMENT_NAME: '.file-name',
		ATTACHMENT_SIZE: '.file-size',
		DELETE: 'button.delete-file',
		RETRY: 'button.retry-upload',
		DELETE_ALL: '.preview-section button.remove-all',
		SECTION_DD: '[data-test-field-name="customField.sr_dd"] .ember-power-select-placeholder',
		HINT_MSG: '.attachment-hint-text',
		CUSTOM_FIELDS_CONTAINER: '.req-item-custom-fields-section li',
		PREVIEW_ATTACHMENTS : '.attachment-list .list-file-item',
		ATTACHMENT_FIELDS: 'li .attachment-container',
		FILE_ICON: '.file-icon',
		DOWNLOAD_ICON: '.attachment-download-link',
		MODAL_SUBMIT: '[data-test-id=modal-submit]',
	},

}

export default create({
  isFieldVisible : (fieldName, customField = true) => {
    return isVisible(FIELD_SELECTOR(fieldName, customField));
  },

  // BR formula-item test: visibility and mandatory from SELECTORS.BR_FORMULA_ITEM
  simpleConcatFormulaVisible   : isVisible(SELECTORS.BR_FORMULA_ITEM.SIMPLE_CONCAT_FORMULA),
  customRteVisible             : isVisible(SELECTORS.BR_FORMULA_ITEM.CUSTOM_RTE),
  customAttachmentVisible      : isVisible(SELECTORS.BR_FORMULA_ITEM.CUSTOM_ATTACHMENT),
  singleTextCustomFieldMandatory: isVisible(`${SELECTORS.BR_FORMULA_ITEM.SINGLE_TEXT_CUSTOM_FIELD} label .star`),

  inputValue : (fieldName, customField = false) => {
    return value(FIELD_INPUT(fieldName, customField)).get();
  },

  isChecked: (fieldName, customField = false) => {
    return property('checked', FIELD_INPUT(fieldName, customField)).get();
  },

  textAreaValue : (fieldName, customField = false) => {
    return value(FIELD_INPUT(fieldName, customField, 'textarea')).get();
  },

  richTextFieldValue : (fieldName, customField = false) => {
    return text(FIELD_INPUT(fieldName, customField, '.fr-element')).get();
  },

  isRichTextFieldVisible : (fieldName, customField = true) => {
    return isVisible(FIELD_INPUT(fieldName, customField, '.fr-element'));
  },

  isDynamicParentVisible   : isVisible(SELECTORS.LBL_DYNAMIC_PARENT),
  isChild1Visible          : isVisible(SELECTORS.LBL_CHILD_1),
  isChild2MandatoryVisible : isVisible(SELECTORS.LBL_CHILD_2_MANDATORY),
  isChild2DeptVisible      : isVisible(SELECTORS.LBL_CHILD_2_DEPT),
  isLocationFieldVisible   : isVisible(SELECTORS.LOCATION_FIELD),
  isSubCategoryVisible     : isVisible(SELECTORS.LBL_SUB_CAT),

  fillPrefixField      : fillable(FIELD_INPUT('prefix')),
  fillNameField        : fillable(FIELD_INPUT('name')),
  fillBioField         : fillable(FIELD_INPUT('bio', true, 'textarea')),
  fillDecimalField     : fillable(FIELD_INPUT('decimal')),
  fillAgeField         : fillable(FIELD_INPUT('age')),
  fillLinkField        : fillable(FIELD_INPUT('link')),
  fillProfileLinkField : fillable(FIELD_INPUT('profile_link')),
  toggleTermsField     : clickable(FIELD_INPUT('terms')),

  fillCustomTextField   : fillable(FIELD_INPUT('custom_text', true)),
  fillCustomNumberField  : fillable(FIELD_INPUT('custom_number', true)),
  fillAdditionalItemCustomTextField(childItemId, textValue) {
    const selector = FIELD_INPUT('custom_text', false, 'input', childItemId);
    return fillable(selector).get().call(this, textValue);
  },
  toggleCustomCheckbox   : clickable(FIELD_INPUT('custom_checkbox', true)),
  clickCustomDateIcon    : clickable(`${FIELD_SELECTOR('custom_date', true)} .date-control div`),
  fillCustomDecimalField : fillable(FIELD_INPUT('custom_decimal', true)),
  fillCustomUrlField     : fillable(FIELD_INPUT('custom_url', true)),
  fillTextPlaceholdersField : fillable(FIELD_INPUT('text_placeholder', true)),
  fillNumberPlaceholderField : fillable(FIELD_INPUT('number_placeholder', true)),
  fillDecimalPlaceholderField : fillable(FIELD_INPUT('decimal_placeholder', true)),
  fillUrlPlaceholderField : fillable(FIELD_INPUT('url_placeholder', true)),
  toggleCheckboxPlaceholder : clickable(FIELD_INPUT('checkbox_placeholder', true)),
  clickDatePlaceholderIcon : clickable(`${FIELD_SELECTOR('date_placeholder', true)} .date-control div`),

  fillChildPrefixField      : fillable(FIELD_INPUT('prefix', false)),
  fillChildNameField        : fillable(FIELD_INPUT('name', false)),
  fillChildBioField         : fillable(FIELD_INPUT('bio', false, 'textarea')),
  fillChildDecimalField     : fillable(FIELD_INPUT('decimal', false)),
  fillChildAgeField         : fillable(FIELD_INPUT('age', false)),
  fillChildProfileLinkField : fillable(FIELD_INPUT('profile_link', false)),
  toggleChildTermsField     : clickable(FIELD_INPUT('terms', false)),

  fillParentItemQuantity    : fillable(SELECTORS.PARENT_ITEM_QTY),
  fillChildItemQuantity     : fillable(SELECTORS.CHILD_ITEM_QTY),

  customFields : collection(SELECTORS.CUSTOM_FIELDS, {
    fieldName  : attribute('formserv-field-name')
  }),
  errorFields      : collection(SELECTORS.ERROR_FIELDS, {
    isInputInvalid : attribute('aria-invalid', SELECTORS.ERROR_INPUT),
    errorFieldName : attribute('formserv-field-name'),
    errorMessage   : text(SELECTORS.ERROR_MSG)
  }),

  attachmentErrorMessage   : text(SELECTORS.ATTACHMENT_ERROR_MSG),
  contentFieldText     : text(SELECTORS.CONTENT_FIELD),
  placeReq             : clickable(SELECTORS.PLACE_REQUEST),

  //HW - Custom Service Item for BR Test
  fillBrHwFieldText     : fillable(FIELD_INPUT(SELECTORS.BR_HW_ITEM.CSTM_TEXT_FIELD)),
  fillBrHwFieldPara     : fillable(FIELD_INPUT(SELECTORS.BR_HW_ITEM.CSTM_TEXT_AREA_FIELD, true, 'textarea')),
  toggleBrHwFieldChkBox : clickable(FIELD_INPUT(SELECTORS.BR_HW_ITEM.CSTM_CHCK_BOX_FIELD)),
  fillBrHwFieldNoField  : fillable(FIELD_INPUT(SELECTORS.BR_HW_ITEM.CSTM_NUM_FIELD)),
  fillBrHwFieldDD       : fillable(FIELD_INPUT(SELECTORS.BR_HW_ITEM.CSTM_DD_FIELD)),
  fillBrHwFieldDecimal  : fillable(FIELD_INPUT(SELECTORS.BR_HW_ITEM.CSTM_DECI_FIELD)),
  fillBrHwFieldUrl      : fillable(FIELD_INPUT(SELECTORS.BR_HW_ITEM.CSTM_URL_FIELD)),
  fillBrManTextField    : fillable(FIELD_INPUT(SELECTORS.BR_HW_ITEM.CSTM_MAND_TXT_FIELD)),
  fillBrHwQty           : fillable(SELECTORS.BR_HW_ITEM.QTY),
  toggleBrHwFieldDyChkBox : clickable(FIELD_INPUT(SELECTORS.BR_HW_ITEM.CSTM_DY_SEC_CHCK_BOX_FIELD)),

  isBrHwAttachmentMandatory :  isVisible(SELECTORS.ATTACHMENT_STAR),

  brHwFieldTextDisabled     : attribute('disabled', FIELD_INPUT(SELECTORS.BR_HW_ITEM.CSTM_TEXT_FIELD)),
  brHwFieldParaDisabled     : attribute('disabled', FIELD_INPUT(SELECTORS.BR_HW_ITEM.CSTM_TEXT_AREA_FIELD, true, 'textarea')),
  brHwFieldChkBoxDisabled   : attribute('disabled', FIELD_INPUT(SELECTORS.BR_HW_ITEM.CSTM_CHCK_BOX_FIELD)),
  brHwFieldNoFieldDisabled  : attribute('disabled', FIELD_INPUT(SELECTORS.BR_HW_ITEM.CSTM_NUM_FIELD)),
  brHwFieldKWNoFieldDisabled: attribute('disabled', FIELD_INPUT('store')),
  brHwFieldDDDisabled       : attribute('aria-disabled', FIELD_INPUT(SELECTORS.BR_HW_ITEM.CSTM_DD_FIELD, true, '.ember-power-select-trigger')),
  brHwFieldDyParaDisabled   : attribute('disabled', FIELD_INPUT(SELECTORS.BR_HW_ITEM.CSTM_DY_SEC_PARA_FIELD, true, 'textarea')),
  brHwFieldDyChkBoxDisabled : attribute('disabled', FIELD_INPUT(SELECTORS.BR_HW_ITEM.CSTM_DY_SEC_CHCK_BOX_FIELD)),
  brHwFieldDyDateDisabled     : attribute('disabled', FIELD_INPUT(SELECTORS.BR_HW_ITEM.CSTM_DY_SEC_DATE_FIELD, true, 'button')),
  brHwFieldDyDateTimeDisabled : attribute('disabled', FIELD_INPUT(SELECTORS.BR_HW_ITEM.CSTM_DY_SEC_DATE_TIME_FIELD, true, 'button')),
  brHwFieldLookUpDDDisabled : attribute('aria-disabled', FIELD_INPUT(SELECTORS.BR_HW_ITEM.CSTM_DD_LOC_LOOKUP_FIELD, true, '.ember-power-select-trigger')),
  brHwFieldMultiDDDisabled  : attribute('aria-disabled', FIELD_INPUT(SELECTORS.BR_HW_ITEM.CSTM_MULTI_DD_FIELD, true, '.ember-power-select-trigger')),
  brHwFieldDecimalDisabled  : attribute('disabled', FIELD_INPUT(SELECTORS.BR_HW_ITEM.CSTM_DECI_FIELD)),
  brHwFieldUrlDisabled      : attribute('disabled', FIELD_INPUT(SELECTORS.BR_HW_ITEM.CSTM_URL_FIELD)),
  brHwFieldNestDDDisabled   : attribute('aria-disabled', FIELD_INPUT(SELECTORS.BR_HW_ITEM.CSTM_NESTED_LVL_1_FIELD, true, '.ember-power-select-trigger')),
  brHwFieldNestDDL2Disabled : attribute('aria-disabled', FIELD_INPUT(SELECTORS.BR_HW_ITEM.CSTM_NESTED_LVL_2_FIELD, true, '.ember-power-select-trigger')),
  brHwFieldNestDDL3Disabled : attribute('aria-disabled', FIELD_INPUT(SELECTORS.BR_HW_ITEM.CSTM_NESTED_LVL_3_FIELD, true, '.ember-power-select-trigger')),
  brHwFieldDateDisabled     : attribute('disabled', FIELD_INPUT(SELECTORS.BR_HW_ITEM.CSTM_DATE_TIME_FIELD)),
  brHwAttachmentDisabled    : attribute('aria-disabled', SELECTORS.BR_HW_ITEM.ATTACHMENTS),

  brHwFieldTextVisible     : isVisible(FIELD_INPUT(SELECTORS.BR_HW_ITEM.CSTM_TEXT_FIELD)),
  brHwFieldParaVisible     : isVisible(FIELD_INPUT(SELECTORS.BR_HW_ITEM.CSTM_TEXT_AREA_FIELD, true, 'textarea')),
  brHwFieldChkBoxVisible   : isVisible(FIELD_INPUT(SELECTORS.BR_HW_ITEM.CSTM_CHCK_BOX_FIELD)),
  brHwFieldNoFieldVisible  : isVisible(FIELD_INPUT(SELECTORS.BR_HW_ITEM.CSTM_NUM_FIELD)),
  brHwFieldDDVisible       : isVisible(FIELD_INPUT(SELECTORS.BR_HW_ITEM.CSTM_DD_FIELD, true, '.ember-power-select-trigger')),
  brHwFieldDyParaVisible   : isVisible(FIELD_INPUT(SELECTORS.BR_HW_ITEM.CSTM_DY_SEC_PARA_FIELD, true, 'textarea')),
  brHwFieldDyChkBoxVisible : isVisible(FIELD_INPUT(SELECTORS.BR_HW_ITEM.CSTM_DY_SEC_CHCK_BOX_FIELD)),
  brHwFieldDyDateVisible     : isVisible(FIELD_INPUT(SELECTORS.BR_HW_ITEM.CSTM_DY_SEC_DATE_FIELD)),
  brHwFieldDyDateTimeVisible : isVisible(FIELD_INPUT(SELECTORS.BR_HW_ITEM.CSTM_DY_SEC_DATE_TIME_FIELD)),
  brHwFieldLookUpDDVisible : isVisible(FIELD_INPUT(SELECTORS.BR_HW_ITEM.CSTM_DD_LOC_LOOKUP_FIELD, true, '.ember-power-select-trigger')),
  brHwFieldMultiDDVisible  : isVisible(FIELD_INPUT(SELECTORS.BR_HW_ITEM.CSTM_MULTI_DD_FIELD, true, '.ember-power-select-trigger')),
  brHwFieldDecimalVisible  : isVisible(FIELD_INPUT(SELECTORS.BR_HW_ITEM.CSTM_DECI_FIELD)),
  brHwFieldUrlVisible      : isVisible(FIELD_INPUT(SELECTORS.BR_HW_ITEM.CSTM_URL_FIELD)),
  brHwFieldNestDDVisible   : isVisible(FIELD_INPUT(SELECTORS.BR_HW_ITEM.CSTM_NESTED_LVL_1_FIELD, true, '.ember-power-select-trigger')),
  brHwField2LvlNestDDVisible  : isVisible(FIELD_INPUT(SELECTORS.BR_HW_ITEM.CSTM_2_LVL_NESTED_LVL_2_FIELD, true, '.ember-power-select-trigger')),
  brHwAttachmentVisible    : isVisible(SELECTORS.BR_HW_ITEM.ATTACHMENTS),
  brHwContentFieldVisible  : isVisible(SELECTORS.CONTENT_FIELD),

  brHwDateFieldClearBtn     : clickable(FIELD_INPUT(SELECTORS.BR_HW_ITEM.CSTM_DATE_TIME_FIELD, true, 'button')),

  brHwFieldTextMandated     : isVisible(FIELD_INPUT(SELECTORS.BR_HW_ITEM.CSTM_TEXT_FIELD, true, 'label .star')),
  brHwFieldParaMandated     : isVisible(FIELD_INPUT(SELECTORS.BR_HW_ITEM.CSTM_TEXT_AREA_FIELD, true, 'label .star')),
  brHwFieldChkBoxMandated   : isVisible(FIELD_INPUT(SELECTORS.BR_HW_ITEM.CSTM_CHCK_BOX_FIELD, true, 'label .star')),
  brHwFieldNoFieldMandated  : isVisible(FIELD_INPUT(SELECTORS.BR_HW_ITEM.CSTM_NUM_FIELD, true, 'label .star')),
  brHwFieldDDMandated       : isVisible(FIELD_INPUT(SELECTORS.BR_HW_ITEM.CSTM_DD_FIELD, true, 'label .star')),
  brHwFieldDyParaMandated   : isVisible(FIELD_INPUT(SELECTORS.BR_HW_ITEM.CSTM_DY_SEC_PARA_FIELD, true, 'label .star')),
  brHwFieldDyChkBoxMandated : isVisible(FIELD_INPUT(SELECTORS.BR_HW_ITEM.CSTM_DY_SEC_CHCK_BOX_FIELD, true, 'label .star')),
  brHwFieldDateMandated     : isVisible(FIELD_INPUT(SELECTORS.BR_HW_ITEM.CSTM_DATE_TIME_FIELD, true, 'label .star')),
  brHwFieldLookUpDDMandated : isVisible(FIELD_INPUT(SELECTORS.BR_HW_ITEM.CSTM_DD_LOC_LOOKUP_FIELD, true, 'label .star')),
  brHwFieldMultiDDMandated  : isVisible(FIELD_INPUT(SELECTORS.BR_HW_ITEM.CSTM_MULTI_DD_FIELD, true, 'label .star')),
  brHwFieldDecimalMandated  : isVisible(FIELD_INPUT(SELECTORS.BR_HW_ITEM.CSTM_DECI_FIELD, true, 'label .star')),
  brHwFieldUrlMandated      : isVisible(FIELD_INPUT(SELECTORS.BR_HW_ITEM.CSTM_URL_FIELD, true, 'label .star')),
  brHwFieldNestDDMandated   : isVisible(FIELD_INPUT(SELECTORS.BR_HW_ITEM.CSTM_NESTED_LVL_1_FIELD, true, 'label .star')),
  brHwFieldManTextMandated  : isVisible(FIELD_INPUT(SELECTORS.BR_HW_ITEM.CSTM_MAND_TXT_FIELD, true, 'label .star')),
  brHwFieldManDateMandated  : isVisible(FIELD_INPUT(SELECTORS.BR_HW_ITEM.CSTM_MAND_DATE_TIME_FIELD, true, 'label .star')),
  brHwFieldManNestedDDMandated  : isVisible(FIELD_INPUT(SELECTORS.BR_HW_ITEM.CSTM_2_LVL_NESTED_LVL_1_FIELD, true, 'label .star')),
  AICstmDDFieldIsMandatory  : isVisible(FIELD_INPUT(SELECTORS.ADDN_ITEM.CHILD_AI_DD, true, 'label .star')),

  //BR on Bundle
  fillBrBundleQty           : fillable(SELECTORS.ADDN_ITEM.PARENT_QTY),
  incQty                    : clickable(SELECTORS.INC_QTY),
  AICCChildItemVisible      : isVisible(SELECTORS.ADDN_ITEM.AI_CC_CHILD),
  AIChildItemVisible        : isVisible(SELECTORS.ADDN_ITEM.AI_CHILD),
  APCSChildItemVisible      : isVisible(SELECTORS.ADDN_ITEM.APCS_CHILD),
  APPChildItemVisible       : isVisible(SELECTORS.ADDN_ITEM.APP_CHILD),
  AICCChildItemIsChecked    : property('checked', SELECTORS.ADDN_ITEM.AI_CC_CHILD + ' .chk-child-item'),
  AIChildItemIsChecked      : property('checked', SELECTORS.ADDN_ITEM.AI_CHILD + ' .chk-child-item'),
  APPChildItemIsChecked     : property('checked', SELECTORS.ADDN_ITEM.APP_CHILD + ' .chk-child-item'),
  AICCChildItemIsDisabled   : property('disabled', SELECTORS.ADDN_ITEM.AI_CC_CHILD + ' .chk-child-item'),
  AIChildItemIsDisabled     : property('disabled', SELECTORS.ADDN_ITEM.AI_CHILD + ' .chk-child-item'),
  APPChildItemIsDisabled    : property('disabled', SELECTORS.ADDN_ITEM.APP_CHILD + ' .chk-child-item'),

  toggleSRParentChckBox     : clickable(FIELD_INPUT(SELECTORS.CSTM_CHCKBOX)),
  toggleChildAIChckBox            : clickable(FIELD_INPUT(SELECTORS.CSTM_CHCKBOX, false, 'input', 74)),
  ChildAIExpand                        : clickable(SELECTORS.ADDN_ITEM.AI_CHILD + ' .accordion-trigger'),
  ChildAICheckboxClick                 : clickable(SELECTORS.ADDN_ITEM.AI_CHILD + ' .chk-child-item'),
  ChildAICstmChckboxChecked       : property('checked', FIELD_INPUT(SELECTORS.CSTM_CHCKBOX, false, 'input', 74)),
  ChildAICstmTxtFieldIsVisible: isVisible(FIELD_INPUT(SELECTORS.ADDN_ITEM.CHILD_AI_CSTM_TEXT, false, 'input', 74)),
  ChildAICstmTxtFieldIsMandatory: isVisible(FIELD_INPUT(SELECTORS.ADDN_ITEM.CHILD_AI_CSTM_TEXT, false, 'label .star')),
  richTextField: collection('.froala-editor-container', {
    clickMoreOptionsBtn: clickable('.fr-toolbar #moreMisc-1'),
    isToolbarOptionVisible: (option) => isVisible(`.fr-toolbar #${option}-1`),
    fillRichTextField: fillable('.fr-element', '.fr-view'),
    richTextValue: text('.fr-view')
  }),
  customAttachmentInfo: {
    visible: isVisible(SELECTORS.CUSTOM_ATTACHEMENTS.ATTACHMENT_FIELD),
    fileFields: collection(SELECTORS.CUSTOM_ATTACHEMENTS.FILE_FIELD, {
      addAttachment: triggerable('change',SELECTORS.CUSTOM_ATTACHEMENTS.FILE_INPUT),
      removeAllAttachments: clickable(SELECTORS.CUSTOM_ATTACHEMENTS.DELETE_ALL),
      hintText: text(SELECTORS.CUSTOM_ATTACHEMENTS.HINT_MSG),
      attachments: collection(SELECTORS.CUSTOM_ATTACHEMENTS.LIST_ITEM, {
        nameText: text(SELECTORS.CUSTOM_ATTACHEMENTS.ATTACHMENT_NAME),
        sizeText: text(SELECTORS.CUSTOM_ATTACHEMENTS.ATTACHMENT_SIZE),
        isVisible: isVisible(),
        classNames: attribute('class'),
        deleteVisible: isVisible(SELECTORS.CUSTOM_ATTACHEMENTS.DELETE),
        deleteFile: clickable(SELECTORS.CUSTOM_ATTACHEMENTS.DELETE),
        retry: {
          click: clickable(SELECTORS.CUSTOM_ATTACHEMENTS.RETRY),
          visible: isVisible(SELECTORS.CUSTOM_ATTACHEMENTS.RETRY)
        }
      }),
    }),
    selectSectionFromDD: clickable(SELECTORS.CUSTOM_ATTACHEMENTS.SECTION_DD),
    deleteConfirmModal: {
      confirm: clickable(SELECTORS.CUSTOM_ATTACHEMENTS.MODAL_SUBMIT),
    },
    preview: {
      customFields: collection(SELECTORS.CUSTOM_ATTACHEMENTS.CUSTOM_FIELDS_CONTAINER),
      attachmentFields: collection(SELECTORS.CUSTOM_ATTACHEMENTS.ATTACHMENT_FIELDS, {
        attachments: collection(SELECTORS.CUSTOM_ATTACHEMENTS.PREVIEW_ATTACHMENTS, {
          fileIconVisible: isVisible(SELECTORS.CUSTOM_ATTACHEMENTS.FILE_ICON),
          nameText: text(SELECTORS.CUSTOM_ATTACHEMENTS.ATTACHMENT_NAME),
          sizeText: text(SELECTORS.CUSTOM_ATTACHEMENTS.ATTACHMENT_SIZE),
          clickFileIcon: clickable(),
          clickDownloadIcon: clickable(SELECTORS.CUSTOM_ATTACHEMENTS.DOWNLOAD_ICON),
          deleteFile: clickable(SELECTORS.CUSTOM_ATTACHEMENTS.DELETE),
        }),
      }),

    }
  },
});
