var fieldFeed        = ci_field_settings,
    // ci_enabled       = true,
    lang             = ci_field_lang,
    DialogFieldPref  = null,
    SourceField        = null,
    sourceDomMap     = null,
    dialogHidden     = true,
    nestedTree       = new NestedField(""),
    sourceData       = null,
    dialogContainer  = jQuery("div#CiTypeFieldsDialog"),
    propertiesContainer = jQuery("#CiTypeFieldProperties"),
    displayContainer = jQuery("ul#custom_ci_type_field_form"),
    formContainer    = jQuery("form#ciTypeFields"),
    displayContainerSelector = 'ul#custom_ci_type_field_form',
    formContainerSelector = 'form#ciTypeFields';

var dialogDOMMap = {
   field_type:             dialogContainer.find('input[name|="customtype"]'),
   label:                  dialogContainer.find('input[name|="customlabel"], #agentlevel1label'),
   description:            dialogContainer.find('input[name|="customdesc"]'),
   active:                 dialogContainer.find('input[name|="customactive"]'),
   required:               dialogContainer.find('input[name|="agentrequired"]'),
   required_for_closure:   dialogContainer.find('input[name|="agentclosure"]'),
   choices:                dialogContainer.find('div[name|="customchoices"]'),
};

var fieldTemplate = $H({
  type:                   "text",
  dom_type:               "text",
  label:                  lang.untitled,
  description:            "",
  field_type:             "custom",
  active:                 true,
  required:               false,
  required_for_closure:   false,
  id:                     null,
  choices:                [],
  levels:                 [],
  action:                 "create" // delete || edit || create
});
