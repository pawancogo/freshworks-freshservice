/*
 * @description Support Custom jQuery validator methods are defined here
 */
(function($){

// Redactor validators
$.validator.addMethod("required_redactor", function(value, element, param) {
  if ($(element).data('redactor')){
  	return $(element).data('redactor').isNotEmpty();	
  }else{
  	return ($(element).val() != "");
  }
}, (typeof I18n == "undefined") ? "This field is required." : I18n.t('js_translations.employee_onboarding.tabs_text.checklist_item_sidemodal.validation_error_label'))
$.validator.addClassRules("required_redactor", { required_redactor : true });

$.validator.addMethod("date", function(value, element) {
  return this.optional( element ) || !!value;
}, (typeof I18n == "undefined") ? "This field is required." : I18n.t('js_translations.employee_onboarding.tabs_text.checklist_item_sidemodal.validation_error_label'));
$.validator.addClassRules("date", { date: true });

$.validator.addMethod("datepair", function(value, element) {
  if($(element).siblings(".datepair").length == 0) 
    return true;
  if(value)
    return !!$(element).siblings(".datepair").val(); 
  else
    return !$(element).siblings(".datepair").val();
}, (typeof I18n == "undefined") ? "Date and time are required together." : I18n.t('js_translations.validator.datepair'));
$.validator.addClassRules("datepair", { datepair: true });

//Decimal Validator for Freshservice
$.validator.addMethod("decimal", function(value, element){
  var regexp = /^(?!-+$)-?\d{0,8}(\.\d{1,2})?$/;     
  return value.match(regexp);
}, jQuery.validator.format("Invalid Format. Eg: 12345678.90"));
$.validator.addClassRules("decimal", {decimal: true})

function showNumFieldErrorMessage(val) {
  var erroMessage = I18n.t('js_translations.validator.number');
  if (val < -99999999999999 || val > 99999999999999) {
    erroMessage = (typeof I18n === "undefined") ? "This field must be between -99999999999999 & 99999999999999" : I18n.t('js_translations.validator.valid_number_range')
  }
  return erroMessage;
};


$.validator.addMethod("number", function(value, element) {
  var val = $(element).val();
  var regex = /^-?\d{0,14}$/;
  $.validator.messages.number = showNumFieldErrorMessage(val);
  return val.match(regex);
}, jQuery.validator.format("Please enter a valid Number"));


$.validator.addMethod("current_date", function(value, element){
    var start= new Date();
    var end = new Date(value);
    if (start > end) 
      return false
    return true
}, jQuery.validator.format("Due by should not be less than today's date"));
$.validator.addClassRules("current_date", {current_date: true});

//Validator to check whether the file is an image file
$.validator.addMethod("validate_image", function(value,element){
  if (window.FileReader){
    var newfile = jQuery(element)[0].files;
    if(newfile.length){
      var file = newfile[0]
      return /^image*/.test(file.type);
    }
  }
  return true;
},jQuery.validator.format("Invalid image format"));

$.validator.addClassRules("validate_image", { validate_image: true });

$.validator.addMethod("validate_item_attachment", function(value,element, options){
  if(!jQuery(options[0]).length){
    return false;
  }
  return true;
}, (typeof I18n == "undefined") ? "Attachment is required." : I18n.t('js_translations.attachment_required'));

$.validator.addClassRules("validate_item_attachment", { validate_item_attachment: [".attachment-item, .attachments-list-form .item:not(.invalid-attachment)"] });

$.validator.addMethod("password_confirmation", function(value, element){
  return ($(element).val() == $("#password").val());
}, "Should be same as Password")

$.validator.addClassRules("password_confirmation", { password_confirmation : true });

$.validator.addMethod("select_atleast_one", function(value,element,options){
  return $('[data-select-one]:checked').length > 0 || $('textarea[data-select-one]').val().length > 0;
 }, "Select atleast one option.");

$.validator.addClassRules("select_atleast_one", { select_atleast_one: ['.select_atleast_one'] });

$('body').on("change", "[data-select-one]", function(){
	var _form = this.form,
      _validator = jQuery(_form).data("validator"),
      _textarea = jQuery(this).parent().find(".select_atleast_one");

	_validator.element(_textarea);
});

$.validator.addMethod("regex_validity", function(value, element) {
        var patternString = $(element).data('regex-pattern');
        var match = patternString.match(new RegExp('^/(.*?)/([gimy]*)$'));
        var regExp;
        if(match) {
          regExp = new RegExp(match[1], match[2]);
        }
        return this.optional(element) || regExp.test(value);
    }, "Invalid value");
$.validator.addClassRules("regex_validity", { regex_validity: true });

$.validator.addMethod("paragraph_limit", $.validator.methods.maxlength, (typeof I18n == "undefined") ? "Character limit exceeded" : I18n.t('portal.validator.character_limit'));
$.validator.addClassRules("paragraph_limit", { paragraph_limit: 65535 });

$.validator.addMethod("field_maxlength", $.validator.methods.maxlength, (typeof I18n == "undefined") ? "Character limit exceeded" : I18n.t('portal.validator.character_limit'));
$.validator.addClassRules("field_maxlength", { field_maxlength: 255 });

$.validator.addMethod("para_mini", function(value, element) {
  // separate max length check added as default jquery maxlength trims the value before check
  return this.optional( element ) || value.length <= 3000;
}, (typeof I18n === "undefined") ? "This field is too long" : I18n.t("js_translations.warning.max_length_generic"));
$.validator.addClassRules("para-mini", { para_mini: true }); 

// Valid Requester field check
  $.validator.addMethod("requester", function(value, element) {
    //ITIL Code Start - requested for in ticket form
    var requested_for = jQuery(element).attr('id') != "helpdesk_ticket_email";
    var req_id = requested_for ? "#"+jQuery(element).attr("id") + "_id" : "#helpdesk_ticket_requester_id";
    
    if(requested_for) {
      if(jQuery.trim(value) == "")
        return true;
    }
    //ITIL Code End
    
    var _returnCondition = jQuery(element).data("requesterCheck"),
        _partial_list = jQuery(element).data("partialRequesterList") || [],
        _user = jQuery(element).data("currentUser"), //for not editing add new requester
        _requester = jQuery(element).data("initialRequester"),
        _requesterId = jQuery(element).data("initialRequesterid");

    if (/(\b[-a-zA-Z0-9.'-_~!$&()*+;=:%+]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,15}\b)/.test(value)){
        _returnCondition = true
        jQuery(req_id).val('')
    }
    
    if (value == _user) 
      _returnCondition = true


    if(value == _requester && jQuery(req_id) && jQuery(req_id).val() == _requesterId)
      _returnCondition = true

    //ITIL Code Start
    if(value == _requester && jQuery("#itil_schedule_handler_attributes_handler_data_helpdesk_ticket_requester_id") && jQuery("#itil_schedule_handler_attributes_handler_data_helpdesk_ticket_requester_id").val() == _requesterId)
      _returnCondition = true
    // ITIL Code End
    
    _partial_list.each(function(item){  //check for item['choice']
      if(trim(value) == trim(item.details)) _returnCondition = true
    });

    if(jQuery(element).closest(".modal").hasClass("in") || requested_for){
      jQuery.extend(jQuery.validator.messages, {requester: "Please enter a valid email address."});
    }
    else{
      jQuery.extend(jQuery.validator.messages, {requester: 'We could not find any matching requester. Please check your query, or try adding a <a href="#" id="add_requester_btn_proxy">new requester.</a>'});
    }
 
    return _returnCondition

 }, jQuery.validator.messages.requester);

  $.validator.addClassRules("requester", { requester: true });

    // timepicker(input) module will add the data attribute based given input/selected value, we can make use of this for validation
    $.validator.addMethod("time_input", function(value, element){
        var isValidTime = element.getAttribute("data-is-valid-time");
        if (value && isValidTime === "false") return false;
        return true;
    }, 'Invalid Time');
    $.validator.addClassRules("time_input", { time_input: true });

  // Validate attachment field using classes added by Business Rules
  $.validator.addMethod("br_attachment", function(value, element){
    var form = jQuery(element).closest('form'),
        items = form.find('.attachments-list-form .item'),
        invalid_items = form.find('.alert-invalid');
    
    if(form.length && items.length && (invalid_items.length == 0 || invalid_items.length < items.length)){
      return true;
    }
    return false;
  }, (typeof I18n == "undefined") ? "Attachment is required." : I18n.t('js_translations.attachment_required'));
  $.validator.addClassRules("mandate-attachment-input", { br_attachment: true });

  $.validator.addMethod("br_asset", function(value, element){
    var form = jQuery(element).closest('form');

    // In support portal V1, if the logged in user email and requster email in the new ticket form is different we hide the
    // associate asset button. The following condition is to prevent blocking of form submit incase BR is violated.

    if(form.length && form.attr("id") == "new_helpdesk_ticket" && jQuery(element).parent().find("#ci_list_drop").css("display") == "none"){
      return true;
    }

    return value != "";
  }, (typeof I18n == "undefined") ? "Asset is required." : I18n.t("js_translations.asset_required"));
  $.validator.addClassRules("mandate-asset-input", { br_asset: true });

})(jQuery);