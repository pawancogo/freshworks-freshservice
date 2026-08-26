// PROFILE AVATARS 
(function($){
  "use strict";
  var AvatarReader = function(options) {
    var defaults = {
      confirmDeleteMessage : 'Are you sure you want to delete this picture?',
      ie9FileChangeMessage : 'You have selected %{filename}. Click save to see the changes.',
      // Path of the default avatar pic
      defaultPath: PROFILE_BLANK_MEDIUM_PATH,
      // Array of supported image formats
      supportedImageFormats : ['image/jpeg', 'image/png'],
      // Selector that wraps the avatar options change & delete
      avatarContainer: '.avatar-options',
      // Selector of the form
      formContainer: 'form.form-unsaved-changes-trigger',
      // Selectors of the innerfields
      fields: {
        // Img Tag to show the pic
        avatarPic : '.avatar-pic img',
        // Input File Tag
        avatarFile : '.avatar-file',
        // Remove Pic link
        avatarRemove : '.remove-avatar',
        // destroy param to indicate whether the avatar is removed
        avatarDestroy : '.avatar-destroy',
        avatarText : '.avatar-text',
        ie9FileChangeElmt: '.ie9-file-change-msg',
        avatarTextImg : '.text-avatar-wrapper'
      },
      isFreshidV2Account: false,
      imageType: '',
      croppr: {} ,
      fileSizeDivider: 1024*1024,
      fileSizeMaxInMB: 5,
      avatarWidth: 200,
      avatarHeight: 200,
      cropImgAspectRatio: 1,
      cropImgMinSize: [20, 20, 'px']
    };
    this.options = $.extend({}, defaults, options);
  };

  AvatarReader.prototype = {
    onFileChange : function(e) {
      var fileField = e.currentTarget,
          fileName = this.options.fields.avatarFile.val(),
          isIE9 = $('html').hasClass('ie9'),
          extension = '';
      if( (isIE9 && fileName != "" ) || 
            (fileField.files && fileField.files[0] && this.checkSupportedImageFormats(fileField.files[0].type)) ){
            if(isIE9) {
              fileName = fileName.replace(/^.*\\/, "");
              extension = fileName.match(/\.[0-9a-z]{1,5}$/i);
              fileName = (fileName.length > 25) ? fileName.substring(0,25) + '...' + extension : fileName;
              fileName = this.options.ie9FileChangeMessage.replace('%{filename}', '<b>' + fileName + '</b>');
              this.setDefaultPic();
              (this.options.fields.ie9FileChangeElmt).html(fileName).show();
            }
            else {
              this.readLocalFile(fileField.files[0]);
            }
            if(!this.options.isFreshidV2Account) {
              this.toggleRemoveOption('show');
              this.changeAvatarText(I18n.t('js_translations.change'));
              this.updateDestroyValue("0");
            }
      }
      else {
        this.setDefaultPic();
        this.toggleRemoveOption('hide');
        this.changeAvatarText(this.getUploadOrAddPhotoText());
      }
    },
    readLocalFile : function(file) {
      var fileReader = new FileReader(),
          self = this,
          $imageUploadError;
      if(self.options.isFreshidV2Account) {
        $imageUploadError = $(".image-upload-error");
        //imageType is the file type of uploaded image used to create cropped image. 
        self.options.imageType = file.type;
        //hide validation error
        $imageUploadError.addClass('hide');
      }
      fileReader.readAsDataURL(file);
      fileReader.onload = function(evt) {
        if(self.options.isFreshidV2Account) {
          //show error if the file size is greater than 5MB.
          if((file.size / self.options.fileSizeDivider) > self.options.fileSizeMaxInMB) {
            $imageUploadError.removeClass('hide');
            return false;
          }
          //Initiate the JavaScript Image object.
          var image = new Image();
          //Set the Base64 string return from FileReader as source.
          image.src = fileReader.result;
          //Validate the file height and width.
          image.onload = function () {
            var height = this.height;
            var width = this.width;
            //show error if the image dimention is less than 200w * 200h
            if (height < self.options.avatarHeight || width < self.options.avatarWidth) {
              $imageUploadError.removeClass('hide');
              return false;
            }
            self.localFileOnLoad(evt);
          };
        } else {
          self.localFileOnLoad(evt);
        }
      }
    },
    localFileOnLoad : function(evt) {
      var $imgCropOverlay, self = this,
          $imgCroppingArea = $("#image-cropping-area");
      if(self.options.isFreshidV2Account) {
        // clone to handle side-modal nested-avatar-modal close & reopen
        if (!$imgCroppingArea.length && this.options.isAvatarNestedModal) {
          var $imgCroppingModalMarkup = $('#image-crop-modal-clone').clone().attr('id', 'image-crop-modal');
          $imgCroppingModalMarkup.find("[data-id='image-cropping-area']").attr('id', 'image-cropping-area');
          $imgCroppingModalMarkup.find("[data-id='croppr-hidden-canvas']").attr('id', 'croppr-hidden-canvas');
          $("#image-crop").after($imgCroppingModalMarkup);
          $imgCroppingArea = $("#image-cropping-area");
        }

        $imgCroppingArea.attr('src', evt.target.result);
        $imgCroppingArea[0].onload = function() {
          $("#image-crop").click();
          setTimeout(function() {
            self.options.croppr = new Croppr('#image-cropping-area', {
              aspectRatio: self.options.cropImgAspectRatio,
              minSize: self.options.cropImgMinSize,
            });
            $imgCropOverlay = $('.croppr-overlay');
            // removing new cropbox create functionality on click on the overlay of image 
            // by removing the mousedown event attached to overlay.
            $imgCropOverlay.replaceWith($imgCropOverlay.clone());
            $('#image-crop-modal').addClass('modal-visible');
          }, 300);
        }
      } else {
        (self.options.fields.avatarPic).attr('src', evt.target.result);
        this.toggleAvatarTextAndImg(true);
      }
    },
    toggleAvatarTextAndImg: function(hideAvatarText) {
      if($('.avatar-pic').closest('.avatar-text').length !== 0) {
        this.options.fields.avatarTextImg.toggleClass('hide', hideAvatarText);
        this.options.fields.avatarPic.toggleClass('hide', !hideAvatarText);
      }
    },
    checkSupportedImageFormats : function(fileType) {
      return ($.inArray(fileType, this.options.supportedImageFormats) !== -1)
    },
    toggleRemoveOption : function(option) {
      (this.options.fields.avatarRemove)[option]();
    },
    changeAvatarText : function(text) {
      (this.options.fields.avatarText).text(text);
    },
    updateDestroyValue : function(value) {
      if((this.options.fields.avatarDestroy).val() != -1) {
        (this.options.fields.avatarDestroy).val(value);
        this.updateFormChanges(true);
      }
    },
    updateFormChanges : function(option) {
      (this.options.formContainer).data('formChanged', option);
    },
    setDefaultPic : function() {
      (this.options.fields.avatarPic).attr('src', this.options.defaultPath);
    },
    resetPicField : function() {
      (this.options.fields.avatarFile).replaceWith( (this.options.fields.avatarFile) = (this.options.fields.avatarFile).clone( true ) );
      (this.options.fields.ie9FileChangeElmt).html('').hide();
    },
    removePic : function() {
      if(this.options.isFreshidV2Account) {
        var $croppedImgData = $('#cropped-img-data');
        this.setDefaultPic();
        this.resetFieldsOnRemove();
        if($croppedImgData.val() != '') {
          $croppedImgData.val('');
        } else {
          this.updateDestroyValue('1');
        }
      } else {
        var confDelete = confirm(this.options.confirmDeleteMessage);
        if(confDelete) {
          this.resetFieldsOnRemove();
          this.updateDestroyValue('1');
          this.setDefaultPic();
        }
        this.toggleAvatarTextAndImg(false);
      }
    },
    resetFieldsOnRemove: function() {
      this.changeAvatarText(this.getUploadOrAddPhotoText());
      this.resetPicField();
      this.toggleRemoveOption('hide');
    },
    getUploadOrAddPhotoText: function() {
      return this.options.isFreshidV2Account ? I18n.t('js_translations.common.upload') : I18n.t('js_translations.add_photo');
    },
    init : function() {
      this.options.isAvatarNestedModal = $('#profile-image-container').hasClass('nested-modal');
      if (this.options.isAvatarNestedModal) {
        $(document).off(".avatar-reader");
      }

      var self = this;
      for(var prop in this.options.fields) {
        if(['avatarPic', 'ie9FileChangeElmt', 'avatarTextImg'].indexOf(prop) != -1) {
          this.options.fields[prop] = $(this.options.fields[prop]);
        }
        else {
          this.options.fields[prop] = $(this.options.avatarContainer).find(this.options.fields[prop]);
        }
      }
      // freshid v2 flag check
      this.options.isFreshidV2Account = $('#profile-image-container').hasClass('fid-v2-avatar');
      this.options.formContainer = $(this.options.avatarContainer).parents(this.options.formContainer);
      var avatarFileInput;
      $(document).on('change.avatar-reader', '.avatar-file', function(e) {
        avatarFileInput = self.options.fields.avatarFile;
        // while moving to back or forward to view already visited edit page, already uploaded non saved profile image get automatically uploaded by firing onchange event automatically
        // preventing that issue in isFreshidV2Account
        if(avatarFileInput.hasClass('manual-upload') || !self.options.isFreshidV2Account) {
          avatarFileInput.removeClass('manual-upload');
          self.onFileChange(e);
        } else if(self.options.isFreshidV2Account) {
          $('#user-avatar-upload').val('');
        }
      });
      $(document).on('click.avatar-reader', '.remove-avatar', function(e) {
        e.preventDefault();
        self.removePic();
      });

      if(this.options.isFreshidV2Account) {
        $('.hint-content').text(I18n.t('js_translations.image_crop.upload_image_hint', { width: self.options.avatarWidth, height: self.options.avatarHeight, file_size: self.options.fileSizeMaxInMB }));
        // profile image crop popup event handler for freshid v2 account
        // assigning empty value to input file, so the onchange event will be called for already uploaded image too. 
        $(document).on('click.avatar-reader', '#user-avatar-upload', function(event) {
          self.options.fields.avatarFile.addClass('manual-upload');
          $(this).val('');
        });
        $(document).on('click.avatar-reader', '#image-crop-modal-cancel, #image-crop-modal.close', function() {
          self.resetCropprInstance();
        });
        $(document).on('click.avatar-reader','#image-crop-modal-submit', function() {
          var croppedImage, img,
          
          //get cropped image dimentions (x-axis, y-axis, width and height)
          dimensions = self.options.croppr.getValue(),
          
          // get hidden canvas and draw cropped image onto it
          canvas = document.getElementById('croppr-hidden-canvas'),
          ctx = canvas.getContext('2d');
          ctx.canvas.width = dimensions.width;
          ctx.canvas.height = dimensions.height;
          img = document.getElementsByClassName('croppr-image')[0];
          ctx.drawImage(img, dimensions.x, dimensions.y, dimensions.width, dimensions.height, 0, 0, dimensions.width, dimensions.height);
          croppedImage = canvas.toDataURL(self.options.imageType);

          $('#profile-image-container .avatar-pic > img').attr('src', croppedImage);
          $('#cropped-img-data').val(croppedImage);
          self.toggleRemoveOption('show');
          self.changeAvatarText(I18n.t('js_translations.change'));
          $('#image-crop-modal').modal('hide');
          self.resetCropprInstance();
        });
      }
      $(document).on("pjax:start.avatar-reader", function() {
        $(document).off(".avatar-reader");
      });
    },
    resetCropprInstance: function() {
      $('#image-crop-modal').removeClass('modal-visible');
      this.options.croppr.destroy();
      this.options.croppr = null;
    }
  };

  $(document).ready(function(){
    var avatarRdr = new AvatarReader({
                          confirmDeleteMessage : customMessages.confirmDelete,
                          ie9FileChangeMessage : customMessages.ie9FileChangeMsg
                        });
    avatarRdr.init();
  });
})(window.jQuery);