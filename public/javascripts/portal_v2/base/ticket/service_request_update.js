var serviceRequestUpdate = function(ctx, data) {
    this.ctx = ctx;
    this.data = data;
    this.ticketId = ctx.params.ticketId;
    this.serviceData = {};
    this.customOpts = {};
    this.currentLoadedForm = null;
    this.allowAttachmentInBundleItems = TEMP_FLAGS.allow_attachment_in_bundle_items;
    this.init();
    this.attachEvent();
    this.fieldValidationDependencyMap = {};
  }
  
  serviceRequestUpdate.prototype = {

    getCustomOpts: function(itemId, displayId) {
        let container = '#requested-item-form-body-' + itemId;
        return this.custom_opts = {
            'main_element_type': 'div',
            'container': container,
            'replace_container': false,
            'level': 1,
            'dropdown_blank': true,
            'catalog_id': displayId,
            'parent_container': container,
            'child_container': '.bundle-items-container',
            'autofill_trigger': container+' .custom-field',
            'is_value_mapping': true,
            'srEditPage': true,
            'applyCharacterLimitForUrl': true,
            onAttachmentChange: function (contextId) {
                var v = window.editServiceRequestBRFormValidator;
                if (v && contextId) v.executeBusinessRules(String(contextId));
            }
        };
    },

    addValidationRule: function(itemId) {
        var validateOptions = {
          ignore: ".input-container.hide .required, .ps-multiple input, .custom_multi_lookup .multiselect input, .attachment-input",
          errorPlacement: function (error, element) {
            if (element.prop("type") == "checkbox") {
              error.insertAfter(element.parent().next());
            }
            else if (element.parents('.req-text-container').length) {
              error.insertAfter(element.parents('.req-text-container'));
            }
            else if (element.parents('.request-for-search').length) {
              error.insertAfter(element.parents('.request-for-search'));
            }
            else if (element.hasClass("hasDatePicker") || element.hasClass("timepicker")) {
              error.insertAfter(element.closest('.date-time-box'));
            }
            else if (element.hasClass("power-select")) {
              error.insertAfter(element.parent());
            }
            else if (element.hasClass("autocomplete_field")) {
              error.insertAfter(element.parent().parent());
            }
            else {
              error.insertAfter(element);
            }
          },
          invalidHandler: function (event, validator) {
            // NOTE: If ignore is from the error handler is not the same, then we should not show the error messages
            // Unless, we are displaying unwanted error messages even while the request is successfully going through.
            if (validator.settings.ignore !== validateOptions.ignore) {
              validator.errorList = [];
							return;
						}
            var firstElement = validator.errorList[0] && validator.errorList[0].element;
            if (firstElement) {
              var errorElement;
              if ($(firstElement).hasClass('autocomplete-mask-element')) {
                errorElement = $(firstElement).parent().find('.search-select')
              }
              else if ($(firstElement).hasClass('power-select') || $(firstElement).hasClass('timepicker')) {
                errorElement = $(firstElement).siblings('.power-select').find('.power-select-trigger');
              }
              else if($(firstElement).prop('type') === "file") {
                errorElement = $(firstElement).parent().find(".attach-btn")
              }
              else {
                errorElement = $(firstElement);
              }
              /* 
                NOTE: Instead of initiating focus for the first element for every error callback in invalidHandler,
                which triggers the focus event again and again and distrupts the UI that depends on the focus event,
                we are using a timer to initiate focus for the first element only once. When the invalidHandler is called again,
                we are simply resetting the timer and initiating focus for the first element only once.

                Adding 50ms as timelimit under the assumption that the other error callbacks will be called within 50ms in average machine setup
              */
              this.srRequestUpdateTimer && clearTimeout(this.srRequestUpdateTimer);
              this.srRequestUpdateTimer = setTimeout(function() {
                errorElement.focus();
              }, 50);
            }
          },
          highlightUnhighlight: function(element, errorClass, state) {
            if ($(element).hasClass('hasDatePicker')) {
              $(element).parent().toggleClass(errorClass + "-date", state);
            }
            else if ($(element).hasClass('timepicker')) {
              $(element).parent().find('.timepicker-select > .power-select-trigger').toggleClass(errorClass + "-time", state);
            }
            else {
              $(element).parents('.custom-field, .request-for, .req-text-container, .input-container').toggleClass(errorClass + "-group", state);
            }
          },
          highlight: function (element, errorClass) {
            validateOptions.highlightUnhighlight(element, errorClass, true);
          },
          unhighlight: function (element, errorClass) {
            validateOptions.highlightUnhighlight(element, errorClass, false);
          },
          showErrors: function (errorMap, errorList) {
            this.defaultShowErrors();
            errorList.forEach(function(error) {
              // Link error message with powerselect
              if(error.element.tagName === 'SELECT') {
                jQuery(error.element).powerselect('validated');
      
              // Link error message with Timepicker
              } else if(error.element.classList.contains('timepicker')) {
                jQuery(error.element).trigger('invalid');
              }
            });
          }
        };
        $('#requested-item-form-' + itemId).removeData('validator').validate(validateOptions);
    },

    getSRFormElementSelector: function (name, formId) {
      return '[data-field-name$="' + formId + '~' + String(name) + '"]';
    },

    renderForm: function(itemId, fields, valueMapping) {
        this.customOpts = this.getCustomOpts(itemId, this.serviceData.display_id);
        this.customOpts['formulaFieldContext'] = portalUtils.buildFormulaFieldContext(this.serviceData.display_id, this.serviceData, { module: 'SR', evaluateAllFormulasOnLoad: true, getSelector: this.getSRFormElementSelector });
        $(this.customOpts.container).empty();
        getServiceItemLocations(this).then(function (locationOptions) {
            this.customOpts['location_lf_options'] = locationOptions;
            jQuery.each(fields, function (index, field) {
                field.editable = (field.field_options.requester_can_edit === 'true');
                field.required = field.required && field.editable;
                if(field.field_options && field.field_options.isSection === 'true') {
                    field.fields.forEach(function(sField) {
                        sField.editable = (sField.field_options.requester_can_edit === 'true');
                        sField.required = sField.required && sField.editable;
                    });
                }
                PortalFormBuilder.init_cf(field, this.customOpts, valueMapping);
            }.bind(this));
            this.addValidationRule(itemId);
            return true;
        }.bind(this));
    },

    applyBusinessRules: function(itemId, id){
        if(FEATURES.business_rules) {
            if(window.editServiceRequestBRFormValidator)  {
                window.editServiceRequestBRFormValidator.stopValidator();
                delete window.editServiceRequestBRFormValidator;
            }
            $LAB.script(BUSINESS_RULES_CDN).wait($.proxy(function(){
                // transform_field_names=true is used to handle the cf_names to api names in the backend
                var path = API_URLS.business_rules.service_request+itemId+'&form_type=edit_form&transform_field_names=true';
                performServerCall({
                url: path,
                type: 'GET',
                dataType: 'json',
                }, true).then(function(data) {
                    if(data.business_rules.length){
                        var config = {
                            formSelector: '#requested-item-form-'+itemId, 
                            submitSelector: '#requested-item-form-'+itemId+' .sr-update-btn',
                            placeRequestFormSelector: '#place-request-form'+itemId,
                            itemCosts: data.items_data.costs,
                            deliveryTimes: data.items_data.delivery_times,
                            displayIds: data.items_data.display_ids,
                            formItemId: this.serviceData.display_id,
                            form_type: 'edit_form',
                            areAttachmentsMandatory: {[this.serviceData.display_id] : this.serviceData.attachment_mandatory},
                            showOrHideBRConfigured: businessRulesFormValidator.showOrHideBRConfigured,
                            isSREditForm: true
                        },
                        srFields = {},
                        mandatedBundleItems = [],
                        editServiceRequestBRFormValidator,
                        locationLFOptions = [];

                        srFields[this.serviceData.display_id] = this.serviceData.fields;

                        if (this.custom_opts['location_lf_options']) {
                            locationLFOptions = frameLocationLFOptions(this.custom_opts['location_lf_options'], []);
                        }

                        // update lookup-Locations choices
                        function updateLocationLFOptions(fields) {
                            fields.forEach(function(field) {
                                if (field.field_options) {
                                    if (field.field_options.data_source === '1' && !field.choices.length) {
                                    // location field
                                    field.choices = locationLFOptions;
                                    } else if (field.field_options.isSection === 'true') {
                                    // nested section
                                    updateLocationLFOptions(field.fields);
                                    }
                                }
                            });
                        }
    
                        updateLocationLFOptions(srFields[this.serviceData.display_id]);

                        editServiceRequestBRFormValidator = new ServiceRequestBusinessRules(data.business_rules, srFields, data.user, config);
                        editServiceRequestBRFormValidator.init();
                        editServiceRequestBRFormValidator.mandatedBundleItems = mandatedBundleItems;
                        window.editServiceRequestBRFormValidator = editServiceRequestBRFormValidator;

                        //ticket BR precedence on show/hide attachments on ticket as well as items
                        if(TEMP_FLAGS.allow_attachment_in_bundle_items && typeof businessRulesFormValidator.showOrHideBRConfigured == 'boolean') {
                          $(config.formSelector + ' .attach-show-container').not('.note-detail-card .attach-show-container').toggle(businessRulesFormValidator.showOrHideBRConfigured);
                        }
                    }
                }.bind(this));
        
            },this));
        }
    },

    validateExistingFiles(formElm) {
        // Since it is input type file, we can't set value to it due to browser security.
        // Strip jQuery "required" on the default item attachment file input when files already
        // exist in the list (.attachment-item), so validate doesn't false-fail.
        // One default attachment section per form — scoped so custom_attachment file inputs are untouched.
        var defaultSection = formElm.find('[id^="requested-item-form-attachment-"].default-attachment-container');
        if (!defaultSection.length) return;

        var fileInput = defaultSection.find('input[type=file]');
        if (!fileInput.length || fileInput.attr('aria-required') !== 'true') return;

        var hasExistingDefaultFiles = defaultSection.find('.attachments-content').length > 0;
        fileInput.toggleClass('required', !hasExistingDefaultFiles);
    },

    submitForm: function(event, formElm, id) {
        this.validateExistingFiles(formElm);
        var areFormAttachmentFieldsValid = true;
        if (typeof areAttachmentFieldsValid === 'function') {
          areFormAttachmentFieldsValid = areAttachmentFieldsValid(formElm, I18n.t("portal.validator.required"));
        }

        if(formElm.valid() && areFormAttachmentFieldsValid) {
            var self = this, srFormData;
            var putUrl = '/support/v2/tickets/'+self.ticketId+'/requested_items/'+id;

            if(window.editServiceRequestBRFormValidator && editServiceRequestBRFormValidator.verifyRulesOnSubmit(event, editServiceRequestBRFormValidator)){
                return false;
            }
            var srFormData;
            if(this.serviceData.attachment_visibility){
              srFormData = formElm.find(':not(select[multiple], input[type=checkbox])').serializeArray();
            } else {
              //if item has attachments already but configuration now changed to not visible, if we pass from frontend, backend throw validation error
              srFormData = formElm.find(':not(select[multiple], input[type=checkbox], .fs-attachment input)').serializeArray();
            }
            srFormData = $.grep(srFormData, function(obj) {
                return obj.name.indexOf('lookup-field-') !== 0;
            });

            // Filter out formula fields - they are computed values, not user input
            srFormData = $.grep(srFormData, function(obj) {
                return !$('[name="' + obj.name + '"]').attr('data-formula');
            });

            // add br validation excludes token
            var excludesToken = window.editServiceRequestBRFormValidator && editServiceRequestBRFormValidator.getBRValidationExcludesToken();
            if(excludesToken) {
              srFormData.push({
                'name': 'br_validation_excludes',
                'value': excludesToken
              });
            }

            formElm.find('select[multiple]:not(:disabled), input[type=checkbox]:not(:disabled)').each(function(){
                if (jQuery(this).attr('type') === 'checkbox') {
                    srFormData.push({
                        'name': jQuery(this).attr('name'),
                        'value': jQuery(this).prop('checked')
                    });
                } else {
                    srFormData.push({
                        'name': jQuery(this).attr('name'),
                        'value': jQuery(this).powerselect('value')
                    });
                }
            });

            formElm.find('.sr-update-btn').attr('disabled', true);
            performServerCall({
                url: putUrl,
                type: 'PUT',
                data: srFormData,
                cache: false
            }).then(function() {
                page.redirect(PAGE_URLS.ticket_show + self.ticketId);
            }).catch(function (error) {
              var errorObj = error && error.responseJSON;
              var hasInlineErrors = expressionValidationUtil.handleSiInlineErrors({
                catalogId: formElm.data('catalog-id'),
                formElement: formElm,
                errors: errorObj && errorObj.errors,
                formElementSelector: self.getSRFormElementSelector
              });

              if(hasInlineErrors) {
                expressionValidationUtil.registerFormChangeEvent(formElm, expressionValidationUtil.getSIDependentFields.bind(self));
                return;
              }
              var attachmentErrors = errorObj && errorObj.error_messages && (errorObj.error_messages.custom_field_attachments || errorObj.error_messages.attachments);
              if (attachmentErrors && attachmentErrors.length) {
                new FSToastr({
                  message: attachmentErrors[0],
                  type: 'error'
                }, false, true);
              }
            }).finally(function() {
                formElm.find('.sr-update-btn').attr('disabled', false);
            })
        }
    },

    attachEvent: function() {
        var self = this;
        var isFormLoadingInProgress;

        var toogleBtwContentAndForm = function(itemId, id) {
            $('#requested-item-body-' + id).toggle('hide');
            $('#requested-item-form-' + itemId).toggleClass('hide');
        }

        var addFormActionEvent = function(itemId, id) {
            $('#requested-item-form-' + itemId)
                .off()
                .on('click', '.btn-cancel', function() {
                    toogleBtwContentAndForm(itemId, id);
                    self.currentLoadedForm = null;
                })
                .on('submit', function(event) {
                    event.preventDefault();
                    self.submitForm(event, jQuery(this), id);
                })
        }
        
        $('#requested-items').on('click', '.edit-sr-item-btn', function(event) {
            event.stopPropagation();
            var itemId = $(this).data('srItemId');
            var id = $(this).data('id');
            if (self.currentLoadedForm === itemId || isFormLoadingInProgress) return;
            isFormLoadingInProgress = true;
            performServerCall({
                url: '/support/v2/tickets/'+self.ticketId+'/requested_items/'+id+'/edit',
                type: 'GET'
                }).then((res) => {
                var hasFields = res.catalog_item && res.catalog_item.fields.length;
                var showEditForm = self.allowAttachmentInBundleItems ? (hasFields || res.catalog_item.attachment_visibility) : hasFields;
                if(showEditForm) {
                    self.serviceData = res.catalog_item;
                    self.currentLoadedForm = itemId;
                    self.renderForm(itemId, res.catalog_item.fields, res.requested_item.custom_fields);
                    if(self.allowAttachmentInBundleItems && res.catalog_item.attachment_visibility) {
                      var requestedItemId = 'requested-item-form-attachment-' + res.requested_item.id;
                      var attachments = res.requested_item.attachments || [];
                      if(res.requested_item.cloud_files.length) {
                        attachments = attachments.concat(res.requested_item.cloud_files);
                      }
                      var opts = { mandatory_attachment: res.catalog_item.attachment_mandatory, attachmentInputName: res.catalog_item.display_id + '~attachment_ids', showAttachFileInput: true, attachments: attachments, attachmentItemId: res.catalog_item.display_id };
                      new FSAttachments(requestedItemId, ATTACHMENT_LIMIT, opts);
                    }
                    self.fieldValidationDependencyMap[res.catalog_item.display_id] = expressionValidationUtil.getFieldsDependencyMapping(res.catalog_item.fields, function(field) {
                      return self.getSRFormElementSelector(field.name, res.catalog_item.display_id);
                    });

                    self.applyBusinessRules(itemId, id);
                    toogleBtwContentAndForm(itemId, id);
                    addFormActionEvent(itemId, id);
                    triggerFSEvent({
                      event: FSEVENTS.PAGEUPDATE,
                      element: $('#requested-item-form-body-' + itemId),
                      detail: {
                        ctx: self.ctx,
                        page: PAGE_NAME[self.ctx.routePath],
                        data: self.serviceData.fields
                      }
                    });
                } else {
                    new FSToastr({
                        message: I18n.t('portal.common.no_editable_fields'),
                        type: 'info'
                    }, true);
                }
            }).catch(function() {
                new FSToastr({
                    message: I18n.t('portal.common.something_went_wrong'),
                    type: 'error'
                }, true);
            }).finally(function() {
                isFormLoadingInProgress = false;
            })
        })


        //disabling update button when the atachments is in progress
        $('#requested-items, [id^="requested-item-form-attachment-"]').on('AttachmentLoad', function(event) {
          $('.sr-update-btn').prop('disabled', true)
        });
    
        $('#requested-items, [id^="requested-item-form-attachment-"]').on('AttachmentDone', function() {
          $('.sr-update-btn').prop('disabled', false)
        });

    },
    
    init: function() {
        // if no business rule configured for edit-service_item, the button will be enabled for related items based on ticket's approval status
        var approvalStatus = this.data.ticket.approver_details ? this.data.ticket.approver_details.status_id : '';
        if(APPROVALS_STATUSES[approvalStatus] === 'rejected') {
            var srId = this.data.ticket.requested_catalog_items[0]['service_request_id'];
            var nodeHeader = $('#requested-items').find('.requested-item-header[data-service-request-id="' + srId + '"]');
            nodeHeader.find('.edit-sr-item-btn').addClass('editable-sr-items');
            $('#requested-items').find('.requested-item.active .edit-sr-item-btn').removeClass('hide')
            
        }
    }
  };
