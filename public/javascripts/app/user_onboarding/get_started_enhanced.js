var UserOnboarding = ProtoClass.create({
  steps: jQuery("#quick-start-steps .step"),
  stepTabContent: jQuery("#quick-start-step-content"),
  onboardingAjaxUrls: {
    get_onboarding_progress: "/admin/getting_started/onboarding_progress",
    get_onboarding_template: "/admin/getting_started/onboarding_template",
    get_started_steps_progress_status: "/admin/getting_started/progress"
  },

  init: function(isEsmCloudType) {
    this.loadOnboardingTemplate(TEMPLATE.PERSONALISATION, isEsmCloudType ? 3000 : 2000);
  }, 
  
  loadOnboardingTemplate: function(templateType, timeOut) {
    var reqData = {
      url: user_onboarding.onboardingAjaxUrls.get_onboarding_template,
      data: { element: templateType },
    };
    user_onboarding.ajaxRequest(reqData).then(function(response) {
      setTimeout(function() {
        jQuery('.getting-started-v5 .page-wrapper').html(response);
      }, timeOut);
    });
  },

  ajaxRequest: function(options) {
    var jsonAjax = {
      type: "GET",
    };

    for (var opt in options) {
      jsonAjax[opt] = options[opt];
    }

    if (jsonAjax.headers && !jsonAjax.headers["Content-Type"]) {
      jsonAjax.headers["Content-Type"] = "application/json";
    }

    return new Promise(function(resolve, reject) {
      if (!navigator.onLine) {
        reject({ errorCode: "no_internet" });
      } else {
        jsonAjax.success = function(data) {
          resolve(data);
        };
        jsonAjax.error = function(err, err2, err3) {
          ItilUtil.showToastr(I18n.t("js_translations.common.something_went_wrong"), "error");
          reject(err);
        };

        jQuery.ajax(jsonAjax);
      }
    });
  }
});

var SetupQuestionnaire = ProtoClass.create({
  initialize: function(options = {}){
    this.is_esm_cloud_type = options.is_esm_cloud_type;
  },

  init: function() {
    this.initializeDropdowns();
    var saveQuestionnaire = jQuery("#start-setup");
    var formInputs = jQuery("#question-container :input");
    var questions = jQuery("#question-container .question");
    var isEsmCloudType = this.is_esm_cloud_type;

    // form validation to check if all inputs are filled
    formInputs.on('change', function() {
      saveQuestionnaire.attr('disabled', false);
      var isValid = true;
      questions.each(function() {
        // Checking if dropdown and radio button has value
        if((jQuery(this).find('input:radio').length && !jQuery(this).find('input:radio').is(':checked')) ||
            jQuery(this).find('select').length && !jQuery(this).find('select').val().length) {
          isValid = false;
        }
      });
      saveQuestionnaire.attr('disabled', !isValid);
    });
    saveQuestionnaire.on("click", function() {
      /**
       * form the request payload 'formData'
       * {{ques_key : [option1, option2]}}
      */ 
      var formData = {};
      var payload = {};
      questions.each(function() {
        var checkedRadio = jQuery(this).find('input:radio:checked');
        var select = jQuery(this).find('select');
        var currentInput = checkedRadio.length ? checkedRadio : select;
        // input name and value attributes
        var inputName = currentInput.eq(0).attr('name');
        var inputValue = currentInput.eq(0).val();
        // setting input value and name in formdata in array format
        formData[inputName] = currentInput.attr('multiple') ? inputValue : [inputValue];
      });
      payload = isEsmCloudType ? {
        cloud_type: {
          msp: false,
          template_type: WS_OPTION_MAP[formData.q1[0]] || 'other',
          name: "ESM"
        }
      } : { completed_item: 'personalization', item_value: formData };

      let submitUrl = isEsmCloudType ? "/api/_/workspaces/signup" : user_onboarding.onboardingAjaxUrls.get_started_steps_progress_status;

      jQuery(".questionnaire-guide").addClass('hide');
      jQuery(".button-container").addClass('hide');
      jQuery(".questionnaire-submit-loader").removeClass('hide');

      // Save personalisation progress
      privateApiAjax({
        type: "POST",
        dataType: 'JSON',
        url: submitUrl,
        data: ItilUtil.jsonStringifyWrapper(payload),

        success: function(resp) {
          if(saveQuestionnaire.attr('data-onboarding-guide-enabled') === 'true') {
            window.open('/a/onboarding', '_self');
          } else {
            window.open('/a/dashboard', '_self');
          }
        },
        error: function(data) {
          jQuery(".questionnaire-guide").removeClass('hide');
          jQuery(".button-container").removeClass('hide');
          jQuery(".questionnaire-submit-loader").addClass('hide');
          console.error('Error:', data);
        }
      });
    });
  },
  /** 
  * Initialise select2 dropdowns
  **/
  initializeDropdowns: function() {

    // Initialising multiselect dropdown
    jQuery('.onboarding-multiselect').each(function(_, el){
        var select2 = jQuery(el).select2({
          placeholder: I18n.t('js_translations.select'),
          closeOnSelect: false,
          width: '100%',
          dropdownCssClass: 'onboarding-select',
          formatResult: function(option) {
              // Showing the options with a checkbox
              if(jQuery(option.element).hasClass('has_sub_description')) {
                return "<div class='multiselect-option with-description'><label><span class='checkbox'></span><span class='dropdown-option-label'><span>" + option.text.split('\n')[1].trim() + "</span><span class='dropdown-option-description'>" + option.text.split('\n')[2].trim() + "</span></span></label></div>";
              }
              return "<div class='multiselect-option'><label><span class='checkbox'></span>" + option.text + "</label></div>";
          },
          formatSelection: function(option) {
            return option.text;
          }
        }).data('select2');
    
        initSelect2Multiselect(select2);
    });
    
    /** 
      * Update the selected option as custom text
    **/
    jQuery('.onboarding-multiselect').on('change', function(e) {
      if(!e.val.length) {
        jQuery(this).parent().find('.select2-custom-text').remove();
        return;
      }

      var selected;
      if(e.val.length > 1) {
        selected = I18n.t('js_translations.user_onboarding.dropdown_options_selected', {count: e.val.length});
      } else  {
        // If only one option is selected, show the option text
        var data = jQuery(this).select2('data');
        if(jQuery(data[0].element).hasClass('has_sub_description')) {
          selected =  data[0].text.split('\n')[1].trim();
        } else {
          selected = data[0].text;
        }
      }

      // Show text 'n options selected' when more than one options are selected
      var selectedText = "<li class='select2-custom-text'>" + selected + "</li>";
      
      jQuery(this).parent().find('.select2-custom-text').remove();
      jQuery(this).parent().find('.select2-choices').prepend(selectedText);
      
    });


    // Initialise industry select with select2
    jQuery('#industry-select').select2({
      placeholder: I18n.t('js_translations.select'),
      width: '100%',
      dropdownCssClass: 'onboarding-select',
      minimumResultsForSearch: -1
    });

    // Initialise role select with select2
    jQuery('#role-select').select2({
      placeholder: I18n.t('js_translations.select'),
      width: '100%',
      dropdownCssClass: 'onboarding-select',
      minimumResultsForSearch: -1,
      formatResult: function(option) {
          // Showing the options with a sub text 
          return "<div class='dropdown-option-label'>" + option.text.split('\n')[1].trim() + "</div> <p class='dropdown-option-description'>" + option.text.split('\n')[2].trim() + "</p>";
      },
      formatSelection: function(option) {
        return option.text.split('\n')[1].trim();
      }
    });
  }
});

var UserEmailActivation = ProtoClass.create({
  init: function() {
    var resendEmail = jQuery(".mandatory-user-activation .mandatory-user-activation-content #resend-email");

    resendEmail.on("click", function() {
      jQuery.ajax({
        url: resendEmail.data().activationUrl,
        type: 'PUT',
        dataType: "JSON",
        success: function () {
          ItilUtil.showToastr(I18n.t('js_translations.user_onboarding.activation_email_sent'), "success");
        },
        error: function () {
          ItilUtil.showToastr(I18n.t("js_translations.common.something_went_wrong"), "error");
        }
      });
    });
  }
});
