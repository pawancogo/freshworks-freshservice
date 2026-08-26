window.DocGenUtils = (function() {
    const C = window.DOC_GEN_CONSTANTS;

    function validateSelectedServiceItems(selectedServiceItems, serviceItemsMap, fieldsMap, isChoiceAddition, docListViewEnabled) {
        const serviceItemsErrors = [];
        let totalErrorCount = 0;
        const ERROR_CODES = C.ERROR_CODES;
        selectedServiceItems.each((_, item) => {
            let errors = [];
            let serviceItemId = jQuery(item).attr('value');
            let serviceItem = serviceItemsMap[serviceItemId];
            if (serviceItem.itemType === C.SERVICE_ITEM_TYPE) { // checking if fulfillment_type is document
                if (serviceItem.autoGenDocument) { // checking if auto_gen_document is enabled
                    totalErrorCount += 1;
                    errors.push(ERROR_CODES.AUTO_SEND_ENABLED);
                }
                let placeholdersMapped;
                if (docListViewEnabled) {
                    const serviceItemFields = fieldsMap[serviceItemId];
                    placeholdersMapped = Array.isArray(serviceItemFields) && serviceItemFields.every(field => 
                        field.type === 'checkbox' || 
                        (serviceItem.mappings[field.name] && serviceItem.mappings[field.name].value) || 
                        !field.required);
                } else {
                    placeholdersMapped = serviceItem.placeholdersMapped;
                }
                if (!placeholdersMapped) { // checking if all placeholders are mapped
                    totalErrorCount += 1;
                    errors.push(ERROR_CODES.MANDATORY_PLACEHOLDERS_NOT_MAPPED);
                }
            } else {
                totalErrorCount += 1;
                errors.push(ERROR_CODES.FULFILLMENT_OPTION_CHANGED);
            }
            if (errors.length > 0) {
                serviceItemsErrors.push({
                    name: serviceItem.name,
                    id: serviceItemId,
                    displayId: serviceItem.displayId,
                    errors,
                });
            }
        });
        if(isChoiceAddition) {
            showHideChecklistImpactInfoBanner(serviceItemsMap);
        } else {
            // Use setTimeout to ensure condition rules dropdown is positioned correctly after a choice is removed, 
            // especially when the last choice and the checklist info banner are removed simultaneously.
            setTimeout(() => {
                showHideChecklistImpactInfoBanner(serviceItemsMap);
            });
        }
        return {
            serviceItemsErrors: serviceItemsErrors,
            totalErrorCount: totalErrorCount
        };
    }

    function getServiceItemValidationMessageDescriptor(result, selectedServiceItems, filterId, config) {
        let templateName = 'doc_gen_error_view_details';
        const selectedLength = selectedServiceItems.length;
        let data = { filterId: filterId, length: selectedLength };
        if (selectedLength === 1 && result.totalErrorCount === 1) {
          const serviceItemsErrors = result.serviceItemsErrors;
          const firstItem = serviceItemsErrors && serviceItemsErrors.length ? serviceItemsErrors[0] : null;
          const firstError = firstItem && firstItem.errors && firstItem.errors.length ? firstItem.errors[0] : null;
          if (firstItem && firstError) {
            templateName = 'doc_gen_error_service_item';
            data = {
              serviceItemdisplayId: firstItem.displayId,
              error: firstError,
              workspaceId: config.workspaceId,
              hasAccess: config.hasAccess,
              isModal: false
            };
          }
        }
        return { templateName: templateName, data: data };
    }

    function getServiceItemValidationLoader(selectedServiceItems) {
        const loadingMessage = I18n.t(C.VALIDATION_LOADING_MSG_KEYS[selectedServiceItems.length > 1 ? 'multiple' : 'single']);
        return '<label class="doc-temp-validation-loader">' +
            '<div class="validation-loader-icon"></div>' +
            '<span>' + loadingMessage + '</span>' +
            '</label>';
    }

    function showHideChecklistImpactInfoBanner(serviceItemsMap, removeBanner) {
        if(!window.agentChecklistEnabled) return;
        var checklistImpactBannerId = 'checklist-impact-info-banner';
        const $checklistImpactInfoBanner = jQuery('#' + checklistImpactBannerId);
        if(removeBanner) {
            $checklistImpactInfoBanner.remove();
            return;
        }
        const $conditionRules = jQuery('.workflow-form.action .cond-rules');
        const $generateDocumentFilter = $conditionRules.find('.cond-rule-filter > .filter-selected[value="generate_document"]');
        const isChecklistImpactInfoBannerVisible = $checklistImpactInfoBanner.length > 0;
        const isServiceItemHasChecklist = $generateDocumentFilter.length > 0 && $generateDocumentFilter.toArray().some(function (generateDocEl) {
            return jQuery(generateDocEl).siblings('.filter-selected[data-type="value"]').toArray().some(function (valueEl) {
                const serviceItemId = jQuery(valueEl).attr('value');
                const serviceItem = serviceItemsMap[serviceItemId];
                return !!(serviceItem && serviceItem.hasChecklist);
            });
        });
        if(isServiceItemHasChecklist) {
            if(!isChecklistImpactInfoBannerVisible) {
                $conditionRules.before(
                    JST['workflow/templates/info_banner']({
                        id: checklistImpactBannerId,
                        text: I18n.t('js_translations.workflows.doc_gen.checklist_impact_info'),
                        bannerWrapperClasses: 'mt24 mb24'
                    })
                );
            }
        } else {
            $checklistImpactInfoBanner.remove();
        }
    }

    return {
        validateSelectedServiceItems,
        getServiceItemValidationMessageDescriptor,
        getServiceItemValidationLoader,
        showHideChecklistImpactInfoBanner
    };
})();
