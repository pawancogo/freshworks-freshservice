/*jslint browser: true es5: true */
/*global  App, alert */
window.App = window.App || {};
window.App.Admin = window.App.Admin || {};
window.ctl_uploaded_languages = {};

(function ($) {
  "use strict";
  App.Admin.LanguageSettings = {

    onVisit: function () {
      this.initialize();
      this.bindHandlers();
    },

    initialize: function () {
      this.supportedLangEl = $("#account_supported_languages");
      this.portalLanguages = $('#manage_languages_form').data().portalLanguages || [];
      this.portalLanguageConfig();
    },

    portalLanguageConfig: function () {
      var $this = this, initialSelectedOptions, key, langCode, visible, optionElements;      
      // Generate the already selected options html
      //code for unsupported browsers ====> selectedOptions is not supported in IE
      optionElements = this.supportedLangEl.get(0).selectedOptions || this.supportedLangEl.find("option:selected");
      initialSelectedOptions = optionElements || [];
      for (key = 0; key < initialSelectedOptions.length; key += 1) {
        langCode = $(initialSelectedOptions[key]).val();
        visible = (this.portalLanguages.indexOf(langCode) !== -1);
        $this.addSingleLanguage(initialSelectedOptions[key], visible, false);
      }
    },

    bindHandlers: function () {
      $("body").on('submit.language_settings', '#manage_languages_form', this.validateLanguage);
      $("body").on('click.language_settings', '.delete-lang-confirm', this.removeLanguage);

      //The event 'select2-selecting' is only for 3.5.x versions of select2, the event is differnt in newer version
      $('#account_supported_languages').on('select2-selecting', $.proxy(function (e) {
        this.addSingleLanguage(e.object.element, false, true);
      }, this));
    },

    addSingleLanguage: function (el, visible, newAddition) {
      var langCode = $(el).val();
			var tempateVariables = {
					langName: $(el).text(),
					langCode: langCode,
					visibleText: (visible ? App.Admin.LanguageSettings.msgPortalVisible : App.Admin.LanguageSettings.msgPortalHidden),
					activeClass: (visible ? "active" : ""),
					disabled: (visible ? '' : 'disabled')
			};
      var newLangEl = HBSUtils.getTemplate('custom_translation/selected_language')({ variables:tempateVariables })
      if (newAddition) {
        $(newLangEl).prependTo('#manage_languages_form .selected-languages');
        $('#'+langCode).animateHighlight();
        $('.edit-'+langCode).hide();
        $('.status-'+langCode).hide();
      } else {
        $(newLangEl).appendTo('#manage_languages_form .selected-languages');
      }

      var selectedLangugages = jQuery("#account_supported_languages").val();
      if(selectedLangugages && selectedLangugages.length >= 1){
        var url = API_V2_PATH + '/custom_translation/translated_languages';
        privateApiAjax({
          url: url,
          type: 'GET',
          success: function(data){
            _.each(data, function(el){
              if(el[1]){
                ctl_uploaded_languages[el[0]] = true;
              }
            });
            if(data.length){
              for (var i = 0; i < data.length; i++) {
                var lang = jQuery('.status-' + data[i][0]);
                lang.find('.status_icon').hide();
                if(data[i][1]) {
                  lang.find('.uploaded').show();
                } else {
                  lang.find('.outdated').show();
                }
              }
            }else{
              if(localStorage.getItem('translation_helptext_read') === null){
                jQuery('.translation_helptext').show();
              }
            }
          }
        });     
      }
    },
    
    validateLanguage: function (ev) {
      if (($.inArray($("#account_main_portal_attributes_language").val(), $("#account_account_additional_settings_attributes_supported_languages").val())) !== -1) {
        ev.preventDefault();
        alert(App.Admin.LanguageSettings.INVALID_LANGUAGE_ALERT);
      }
    },

    removeLanguage: function (e) {
      var langCode = $(this).data().langCode;
			var supportedLangEl = $("#account_supported_languages");
      $(supportedLangEl).select2('val', (supportedLangEl.val() || []).reject(function (a) {return a === langCode; })).trigger('change');
      $(this).closest('.lang-selected-option').remove();
    },

    onLeave: function () {
      $('body').off('.language_settings');
    }

  };
}(window.jQuery));
