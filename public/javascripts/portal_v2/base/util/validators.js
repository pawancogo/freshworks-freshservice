// Extending the string protoype to check if the entered string is a valid email or not
function isValidEmail(str){
  return /^[a-zA-Z0-9.!#$%&'*+\/=?^_`{|}~-]+@[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?(?:\.[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?)*$/.test(str)
}

String.prototype.trim = function(){
  return this.replace(/^\s+|\s+$/g, '')
}

/* 
  overriding validator method to get id first even for checkbox and radio buttons
  Having the id of the error element based on the name of the field is causing issues in jQuery validators,
  As most of the name of our fields will have square braces
  For Eg. 
    <input type="checkbox" id="34" name="helpdesk_ticket[customfield][checkbox1]" aria-describedby="helpdesk_ticket[custom_field][checkbox1]-error" />
    <div class="error" id="helpdesk_ticket[custom_field][checkbox1]-error" >This field is required</div>
  On jQuery selector $("#helpdesk_ticket[custom_field][checkbox1]-error") 
  will return empty as it will look for the field with id `helpdesk_ticket` with attribute `custom_field` in it
*/
jQuery.validator.prototype.idOrName = function( element ) {
  return this.groups[ element.name ] || ( element.id || element.name );
}

jQuery.extend(jQuery.validator.messages, {
  required: I18n.t('portal.validator.required'),
  email: I18n.t('portal.validator.email'),
  url: I18n.t('portal.validator.url'),
  date: I18n.t('portal.validator.date'),
  number: I18n.t('portal.validator.number')
});

// Date and Time picker
jQuery.validator.addMethod("datetimepair", function(value, element) {
  var parent = $(element).parents('.date-time-box');
  if($(parent).find(".datetimepair").length == 1) 
    return true;
  if(value) 
    return !!$(parent).find(".datetimepair").val(); 
  else
    return !$(parent).find(".datetimepair").val();
}, I18n.t('portal.validator.datepair'));

jQuery.validator.addClassRules("datetimepair", { datetimepair: true });

// Only works with date picker
jQuery.validator.addMethod('date', function(value, element) {
  var yearIndex = element.getAttribute('placeHolder').split('-').indexOf("YYYY");
  var year = value && value.split('-')[yearIndex];
  if(year && (Number(year) < 1800 || Number(year) > 2099))
    return false;
  if(value.length && element.getAttribute('aria-invalid'))
    return element.getAttribute('aria-invalid') === 'false';
  
  return true;
});

// mini paragraph validation
$.validator.addMethod("para_mini", function(value, element) {
  // separate max length check added as default jquery maxlength trims the value before check
  return this.optional( element ) || value.length <= 3000;
}, I18n.t('portal.validator.field_too_long'));
$.validator.addClassRules("para-mini", { para_mini: true }); 

jQuery.validator.addMethod('decimal', function(value, element){
  var regexp = /^(?!-+$)-?\d{0,8}(\.\d{1,2})?$/;     
  return value.match(regexp);  
}, jQuery.validator.format(I18n.t('portal.validator.decimal')));

jQuery.validator.addClassRules('decimal', {decimal: true})

jQuery.validator.setDefaults({
  errorElement: 'div'
});



function showNumFieldErrorMessage(val) {
  var erroMessage = I18n.t('portal.validator.valid_number');
  if (val < -99999999999999 || val > 99999999999999) {
    erroMessage = I18n.t('portal.validator.valid_number_range');
  }
  return erroMessage;
};

jQuery.validator.addMethod("field_maxlength", jQuery.validator.methods.maxlength, I18n.t('portal.validator.character_limit'));
jQuery.validator.addClassRules("text", { field_maxlength: 255 });

jQuery.validator.addMethod("input_field_character_limit", jQuery.validator.methods.maxlength, function(count) {
  return I18n.t('portal.validator.input_field_char_limit_error', {count: count});
});
jQuery.validator.addClassRules("url_char_limit", { input_field_character_limit: 255 });

jQuery.validator.addMethod("paragraph", jQuery.validator.methods.maxlength, I18n.t('portal.validator.character_limit'));
jQuery.validator.addMethod("required_froala", function(value, element) {
  var froalaValidationElement = document.createElement('div');
  froalaValidationElement.innerHTML = value;
  let hasImage = Boolean(froalaValidationElement.querySelector('img'))
  let trimmed = froalaValidationElement.innerText.trim();
  return trimmed.length > 0 || hasImage
}, I18n.t('portal.validator.required'));
jQuery.validator.addClassRules("required_froala", { required_froala: true });

// Check required_froala validation if we add the minLength validation for paragraph
jQuery.validator.addMethod("paragraph", jQuery.validator.methods.maxlength, I18n.t('portal.validator.character_limit', {count: 65535 }));
jQuery.validator.addClassRules("paragraph", { paragraph: 65535 });

//1MB is the max length for custom rich text field
jQuery.validator.addMethod("rich_text_maxlength", jQuery.validator.methods.maxlength, I18n.t('portal.validator.rich_text_character_limit'));
jQuery.validator.addClassRules("rich_text_maxlength", { rich_text_maxlength: 1048576 });

$.validator.addMethod("number", function(value, element) {
  var val = $(element).val();
  var regex = /^-?\d{0,14}$/;
  return val.match(regex);
}, function(params, element) {
  var val = $(element).val();
  return showNumFieldErrorMessage(val);
});

// validate multiselect feilds
jQuery.validator.addMethod('ps-multiple', function(value, element) {
  var elm = jQuery(element);
  if(!elm.hasClass('required'))
    return true
  return elm.hasClass('required') && (elm.val().length !== 0 || elm.powerselect('value').length != 0);

}, I18n.t('portal.validator.required'));

jQuery.validator.addMethod("validate_item_attachment", function(value,element, options){
  if(jQuery(element).parents('form.requested-item-edit-form').length) {
      if($(element).parents('.attach-show-container').is(':visible') && !$(element).parent().find(options[0]).length){
        return false;
      }
  } else if(jQuery(element).parents('#service-item-request').length) {
    if(jQuery(element).closest('.bundle-section').find('input.bundle-item-check').is(':checked') || jQuery(element).closest('#place-request-attachments').length){
      if(!jQuery(element).parent().find(options[0]).length){
        return false;
      }
    }        
  } else {
    if(!jQuery(options[0]).length){
      return false;
    }
  }
  return true;
}, I18n.t('portal.validation.attachment'));

jQuery.validator.addClassRules("validate_item_attachment", { validate_item_attachment: [".attachment-item:not(.error), .attachments-list-form .item"]});

// Validate attachment field using classes added by Business Rules
jQuery.validator.addMethod("br_attachment", function(value, element){
  var form = jQuery(element).closest('form'),
      items = form.find('.attachment-item'),
      invalid_items = form.find('.attachment-item.error');
  
  if(form.length && items.length && (invalid_items.length == 0 || invalid_items.length < items.length)){
    return true;
  }
  return false;
}, I18n.t('portal.validation.attachment'));
jQuery.validator.addClassRules("mandate-attachment-input", { br_attachment: true });

jQuery.validator.addMethod("br_asset", function(value, element){
  return value != "";
}, I18n.t('portal.validation.asset'));
jQuery.validator.addClassRules("mandate-asset-input", { br_asset: true });

jQuery.validator.addMethod("field_inline_server_error", function() {
  // always fail the validation on once class added for the rule
  return false;
}, function(_, ele) {
  return $(ele).data('field-inline-server-error');
});

jQuery.validator.addClassRules("field-inline-server-error", { field_inline_server_error: true });
