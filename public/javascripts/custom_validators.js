/*
 * @description Custom jQuery validator methods are defined here
 */
(function($){

  // Tweet custom class
  $.validator.addMethod("notEqual", function(value, element, param) {
    return ((this.optional(element) || value).fs_strip().toLowerCase() != $(param).val().fs_strip().toLowerCase());
  }, "This element should not be equal to");

  // Validation for positive number or zero
  $.validator.addMethod('non_negative_number', function (val) { 
    return Number(val) >= 0;
  }, I18n.t('js_translations.validation_messages.positive_number'));

  // Validation for cost field with format(12,2)
  $.validator.addMethod("decimal_cost", function(value, element){
      var val = value.split(".");
      return (val[0].length <= 10 && val.join('').length <= 12 && (!val[1] || val[1].length <= 2))
  }, I18n.t('js_translations.validation.decimal_cost'));
  $.validator.addClassRules("decimal_cost", {decimal_cost: true, number: true})

  $.validator.addMethod("multiemail", function(value, element) {
     if (this.optional(element)) // return true on optional element
       return true;
     var emails = value.split( new RegExp( "\\s*,\\s*", "gi" ) );
     valid = true;
     $.each(emails, function(i, email){            
        valid=/^((([a-z]|\d|[!#\$%&'\*\+\-\/=\?\^_`{\|}~]|[\u00A0-\uD7FF\uF900-\uFDCF\uFDF0-\uFFEF])+(\.([a-z]|\d|[!#\$%&'\*\+\-\/=\?\^_`{\|}~]|[\u00A0-\uD7FF\uF900-\uFDCF\uFDF0-\uFFEF])+)*)|((\x22)((((\x20|\x09)*(\x0d\x0a))?(\x20|\x09)+)?(([\x01-\x08\x0b\x0c\x0e-\x1f\x7f]|\x21|[\x23-\x5b]|[\x5d-\x7e]|[\u00A0-\uD7FF\uF900-\uFDCF\uFDF0-\uFFEF])|(\\([\x01-\x09\x0b\x0c\x0d-\x7f]|[\u00A0-\uD7FF\uF900-\uFDCF\uFDF0-\uFFEF]))))*(((\x20|\x09)*(\x0d\x0a))?(\x20|\x09)+)?(\x22)))@((([a-z]|\d|[\u00A0-\uD7FF\uF900-\uFDCF\uFDF0-\uFFEF])|(([a-z]|\d|[\u00A0-\uD7FF\uF900-\uFDCF\uFDF0-\uFFEF])([a-z]|\d|-|\.|_|~|[\u00A0-\uD7FF\uF900-\uFDCF\uFDF0-\uFFEF])*([a-z]|\d|[\u00A0-\uD7FF\uF900-\uFDCF\uFDF0-\uFFEF])))\.)+(([a-z]|[\u00A0-\uD7FF\uF900-\uFDCF\uFDF0-\uFFEF])|(([a-z]|[\u00A0-\uD7FF\uF900-\uFDCF\uFDF0-\uFFEF])([a-z]|\d|-|\.|_|~|[\u00A0-\uD7FF\uF900-\uFDCF\uFDF0-\uFFEF])*([a-z]|[\u00A0-\uD7FF\uF900-\uFDCF\uFDF0-\uFFEF])))\.?$/i.test(email);                     
        if(!valid) return false
     });
     return valid;
  }, I18n.t("js_translations.custom_validators_js_plugin.invalid_email"));
  $.validator.addClassRules("multiemail", { multiemail: true });

  $.validator.addMethod("password_confirmation", function(value, element){
    return ($(element).val() == $("#password").val());
  }, I18n.t("js_translations.custom_validators_js_plugin.wrong_password"));

  $.validator.addClassRules("password_confirmation", { password_confirmation : true });

  $.validator.addMethod("hours", function(value, element) {
     hours = normalizeHours(value);
     element.value = hours;       
     return /^([0-9]*):([0-5][0-9])(:[0-5][0-9])?$/.test(hours);
  }, 'Please enter a valid hours.');
  $.validator.addClassRules("hours", { hours: true });

  //Sla Validator
  $.validator.addMethod("only_digits", function(value, element) {
    if (/[0-9]+/.test(value)){
      jQuery('#text_'+element.id.match(/[0-9].+/)).removeClass('sla-error');
      return true;
    }
    else {
      jQuery('#text_'+element.id.match(/[0-9].+/)).addClass('sla-error');
      return false;
    }
  }, '');
  $.validator.addMethod("sla_min_time", function(value, element) {
    var min_time = typeof SLA_MIN_TIME_SECONDS == 'undefined' ? 900 : SLA_MIN_TIME_SECONDS;

    if (value>=min_time){
      jQuery('#text_'+element.id.match(/[0-9].+/)).removeClass('sla-error');
      return true;
    }
    else {
      jQuery('#text_'+element.id.match(/[0-9].+/)).addClass('sla-error');
      return false;
    }
  }, '');
  $.validator.addMethod("sla_max_time", function(value, element) {
    if (value<=31536000){
      jQuery('#text_'+element.id.match(/[0-9].+/)).removeClass('sla-error');
      return true;
    }
    else {
      jQuery('#text_'+element.id.match(/[0-9].+/)).addClass('sla-error');
      return false;
    }
  }, '');
  $.validator.addClassRules("sla_time", { only_digits:true, sla_min_time: true, sla_max_time: true });

  //Domain Name Validator 
  $.validator.addMethod("domain_validator", function(value, element) {
     if (this.optional(element)) // return true on optional element
       return true;
      if (value.length == 0) { return true; }       
    if(/((http|https|ftp):\/\/)\w+/.test(value))
    valid = false;
    else if(/\w+[\-]\w+/.test(value))
    valid = true;
      else if((/\W\w*/.test(value))) {
      valid = false;
      }
      else valid = true;
      if(/_+\w*/.test(value))
      valid = false;               
     return valid;
  }, 'Invalid URL format');
  $.validator.addClassRules("domain_validator", { domain_validator: true });

  //URL Validator
  $.validator.addClassRules("url_validator", { url : true });

  //URL Validator without protocol
  $.validator.addMethod("url_without_protocol", function(value, element) {
      var domain_name = (element && $(element).data('domain')) || 'freshdesk.com',
      domian_restricted_regex = new RegExp("^(?!.*\\."+domain_name+"$)[/\\w\\.-]+$");
      value = trim(value)
      return this.optional(element) || (/^(?:(?:[^\]\[?\/<~#`!@$^&*()+=}|:";',>{ ]|%[0-9A-Fa-f]{2})+(?::(?:[^\]\[?\/<~#`!@$^&*()+=}|:";',>{ ]|%[0-9A-Fa-f]{2})*)?@)?(?:(?!(?:10|127)(?:\.\d{1,3}){3})(?!(?:169\.254|192\.168)(?:\.\d{1,3}){2})(?!172\.(?:1[6-9]|2\d|3[0-1])(?:\.\d{1,3}){2})(?:[1-9]\d?|1\d\d|2[01]\d|22[0-3])(?:\.(?:1?\d{1,2}|2[0-4]\d|25[0-5])){2}(?:\.(?:[1-9]\d?|1\d\d|2[0-4]\d|25[0-4]))|(?:(?:[a-z0-9\u00a1-\uffff][a-z0-9\u00a1-\uffff_-]{0,62})?[a-z0-9\u00a1-\uffff]\.)+(?:[a-z\u00a1-\uffff]{2,}\.?))(?::\d{2,5})?(?:[/?#]\S*)?$/i.test( value ) && domian_restricted_regex.test(value));
  }, I18n.t("js_translations.custom_validators_js_plugin.invalid_url"));
  $.validator.addClassRules({
      url_without_protocol : { url_without_protocol : true }
  });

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
        _addRequester = jQuery(element).data("addRequester");

    if (/(\b(?:[a-zA-Z0-9'_~!$&()*+;=:%+`-]+(?:\.[a-zA-Z0-9'_~!$&()*+;=:%+`-]+)*)@[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?(?:\.[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?)+\b)/.test(value)){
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

    if((jQuery(element).closest(".modal").hasClass("in") && !_addRequester) || requested_for){
      jQuery.extend(jQuery.validator.messages, {requester: "Invalid Email Format"});
    }
    else{
      jQuery.extend(jQuery.validator.messages, {requester: 'We could not find any matching requester. Please check your query, or try adding a <a href="#" id="add_requester_btn_proxy">new requester.</a>'});
    }
 
    return _returnCondition

 }, jQuery.validator.messages.requester);

  $.validator.addClassRules("requester", { requester: true });


//Check if one of the two fields is filled 
$.validator.addMethod("require_from_group", function(value, element, options) {
  var numberRequired = options[0];
  var selector = options[1];
  var fields = $(selector, element.form);
  var filled_fields = fields.filter(function() {
    return $(this).val() != ""; 
  });
  var empty_fields = fields.not(filled_fields);
  if (filled_fields.length < numberRequired && empty_fields[0] == element) {
    return false;
  }
  return true;
}, jQuery.validator.format("Please enter a Email or Phone Number"));

$.validator.addClassRules("require_from_group" ,{require_from_group: [1, ".user_info"]});

// validator to verify the size of an upload
$.validator.addMethod("upload_size_validity", function(value,element){
  if (!!window.FileReader){
    var newfile = jQuery(element)[0].files;
    if(newfile.length){
      filesize = (newfile[0].size)/(1024*1024);
      return (filesize<25)
    }
  }
  return true;
},jQuery.validator.format("Upload exceeds the available 25MB limit"));

$.validator.addClassRules("upload_size_validity", { upload_size_validity: true });


$.validator.addMethod("validate_item_attachment", function(value,element, options){
  if(jQuery(options[0]).length){
    return true;
  }
  var isAttachmentPanePresent = !(jQuery('body').hasClass('ticket_details') && !SERVICE_REQUEST.IS_CHILD_TICKET);
  var attachmentCheckRequired = true;
  if(isAttachmentPanePresent) {
    var isFreshcallerPane = !!jQuery("#sidepanel-serivcereq").attr('fc_call_id');      
    if(isFreshcallerPane) {
      attachmentCheckRequired = false;
    }
  }
  else {
    attachmentCheckRequired = false;
  }
  return !attachmentCheckRequired;
}, I18n.t('js_translations.attachment_required'));

$.validator.addClassRules("validate_item_attachment", { validate_item_attachment: [".attachments .item"] });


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

// Agent role validation
// To check if atleast one role is present
$.validator.addMethod("at_least_one_item", function(value, element, options) {
  return ($($(element).data("selector")).length != 0);
}, jQuery.validator.format("At least one role is required for the agent"));

$.validator.addClassRules("at_least_one_item", { at_least_one_item: true});

// Time validator

$.validator.addMethod("hhmm_time_duration",function(value, element){
     var hours = value.trim().length ? normalizeHours(value) : value;
     element.value = hours;
     return (/(^[0-9]*$)|(^[0-9]*:([0-5][0-9]{0,1}|[0-9])$)|(^[0-9]*\.{1}[0-9]+$)/).test(hours);}, 
     "Please enter a valid time")
$.validator.addClassRules("hhmm_time_duration", {
     hhmm_time_duration: true
  });

//Email validation

$.validator.addMethod( //override email to sync ruby's email validation
    'email',
    function(value, element){
        return this.optional(element) || /^(?:[a-zA-Z0-9'_~!$&()*+;=:%+`-]+(?:\.[a-zA-Z0-9'_~!$&()*+;=:%+`-]+)*)@[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?(?:\.[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?)+$/.test( value );
    },
    'Please enter a valid email address.'
);

//UserEmail Validation
$.validator.addMethod( //override email to sync ruby's email validation
    'useremail',
    function(value, element){
        var result = this.optional(element) || /^(?:[a-zA-Z0-9'_~!$&()*+;=:%+`-]+(?:\.[a-zA-Z0-9'_~!$&()*+;=:%+`-]+)*)@[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?(?:\.[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?)+$/.test( value );
        if(!result)
          $(element).addClass("email-error");
        else
          $(element).removeClass("email-error");
        return result
    },
    'Please enter a valid email address.'
);

$.validator.addMethod("time_12", function(value, element){
  if( ! /^[0-9]{1,2}:[0-9]{1,2} [ap]m$/i.test(value) ) return false;  
  var t = value.split(' ');
  var hm = t[0].split(':'), meridian = t[1];
  var h = hm[0], m = hm[1];
  if(meridian!='am' && meridian!='pm') return false;
  if(h<1 || h>12) return false;
  if(m<0 || m>59) return false;
  return true;
}, 'Invalid time.');
$.validator.addClassRules("time-12", { time_12: true });

// Ajax remote validation with class rules
$.validator.addMethod("remotevalidate", function(value, element, param) {
      if ( this.optional(element) )
        return "dependency-mismatch";

      var $element = $(element),
          previous = this.previousValue(element);
      if (!this.settings.messages[element.name] )
        this.settings.messages[element.name] = {};
      
      previous.originalMessage = this.settings.messages[element.name].remotevalidate;
      this.settings.messages[element.name].remotevalidate = previous.message;

      param = typeof param == "string" && {url:param} || param;

      var url = $element.data("validateUrl") || param,
          d_name = $element.data("validateName") || element.name;

      if ( this.pending[element.name] ) {
        return "pending";
      }
      if ( previous.old === value ) {
        return previous.valid;
      }

      previous.old = value;
      var validator = this;
      this.startRequest(element);
      var data = {};
      data[d_name] = value;
      
      $.ajax($.extend(true, {
        url: url,
        mode: "abort",
        port: "validate" + element.name,
        dataType: "json",
        data: data,
        success: function(response) {
          validator.settings.messages[element.name].remotevalidate = previous.originalMessage;
          var valid = response["success"] === true;
          if ( valid ) {
            var submitted = validator.formSubmitted;
            validator.prepareElement(element);
            validator.formSubmitted = submitted;
            validator.successList.push(element);
            validator.showErrors();
          } else {
            var errors = {};
            var message = response["message"] || validator.defaultMessage( element, "remote" );
            errors[element.name] = previous.message = message;
            validator.showErrors(errors);
          }
          previous.valid = valid;
          validator.stopRequest(element, valid);
        }
      }, param));
      return "pending";
}, "Remote validation failed");

$.validator.addClassRules("remote-data", { remotevalidate: true });


$.validator.addMethod("trim_spaces", function(value, element){
  element.value = trim(element.value)
  return true;
}, "Auto trim of leading & trailing whitespace");
$.validator.addClassRules("trim_spaces", { trim_spaces: true });

// Redactor validator
$.validator.addMethod("required_redactor", function(value, element, param) {
  return $(element).data('redactor').isNotEmpty();
}, (typeof I18n == "undefined") ? "This field is required." : I18n.t('js_translations.validator.required'))
$.validator.addClassRules("required_redactor", { required_redactor : true });

//Decimal Validator for Freshservice
$.validator.addMethod("decimal", function(value, element){
  var regexp = /^(?!-+$)-?\d{0,8}(\.\d{1,2})?$/;     
  return value.match(regexp);
}, jQuery.validator.format("Invalid Format. Eg: 12345678.90"));

$.validator.addMethod("validate_archive_field", function(value, element){
  //  Only archived fields will have this class
  return false;
}, jQuery.validator.format(I18n.t('js_translations.workflows.archived_error_message')));
$.validator.addClassRules("archived-workflow-field", {validate_archive_field: true})

$.validator.addClassRules("decimal", {decimal: true})

$.validator.addMethod("current_date", function(value, element){
    var start= new Date();
    var end = new Date(value);
    if (start > end) 
      return false
    return true
}, jQuery.validator.format("Due by should not be less than today's date"));
$.validator.addClassRules("current_date", {current_date: true})

  // Color hex validation rules
  $.validator.addMethod("color_field", function(hexcolor, element, param) {
    return /^#(?:[0-9a-fA-F]{3}){1,2}$/.test(hexcolor);
  }, "Please enter a valid hex color value.")
  $.validator.addClassRules("color_field", { color_field : true });

// validator to check the folder name presence in canned response

  $.validator.addMethod("presence_in_list", function(value, element) {
    return ($(element).data("list").indexOf(value.toLowerCase()) == -1 || $(element).data('current-folder') == value);
  }, "The name already exists.")
  $.validator.addClassRules("presence_in_list", { presence_in_list : true });

// validator to verify the size of an upload
$.validator.addMethod("zendesk_size_validity", function(value,element){
  var is_valid = true;
  if (!!window.FileReader){
    var newfile = jQuery(element)[0].files;

    if(newfile.length){
      is_valid = (newfile[0].size)/(1024*1024) <= 50;
    }
  }
  jQuery("#file_size_limit").toggle(!is_valid);
  return is_valid;
},jQuery.validator.format(''));

$.validator.addClassRules("zendesk_size_validity", { zendesk_size_validity: true });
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

$.validator.addMethod('validate_regexp', function(value, element) {
  var regExp = new RegExp('^/(.*?)/([gimy]*)$');
  var match = value.match(regExp);
  var is_valid = true;
  try {
      new RegExp(match[1], match[2]);
  }
  catch(err) {
    is_valid = false;
  }
  return is_valid;
}, "Invalid Regular Expression");

$.validator.addMethod("special_char", function(value, element) {
     return this.optional(element) || /([0-9a-zA-Z\s])$/.test(value);
}, "Spcial characters are not allowed.")
$.validator.addClassRules("special_char", { special_char : true });

$.validator.addMethod("require_from_group", function(value, element, options) {
  var $fields = $(options[1], element.form),
    $fieldsFirst = $fields.eq(0),
    validator = $fieldsFirst.data("valid_req_grp") ? $fieldsFirst.data("valid_req_grp") : $.extend({}, this),
    isValid = $fields.filter(function() {
      return validator.elementValue(this);
    }).length >= options[0];

  // Store the cloned validator for future validation
  $fieldsFirst.data("valid_req_grp", validator);

  // If element isn't being validated, run each require_from_group field's validation rules
  if (!$(element).data("being_validated")) {
    $fields.data("being_validated", true);
    $fields.each(function() {
      validator.element(this);
    });
    $fields.data("being_validated", false);
  }
  return isValid;
}, $.validator.format(I18n.t("js_translations.error_heading.atleast_one_field")));

$.validator.addClassRules("fillone", {
    require_from_group: [1,".fillone"]
});

$.validator.addMethod("ca_same_folder_validity", function(value, element) {
  var is_valid = true;
  var current_folder = $(element).data('currentFolder');
  if(current_folder == value)
    is_valid = false;
  return is_valid;
}, I18n.t("js_translations.same_folder_error"));

$.validator.addClassRules("ca_same_folder_validity", { ca_same_folder_validity: true });

$.validator.addMethod("field_maxlength", $.validator.methods.maxlength, I18n.t("js_translations.warning.max_length_generic"));   
$.validator.addClassRules("field_maxlength", { field_maxlength: 255 });

$.validator.addMethod("ticket_field_maxlength", $.validator.methods.maxlength, I18n.t("js_translations.warning.maxlength_restriction", { maxlength: 200 }));
$.validator.addClassRules("ticket_field_maxlength", { ticket_field_maxlength: 200 });

$.validator.addMethod("ws_name_field_maxlength", $.validator.methods.maxlength, I18n.t("js_translations.warning.maxlength_restriction", { maxlength: 100 }));
$.validator.addClassRules("ws_name_field_maxlength", { ticket_field_maxlength: 100 });

$.validator.addMethod("para_mini", function(value, element) {
  // separate max length check added as default jquery maxlength trims the value before check
	return this.optional( element ) || value.length <= 3000;
}, I18n.t("js_translations.warning.max_length_generic"));
$.validator.addClassRules("para-mini", { para_mini: true }); 

// commented in ITIL - already implemented
// $.validator.addClassRules("decimal", { number: true });

$.validator.addMethod("require_from_group", function(value, element, options) {
  var $fields = $(options[1], element.form),
    $fieldsFirst = $fields.eq(0),
    validator = $fieldsFirst.data("valid_req_grp") ? $fieldsFirst.data("valid_req_grp") : $.extend({}, this),
    isValid = $fields.filter(function() {
      return validator.elementValue(this);
    }).length >= options[0];

  // Store the cloned validator for future validation
  $fieldsFirst.data("valid_req_grp", validator);

  // If element isn't being validated, run each require_from_group field's validation rules
  if (!$(element).data("being_validated")) {
    $fields.data("being_validated", true);
    $fields.each(function() {
      validator.element(this);
    });
    $fields.data("being_validated", false);
  }
  return isValid;
}, $.validator.format(I18n.t("js_translations.error_heading.atleast_one_field")));

$.validator.addClassRules("fillone", {
    require_from_group: [1,".fillone"]
});

// validator to restrict agent from adding new requester during ticket creation
jQuery.validator.addMethod("onlySuggestedRequester", function(value, element) {
  var isValidEmail = false;
  var inputEmail = getSearchText(value).trim();
  var cachedRequesterData = jQuery(element).data("cachedRequester");
  jQuery.extend(jQuery.validator.messages, {onlySuggestedRequester: jQuery(element).data("mspEnabled") ? I18n.t("js_translations.error_heading.requester_not_exist_msp") : I18n.t("js_translations.error_heading.requester_not_exist")});
  var suggestedRequester = jQuery(element).data("suggestedRequester");

  var requested_for = jQuery(element).attr('id') != "helpdesk_ticket_email";
  var req_id = requested_for ? "#"+jQuery(element).attr("id") + "_id" : "#helpdesk_ticket_requester_id";

  if (ItilUtil.REGEX_EMAIL.test(inputEmail)){
    jQuery(req_id).val('');
  } else {
    if(inputEmail!="") {
      jQuery.extend(jQuery.validator.messages, {onlySuggestedRequester: I18n.t("js_translations.error_heading.invalid_email")});
      return false;
    }
  }
  
  if(inputEmail === "" || jQuery(element).data("requester") === inputEmail) {
    isValidEmail = true;
  }
  if(cachedRequesterData && !isValidEmail) {
    for(var searchText in cachedRequesterData) {
      var cachedReq = cachedRequesterData[searchText][0];
      if(cachedReq.match(/\<(.*)\>/) && cachedReq.match(/\<(.*)\>/)[1] === inputEmail) {
        isValidEmail = true;
        break;
      }
    }
  }

  if(suggestedRequester && suggestedRequester.length > 0 && !isValidEmail) {
    for(var i = 0; i < suggestedRequester.length; i++) {
        if(suggestedRequester[i].email === inputEmail) {
          isValidEmail = true;
          break;
        }
    }
  }
  
  if(isValidEmail) {
    jQuery(element).data("requester", inputEmail);
  }
  return isValidEmail;
},jQuery.validator.messages.onlySuggestedRequester)

function getSearchText(searchText) {
  if(searchText.indexOf('<') >= 0) {
    return searchText.match(/\<(.*)\>/) ? searchText.match(/\<(.*)\>/)[1] : searchText;
  } else {
    return searchText;
  }
}

// timepicker(input) module will add the data attribute based given input/selected value, we can make use of this for validation
$.validator.addMethod("time_input", function(value, element){
    var isValidTime = element.getAttribute("data-is-valid-time");
    if (value && isValidTime === "false") return false;
    return true;
}, '');
$.validator.addClassRules("time_input", { time_input: true });

// Validate attachment field using classes added by Business Rules
$.validator.addMethod("br_attachment", function(value, element){
  var form = jQuery(element).closest('form'),
      items = form.find('.attachment_list .attachment:visible, .attachments .item'),
      invalid_items = form.find('.invalid_attachment');
    if(jQuery('body').hasClass('change_new_form') || jQuery('body').hasClass('change-details'))
     items = form.find('.attachment_list .attachment:visible, .attachment_list .item');
  if(form.length && items.length && (invalid_items.length == 0 || invalid_items.length < items.length)){
    return true;
  }
  return false;
}, I18n.t("js_translations.attachment_required"));

$.validator.addClassRules("mandate-attachment-input", { br_attachment: true });

$.validator.addMethod("br_asset", function(value, element){
  return value != "";
}, I18n.t("js_translations.asset_required"));

$.validator.addClassRules("mandate-asset-input", { br_asset: true });

$.validator.addMethod("required_no_msg", function(value, element){
    if(value.trim() === "" || element.classList.contains('duplicate_webhook_key')){
        return false;
    }
    return true;
}, "");
$.validator.addClassRules("required_no_msg", { required_no_msg: true });

// // Validate effort format
$.validator.addMethod("effort_format",function(value, element){
  return (/^(([0-9]\d*(\.\d+)?)|([0-9]\d*[h]\s[0-9]\d*[m])|([0-9]\d*(\.\d+)?[h])|[0-9]\d*[m]|(^$))$/).test(value);}, 
  I18n.t("js_translations.invalid_effort_format"));

$.validator.addClassRules("effort_format", {
  effort_format: true
});

$.validator.addMethod(
  "number_range",
  function (value, element) {
    if (this.optional(element)) {
      return true;
    }

    // integer only (no decimals)
    if (!/^-?\d+$/.test(value)) {
      return false;
    }

    const LIMIT = "9223372036854775807";
    const digits = value[0] === "-" ? value.slice(1) : value; // Remove negative sign if present

    return (
      digits.length < 19 ||
      (digits.length === 19 && digits <= LIMIT)
    );
  },
  function (params, element) {
    const value = element.value;

    // format error
    if (!/^-?\d+$/.test(value)) {
      return I18n.t("js_translations.validation.number");
    }

    // range error
    return I18n.t("js_translations.validation.number_range");
  }
);

$.validator.addClassRules("number_range", {
  number_range: true
});

jQuery.validator.addMethod("field_inline_server_error", function() {
  // always fail the validation on once class added for the rule
  return false;
}, function(_, ele) {
  return $(ele).data('field-inline-server-error');
});

jQuery.validator.addClassRules("field-inline-server-error", { field_inline_server_error: true });

})(jQuery);
