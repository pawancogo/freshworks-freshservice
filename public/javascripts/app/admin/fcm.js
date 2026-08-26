(function($) {
  var portalUrlOnLoad = $('#portal-url').val();
  var addCustomUrlBtn = jQuery('.add-custom-url-btn');
  var portalRedirect = jQuery('#custom-service-desk-url-wrapper').data('redirect-from-portal');
  var customUrlField = jQuery('#custom-service-desk-url-field');
  var allowCustomURLEdit = jQuery('#custom-service-desk-url-wrapper').data('allow-custom-url');

  function hasClientField() {
    return jQuery('.portal-form-new #client_form_field').length > 0;
  }

  if (!portalRedirect || allowCustomURLEdit) {
    if (portalUrlOnLoad === '') {
      customUrlField.hide();
      addCustomUrlBtn.parent().show();
    } else {
      customUrlField.show();
      addCustomUrlBtn.parent().hide();
    }
  }

  // Custom Validation To Validate Cname Entry
  $('#portal-url').parents('form').validate({
    submitHandler: function(form) {
      var portalUrlOnSubmit = $('#portal-url').val().trim();
      if( portalUrlOnSubmit != portalUrlOnLoad && portalUrlOnSubmit != '' && $('#ssl-validation').val() == ''){
        $('#portal-url').trigger('blur');
        $('#error-block-complete').show();
        return true;
      }else {
        $('#error-block-complete').hide();
      }
      
      // Check for React validation if available
      var input = form.querySelector('#validate-react-field');
      if (input) {
        input.dispatchEvent(new Event('validate'));
        if (input.hasAttribute('invalid')) {
          return false;
        }
      }
      
      hasClientField() ? $(form).trigger('portal.submit') : form.submit();
    }
  });
})(jQuery);

jQuery(document).ready(function(){
  var portalUrlSelector = jQuery('#portal-url');
  var portalUrlOnLoad = portalUrlSelector.val();
  var loader = jQuery('#loader');
  var sslInfo = jQuery('#ssl-info');
  var statusDiv = jQuery('#status');
  var sslValidationInput = jQuery('#ssl-validation');
  var editBut = jQuery('#edit-btn');
  var errorBlockDiv = jQuery('#error-block');
  var errorBlockCompleteDiv = jQuery('#error-block-complete');
  var cnameBut = jQuery('.cname-but');
  var errorVerificationDiv = jQuery('#error-verification');
  var cnameValueDiv = jQuery('#cname-value');
  var sslMigrationDiv = jQuery('#ssl-migration');
  var addSslBut = jQuery('#add-ssl-but');
  var addCustomUrlBtn = jQuery('.add-custom-url-btn');
  var customUrlField = jQuery('#custom-service-desk-url-field');
  var cancelEditBtn = jQuery('#cancel-edit');
  var editCustomUrlSelector = jQuery('#edit-portal-url');
  var portalRedirect = jQuery('#custom-service-desk-url-wrapper').data('redirect-from-portal');
  function hasClientField() {
    return jQuery('.portal-form-new #client_form_field').length > 0;
  }
  // To Show Status Of Custom Domain
  if(portalUrlOnLoad != ''){
    loader.show();
    var msg;
    privateApiAjax({
      type: 'GET',
      url: API_V2_PATH + '/fcm/get_certificate_status',
      dataType: 'json',
      data: { fcm: {custom_domain: portalUrlOnLoad } },
      success: function(data) {
        if(data.success){
          if(data.success != '404'){
            portalUrlSelector.addClass('input-disabled');
            if(data.status){
              msg = data.msg;
              statusDiv.show();
              jQuery('#status-info').html(msg);
              if(data.status_code == 'in_progress'){
                jQuery('#status-cname').html(portalUrlOnLoad);
                jQuery('#status-default-url').html('https://' + current_account_full_domain.domainName);
              }
              jQuery('#badge-status').addClass('badge_'+data.status_code).text(data.status);
              sslValidationInput.val('true');
              if(data.status_code == 'active'){
                editBut.show();
              }
            }
            cancelEditBtn.hide()
          } else if(data.success == '404'){
            portalUrlSelector.addClass('input-disabled');
            editBut.show();
            cancelEditBtn.hide()
            if(jQuery('#ssl-enabled-flag').val() != 'true'){
              sslMigrationDiv.show();
            }
          }
        } else {
          toastr.error(I18n.t('js_translations.common.something_went_wrong'));
        }
      },
      error: function(data) {
        toastr.error(I18n.t('js_translations.common.something_went_wrong'));
      },
      complete: function(data) {
        loader.hide();
      }
    });
  }

  function generateAndSetCnameValue(htmlElement) {
    privateApiAjax({
      type: 'POST',
      url: API_V2_PATH + '/fcm/create_cname',
      dataType: 'json',
      data: ItilUtil.jsonStringifyWrapper({ fcm: {custom_domain: portalUrlSelector.val()} }),
      success: function(data) {
        if(data.success){
          htmlElement.text(data.cname_domain);
        } else {
          toastr.error(I18n.t('js_translations.common.something_went_wrong'));
        }
      },
      error: function(data) {
        toastr.error(I18n.t('js_translations.common.something_went_wrong'));
      }
    });
  }

  // Validate Cname
  portalUrlSelector.on('blur', function(){
    var formEle = jQuery(this);
    var portalUrlOnSubmit = formEle.val().trim();
    if(formEle.valid() && portalUrlOnSubmit !== ''){
      loader.show();
      privateApiAjax({
        type: 'GET',
        url: API_V2_PATH + '/fcm/validate_domain',
        dataType: 'json',
        data: { fcm: {custom_domain: portalUrlOnSubmit} },
        success: function(data) {
          if(data.success){
            errorBlockDiv.hide();
            sslInfo.show().css('display','inline-flex');
          } else {
            sslInfo.hide();
            errorBlockDiv.show();
            errorBlockCompleteDiv.hide();
          }
        },
        error: function(data) {
          toastr.error(I18n.t('js_translations.common.something_went_wrong'));
        },
        complete: function(data) {
          loader.hide();
        }
      });
    } else {
      sslInfo.hide();
      errorBlockDiv.hide();
      errorBlockCompleteDiv.hide();
    }
  });
  portalUrlSelector.on('input',function(){
    sslValidationInput.val('');
    cancelEditBtn.show();
  });

  // Copy Button
  cnameBut.on('click', function(){
    var element = jQuery(this);
    ItilUtil.copyContent(element.prev().attr('id'));

    var tippyInstance = element[0]._tippy;
    var copiedText = I18n.t('js_translations.common.copied');

    element.attr('data-original-title', copiedText);

    if (tippyInstance) {
      tippyInstance.setContent(copiedText);
      tippyInstance.show();
    }
  });
  cnameBut.on('mouseout',function(){
    var element = jQuery(this);
    var originalText = I18n.t('js_translations.common.copy');

    element.attr('data-original-title', originalText);

    var tippyInstance = element[0]._tippy;
    if (tippyInstance) {
      tippyInstance.setContent(originalText);
    }

  });

  // Create Cname
  addSslBut.on('click', function(){
    jQuery('#cname').text(portalUrlSelector.val());
    errorVerificationDiv.hide();
    generateAndSetCnameValue(cnameValueDiv);
  });

  // Migration Enable SSL But
  jQuery('#ssl-btn').on('click', function(){
    addSslBut.trigger("click");
  });

  // SSL Verification Dialog
  jQuery(document).on('click', '#ssl-freshdialog-submit', function(){
    privateApiAjax({
      type: 'POST',
      url: API_V2_PATH + '/fcm/validate_cname',
      dataType: 'json',
      data: ItilUtil.jsonStringifyWrapper({ fcm: {custom_domain: portalUrlSelector.val(), cname_domain: cnameValueDiv.text()} }),
      success: function(data) {
        if(data.success){
          sslInfo.hide();
          jQuery('#ssl-freshdialog').modal('hide');
          portalUrlSelector.addClass('input-disabled');
          sslValidationInput.val('true');
          portalUrlSelector.parents('form').trigger(hasClientField() ? 'portal.submit': 'submit');
        } else {
          errorVerificationDiv.show();
        }
      },
      error: function(data) {
        toastr.error(I18n.t('js_translations.common.something_went_wrong'));
      }
    });
  });

  jQuery(document).on('click', '#ssl-conf-but', function(){
    jQuery('#warn-cname').text(portalUrlSelector.val());
  });

  jQuery(document).on('click', '#cname-details', function(){
    jQuery('#details-cname').text(portalUrlSelector.val());
    generateAndSetCnameValue(jQuery('#details-cname-value'));
  });
  
  // SSL Confirmation Dialog
  jQuery(document).on('click', '#ssl-confirmation-freshdialog-submit', function(){
    jQuery('#ssl-confirmation-freshdialog').modal('hide');
    addSslBut.trigger("click");
  });

  // Edit Portal Url Dialog
  jQuery(document).on('click', '#edit-url-freshdialog-submit', function(){
    statusDiv.hide();
    sslMigrationDiv.hide();
    portalUrlSelector.removeClass('input-disabled');
    jQuery('#edit-url-freshdialog').modal('hide');
    editBut.hide();
  });

  //Edit service desk url input
  editCustomUrlSelector.on('input', function (e) {
    var val = editCustomUrlSelector.val();
    val.length <= 0 ? jQuery('#edit-portal-url-freshdialog-submit').attr('disabled', true) : jQuery('#edit-portal-url-freshdialog-submit').attr('disabled', false);
  });

  // Add Custom Url Button
  addCustomUrlBtn.off('click').on('click', function (e) {
    e.preventDefault();
    e.stopPropagation();
    customUrlField.show();
    addCustomUrlBtn.parent().hide();
    if (jQuery("#portal-url").hasClass("input-disabled") || jQuery("#portal-url").hasClass("disabled")) {
      cancelEditBtn.hide();
    } else {
      cancelEditBtn.show();
    }
  });

  //Cancel Url Edit Button
  cancelEditBtn.on('click', function (e) {
    e.preventDefault();
    e.stopPropagation();
    customUrlField.hide();
    addCustomUrlBtn.parent().show();
    portalUrlSelector.val('')
  });

  function regexTestAccountUrl(string) {
    var regex = /^(?=.*?[a-z])(?!.*--)[a-z\d]+[a-z\d-]*[a-z\d]+$/
    return regex.test(string)
  }

  jQuery(document).off('click', '#edit-portal-url-freshdialog-cancel,#edit-portal-url-freshdialog .close').on('click', '#edit-portal-url-freshdialog-cancel,#edit-portal-url-freshdialog .close', function (e) {
    jQuery('.ficon-warning-rounded').hide();
    jQuery('.error-text').text("");
    editCustomUrlSelector.val("");
  })

  //Edit Url Input Validation
  jQuery(document).on('click', '#edit-portal-url-freshdialog-submit', function (e) {
    var customUrlVal = editCustomUrlSelector.val();
    if (customUrlVal.length < 3) {
      jQuery('.ficon-warning-rounded').show();
      jQuery('.error-text').text(I18n.translate("js_translations.account.edit_service_desk_url.validation_error.error1"));
      return;
    } else if (customUrlVal.length > 64) {
      jQuery('.ficon-warning-rounded').show();
      jQuery('.error-text').text(I18n.translate("js_translations.account.edit_service_desk_url.validation_error.error4"));
      return;
    } else if (!regexTestAccountUrl(customUrlVal)) {
      jQuery('.ficon-warning-rounded').show();
      jQuery('.error-text').text(I18n.translate("js_translations.account.edit_service_desk_url.validation_error.error2"));
      return;
    }
    var data = {
      "sub_domain": customUrlVal
    }
    privateApiAjax({
      type: 'PATCH',
      url: `/account/change_sub_domain_url`,
      data: JSON.stringify(data),
      success: function (data) {
        jQuery('.error-block').hide();
        const PROTOCOL = window.location.protocol ? window.location.protocol + '//' : 'https://';
        const PATH = '/account/edit';
        var returnUrl = PROTOCOL + data.url + PATH;
        if (data.status == "success") {
          if (portalRedirect) {
            returnUrl = PROTOCOL + data.url + default_portal_edit_redirect_url;
          }
          toastr.success('successfully changed the domain', "", {
            extendedTimeOut: 0, timeOut: 500, onHidden: function () {
              window.location.replace(returnUrl);
            }
          });
        }
      },
      error: function (err) {
        if (err.status !== 422) {
          toastr.error(I18n.t('js_translations.common.something_went_wrong'));
        } else {
          jQuery('.ficon-warning-rounded').show();
          jQuery('.error-text').text(I18n.translate("js_translations.account.edit_service_desk_url.validation_error.error3"));
        }
      }
    });
  });

  jQuery(document).on('click', '#edit-portal-url-btn', function (e) {
    e.preventDefault();
    e.stopPropagation();
    var val = editCustomUrlSelector.val();
    if (val.length < 1) {
      jQuery('#edit-portal-url-freshdialog-submit').attr('disabled', true)
    }
  });

});
