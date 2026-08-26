function Signup(ctx) {
  this.pageData = {};
  this.custom_opts = {
    "main_element_type": "div",
    "container": "#signup-fields",
    "name_wrapper": "user",
    "options_wrapper": true,
    "replace_container": false,
    "level": 1,
    "dropdown_blank": true
  };
  this.ctx = ctx;
  this.init(ctx);
}

Signup.prototype = {

  init: function(context){
    var self = this;
    self.renderDOM(context);
    var $loader = jQuery('.results-loader');
    $loader.show();
    performServerCall({
      url: PAGE_URLS.signup+'?isApi=false', 
      type : 'GET',
      getPageData: true
    }).then(function(response){
      $loader.hide();
      jQuery('.signup-form-fields').removeClass('hide');
      self.pageData = response;
      self.renderFields();
    }).catch(function(error){ 
      console.log(error);
    });
  },

  renderDOM: function(context){
    setPageName(context);
    jQuery(PAGE_MAIN).html(
      PAGES_TEMPLATES.signup({
        siteKey: RECAPTCHA_CONST.siteKey,
        serverUrl: RECAPTCHA_CONST.serverUrl,
        invisibleRecaptcha: RECAPTCHA_CONST.invisibleRecaptcha
      })
    ); 
  },

  renderFields: function(){
    var self = this;

    jQuery.each(self.pageData.fields, function(index, field){
      if( (field.field_type === 'default_time_format') || (field.field_type === 'default_time_zone') || (field.field_type ==='default_language')) {
        field.show_only_options = true;
        if(field.field_type === 'default_time_format') {
          field.value = PORTAL.time_format;
        }
      }
      field.custom_name = field.default ? "user["+ field.name + "]" : "user[custom_field]["+ field.name+"]";
      PortalFormBuilder.init_cf(field, self.custom_opts, field.value);
    });
    triggerFSEvent({
      event: FSEVENTS.PAGEUPDATE,
      detail: {
        ctx: this.ctx,
        page: PAGE_NAME[this.ctx.routePath],
        data: this.pageData
      }
    });
    self.afterRender();
    self.bindEvents();
  },
  validateCaptcha: function(form) {
    // Execute reCAPTCHA
    var captcha = grecaptcha.enterprise ? grecaptcha.enterprise.execute() : grecaptcha.execute();
    captcha.then(function(token) {
      if (token) {
        var captchaInput = form.querySelector('input[name="g-recaptcha-response"]');
        
        // If reCAPTCHA response input doesn't exist, create it
        if (!captchaInput) {
          captchaInput = document.createElement('input');
          captchaInput.type = 'hidden';
          captchaInput.name = 'g-recaptcha-response';
          form.appendChild(captchaInput);
        }
        captchaInput.value = token;
        form.submit(); // Submit the form after appending the token
      } else {
        // Show error if reCAPTCHA token is missing or invalid
        new FSToastr({
          message: I18n.t("portal.common.invalid_captcha"), 
          type: 'error'
        }, false, true);
        return;
      }
    }).catch(function(err) {
      // Handle errors during reCAPTCHA execution
      console.error(err);
      new FSToastr({
        message: I18n.t("js_translations.common.recaptch_execution_failed"),
        type: 'error'
      }, false, true);
    });
  },

  afterRender: function(){
    var options = {

      errorPlacement: function(error, element) {
        if(element.hasClass("hasDatePicker") || element.hasClass("timepicker")) 
          error.insertAfter(element.closest('.control-element'));
        else if(element.hasClass("checkbox"))
          error.insertAfter(element.closest('.control-element').siblings('.control-label'));
        else
          error.insertAfter(element);
      },
      ignore: 'fieldset:hidden select, fieldset:hidden input, fieldset:hidden textarea',

      showErrors: function (errorMap, errorList) {
        this.defaultShowErrors();
        errorList.forEach(function(error) {
          // adding extra class for power select errors
          if(error.element.tagName === 'SELECT'){
            jQuery('#'+jQuery(error.element).attr('id')+'-error').addClass('powerselect-error');
          }
        });
      }

    };
    jQuery('#signup-form').validate(options);
    var captchaValidationFn = this.validateCaptcha.bind(this);
    // Handle form submission
    if(!RECAPTCHA_CONST.invisibleRecaptcha) {
      document.getElementById('signup-form').addEventListener('submit', function (e) {
        e.preventDefault(); // Prevent default form submission
        
        if(jQuery(this).valid()) { 
          // Only if form is valid → then validate captcha
          captchaValidationFn(this);
        }
      })
    }
  },

  bindEvents: function(){
    jQuery('#'+this.pageData.fields[0].field_type).focus().attr({'aria-describedby':'toast-message'});  
  }

}

function signup(ctx) {
  new Signup(ctx);
}