var BulkUploadJourneyRequests = function(options) {
  this.currentConfigId = null;
  this.templateCsvContent = null;
  this.templateHeaderFields = null;
  this.journeyTypes = [];
  this.journeyConfigs = [];
  this.allJourneyConfigs = [];
  this.uploadedCsvFile = null;
  this.uploadedCsvFields = [];
  this.fieldMappings = {};
  this.selectedDateFormat = 'YYYY-MM-DD';

  // RTS configuration options
  this.options = options || {};
  this.showListViewProgress = this.options.showListViewProgress || false;
  this.rtsConnection = null;
};

// Constants for RTS configuration
BulkUploadJourneyRequests.BULK_UPLOAD_RTS_CHANNEL_NAME = 'fs_journey_request_bulk_initiate';
BulkUploadJourneyRequests.BULK_UPLOAD_RTS_SOURCE = 'journeys';

BulkUploadJourneyRequests.prototype = {
  init: function() {
    $('#journey-requests-bulk-upload-btn').click(this.openBulkUploadSlider.bind(this));

    // Initialize RTS connection
    this.initBulkUploadRTS();
  },

  initBulkUploadRTS: function() {
    var self = this;
    this.rtsConnection = window.rtsConnection.connect(
      BulkUploadJourneyRequests.BULK_UPLOAD_RTS_CHANNEL_NAME,
      BulkUploadJourneyRequests.BULK_UPLOAD_RTS_SOURCE,
      function(payload) {
        console.log('RTS payload: ', payload)
        // Handle the bulk upload progress message
        if (payload && typeof payload === 'object') {
          if (payload.error_details && typeof payload.error_details === 'object') {
            const defaultErrorPath = 'portal.journey.bulk_upload.progress.errors.DEFAULT';
            payload.error_details = payload.error_details.map(function(errorDetail) {
              if(errorDetail.reason) {
                // Extract the reason from the error detail as backend has confirmed that it is difficult for them to send it in formatted manner considering timelines, so in frontend we have decided to parse it.
                let reasonIndex = errorDetail.reason.startsWith('formserv.') ? 3 : 2;
                errorDetail.reason = errorDetail.reason.split('.')[reasonIndex] || 'DEFAULT';
                if (I18n.lookup('portal.journey.bulk_upload.progress.errors.' + errorDetail.reason)) {
                  errorDetail.reason = I18n.t('portal.journey.bulk_upload.progress.errors.' + errorDetail.reason);
                } else {
                  errorDetail.reason = I18n.t(defaultErrorPath);
                }
              } else {
                errorDetail.reason = I18n.t(defaultErrorPath);
              }
              return errorDetail;
            });
          }
          self.handleRtsEvent(payload);
        }
      }
    );

    return this.rtsConnection;
  },

  handleRtsEvent: function(payload) {
    // Update list view progress only if configured to do so
    if (this.showListViewProgress) {
      $('#bulk-upload-container').html(PARTIALS.journey_request_bulk_upload_progress(Object.assign(payload, { showViewCta: true })));
      $('#bulk-upload-progress-view').click(this.showBulkUploadProgressModal.bind(this, payload));
      $('#bulk-upload-progress-close-cta').click(function() {
        $('#bulk-upload-container').html('');
      });
    }

    // Handle modal transitions
    if (window.isJourneyBulkUploadFormModalOpen) {
      window.isJourneyBulkUploadFormModalOpen = false;
      this.showBulkUploadProgressModal(payload);
      return;
    }

    // Update modal progress if modal is open
    if (window.isJourneyBulkUploadProgressModalOpen) {
      this.renderBulkProgressContent(payload);
    }
  },

  showBulkUploadProgressModal: function(payload) {
    var self = this;
    new SideModalActions({
      template: PARTIALS.journey_requests_bulk_upload_progress_modal,
      afterClose: function() {
        window.isJourneyBulkUploadProgressModalOpen = false;
      }
    });

    setTimeout(function() {
      window.isJourneyBulkUploadProgressModalOpen = true;
      self.renderBulkProgressContent(payload);
    }, 0);
  },

  renderBulkProgressContent: function(payload) {
    $('#bulk-upload-progress-modal').html(
      PARTIALS.journey_requests_bulk_upload_progress_modal_content(
        Object.assign(payload, { showViewCta: false })
      )
    );
  },

  openBulkUploadSlider: function() {
    new SideModalActions({
      template: PARTIALS.journey_requests_bulk_upload,
      afterClose: function() {
        window.isJourneyBulkUploadFormModalOpen = false;
        $('#journey-requests-bulk-upload-btn').focus();
      }
    });

    var self = this;
    setTimeout(function() {
      window.isJourneyBulkUploadFormModalOpen = true;
      performServerCall({
        url: API_URLS.journey_configs.list,
        method: 'GET',
        data: { per_page: 50 },
        headers: {
          'Accept-Language': I18n.locale
        }
      }).then(self.renderBulkUploadForm.bind(self))
        .catch(function(error) {
          if (error.responseJSON && error.responseJSON.errors && error.responseJSON.errors.length) {
            new FSToastr(error.responseJSON.errors.map(function (error) {
              return {
                type: 'error',
                message: error.message
              }
            }), true);
          } else {
            new FSToastr({
              message: I18n.t('portal.journey.bulk_upload.fetch_config_failure_message', {
                support_email: PORTAL.support_email
              }),
              type: "error"
            }, true);
          }
        });

      $('#back-bulk-upload').addClass('hide');
      $('#bulk-upload-import').addClass('hide');
      var nextButton = $('#bulk-upload-next');
      nextButton.attr('disabled', true);

      $('#cancel-bulk-upload').click(function() {
        $('#side-modal-close').click();
      });
      
      nextButton.click(self.showFieldsMapping.bind(self));
      $('#back-bulk-upload').click(self.hideFieldsMapping.bind(self));
    }, 0);
  },

  renderBulkUploadForm: function(response) {
    this.currentConfigId = null;
    this.templateCsvContent = null;
    this.templateHeaderFields = null;
    
    this.journeyTypes = response.response_data.journey_types.map(function(item) {
      return {
        id: item.journeyTypeId,
        text: item.journeyTypeName
      };
    });
    this.journeyConfigs = [];
    this.allJourneyConfigs = response.response_data.journey_configs.map(function(item) {
      return {
        id: item.id,
        text: item.name,
        journey_type_id: item.journey_type_id
      };
    });
    this.postRenderBulkUploadForm();

    var self = this;
    $('.bulk-upload-csv-template-cta').click(function() {
      performServerCall({
        url: API_URLS.journeys.downloadConfigTemplate + self.currentConfigId,
        method: 'GET',
        dataType: 'text'
      }).then(function(response) {
        self.templateCsvContent = response;
        self.postTemplateDownload(response);
      }).catch(function(error) {
        new FSToastr({
          message: I18n.t('portal.journey.bulk_upload.donwload_template_failure_message', {
            support_email: PORTAL.support_email
          }),
          type: "error"
        }, true);
      });
    });
  },

  postRenderBulkUploadForm: function() {
    $("#bulk-upload-journey-requests").html(PARTIALS.journey_request_bulk_upload_form({
      journeyTypes: this.journeyTypes,
      journeyConfigs: this.journeyConfigs
    }));

    $('.bulk-upload-journey-modal__loader').addClass('hide');

    new AppMenuActions('#bulk-upload-journey-type', this.onBulkUploadTypeChange.bind(this));
    new AppMenuActions('#bulk-upload-journey', this.onBulkUploadConfigChange.bind(this));
    if (!this.journeyConfigs.length) {
      $('#bulk-upload-journey').attr('disabled', true);
    } else {
      $('#bulk-upload-journey').removeAttr('disabled');
    }
  },

  postTemplateDownload: function(response) {
    var blob = new Blob([response], { type: 'text/csv;charset=utf-8;' });
    var link = document.createElement("a");
    var url = URL.createObjectURL(blob);
    link.setAttribute("href", url);
    
    var self = this;
    var selectedConfig = this.journeyConfigs.find(function(item) {
      return item.id == self.currentConfigId;
    });
    var templateName = selectedConfig && selectedConfig.text ? selectedConfig.text.split(' ').join('_') : "journey_config";
    
    link.setAttribute("download", templateName + "_template.csv");
    link.style.visibility = 'hidden';
    document.body.appendChild(link);
    link.click();
    document.body.removeChild(link);
  },

  onBulkUploadTypeChange: function(ev) {
    this.journeyConfigs = this.allJourneyConfigs.filter(function(item) {
      return item.journey_type_id == ev.target.id;
    });
    this.journeyTypes.forEach(function(item) {
      item.selected = item.id == ev.target.id;
    });
    this.postRenderBulkUploadForm();
    
    $('.bulk-upload-csv-template').addClass('hide');
    $('.bulk-upload-container').addClass('hide');
    $('.separator').addClass('hide');
    
    this.templateCsvContent = null;
    this.templateHeaderFields = null;
    
    this.removeUploadedFile();
    $('#bulk-upload-next').attr('disabled', true);
  },

  onBulkUploadConfigChange: function(ev) {
    // on selection, wrap the selected text with class curr-selected-text, as this required to remove placeholder text
    $('#bulk-upload-journey').html('<span class="curr-selected-text">' + ev.currentTarget.innerText.trim() + '</span>');
    ev.currentTarget.classList.add('selected');
    this.currentConfigId = ev.target.id;
    $('.bulk-upload-csv-template').removeClass('hide');
    $('.bulk-upload-container').removeClass('hide');
    $('.separator').removeClass('hide');
    
    this.templateCsvContent = null;
    this.templateHeaderFields = null;
    
    this.removeUploadedFile();
    $('#bulk-upload-next').attr('disabled', true);

    $('#bulk-upload-csv-input').off('change').on('change', this.handleFileSelect.bind(this));
    
    $('#bulk-upload-browse-btn').off('click').on('click', function() {
      $('#bulk-upload-csv-input').click();
    });

    var dropzone = document.getElementById('dropzone');
    dropzone.addEventListener('dragover', this.handleDragOver.bind(this), false);
    dropzone.addEventListener('dragleave', this.handleDragLeave.bind(this), false);
    dropzone.addEventListener('drop', this.handleFileDrop.bind(this), false);
    
    $('.file-remove').off('click').on('click', this.handleFileRemove.bind(this));
  },

  handleFileSelect: function(event) {
    var file = event.target.files[0];
    if (file) {
      this.displaySelectedFile(file);
    }
  },
  
  handleDragOver: function(event) {
    event.preventDefault();
    event.stopPropagation();
    $('#dropzone').addClass('drag-over');
  },
  
  handleDragLeave: function(event) {
    event.preventDefault();
    event.stopPropagation();
    $('#dropzone').removeClass('drag-over');
  },
  
  handleFileDrop: function(event) {
    event.preventDefault();
    event.stopPropagation();
    $('#dropzone').removeClass('drag-over');
    
    var file = event.dataTransfer.files[0];
    if (file && file.type === 'text/csv') {
      $('#bulk-upload-csv-input')[0].files = event.dataTransfer.files;
      this.displaySelectedFile(file);
    } else {
      new FSToastr({
        message: I18n.t('portal.journey.bulk_upload.wrong_format'),
        type: "error"
      }, true);
    }
  },
  
  displaySelectedFile: function(file) {
    if (!file) return;
    
    $('.file-name').text(file.name);
    $('#selected-file-display').removeClass('hide');
    $('#dropzone').addClass('hide');
    $('#bulk-upload-next').removeAttr('disabled');
    
    this.uploadedCsvFile = file;
  },
  
  handleFileRemove: function(event) {
    event.preventDefault();
    event.stopPropagation();
    this.removeUploadedFile();
  },

  removeUploadedFile: function() {
    $('#bulk-upload-csv-input').val('');
    $('#selected-file-display').addClass('hide');
    
    $('#bulk-upload-next').attr('disabled', true);
    $('#dropzone').removeClass('hide');
    $('#bulk-upload-next').removeClass('hide');
    $('#back-bulk-upload').addClass('hide');
    $('#bulk-upload-import').addClass('hide');
    $('.bulk-upload-fields-map').addClass('hide');
    
    this.uploadedCsvFile = null;
  },

  showFieldsMapping: function() {
    $('#bulk-upload-next').addClass('hide');
    $('#back-bulk-upload').removeClass('hide');
    $('#bulk-upload-import').removeClass('hide');
    
    $('.bulk-upload-fields-map').removeClass('hide');
    
    this.loadFieldMappingContent();
  },

  hideFieldsMapping: function() {
    $('#bulk-upload-next').removeClass('hide');
    $('#back-bulk-upload').addClass('hide');
    $('#bulk-upload-import').addClass('hide');
    
    $('.bulk-upload-fields-map').addClass('hide');
  },

  loadFieldMappingContent: function() {
    var self = this;
    var fieldMapArea = $('.bulk-upload-fields-map');
    
    if (!this.uploadedCsvFile) return;
    
    var dateFormats = [
      { id: 'YYYY-MM-DD', text: "YYYY-MM-DD", selected: true },
      { id: 'MM-DD-YYYY', text: "MM-DD-YYYY" },
      { id: 'DD-MM-YYYY', text: "DD-MM-YYYY" }
    ];
    
    var reader = new FileReader();
    reader.onload = function(e) {
      var csvContent = e.target.result;
      var lines = csvContent.split('\n');
      if (lines.length === 0) return;
      
      var headers = lines[0].split(',');
      var uploadedCsvFields = headers.map(function(header, index) {
        return {
          id: 'csv_field_' + index,
          text: header.trim().replace(/^"|"$/g, '')
        };
      });
      
      self.uploadedCsvFields = uploadedCsvFields;

      self.getTemplateHeaderFields(function(templateHeaderFields) {
        // Create row-specific field lists with proper selection states
        var templateFieldsWithMenuItems = templateHeaderFields.map(function(field) {
          // For each template field, create a copy of uploadedCsvFields
          var isFieldSelected = false;
          var rowSpecificItems = uploadedCsvFields.map(function(csvField) {
            csvField.text = DOMPurify.sanitize(csvField.text);
            if (csvField.text.toLowerCase().trim() === field.headerName.toLowerCase()) {
              isFieldSelected = true;
            }
            return {
              id: csvField.id,
              text: csvField.text,
              // Mark as selected if exact text match
              selected: csvField.text.toLowerCase().trim() === field.headerName.toLowerCase()
            };
          });
          rowSpecificItems.unshift({
            id: 'csv_field_empty_state',
            text: '...'
          });
          if (!isFieldSelected) {
            rowSpecificItems[0].selected = true;
          }

          var formattedField = Object.assign(field, {menuItems: rowSpecificItems});

          return formattedField;
        });

        fieldMapArea.html(PARTIALS.journey_request_fields_mapping_form({
          dateFormats: dateFormats,
          templateHeaderFields: templateFieldsWithMenuItems
        }));
        $('.bulk-upload-journey-modal').scrollTop(0);
        
        self.initFieldMappingDropdowns();

        // Initialize fieldMappings based on exact matches
        self.fieldMappings = {};
        templateFieldsWithMenuItems.forEach(function(field, index) {
          var selectedItem = field.menuItems.find(function(item) {
            return item.selected;
          });
          if (selectedItem) {
            self.fieldMappings[index] = selectedItem.text === '...' ? '' : selectedItem.id;
          }
        });

        self.validateFieldMapping();
      });
    };
    
    reader.readAsText(this.uploadedCsvFile);
  },

  extractLabelAndRequired: function(fields) {
    var index = 0;
    /**
     * field types excluded for bulk upload
     * 1014 - Attachment
     * 1015 - Section
     * 1025 - Content
     * */
    var skipTypes = [1014, 1015, 1024];
    var result = [];

    function recurse(fieldList) {
      for (var field of fieldList) {
        if (Array.isArray(field.fields) && field.fields.length > 0) {
          recurse(field.fields);
        }

        if (!skipTypes.includes(field.type)) {
          result.push({
            id: 'field-' + index,
            headerName: field.label,
            required: !!field.required
          });
          index = index + 1;
        }
      }
    }

    recurse(fields);

    this.templateHeaderFields = result;
  },

  getTemplateHeaderFields: function(callback) {
    var self = this;
    
    if (this.templateHeaderFields) {
      callback(this.templateHeaderFields);
      return;
    }
    
    performServerCall({
      url: API_URLS.journeys.initiatorFormConfig.replace('[journey_id]', this.currentConfigId),
      type: "GET",
      getPageData: true
    }).then(function(response) {
      self.extractLabelAndRequired(response.response_data.initiator_config.form.fields);
      callback(self.templateHeaderFields);
    }).catch(function() {
      callback([]);
    });
  },

  initFieldMappingDropdowns: function() {
    new AppMenuActions('#bulk-upload-journey-dateformat', this.onDateFormatChange.bind(this));
    
    var self = this;
    if (this.templateHeaderFields) {
      this.templateHeaderFields.forEach(function(field, index) {
        var dropdownId = '#bulk-upload-' + field.id + '-fieldmap';
        if ($(dropdownId).length) {
          new AppMenuActions(dropdownId, self.onFieldMappingChange.bind(self, index));

          $(dropdownId).off('click').on('click', function() {
            setTimeout(function() {
              $('#bulk-upload-' + field.id + '-fieldmap-options')[0].scrollIntoViewIfNeeded({
                behavior: "smooth",
                block: "start"
              });
            }, 100);
          });
        }
      });
    }
    
    $('#bulk-upload-import').attr('disabled', true);
    this.selectedDateFormat = 'YYYY-MM-DD';

    var self = this;
    $('#bulk-upload-import').off('click').on('click', function() {
      self.submitBulkUpload();
    });
  },

  submitBulkUpload: function() {
    $('#bulk-upload-import').attr('disabled', true);
    
    var formData = new FormData();
    
    if (this.uploadedCsvFile) {
      formData.append('file', this.uploadedCsvFile);
    }
    
    if (this.selectedDateFormat) {
      formData.append('dateFormat', this.selectedDateFormat);
    }
    
    if (this.fieldMappings) {
      var mappingsData = {};
      
      this.templateHeaderFields.forEach(function(field, index) {
        var csvFieldId = this.fieldMappings[index];
        var csvFieldText = this.findCsvFieldTextById(csvFieldId);

        mappingsData[field.headerName] = csvFieldText;
      }, this);
      
      formData.append('fieldsMap', JSON.stringify(mappingsData));
    }
    
    var self = this;
    performServerCall({
      url: API_URLS.journeys.initiateJourneyRequest + '?journeyId=' + this.currentConfigId,
      method: 'POST',
      data: formData,
      processData: false,
      contentType: false,
      dataType: 'json'
    }).then(function(response) {
      new FSToastr({
        message: response.message,
        type: "success"
      }, true);
      $('#back-bulk-upload').addClass('hide');
      $('#bulk-upload-import').addClass('hide');
    }).catch(function(error) {
      if (error.responseJSON && error.responseJSON.errors && error.responseJSON.errors.length) {
        new FSToastr(error.responseJSON.errors.map(function (error) {
          return {
            type: 'error',
            message: error.message
          }
        }), true);
      } else {
        new FSToastr({
          message: I18n.t('portal.journey.bulk_upload.bulk_upload_failure_msg', {
            support_email: PORTAL.support_email
          }),
          type: "error"
        }, true);
      }
      
      $('#bulk-upload-import').removeAttr('disabled');
    });
  },

  findCsvFieldTextById: function(csvFieldId) {
    if (!this.uploadedCsvFields) return '';
    
    var field = this.uploadedCsvFields.find(function(field) {
      return field.id === csvFieldId;
    });
    
    return field ? field.text : '';
  },

  onDateFormatChange: function(ev) {
    $('#bulk-upload-journey-dateformat').html('<span class="curr-selected-text">' + ev.currentTarget.innerText.trim() + '</span>');
    ev.currentTarget.classList.add('selected');
    this.selectedDateFormat = ev.target.id;
  },

  onFieldMappingChange: function(fieldIndex, ev) {
    if (!this.fieldMappings) {
      this.fieldMappings = {};
    }
    
    $(`#bulk-upload-field-${fieldIndex}-fieldmap`).html('<span class="curr-selected-text">' + DOMPurify.sanitize(ev.currentTarget.innerText.trim()) + '</span>');
    ev.currentTarget.classList.add('selected');

    if (ev.currentTarget.innerText.trim() === '...') {
      this.fieldMappings[fieldIndex] = '';
    } else {
      this.fieldMappings[fieldIndex] = ev.target.id;
    }
    
    this.validateFieldMapping();
  },

  validateFieldMapping: function() {
    var requiredFieldsMapped = true;
    
    if (this.templateHeaderFields) {
      this.templateHeaderFields.forEach(function(field, index) {
        if (field.required && (!this.fieldMappings || !this.fieldMappings[index])) {
          requiredFieldsMapped = false;
        }
      }, this);
    } else {
      requiredFieldsMapped = false;
    }
    
    if (requiredFieldsMapped) {
      $('#bulk-upload-import').removeAttr('disabled');
    } else {
      $('#bulk-upload-import').attr('disabled', true);
    }
  }
};
