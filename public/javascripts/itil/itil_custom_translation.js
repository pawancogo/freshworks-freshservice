jQuery(document).ready(function(){

  jQuery('.selected-primary .language-flags-sprite').addClass(primaryLanguage);

  var sidepanel = new sideModal();
  var language_code_delete;
  var language_code_edit;
  var translation_unavailable_section = jQuery('#translation_unavailable');
  var translation_available_section = jQuery('#translation_available');
  var translation_upload_form = jQuery('#drop-area');
  var translation_upload_form_buttons = jQuery('.upload_selected_file_section');
  var delete_translation_inline_popup = jQuery('.delete_translation_inline_popup');
  var translation_exists_warning = jQuery('#delete-warn');
  var upload_file_input = jQuery('#yml-translation-file');

  if(localStorage.getItem('translation_helptext_read') === "true"){
    jQuery('.translation_helptext').hide();
  }

  function customAjax(payload){
    var url = API_V2_PATH + payload.url;
    var defaults = {
      dataType: 'JSON',
      url: url,
      error: function(data){
        if(data.responseText) {
          toastr.error(JSON.parse(data.responseText).message);
        } else {
          toastr.error(I18n.t('js_translations.common.something_went_wrong'));
        }
        jQuery('#file-upload-submit').text(I18n.t('js_translations.common.upload')).prop('disabled', false);
        jQuery('#sideModal-close').trigger('click');
        jQuery('#delete-yml').prop('disabled', false);
      }
    }
    privateApiAjax(jQuery.extend(payload, defaults));
  }

  function getLangInfo(lang_code){
    var url = "/custom_translation/manage/" + lang_code;
    customAjax({
      url: url,
      type: 'GET',
      success: function(res){
        if(res['yml_file'] !== null){
          translation_available_section.show();
          translation_unavailable_section.hide();
          jQuery('#old-file').text(res["yml_file"]);
          jQuery('#last-mod').text(I18n.t('js_translations.custom_translation.uploaded') + " " + res["created_at"]);

          // re-uploaded hide (outdated/not uploaded) and show uploaded
          if(!jQuery('#'+lang_code).find('.outdated').is(':visible') || lang_code in ctl_uploaded_languages){
            jQuery('#'+lang_code).find('.outdated, .not-uploaded').hide();
            jQuery('#'+lang_code).find('.uploaded').show();
          }
        }
        else{
          translation_unavailable_section.show();
          translation_upload_form.show();
          translation_available_section.hide();
          translation_upload_form_buttons.hide();
        }
      },
    });
  }

  function multiFileError() {
    jQuery('.multiple-file-error').show().text(I18n.t('js_translations.common.multiple_file_error')).delay(5000).fadeOut();
    upload_file_input.val('');
    jQuery('.upload-container').show();
    jQuery('.uploaded-files-list').addClass('hide');
  };

  function handleFileSelect(evt) {
    var files = evt.target.files[0];
    var reader = new FileReader();
    reader.readAsDataURL(files);
    reader.onload = (function(file) {
      return function() {
        translation_upload_form_buttons.show();
        translation_upload_form.hide();
        jQuery('.selected_translation_yml').text(file.name + " (" + file.size/1000 + "KB)");
      };
    })(files);
  }

  jQuery('body').on('click', '.manage_lang', function(e){
    e.preventDefault();
    if(_.include(ct_supported_languages, this.id)){
      getLangInfo(jQuery(this).attr('id'));
      sidepanel.initialize('manage-translation-form');
      jQuery('.import-heading').attr('current_lang', jQuery(this).attr('name')).attr('language_code', this.id).text(jQuery(this).attr('name') + " " + I18n.t('js_translations.custom_translation.translation'));
      language_code_edit = jQuery(this).attr('id');
      translation_exists_warning.hide();
      jQuery('#new-file').text(jQuery(this).attr('name') + "_translation.yml");
    }
  });

  jQuery('#file-upload-submit').on('click', function(e){
    e.preventDefault();
    if(upload_file_input.val().length) {
      jQuery('#file-upload-submit').text(I18n.t('js_translations.common.uploading')).prop('disabled', true);
      var lang_code = language_code_edit;
      var url = "/custom_translation/upload/" + lang_code;
      customAjax({
        url: url,
        type: 'POST',
        data: new FormData(translation_upload_form.find('form')[0]),
        cache: false,
        contentType: false,
        processData: false,
        success: function(res) {
          jQuery('#file-upload-submit').text(I18n.t('js_translations.common.upload')).prop('disabled', false);
          toastr.success(I18n.t('js_translations.custom_translation.upload_success'));
          getLangInfo(lang_code);
          // uploaded language
          ctl_uploaded_languages[lang_code] = true;
        }
      });
    }else{ 
      jQuery('.no-file-error').show().delay(5000).fadeOut(); 
    }
  });

  jQuery('#delete-yml').on('click', function(e){
    var lang_code = language_code_edit;
    var url = "/custom_translation/reset/" + language_code_edit;
    e.preventDefault();
    jQuery('#delete-yml').prop('disabled', true);
    translation_exists_warning.hide();
    upload_file_input.val('');
    customAjax({
      url: url,
      type: 'PUT',
      success: function(res) {
        jQuery('#delete-yml').prop('disabled', false);
        jQuery('#cancel-delete').trigger('click');
        translation_available_section.hide();
        translation_unavailable_section.show();
        translation_upload_form_buttons.hide();
        translation_upload_form.show();
        jQuery('#'+lang_code).find('.status_icon').hide();
        jQuery('#' + lang_code).find('.not-uploaded').show();
        delete ctl_uploaded_languages[lang_code];
      }
    });
  });

  jQuery(document).on("click", '#language-delete-confirmation-submit', function(){
    jQuery('#delete-lang-confirm-' + language_code_delete).trigger('click');
    jQuery('#manage_languages_form').submit();
  });

  jQuery('#manage_languages_submit').on('click', function(){
    jQuery(this).addClass('disabled');
    jQuery('#manage_languages_form').submit();
  });

  jQuery(".add_language_icon").click(function(){
    jQuery('#account_supported_languages').select2('open');
  });

  jQuery('#default-download-submit').on('click', function(e){
    e.preventDefault();
    location.href = API_V2_PATH + '/custom_translation/download_default';
  });

  jQuery('#file-download-submit').on('click', function(e){
    e.preventDefault();
    location.href = API_V2_PATH + "/custom_translation/download/" + language_code_edit; 
  });

  jQuery('.translation_helptext .close').on('click', function(e){
    e.preventDefault();
    jQuery('.translation_helptext').hide();
    localStorage.setItem('translation_helptext_read', true);
  });

  jQuery('body').on('click', '.delete-lang',function(e){
    e.stopPropagation();
    language_code_delete = jQuery(this).data('langCode');
    if(_.include(ct_supported_languages, language_code_delete)){
      jQuery('.supported_language').text(I18n.t("js_translations.custom_translation.delete_associated_items", { 
        lang: jQuery(this).data('langName')
      }));
      jQuery('#delete-modal').trigger('click');
    }else{
      jQuery('#delete-lang-confirm-' + language_code_delete).trigger('click');
    }
  });

  jQuery('#file-reset-submit').on('click', function(e){
    e.preventDefault();
    jQuery(this).addClass('disabled');
    delete_translation_inline_popup.find('.delete-message').text(I18n.t('js_translations.custom_translation.delete_translation_warning', { language: jQuery('.import-heading').attr('current_lang') }))
    delete_translation_inline_popup.show();
  });

  jQuery('#cancel-delete').on('click', function(e){
    e.preventDefault();
    jQuery('#file-reset-submit').removeClass('disabled');
    delete_translation_inline_popup.hide();
    translation_exists_warning.hide();
  });

  jQuery('#file-re-upload').on('click', function(e){
    e.preventDefault();
    translation_upload_form_buttons.hide();
    translation_exists_warning.show();
    jQuery('#cancel-delete').trigger('click');
    upload_file_input.val('').trigger('click');
  });

  jQuery('#file-cancel-submit').on('click', function(e){
    e.preventDefault();
    var current_lang = jQuery('.import-heading').attr('language_code');
    if(current_lang in ctl_uploaded_languages){
      translation_available_section.show();
      translation_unavailable_section.hide();
    }else{
      translation_upload_form.show();
      translation_upload_form_buttons.hide();
    }
    upload_file_input.val('');
  });

  jQuery('body').on('click', '#sideModal-close',function(e){
    e.preventDefault();
    jQuery('#file-cancel-submit').trigger('click');
  });

  // Drag and Drop file 
  var drop = jQuery("#yml-translation-file");
  drop.on('dragenter', function (e) {
    translation_upload_form.addClass('dragging');
  }).on('dragleave dragend mouseout drop', function (e) {
    translation_upload_form.removeClass('dragging');
  });

  jQuery(document).on('change', '#yml-translation-file', function(e){
    if(/(.yml)$/.test(jQuery(this).val())) {
      translation_unavailable_section.show();
      translation_available_section.hide();
      var current_lang = jQuery('.import-heading').attr('language_code');
      if(current_lang in ctl_uploaded_languages){
        translation_exists_warning.show();
      }
      handleFileSelect(e);
    }else { 
      multiFileError();
    }
  });
});
