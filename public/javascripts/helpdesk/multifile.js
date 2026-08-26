if(!window.Helpdesk) Helpdesk = {};

Helpdesk.Multifile = {	
    
    FILE_LOCATION : /^.*[\\\/]/ ,

    load: function(){
        // jQuery("input[fileList]").each( function () {
        //     console.log("Attachment form " + this);
        //     Helpdesk.Multifile.addEventHandler(this);
        // });
        Helpdesk.Multifile.template = jQuery("#file-list-template").template();
    },

    onFileSelected: function(input){ 
        if(jQuery(input).css("display") != "none"){
           this.duplicateInput(input);
           if (!this.addFileToList(input)) {
                jQuery(input).remove();
           }
           else {
                this.saveAttachment(input);
           }
        }
        Helpdesk.Multifile.addValidation(input);
    },

    saveAttachment: function(input){
        var inputfile = jQuery(input);
        file = inputfile[0].files[0];
        input_id = input.id;
        if(input_id == undefined) {
            input_id = input[0].id;
        }
        var parent_div = jQuery("a[inputid="+input_id+"]").parents('.item');
        var remove_link = parent_div.find("a")[0];
        jQuery("<div class='loading loading-box pull-left'></div>").insertBefore(remove_link);
        remove_link.hide();
        var controller = this.getController(input_id);
        var reader = new FileReader();
        const fileLastModifiedAt = ItilUtil.getLastFileModifiedTime(file.lastModified);
        reader.onload = function (e) {
          var newFile  = {
               'content'                : reader.result,
               'content_updated_at'     : fileLastModifiedAt,
               'content_file_name'      : file.name,
               'content_file_size'      : file.size,
               'content_content_type'   : file.type
          };
          jQuery('.has_attachment_form, .has_attachment_form + .dropdown-toggle').addClass("disabled");
          privateApiAjax({
              type:"POST",
              url: API_V2_PATH+"/"+controller,
              contentType: "application/json",
              data: (typeof ItilUtil !== 'undefined') ? ItilUtil.protoJSONStringify(newFile) : JSON.stringify(newFile),
              inputId: input_id,
              success: function(data) {
                var input_id = this.inputId;
                var parent_div = jQuery("a[inputid="+input_id+"]").parents('.item');
                parent_div.find('.loading').remove();
                var remove_link = parent_div.find("a")[0];
                remove_link.show();
                parent_div.html(parent_div.html() + '<input type="hidden" name="'+input_id+'" value="'+data.id+'">');
                toastr.success(I18n.t('js_translations.multifile_attachments.attachment_upload_success'));
                Helpdesk.Multifile.showOrHideAttachmentRequired();
              },
              error: function(data) {
                jQuery("a[inputid="+input_id+"]").parents('.item').remove();
                inputfile.remove();
                Helpdesk.Multifile.updateAttachments();
                resp = JSON.parse(data.responseText);
                toastr.error(resp["errors"][0]["message"]);
              },
              complete: function(data) {
                if(jQuery("a[inputid*=_file]").parents('.item').find('.loading').length == 0) {
                    jQuery('.has_attachment_form, .has_attachment_form + .dropdown-toggle').removeClass("disabled");
                }
              }
          });
        }
        reader.readAsDataURL(file);
    },

    getController: function(input_id){
        var controller;
        switch (input_id.split("_file")[0]) {
          case "cmdb_contract":
            controller = "itil_attachments";
            break;
          case "admin_canned_responses_response":
            controller = "shared_attachments";
            break;
          case "project":
            controller = "itil_attachments";
            break;
          case "it_task":
            controller = "itil_attachments";
            break;
          default: 
            controller = "attachments";
        }
        return controller;
    },

    duplicateInput: function(input){
        jQuery(input).removeClass('original_input');
        var i2 = jQuery(input).clone();
        i2.attr('id', i2.attr('id') + "_c");
        i2.val("");
        i2.addClass('original_input');
        jQuery(input).before(i2);

        jQuery(input).attr('name',jQuery(input).attr('nameWhenFilled'));
        jQuery(input).hide();
        this.removeEventHandler(input);
        this.addEventHandler(i2); 
        return i2;
    },
	
	changeUploadFile: function(e){ 
		Helpdesk.Multifile.onFileSelected(e); 
	},
	
    addEventHandler: function(input){
        jQuery(input).addClass('original_input');
        jQuery(input).bind('change', function() {
                Helpdesk.Multifile.onFileSelected(input);
        });
    },

    removeEventHandler: function(input){
       jQuery(input).unbind('change');
    },

    addFileToList: function(oldInput){
        var container = jQuery(oldInput).attr('fileContainer'),
            filesize = 0,
            isValidExtension = true,
            validFile = true,
            filereader = !!window.FileReader;

        jQuery("#"+container).show();

        if (filereader)
        {
    		filesize = this.findFileSize(oldInput);

            if (typeof ALLOWED_ATTACHMENT_TYPES !== 'undefined' && ALLOWED_ATTACHMENT_TYPES.length > 0){
                isValidExtension = this.isValidAttachmentExtFn(oldInput);
            }
            validFile = isValidExtension && this.validateTotalSize(oldInput);
            if(validFile){
                this.incrementTotalSize(oldInput,filesize);
            }
            if (filesize < 1)
            {
                filesize *=1024;
                filesize = filesize.toFixed(2) + ' KB '; 
            }
            else
            {
                filesize = filesize.toFixed(2) + ' MB ';
            }
        }
        var target = jQuery("#"+jQuery(oldInput).attr('fileList'));
        target.append(jQuery.tmpl(this.template, {
                name: jQuery(oldInput).data('filename') || jQuery(oldInput).val().replace(this.FILE_LOCATION, ''),
                inputId: jQuery(oldInput).attr('id'),
                size: filesize,
                file_valid: validFile,
                invalid_file_extension: !isValidExtension,
                provider: (jQuery(oldInput).data('provider') || "").toLowerCase()
            }));
        jQuery("#"+container + ' .a-count').text(target.children(':visible').length);
        return validFile;
    },

    decrementTotalSize: function(fileInput)
    {
        var filesize = this.findFileSize(fileInput);
        this.incrementTotalSize(fileInput, -filesize);
    },

    getTotalSize: function(fileInput){
        return jQuery(fileInput).parents('form').data('totalAttachmentSize') || 0;
    },

    incrementTotalSize: function(fileInput, addition){
        var totalfilesize = this.getTotalSize(fileInput);
        jQuery(fileInput).parents('form').data('totalAttachmentSize', totalfilesize + addition);
    },

    validateTotalSize: function(fileInput){
        var totalfilesize = this.getTotalSize(fileInput);
        var filesize = this.findFileSize(fileInput);
        return !((filesize + totalfilesize) > MAX_ATTACHMENT_LIMIT);
    },

    findFileSize: function(oldInput){
        if(jQuery(oldInput)[0].files && jQuery(oldInput).attr('type') === 'file'){
            return jQuery(oldInput)[0].files[0].size / (1024 * 1024);    
        }
        else{
            return 0;
        }
    },

    isValidAttachmentExtFn: function(fileInput){
        fileExt = this.getFileExtension(fileInput);
        if(fileExt === '' && ALLOW_EMPTY_EXTENSION) {
            return true;
        }
        return ALLOWED_ATTACHMENT_TYPES.includes(fileExt);
    },

    getFileExtension: function(oldInput){
        if(jQuery(oldInput)[0].files && jQuery(oldInput).attr('type') === 'file'){
            var extSplit = jQuery(oldInput)[0].files[0].name.split('.');
            // file names without extension
            if(extSplit.length === 1 || extSplit.last() === "" || extSplit[0] === "" ) {
                return '';
            }
            return ('.' + extSplit.pop().toLowerCase());
        }
        else{
            return '';
        }
    },

    showOrHideAttachmentRequired: function() {
        var errorElement = jQuery('.attachment-error');
        jQuery('.attachments .item').length === 0 ? errorElement.show() : errorElement.hide();
    },

    remove: function(link){
		try{
            var fileInput = jQuery('#'+jQuery(link).attr('inputId'));
            input_id = fileInput[0].id;
            var controller = this.getController(input_id);
            var attachment = jQuery('[name="'+fileInput[0].id+'"]')[0];
            if(attachment){
                var attachment_id = attachment.value;
                privateApiAjax({
                  type:"DELETE",
                  url: API_V2_PATH+"/"+controller+"/"+attachment_id,
                  contentType: "application/json",
                  success: function() {
                    Helpdesk.Multifile.updateAttachments();
                    Helpdesk.Multifile.showOrHideAttachmentRequired();
                  },
                  error: function(data) {
                    toastr.error(data.statusText);
                  },
                });
            }
            if (window.FileReader)
            {
                this.decrementTotalSize(fileInput);
            }
            var target = jQuery("#"+jQuery(fileInput).attr('fileList'));
            var container = jQuery(fileInput).attr('fileContainer');
			jQuery('#'+jQuery(link).attr('inputId')).remove();
            jQuery(link).parents("div:first, .attachment.list_element").remove();
            jQuery("#"+container + ' .a-count').text(target.children(':visible').length);
            Helpdesk.Multifile.addValidation(target);
            return true;
		}catch(e){
			alert(e);
		}
    },

    updateAttachments: function() {
        var attachmentLen = jQuery('.attachments .item').length;
        if (attachmentLen == 0) {
            jQuery(".filename").text(I18n.t('js_translations.multifile_attachments.no_files_selected'));
        }
        else {
            jQuery(".filename").text(attachmentLen + I18n.t('js_translations.multifile_attachments.files_selected'));
        }
    },    

    updateCount: function(item) {
        var target = jQuery("#"+jQuery(item).attr('fileList'));
        var container = jQuery(item).attr('fileContainer');
        jQuery("#"+container + ' .a-count').text(target.children(':visible').length);
    }, 

    addValidation: function(elm) {
        var attachmentSection = jQuery(elm).closest('.mandate-attachment-section');
        if(attachmentSection.length){
            attachmentSection.find('.mandate-attachment-input').valid();
        }
    },

    resetAll: function(form) {

        var inputs = jQuery(form).find("input[fileList]");
        jQuery(form).data('totalAttachmentSize',0);
        jQuery("input[type='file'][id*='_file']").attr("disabled", false);
        if (inputs.length >= 1) {
            jQuery("#"+inputs.first().attr('fileList')).children().not('[rel=original_attachment]').remove();
            jQuery("#"+inputs.first().attr('fileList')).children().show();
            inputs.prop('disabled', false);
            jQuery("#"+inputs.first().attr('fileContainer')+ ' .a-count').text(jQuery("#"+inputs.first().attr('fileList')).children().length);
            inputs.not(".original_input").remove();
        }

    }
};

jQuery("document").ready(function(){
    // setTimeout(function() {
    //     Helpdesk.Multifile.load();
    // },500);
    
    jQuery("input[fileList]").livequery("input[fileList]", function(){ 
        $input_file = jQuery(this)
        Helpdesk.Multifile.load()
        Helpdesk.Multifile.addEventHandler(this)
        jQuery(this.form).off("reset.Multifile")
        jQuery(this.form).on("reset.Multifile", function(){
            Helpdesk.Multifile.resetAll(this)
        })
    });
});

