window.moveFormBrUtil = {
    addFormdata: function(formsData) {
        if (!brUtil.multi_workspace_mode) return;
        const moduleName = brUtil.BUSINESS_RULE_CONSTANTS.BR_TYPE;
        const moduleForm = formsData.find(form => form.name === moduleName);
        let moveForm = window.structuredClone(moduleForm);
        const moveFormConstant = brUtil.BUSINESS_RULE_CONSTANTS.MOVE_FORM;
        brUtil.BUSINESS_RULE_CONSTANTS.ALL_MODULES.push(moveFormConstant.name);
        moveForm.name = moveFormConstant.name;
        moveForm.label = I18n.t('js_translations.business_rules.sub_forms.' + moduleName + '.' + moveFormConstant.name);

        moveForm.choices = moveForm.choices.reduce((arr, field) => {
            if (moveFormConstant.formFields[moduleName].includes(field.name)) {
                arr.push(field);
                return arr;
            }
            return arr;
        }, [])
        formsData.push(moveForm);
    },

    validate: function({actionData, actionComponentDiv, applicableFor, formType, hasError, conditionData, conditionComponentDiv, conditionArray}){
        let actions = actionData['action'] || [];
        let isMoveEntityWsAction = null;
        const moveFormPrefixes = this.getMoveFormPrefixes();
        for (let i = 0; i < actions.length; i++) {
            if (actions[i].name.indexOf(brUtil.BUSINESS_RULE_CONSTANTS.MOVE_ENTITY_WS_ACTION) !== -1) {
                isMoveEntityWsAction = true;
            }
            if (brUtil.isMoveWorkspaceEnabled()){
                const moveFormField = actions[i].name.find(field => {
                    return field.startsWith(moveFormPrefixes[1]);
                });
                const moveFormCombinedWSField = actions[i].name.find(field => {
                    return field === moveFormPrefixes[0] + 'workspace_id';
                });
                const moveFormCombinedField = actions[i].name.find(field => {
                    return field.startsWith(moveFormPrefixes[0]);
                });
                const isNewFormError = (moveFormField || moveFormCombinedField) && formType === brUtil.BUSINESS_RULE_CONSTANTS.NEW_FORM;
                const isNotEditFormError = moveFormField && formType !== brUtil.BUSINESS_RULE_CONSTANTS.EDIT_FORM;
                const isMfCombinedWsFieldError = moveFormCombinedWSField && formType === brUtil.BUSINESS_RULE_CONSTANTS.EDIT_FORM;
                if (isNewFormError || isNotEditFormError || isMfCombinedWsFieldError) {
                    hasError = true;
                    const errorField = moveFormField || moveFormCombinedField || moveFormCombinedWSField;
                    const applicableForTranslation = I18n.t("js_translations.business_rules.applicable_for." + applicableFor);
                    brUtil.renderErrorMessage(
                        actionComponentDiv.find(`div[value='${errorField}']`).parent(),
                        I18n.t('js_translations.business_rules.validation_error.move_form_related_error', {
                            action: I18n.t('js_translations.business_rules.action_type.' + actions[i].property),
                            applicable_for: applicableForTranslation,
                            form_type: I18n.t("js_translations.business_rules.applies_for." + formType)
                        })
                    );
                }
            }
        }

        if(isMoveEntityWsAction && (applicableFor !== 'agent' || formType !== brUtil.BUSINESS_RULE_CONSTANTS.EDIT_FORM)) {
            hasError = true;
            brUtil.renderErrorMessage(
                actionComponentDiv.find('div[value='+brUtil.BUSINESS_RULE_CONSTANTS.MOVE_ENTITY_WS_ACTION+']').parent(),
                I18n.t('js_translations.business_rules.validation_error.move_entity_ws_error')
            );
        }

        hasError = this.validateSameFieldInActionAndCond({actionComponentDiv, conditionComponentDiv, hasError, conditionArray, conditionData});
        return hasError;
    },

    validateSameFieldInActionAndCond: function({actionComponentDiv, conditionComponentDiv, hasError, conditionArray, conditionData}) {
        if (!brUtil.isMoveWorkspaceEnabled()) return hasError;
        const moveFormConstant = brUtil.BUSINESS_RULE_CONSTANTS.MOVE_FORM;
        conditionData.filter(condition => condition.parent_name === moveFormConstant.name).forEach(cond => {
            let actionFilter = actionComponentDiv.find('div[value='+moveFormConstant.getFieldName(cond.name)+']').parent();
            if (actionFilter.length > 0) {
                hasError = true;
                this.renderCondAndActionError({actionFilter, conditionComponentDiv, ymlKey: cond.name, value: cond.name, multiLevelKey: moveFormConstant.name});
            }
            let actionFilterCombined = actionComponentDiv.find('div[value='+moveFormConstant.getFieldName(cond.name, true)+']').parent();
            if (actionFilterCombined.length > 0) {
                hasError = true;
                this.renderCondAndActionError({actionFilter: actionFilterCombined, conditionComponentDiv, ymlKey: cond.name, value: cond.name, multiLevelKey: moveFormConstant.name});
            }
        });
        moveFormConstant.conditionSupportedFields[brUtil.BUSINESS_RULE_CONSTANTS.BR_TYPE].forEach(field => {
            if(!conditionArray.includes(field)) return;
            let actionFilterCombined = actionComponentDiv.find('div[value='+moveFormConstant.getFieldName(field, true)+']').parent();
            if (actionFilterCombined.length > 0) {
                hasError = true;
                this.renderCondAndActionError({actionFilter: actionFilterCombined, conditionComponentDiv, ymlKey: brUtil.BUSINESS_RULE_CONSTANTS.BR_TYPE, value: field, multiLevelKey: brUtil.BUSINESS_RULE_CONSTANTS.BR_TYPE});
            }

        });
        return hasError;
    },

    renderCondAndActionError: function({actionFilter, conditionComponentDiv, ymlKey, value, multiLevelKey}) {
        const moveFormConstant = brUtil.BUSINESS_RULE_CONSTANTS.MOVE_FORM;
        brUtil.renderErrorMessage(actionFilter, I18n.t('js_translations.business_rules.validation_error.' + ymlKey + '_both_action_and_condition'));
        let conditionFilter = conditionComponentDiv.find('div[value='+value+'][multilevel_key='+multiLevelKey+']').parent();
        if (conditionFilter.length > 0) {
            brUtil.renderErrorMessage(conditionFilter, I18n.t('js_translations.business_rules.validation_error.' + ymlKey + '_both_action_and_condition'));
        }
    },

    fillUpActionData: function({dropdownHash, dropdownOptionsHash, fieldHash, showHideFieldHash, conditionDataClone}) {
        const moveFormConstant = brUtil.BUSINESS_RULE_CONSTANTS.MOVE_FORM;
        function addActionField(fieldName, combined = false) {
            const moveFormFieldName = moveFormConstant.getFieldName(fieldName, combined);
            const translationString = combined ? (moveFormConstant.combinedActionPrefix + 'mvf_' + fieldName) : 'mvf_' + fieldName;
            const translatedFieldName = I18n.t(`js_translations.business_rules.fields.${brUtil.BUSINESS_RULE_CONSTANTS.BR_TYPE}.` + translationString);
            dropdownHash[moveFormFieldName] = translatedFieldName;
            dropdownOptionsHash[moveFormFieldName] = conditionDataClone
                .find(item => item.name === moveFormConstant.name)
                .choices.find(item => item.name === fieldName).choices;

            // workspace_id is supported only for set options/remove options action
            if (fieldName === 'workspace_id') return;

            fieldHash[moveFormFieldName] = translatedFieldName;
            showHideFieldHash[moveFormFieldName] = translatedFieldName;
        }
        const moveFormProperties = _.find(conditionDataClone, function(obj) { return obj.name == moveFormConstant.name });
        if (moveFormProperties) {
            for (const field of moveFormProperties.choices) {
                if (!moveFormConstant.actionSupportedFields[brUtil.BUSINESS_RULE_CONSTANTS.BR_TYPE].includes(field.name)) {
                    continue;
                }
                addActionField(field.name);
                addActionField(field.name, true);
            }
        }
    },

    filterConditions: function(conditions) {
        const moveFormConstant = brUtil.BUSINESS_RULE_CONSTANTS.MOVE_FORM;
        let moveFormProperties = _.find(conditions, function(obj){ return obj.name == moveFormConstant.name});
        if (moveFormProperties) {
            moveFormProperties.choices = moveFormProperties.choices.filter(obj => {
                return moveFormConstant.conditionSupportedFields[brUtil.BUSINESS_RULE_CONSTANTS.BR_TYPE].includes(obj.name);
            });
        }
    },

    getMoveFormPrefixes: function() {
        return Object.keys(brUtil.BUSINESS_RULE_CONSTANTS.MOVE_FORM.getSerialize());
    },

    bindBannerEvent: function() {
        if (brUtil.isGlobalWsInMultiWsAcc()) return;
        jQuery(document).off('cf.change.moveForm');
        jQuery(document).on('cf.change.moveForm', moveFormBrUtil.showMovebanner);

        jQuery(window).off('unload.moveForm');
        jQuery(window).on('unload.moveForm', () => {
            jQuery(document).off('cf.change.moveForm');
        });
    },

    insertMoveBannerInDom: function() {
        if (jQuery("#move_form_info_banner").length) return;
        const element = `
            <div class='move_form fs-banner warning' id='move_form_info_banner'>
                <div class='banner-content'>
                ${I18n.t(
                    'js_translations.business_rules.sub_forms.' +
                    brUtil.BUSINESS_RULE_CONSTANTS.BR_TYPE +
                    '.move_form_info',
                    { ws: brUtil.metaData.current_workspace_name }
                )}
                </div>
            </div>
        `;
        jQuery('#businessrule_action').before(element);
    },

    showMovebanner: function(_, obj) {
        const moveFormPrefixes = moveFormBrUtil.getMoveFormPrefixes();
        if (moveFormPrefixes.some(prefix => obj.name.startsWith(prefix))) {
            moveFormBrUtil.insertMoveBannerInDom();
            jQuery(document).off('cf.change.moveForm', moveFormBrUtil.showMovebanner);
        }
    },

    renderMoveBannerIfNeeded: function(actiondata) {
        if (brUtil.isGlobalWsInMultiWsAcc()) return;
        let moveFormPrefixes = this.getMoveFormPrefixes();
        return actiondata.some(action => {
            if (moveFormPrefixes.some(prefix => action.name.some(n => n.startsWith(prefix)))) {
                this.insertMoveBannerInDom();
                return true;
            }
            return false;
        });
    }
};