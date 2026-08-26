/*
    * Handles attachments part in our product from client side.
    * Enables both readonly and editable mode.
    * Enables multiple files selection with max file size check.
    * If the attached files sizes is greater than max file size, it will be seperated out in errors container.
    * After deleting the files, files from the error container gets automatically added based on the files size.
    * Followed w3c standards.
    
    Attachments Component can be used in two ways,
        1) Only for showing the existing attachments.
        2) Full Functionality of Attachments (Adding / Deleting files from both local and cloud).
    
    How to use it.
        1) For just showing attachments use fsAttachments helper function for hbs. Pass attachments object
           which is in the format of,
           attachments = {
               id: 1234,
               content_file_name: 'file1',
               content_file_size: 1124
           }
        2) For full functionality of attachments,
           Call the FSAttachments with two parameters. ContainerID (element Id) and maximum file size.

           Example:
                new FSAttachments('container', 2122200000);
*/

/**
 * Initiates the Attachment container with given options(view or view/edit attachments).
 * @param {string | boolean} containerIdOrReadOnly container id is needed for edit attachments/readonly for show attachments.
 * @param {number | object} maxSizeOrAttachments max size is needed for edit attachments/attachments object for show attachments.
 */
function FSAttachments(containerIdOrReadOnly, maxSizeOrAttachments, options) {
  if (typeof arguments[0] === 'boolean' && arguments[0]) {
      this.init(true);
  }
  else {
      this.containerId = containerIdOrReadOnly;
      this.inputId = null;
      this.fileSize = 0;
      this.multiple = true;
      this.acceptType = ALLOWED_ATTACHMENT_TYPES.join(',');
      this.fileCount = 0;
      this.currCount = 0;
      this.cloudEnabled = (CLOUD_INTEGRATIONS.gdrive || CLOUD_INTEGRATIONS.dropbox || CLOUD_INTEGRATIONS.box);
      this.failedList = [];
      this.tempFileSize = 0;
      this.fileMapper = {};
      this.failedMap = {};
      this.inValidExtAttachments = [];
      this.validAttachments = [];
      this.FILE_MAX_SIZE = maxSizeOrAttachments || ATTACHMENT_LIMIT;
      options = options || {};
      this.mandatory_attachment = (options.mandatory_attachment || false);
      this.showAttachFileInput = options.showAttachFileInput;
      this.attachmentInputName = options.attachmentInputName;
      this.attachments = options.attachments;
      this.attachmentItemId = options.attachmentItemId;
      this.init();
  }
}

FSAttachments.prototype = (function () {
  var INTERNAL_ATTACHMENTS_URL = '/api/_/attachments';
  /**
   * Calculates the total files size for the selected files.
   * @param {object} files 
   */
  function calculateCurrentFilesSize(files) {
      var currentSize = 0;
      for( var file=0; file < files.length; file++) {
          currentSize += files[file].size;
      }
      return currentSize;
  }

  /**
   * Gives unique name for the dom elements.
   * @param {string} name 
   * @param {object} hash 
   */
  function assignId(name, hash) {
      var idSuffix = 0;
      while (true) {
          if (hash && hash[name + idSuffix] || document.getElementById(name + idSuffix)) {
              idSuffix++;
          }
          else {
              break;
          }
      }
      return name + idSuffix;
  }

  /**
   * Gets file content from the given file.
   * @param {object} file 
   */
  function readFile(file) {
      return new Promise(function (resolve, reject) {
          var reader = new FileReader();
          var fileLastModifiedAt = portalUtils.getLastFileModifiedTime(file.lastModified);
          reader.onload = function () {
              resolve({
                  'file': file,
                  'content': reader.result,
                  'content_updated_at': fileLastModifiedAt,
                  'content_file_name': file.name,
                  'content_file_size': file.size,
                  'content_content_type': file.type,
                  'clientId': file.id
              });
          }
          reader.onerror = function () {
              reject(reader.error);
          }
          reader.readAsDataURL(file);
      });
  }

  /**
   * Creates Input Element with given anme and value
   * @param {string} name 
   * @param {string} value 
   */
  function createInputElement(name, value) {
      var input = document.createElement('input');
      input.setAttribute('name', name);
      input.setAttribute('value', value);
      input.setAttribute('aria-hidden', true);
      input.style.display = 'none';
      return input;
  }
  return {
      /**
       * Initializes file attachments with either readonly or edittable mode.
       * @param {object} attachments 
       */
      init: function (attachments) {
          if(attachments) {
              this.attachEvents(false);
          }
          else {
              this.createInnerContainer(false, this.attachments);
              this.attachEvents(true);
              this.onAfterRendering();
          }
      },

      onAfterRendering: function() {
          if(CLOUD_INTEGRATIONS.gdrive) {
              $LAB.script(CLOUD_INTEGRATIONS.gdrive.path).wait(function(){
                  googleDrive.parseScript();
              });
          }
          if(CLOUD_INTEGRATIONS.box) {
              $LAB.script(CLOUD_INTEGRATIONS.box.path);
          }
          if(CLOUD_INTEGRATIONS.dropbox) {
              var script = document.createElement('script');
              script.src = CLOUD_INTEGRATIONS.dropbox.path;
              script.setAttribute('id', CLOUD_INTEGRATIONS.dropbox.id);
              script.setAttribute('data-app-key', CLOUD_INTEGRATIONS.dropbox.key);
              document.getElementsByTagName('head')[0].appendChild(script);
          }
      },

      /**
       * Gives readonly mode attachment DOM content.
       * @param {object} attachments 
       */
      getHTMLDOM: function(attachments) {
          return this.createInnerContainer(true, attachments);
      },

      /**
       * Updates the count of files.
       */
      updateAttachmentLength: function(fileContainer) {
        var attachmentCountEle;
        if(this.attachmentInputName) {
            attachmentCountEle =  jQuery(fileContainer).parent().siblings().find('.attach-count')[0];
        } else {
            attachmentCountEle = document.getElementsByClassName('attach-count')[0];
        }

        attachmentCountEle.innerHTML = (this.fileCount > 0) ? I18n.t('portal.attachments.attach_count', {count: this.fileCount}) : '';
          
        if(this.fileCount > 0) {
            jQuery("#" + this.inputId + "-error").hide();
          }
          else if(this.fileCount === 0){
            jQuery("#" + this.inputId + "-error").show();
          }
      },

      /**
       * Checks the total files size attached is less then the given maximum file size.
       * @param {number} size 
       */
      checkFileSize: function(size) {
          return (this.fileSize + this.tempFileSize + size) < this.FILE_MAX_SIZE;
      },

	  handleExistingAttachments: function(attachments) {
		var self = this;
		//deep copy is required because createAttachElement method changes the id of the object to create input element
		var deepCopiedAttachmentsArr =  JSON.parse(JSON.stringify(attachments));
		var inputFileId = $('#' + this.inputId);

		this.createAttachElements(attachments); //creating attachment in the ui
		deepCopiedAttachmentsArr.forEach(function(attachment, index) {
			//file size handling required params
			self.fileMapper[attachment.id] = attachment.size;
			self.fileSize += attachment.size;

			//adding attachments in the form of input inside local-form element to send attachments ids and values in api
			self.formLocalInputData(attachment, inputFileId);
			$('#' + attachments[index].id).attr('data-id', attachment.id); //attachments[index].id will be like file0(file which is visible)
		})
		//we need to explicity to show this remove button because it will be hidden while creation and showed when api is succes
		//since we are just showing existing attachments not using executeSave method, we need to manually handle it.
		inputFileId.parents('.fs-attachment').find('.attachment-close-btn').show();
	  },

      /**
       * CreatesHTML DOM for attachment container for either readonly/editable mode.
       * @param {boolean} readOnly 
       * @param {object} attachments 
       */
      createInnerContainer: function (readOnly, attachments) {
          if(readOnly) {
              return PARTIALS.attachments_holder({
                  readOnly: readOnly,
                  attachments: attachments,
                  countHeader: attachments.list && attachments.list.length,
                  headersCount: attachments.list && attachments.list.length > 1,
                  attachmentInputName: this.attachmentInputName
              });
          }
          else {
              //Else block used for new form and edit form of attachments
              this.inputId = this.inputId || assignId('fs-attachments');
              document.getElementById(this.containerId).innerHTML = PARTIALS.attachments_holder({
                  inputId: this.inputId,
                  acceptType: this.acceptType,
                  maxSizeMsg: getFileSize(this.FILE_MAX_SIZE),
                  isCloudNotEnabled: !this.cloudEnabled,
                  isGdriveEnabled: !!CLOUD_INTEGRATIONS.gdrive,
                  isDropboxEnabled: !!CLOUD_INTEGRATIONS.dropbox,
                  isBoxEnabled: !!CLOUD_INTEGRATIONS.box,
                  mandatoryAttachment: this.mandatory_attachment,
                  attachment_limit_info: ATTACHMENT_LIMIT_INFO,
                  attachmentInputName: this.attachmentInputName,
                  showAttachFileInput: this.showAttachFileInput
              });

              //attachments will have value only if edit form has any attachments
              if(attachments && attachments.length) {
                this.handleExistingAttachments(attachments);
              } else {
                document.querySelector('#' + this.containerId).querySelectorAll('.attachments-content')[0].style.display = 'none';
              }
              document.querySelector('#' + this.inputId).style.display = 'none';
              if(this.cloudEnabled) {
                  document.querySelector('.attachment-dropdown-container .menu').style.display = 'none';
              }
          }
      },

      /**
       * Trigger FS Attachments events.
       * @param {string} eventType 
       */
      triggerFSAttachmentEvent: function(eventType, customDetail, element) {
        $('.attachment-announcement').html(I18n.t('portal.attachments.error_container', {count: this.fileCount}));

        var detail = Object.assign({
          currFileSize : this.fileSize,
          fileCount    : this.fileCount,
          cloudEnabled : this.cloudEnabled,
          failedList   : this.failedList,
          fileMapper   : this.fileMapper,
          failedMap    : this.failedMap,
          inValidExtAttachments : this.inValidExtAttachments,
        }, customDetail);

        triggerFSEvent({
            event: FSEVENTS[eventType],
            detail: detail,
            element: element || document.getElementById(this.containerId)
        });
      },

      /**
       * Initiates flow for saving the selected files.
       * @param {object} files 
       * @param {boolean} neglectTempFile 
       */
      saveFiles: function(files, neglectTempFile) {
          this.triggerFSAttachmentEvent('ATTACHMENTLOAD', {type: 'default'});
          this.createAttachElements(files, neglectTempFile);
          this.saveAttachments(files)
          .catch(function (err) {
              console.log(err);
          }.bind(this));
      },

      /**
       * Gets all files which got attached in the given container.
       */
      getAttachFiles: function() {
          var inputElements = document.querySelectorAll('#' + this.containerId + ' .attachments-form input');
          var resultObj = {}, cloudResult = [];
          for(var file = 0; file < inputElements.length; file++) {
              var attrName = inputElements[file].getAttribute('name');
              var attrValue = inputElements[file].getAttribute('value');
              var cloudFileAttachments = this.attachmentItemId && attrName.startsWith('cloud_file_attachments');
              if(cloudFileAttachments || attrName === '[cloud_file_attachments][]') {
                  cloudResult.push(attrValue);
              }
              resultObj[attrName] = (attrName === '[cloud_file_attachments][]' || cloudFileAttachments) ? cloudResult : attrValue;
          }
          return resultObj;
      },

      /**
       * Checks whether the selected files is less than max file size and save those files
       * which are less than max size and eliminates the files which are greater than max size.
       * @param {object} files 
       * @param {booelan} isFlush 
       */
      trialAndSave: function(files, isFlush) {
          files = [].slice.call(files);
          files.sort(function(file1, file2) {
              return file1.size - file2.size;
          });
          var validFiles = [];
          while(files[0] && this.checkFileSize(files[0].size)) {
              this.tempFileSize += files[0].size;
              validFiles.push(files.shift());
          }
          this.saveFiles(validFiles, true);
          this.failedList = isFlush ? files : this.failedList.concat(files);
          this.createAttachElements(files, 'error', isFlush);
      },

      /**
       * Checks for extension of file and return extention type
       * @param {object} file
       */
        getFileExtension: function(file){
            var extSplit = file.name.split('.');
            // file names without extension
            //extSplit.length === 1 -> File without ext
            //(extSplit[0] === "" && extSplit.length === 2) -> hidden files
            // extSplit[extSplit.length-1] === "" -> File name ends with '.'
            if(extSplit.length === 1 || (extSplit[0] === "" && extSplit.length === 2) || extSplit[extSplit.length-1] === "") {
                return "";
            }
            else {
                return ('.' + extSplit.pop().toLowerCase());
            }
        },

        /**
         * Validate the attachements allowed by admin
         * @param {object} files
         */
        validateAttachmentExt: function(files){
            this.validAttachments = [];
            for(var file = 0; file < files.length; file++){
                var exten = this.getFileExtension(files[file]);
                if(ALLOWED_ATTACHMENT_TYPES.includes(exten)){
                    this.validAttachments.push(files[file]);
                }
                else{
                    this.inValidExtAttachments.push(files[file]);
                }
            }
            this.createAttachElements(this.inValidExtAttachments, 'notValid', false);
        },

      /**
       * Attaches the selected files.
       * @param {object} files 
       */
      attachFiles: function(files) {
        if(ALLOWED_ATTACHMENT_TYPES.length > 0){
            this.validateAttachmentExt(files);
        }
        else{
            this.validAttachments = files;
        }
        if(this.checkFileSize(calculateCurrentFilesSize(this.validAttachments))){
            this.saveFiles(this.validAttachments);
        }
        else{
            this.trialAndSave(this.validAttachments);
        }
      },

      /**
       * Attach the required events for both readonly/editable mode.
       * @param {boolean} isLiveRegion 
       */
      attachEvents: function (isLiveRegion) {
          var self = this;
          if(isLiveRegion) {
              var parentContainer = $('#' + this.containerId);
              parentContainer.off('.livechange').on('change.livechange', '#' + this.inputId, function () {
                  var files = $(this).files || $(this)[0].files;
                  self.attachFiles(files);
              });

              if(this.cloudEnabled) {
                if(this.containerId) {
                  window.currentAppMenu = new AppMenuActions('#' + this.containerId + ' input.attach-btn');
                } else {
                  window.currentAppMenu = new AppMenuActions('input.attach-btn');
                }

                  parentContainer.on('click.livechange', '.local-attach', function (event) {
                      event.preventDefault();
                      $(this).closest('.attachment-btn').siblings('input').trigger('click');
                  });

                  if(CLOUD_INTEGRATIONS.gdrive) {
                      parentContainer.on('click.livechange', '.gdrive-attach', function (event) {
                          event.preventDefault();
                          if(!(window.gdrive_id && window.gdrive_key)) {
                              window.gdrive_id = CLOUD_INTEGRATIONS.gdrive.id;
                              window.gdrive_key = CLOUD_INTEGRATIONS.gdrive.key;
                          }
                          self.triggerFSAttachmentEvent('ATTACHMENTLOAD', {type: 'gdrive'});
                          initdrive.call(self);
                      });
                  }
                  if(CLOUD_INTEGRATIONS.box) {
                      parentContainer.on('click.livechange', '.box-attach', function (event) {
                          event.preventDefault();
                          var options = {
                              success: function(files) {
                                  var obj = {
                                      name: files[0].name,
                                      link: files[0].link,
                                      provider: 'box'
                                  };
                                  self.formCloudInputData(JSON.stringify(obj));
                                  obj.provider = 'Box';
                                  self.createAttachElements([obj]);
                                  if(self.currCount === 0) {
                                      self.triggerFSAttachmentEvent('ATTACHMENTDONE', {type: 'box'});
                                  }
                              },
                              cancel: function(err) {
                                  if(self.currCount === 0) {
                                      self.triggerFSAttachmentEvent('ATTACHMENTDONE', {type: 'box'});
                                  }
                                  console.log(err);
                              }
                          };
                          self.triggerFSAttachmentEvent('ATTACHMENTLOAD', {type: 'box'});
                          Box.choose(options);
                      });
                  }
                  if(CLOUD_INTEGRATIONS.dropbox) {
                      parentContainer.on('click.livechange', '.dropbox-attach', function (event) {
                          event.preventDefault();
                          var options = {
                              success: function(files) {
                                  var obj = {
                                      name: files[0].name,
                                      link: files[0].link,
                                      provider: 'dropbox'
                                  };
                                  self.formCloudInputData(JSON.stringify(obj));
                                  obj.provider = 'Dropbox';
                                  self.createAttachElements([obj]);
                                  if(self.currCount === 0) {
                                      self.triggerFSAttachmentEvent('ATTACHMENTDONE', {type: 'dropbox'});
                                  }
                              },
                              cancel: function(err) {
                                  if(self.currCount === 0) {
                                      self.triggerFSAttachmentEvent('ATTACHMENTDONE', {type: 'dropbox'});
                                  }
                                  console.log(err);
                              }
                          };
                          self.triggerFSAttachmentEvent('ATTACHMENTLOAD', {type: 'dropbox'});
                          Dropbox.choose(options);
                      });
                  }
              }
              else {
                  parentContainer.on('click.livechange', 'input.attach-btn', function () {
                      $(this).closest('.attachment-btn').siblings('input').trigger('click');
                  });
              }

              parentContainer.on('click.livechange', 'a.attachment-close-btn', function (event) {
                  self.deleteAttachment($(this).closest('.attachment-item'), true);
                  event.preventDefault();
              });

              parentContainer.on('click.livechange', 'input.retry', function() {
                  var file = $(this).closest('.attachment-item');
                  var fileContent = self.failedMap[file.attr('id')];
                  file.remove();
                  self.attachFiles([fileContent]);
              });
          }
          else {
              $('body').off('.readonly').on('click.readonly', '.attach-show-container a.attachment-delete-btn', function (event) {
                  if(isLiveRegion) {
                      self.deleteAttachment($(this).closest('.attachment-item'), true);
                  }
                  else {
                      var deleteModal = FSModal({
                          title: I18n.t('portal.attachments.remove_attachment'),
                          template_str: I18n.t('portal.attachments.delete_attachment'),
                          submit_label: I18n.t('portal.ok'),
                          submit_callback: function(){
                              deleteModal.hide();
                              self.deleteAttachment($(this).closest('.attachment-item'), false, $(this).data('delete-url'));
                          }.bind(this)
                      });
                  }
                  event.preventDefault();
              });
          }
      },

      captureGoogleDocs: function(docs) {
          for(var index = 0; index<docs.length; index++) {
              var obj = {
                  name: docs[index].name,
                  link: docs[index].url,
                  provider: 'google_drive'
              };
              this.formCloudInputData(JSON.stringify(obj));
              obj.provider = 'GDrive';
              this.createAttachElements([obj]);
          }
          if(this.currCount === 0) {
              this.triggerFSAttachmentEvent('ATTACHMENTDONE', {type: 'gdrive'});
          }
      },

      /**
       * Creates attachment html dom in both correct and error state.
       * @param {object} files 
       * @param {string | boolean} type 
       * @param {booelan} isFlush 
       */
      createAttachElements: function (files, type, isFlush) {
          var filesContainer = [], idHash = {}, fileId;
          var attachmentContainer;
          if(type === 'error'){
            attachmentContainer = $('#' + this.containerId).find('.attachments-error-content').show();
          }
          else if(type === 'notValid'){
            attachmentContainer = $('#' + this.containerId).find('.attachments-invalid-ext-content').show();
          }
          else{
            attachmentContainer = $('#' + this.containerId).find('.attachments-content').show();
          }
          for (var file = 0; file < files.length; file++) {
              fileId = assignId('file', idHash);
              var nameArr = files[file].name.split('.');
              var name = nameArr[0];
              var ext = nameArr[nameArr.length-1];
              filesContainer.push({
                  name: escapeHtml(name),
                  fullName: escapeHtml(files[file].name),
                  size: files[file].provider ? files[file].provider : getFileSize(files[file].size),
                  actualSize: files[file].size,
                  id: fileId,
                  link: files[file].link,
                  type: typeof type === 'boolean' ? '' : type,
                  provider: files[file].provider,
                  hasAccess: true   // As this attachment is currently uploaded, user by default has access for this. For other attachemnts, has access is computed by 'accessible_in_portal?' in app/models/helpdesk/attachment.rb
              });
              files[file].id = fileId;
              if(!files[file].provider && typeof type !== 'boolean'){
                  this.tempFileSize += files[file].size;
              }
              idHash[fileId] = true;
          }
          var addOrAppend = (isFlush || type=='notValid') ? 'html' : 'append';
          attachmentContainer[addOrAppend](PARTIALS.attachments({
             attachments: { list: filesContainer }
          })); 
          
          for(var file = 0; file < filesContainer.length; file++) {
              var fileContainer = document.querySelector('#' + filesContainer[file].id);
              var errorSelector = (type == 'notValid') ? '.attachment-invalid-ext-msg' : '.attachment-error-msg';
              if(type !== 'error' && type !== 'notValid') {
                  if(!files[file].provider) {
                      fileContainer.querySelector('.attachment-close-btn').style.display = 'none';
                  }
                  this.fileCount++;
                  this.updateAttachmentLength(fileContainer);
              }
              else {
                  fileContainer.classList.add('error');
                  fileContainer.querySelector('.attachment-loading').classList.add('hide');
                  document.querySelector('#' + this.containerId).querySelector(errorSelector).style.display = 'block';
                  this.tempFileSize -= filesContainer[file].actualSize;
              }
          }
      },

      /**
       * Handling the server side errors through toastr.
       * @param {object} error 
       */
      handleErrors: function(error) {
          if(error.responseJSON && error.responseJSON.errors) {
              new FSToastr(error.responseJSON.errors.map(function(error) {
                  return {
                      type: 'error',
                      message: error.message
                  }
              }), true);
          }
      },
      
      /**
       * Save selected files for attachments
       * @param {object} options 
       * @param {string} clientId 
       * @param {object} file 
       */
      executeSave: function(options, clientId, file) {
          var fileClient = $('#' + clientId);
          fileClient.find('.attachment-loading').removeClass('hide');
          return performServerCall(options, true).then(function(savedFile) {
              fileClient.find('.attachment-close-btn').show();
              fileClient.find('.attachment-loading').addClass('hide');
              fileClient.removeClass('error').find('.retry').hide();
              fileClient.find('.attachment-size-text').removeClass('error').html('(' + getFileSize(file.size) + ')');
              fileClient.attr('data-id', savedFile.id);
              this.currCount--;
              this.fileMapper[savedFile.id] = savedFile.size;
              this.tempFileSize -= savedFile.size;
              this.fileSize += savedFile.size;
              this.formLocalInputData(savedFile, fileClient);
              if(this.currCount === 0) {
                this.triggerFSAttachmentEvent('ATTACHMENTDONE', {type: 'default'});
              }
              return savedFile;
          }.bind(this)).catch(function(err) {
              fileClient.find('.attachment-loading').addClass('hide');
              fileClient.find('.attachment-close-btn').show();
              fileClient.find('.attachment-size-text').addClass('error').html(I18n.t('portal.attachments.failed'));
              this.fileCount--;
              this.currCount--;
              if(this.currCount === 0) {
                  this.triggerFSAttachmentEvent('ATTACHMENTDONE', {type: 'default'});
              }
              this.updateAttachmentLength(fileClient);
              this.failedMap[clientId] = file;
              this.inValidExtAttachments[clientId] = file;
              this.tempFileSize -= file.size;
              fileClient.addClass('error').find('.retry').show();
              this.handleErrors(err);
              return err;
          }.bind(this));
      },

      /**
       * Save attachments which got selected with provided attachment api.
       * @param {object} files 
       */
      saveAttachments: function (files) {
        if(files.length) {
          var attachmentList = [];
          this.currCount = this.currCount + files.length;
          for (var file = 0; file < files.length; file++) {
              attachmentList.push(readFile(files[file]));
          }
          return Promise.all(attachmentList).then(function (resultList) {
              resultList = resultList.map(function (fileContent) {
                  var clientId = fileContent.clientId;
                  var file = fileContent.file;
                  delete fileContent.file;
                  delete fileContent.clientId;
                  return this.executeSave({
                      url: INTERNAL_ATTACHMENTS_URL,
                      contentType: "application/json",
                      data: JSON.stringify(fileContent)
                  }, clientId, file);
              }.bind(this));
              return Promise.all(resultList);
          }.bind(this));
        }
        else {
          if(this.currCount === 0) {
            this.triggerFSAttachmentEvent('ATTACHMENTDONE', {type: 'default'});
          }
          return Promise.resolve(1);
        }
      },

      /**
       * Adds Hidden Input elements for local attachments.
       * @param {Array} attachments 
       */
      formLocalInputData: function(attachment, fileClient) {
        if(this.attachmentItemId) {
            var attachmentFileInputName = 'attachments['+ this.attachmentItemId + ']'; //eg attachments[26], 26 --> item id
            var attachmentFileInputEle =document.getElementsByName(attachmentFileInputName);
            if(!attachmentFileInputEle[0]) {
                var newAttachmentFileInput = createInputElement(attachmentFileInputName, attachment.id)
                var attachmentsParentEle = fileClient.parents('.fs-attachment');
                attachmentsParentEle[0].querySelector('.attachments-form > .local-form').appendChild(newAttachmentFileInput);
            } else {
                //handling multiple attachments
                attachmentFileInputEle[0].value = attachmentFileInputEle[0].value + ',' + attachment.id;
            }
        } else {
            // other than service request, everywhere we use this
            var existingInputLength = document.querySelectorAll('.attachments-form > .local-form > input').length;
            var input = createInputElement('ticket_file_' + existingInputLength++, attachment.id);
            document.querySelector('.attachments-form > .local-form ').appendChild(input);
        }
      },

      /**
       * Adds Hidden Input elements for local attachments.
       * @param {Array} attachments 
       */
      formCloudInputData: function(data) {
        if(this.attachmentItemId) {
            var attachmentFileInputName = 'cloud_file_attachments['+ this.attachmentItemId + ']'; //eg attachments[26], 26 --> item id
            var attachmentFileInputEle =document.getElementsByName(attachmentFileInputName);
            if(!attachmentFileInputEle[0]) {
                var newAttachmentFileInput = createInputElement(attachmentFileInputName, JSON.stringify([JSON.parse(data)]))
                var attachmentsParentEle = $('#' + this.inputId).parents('.fs-attachment');
                attachmentsParentEle[0].querySelector('.attachments-form > .cloud-form').appendChild(newAttachmentFileInput);
            } else {
                //handling multiple attachments
                var parsedAttachmentArr = JSON.parse(attachmentFileInputEle[0].value);
                parsedAttachmentArr.push(data)
                attachmentFileInputEle[0].value = JSON.stringify(parsedAttachmentArr);
            }
        } else {
          var input = createInputElement('[cloud_file_attachments][]', data);
          input.setAttribute('data-link', JSON.parse(data).link);
          document.querySelector('.attachments-form > .cloud-form ').appendChild(input);
        }
      },

      /**
       * Hides Error Message if its not in error state.
       */
      hideErrorMessage: function() {
          if(!document.querySelector('.attachments-error-content > .attachment-item')) {
              document.querySelector('.attachment-error-msg').style.display = 'none'; 
          }
          if(!document.querySelector('.attachments-invalid-ext-content > .attachment-item')) {
            document.querySelector('.attachment-invalid-ext-msg').style.display = 'none'; 
        }
      },

      /**
       * Updates Read only container attachment header
       * @param {object} parent 
       */
      updateAttachmentsHeader: function(parent) {
          var count = parent.children.length;
          var readonlyContainer = $(parent).siblings();
          if(count > 0) {
              readonlyContainer.find('.readonly-header').html(count > 1 ? I18n.t('portal.attachments.headers', {count: count}) : I18n.t('portal.attachments.header', {count: count}));
          }
          else {
              readonlyContainer.remove();
          }
      },

      /**
       * Deletes the attachment file in both readonly/editable state.
       * @param {object} fileContainer 
       * @param {boolean} isLiveRegion 
       */
      deleteAttachment: function(fileContainer, isLiveRegion, deleteUrl) {
          var attachmentId = fileContainer.data('id');
          var parent = fileContainer.parent()[0];
          if(attachmentId) {
              fileContainer.find('.attachment-close-btn').hide();
              fileContainer.find('.attachment-delete-btn, .attachment-download-btn').hide();
              fileContainer.find('.attachment-loading').removeClass('hide');
              var deleteReqObject = {
                  url: (isLiveRegion ? INTERNAL_ATTACHMENTS_URL : (deleteUrl || '/helpdesk/attachments')) + '/' + attachmentId,
                  type: 'DELETE'
              };
              this.triggerFSAttachmentEvent('ATTACHMENTLOAD', {},!isLiveRegion && parent);
              performServerCall(deleteReqObject, true)
              .then(function() {
                  if(isLiveRegion) {
                      if(this.attachmentItemId) {
                        var attachmentInput = $(parent).siblings('.attachments-form').find('.local-form input')[0];
                        var attachmentsArr =   attachmentInput.value.split(',');

                        attachmentsArr = attachmentsArr.filter(function(id){
                          return id != attachmentId
                        })
                        if(attachmentsArr.length) {
                            $(attachmentInput).val(attachmentsArr.join(','));
                        } else {
                            $(parent).siblings('.attachments-form').find('.local-form').empty();
                        }
                      } else {
                        var removeInput = document.querySelector('.attachments-form .local-form input[value="' + attachmentId + '"]');
                        removeInput.parentNode && removeInput.parentNode.removeChild(removeInput);
                        var totalInputs = document.querySelectorAll('.attachments-form .local-form input');
                        for(var len = 0; len < totalInputs.length; len++) {
                            totalInputs[len].setAttribute('name', 'ticket_file_' + len);
                        }
                      }
                      this.fileSize -= this.fileMapper[attachmentId];
                      this.fileCount--;
                      this.updateAttachmentLength(fileContainer);
                      delete this.fileMapper[attachmentId];
                  }
                  $('.attachment-item[data-id="' + attachmentId + '"]').closest('.fs-attachment').find('input[type="file"]')[0].value = ''; // Clear input to allow re-selection of same file after removal
                  fileContainer.remove();
                  this.triggerFSAttachmentEvent('ATTACHMENTDONE', {}, !isLiveRegion && parent);
                  if(isLiveRegion) {
                      this.trialAndSave(this.failedList, true);
                  }
                  else {
                      this.updateAttachmentsHeader(parent);
                  }
                  this.hideErrorMessage();
              }.bind(this))
              .catch(function(err) {
                  fileContainer.find('.attachment-close-btn').show();
                  fileContainer.find('.attachment-delete-btn, .attachment-download-btn').show();
                  fileContainer.find('.attachment-loading').addClass('hide');
                  if(this.currCount === 0) {
                      this.triggerFSAttachmentEvent('ATTACHMENTDONE', {}, !isLiveRegion && parent);
                  }
                  console.log(err);
              }.bind(this));
          }
          else {
              this.triggerFSAttachmentEvent('ATTACHMENTLOAD', {}, !isLiveRegion && parent);
              this.failedList = this.failedList.filter(function(failedFile) {
                  return failedFile.id !== fileContainer.attr('id');
              });
              this.inValidExtAttachments = this.inValidExtAttachments.filter(function(failedFile) {
                return failedFile.id !== fileContainer.attr('id');
              });
              if(fileContainer.data('cloud')) {
                if(this.attachmentItemId) {
                    var cloudInput = document.querySelector('.attachments-form .cloud-form input');
                    var cloudInputValue = JSON.parse(cloudInput.value);
                    cloudInputValue = cloudInputValue.filter(function(cloudObj) {
                        return cloudObj.link != fileContainer.data('link')
                    });
                    if(cloudInputValue.length) {
                        cloudInput.value = JSON.stringify(cloudInputValue);
                    } else {
                        cloudInput.remove();
                    }
                    this.fileCount--;
                    this.updateAttachmentLength(fileContainer);
                } else {
                    var removeInput = document.querySelector('.attachments-form .cloud-form input[data-link="' + fileContainer.data('link') + '"]');
                    removeInput.parentNode && removeInput.parentNode.removeChild(removeInput);
                    this.fileCount--;
                    this.updateAttachmentLength(fileContainer);
                }
              }
              if(!isLiveRegion) {
                  this.updateAttachmentsHeader(parent);
              }
              fileContainer.remove();
              this.hideErrorMessage();
              if(this.currCount === 0) {
                  this.triggerFSAttachmentEvent('ATTACHMENTDONE', {}, !isLiveRegion && parent);
              }
          }
      }
  }
})();
