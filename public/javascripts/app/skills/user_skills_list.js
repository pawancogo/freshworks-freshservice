var UserSkillsList = function () {};
(function($) {
    'use strict';
    UserSkillsList = function(opts) {
            this.iframeManager;
            this.agentId = opts.agentId;
            this.canManageSkills = opts.canManageSkills;
            this.isRerender = false;
            this.skillAssociateModal = opts.skillAssociateModal;
            this.constant = {
                URL: window.location.origin + '/a/agents/' + opts.agentId + '/skills?iframe=true',
                eventChannel: 'userSkillsList',
                eventActions: {
                    HANDLE_TOAST_MESSAGE: 'toaster-msg',
                    SHOW_CONFIRM_MODAL: 'show-confirm-modal',
                    CLOSE: 'close'
                },
                postEvents: {
                    UPDATED: 'updated'
                }
            };
            this.iframeContainer = $('#user-skills-list-iframe-container');
            this.loadingContainer = $('.user-skills-list-container #loading-container');
        }

        UserSkillsList.prototype = {
            init(onLoadCB){
                // remove the hide class from the loading container
                this.loadingContainer.removeClass('hide');
                if(this.iframeManager) {
                    this.loadingContainer.addClass('hide');
                    onLoadCB();
                } else {
                    this.initializeIframe();
                    this.iframeManager.iframe.on('load', this.onIFrameLoad.bind(this, onLoadCB));
                }
            },

            initializeIframe() {
                this.iframeManager = new IframeManager({
                    iframeId: 'ember-user-skills-list',
                    iframeClass: 'fservice-app-in-iframe',
                    appendToCont: this.iframeContainer,
                    url: this.constant.URL,
                    eagerLoad: true,
                    eventChannel: this.constant.eventChannel,
                    eventActions: {
                        [this.constant.eventActions.HANDLE_TOAST_MESSAGE]: this.onHandleToastMessage.bind(this),
                        [this.constant.eventActions.SHOW_CONFIRM_MODAL]: this.onShowConfirmModal.bind(this),
                        [this.constant.eventActions.CLOSE]: this.onCloseModal.bind(this)
                    }
				});
            },

            onIFrameLoad(onLoadCB) {
               onLoadCB();
               this.loadingContainer.addClass('hide');
            },

            toggleDisplay(isShow) {
                this.iframeManager.toggleIframe(isShow);
                this.iframeManager.triggerIframeEvent(this.constant.postEvents.UPDATED, {
                    updateActionType: 'TAB_VIEW_CHANGE',
                    data: {
                        isShow
                    }
                });
            },

            onCloseModal(data) {
                this.toggleDisplay(false);
                if(data.actionType === 'REDIRECT_ON_ERROR') {
                    this.onHandleToastMessage({
                        type: 'error',
                        message: data.message
                    });

                    // open the redirect url
                    window.location.href = data.redirectUrl;
                }
            },

            onSkillsAssociatedSaved() {
                this.iframeManager.triggerIframeEvent(this.constant.postEvents.UPDATED, {
                    updateActionType: 'REFRESH_VIEW_SKILLS_SAVED'
                });
            },

            onShowBulkEnableConfirmModal(data) {
                var skillListContext = this;
                // Handle bulk enable confirm modal
                var allProficiencyOptions = data.allProficiencyOptions;
                var getProficiency = function(value) {
                    return allProficiencyOptions.find(function(option) {
                        return value === option.value;
                    });
                }
                var firstSelectedSkill = data.selectedSkills[0];
                var firstSuggestProficiency = getProficiency(firstSelectedSkill.fs_proficiency_suggestion);
                var selectedProficiency = data.isInlineAction ? getProficiency(firstSelectedSkill.proficiency): allProficiencyOptions[0];

                // to maintain the selection state
                var selectionState = {
                    updateType: 'MANUAL',
                    proficiency: selectedProficiency.value
                };

                function bindModalContentEvents () {
                    var proficiencyUpdateTypeRadios = $('input[name="proficiency-update-type"]');
                    var proficiencyDropdownTrigger = $('#proficiency-dropdown-trigger');
                    var proficiencyDropdownSelectedEle = $('#proficiency-dropdown-trigger .skill-proficiency-level');
                    var proficiencyDropdownContent = $('#proficiency-dropdown-content');
                    var proficiencyDropdownItems = $('#proficiency-dropdown-content a');
                    var chevronIcon = $('#proficiency-dropdown-chevron-icon');
                    var isDropdownOpen = false;
                    var proficiencyDropdownContentWidth = 244;

                    // Function to position dropdown relative to trigger
                    function positionDropdown() {
                        var triggerOffset = proficiencyDropdownTrigger.offset();
                        var triggerHeight = proficiencyDropdownTrigger.outerHeight();
                        proficiencyDropdownContent.css({
                            position: 'absolute',
                            top: triggerOffset.top + triggerHeight,
                            left: triggerOffset.left,
                            minWidth: proficiencyDropdownContentWidth,
                            zIndex: 9999,
                            border: 'none'
                        });
                    }

                    function toggleChevronIcon() {
                        // change the icon
                        chevronIcon.toggleClass('ficon-caret-down ficon-caret-up');
                    }
                    
                    // Function to show dropdown
                    function showDropdown() {
                        // if trigger is disabled, then return
                        if (proficiencyDropdownTrigger.prop('disabled')) return;
                        // Attach to body and position
                        proficiencyDropdownContent.appendTo('body');
                        positionDropdown();
                        proficiencyDropdownContent.show();
                        isDropdownOpen = true;
                        toggleChevronIcon();
                        // Update positioning on window resize/scroll
                        $(window).on('resize.proficiencyDropdown scroll.proficiencyDropdown', positionDropdown);
                    }

                    // Function to hide dropdown
                    function hideDropdown() {
                        proficiencyDropdownContent.hide();
                        isDropdownOpen = false;
                        toggleChevronIcon();
                        $(window).off('resize.proficiencyDropdown scroll.proficiencyDropdown');
                    }

                    proficiencyDropdownTrigger.off('click').on('click', function(e) {
                        if (isDropdownOpen) {
                            hideDropdown();
                        } else {
                            showDropdown();
                        }
                    });


                    // radio button events
                    proficiencyUpdateTypeRadios.off('change').on('change', function () {
                        var selectedRadio = $(this).val();

                        selectionState.updateType = selectedRadio;
                        proficiencyDropdownTrigger.prop('disabled', selectedRadio === 'AUTO');
                    });

                    // proficiency dropdown event
                    proficiencyDropdownItems.off('click').on('click', function(e) {
                        e.preventDefault();
                        var selectedLabel = $(this).data('label');
                        var selectedValue = $(this).data('value');

                        selectionState.proficiency = selectedValue;
                        proficiencyDropdownSelectedEle.text(selectedLabel);
                        proficiencyDropdownSelectedEle.attr('class', 'skill-proficiency-level skill-proficiency-level-'+selectedValue);
                        // hide the dropdown once item selected
                        hideDropdown();
                    });

                    // Close dropdown when clicking outside
                    $(document).off('click.proficiencyDropdown').on('click.proficiencyDropdown', function(e) {
                        if (isDropdownOpen && !$(e.target).closest('#proficiency-dropdown-trigger, #proficiency-dropdown-content').length) {
                            hideDropdown();
                        }
                    });
                }

                function clearDropdownEvents() {
                    // clean the attached events
                    $(window).off('resize.proficiencyDropdown scroll.proficiencyDropdown');
                    $(document).off('click.proficiencyDropdown');
                }

                var modalBodyContent = HBSUtils.getTemplate('skills/bulk-enable')({
                    selectedProficiency,
                    allProficiencyOptions,
                    title: data.title,
                    confirmMessage: data.confirmMessage,
                    isInlineAction: data.isInlineAction,
                    fsSuggestedProficiency: firstSuggestProficiency
                });
                var templateOptions = {
                    modalId: 'user_enable_skills_modal',
                    submitLabel: data.submitLabel,
                    modalBodyContent,
                    onCancel: function(modalContext) {
                        modalContext.toggleVisibility(false);
                        skillListContext.iframeManager.triggerIframeEvent(skillListContext.constant.postEvents.UPDATED, {
                            updateActionType: 'RESET_SKILL_SWITCH_STATE'
                        });
                        clearDropdownEvents();
                    },
                    onConfirm: function(modelContext) {
                        modelContext.setConfirmButtonDisableState(true);

                        var payload = {
                            agent_skills: []
                        };

                        if(selectionState.updateType === 'MANUAL') {
                            payload.agent_skills = data.selectedSkills.map((skill) => ({
                                agent_id: skillListContext.agentId,
                                skill_id: skill.id,
                                proficiency: selectionState.proficiency,
                                proficiency_updated_manually: true,
                            }));
                        } else {
                            payload.agent_skills = data.selectedSkills.map((skill) => ({
                                agent_id: skillListContext.agentId,
                                skill_id: skill.id,
                                proficiency_updated_manually: false,
                            }));
                        }

                        privateApiAjax({
                            type: 'PUT',
                            url: API_V2_PATH + '/skills/agent-skills/enable',
                            datatype: 'JSON',
                            data: ItilUtil.jsonStringifyWrapper(payload),
                            success: function (response, status, xhr) {
                                // changeME: toaster message
                                var successMessage = data.isInlineAction
                                    ? I18n.t('js_translations.manage_user_skills.enable.success_inline_msg')
                                    : I18n.t('js_translations.manage_user_skills.enable.success_bulk_msg', { count: data.selectedSkills.length });

                                toastr.success(successMessage);
                                skillListContext.iframeManager.triggerIframeEvent(skillListContext.constant.postEvents.UPDATED, {
                                    updateActionType: 'REFRESH_LIST'
                                });
                                modelContext.toggleVisibility(false);
                                clearDropdownEvents();
                            },
                            error: function () {
                                toastr.error(I18n.t('js_translations.common.something_went_wrong'));
                                modelContext.setConfirmButtonDisableState(false);
                            }
                        });
                    }
                }

                var skillEnableModal = new ModalDialogHelper(templateOptions);

                bindModalContentEvents();
                skillEnableModal.toggleVisibility(true);
            },

            onShowBulkDissociateConfirmModal(data) {
                var self = this;
                var templateOptions = {
                    modalId: 'user_dissociate_skills_modal',
                    title: data.title,
                    submitLabel: data.submitLabel,
                    modalBodyContent: data.confirmMessage,
                    onCancel: function(modalContext) {
                        modalContext.toggleVisibility(false);
                    },
                    onConfirm: function(modelContext) {
                        modelContext.setConfirmButtonDisableState(true);
                        var payload = {
                            agent_skills: data.selectedSkills.map(skill => ({
                                agent_id: self.agentId,
                                skill_id: skill.id
                            }))
                        };

                        privateApiAjax({
                            type: 'PUT',
                            url: API_V2_PATH + '/skills/agent-skills/dissociate',
                            datatype: 'JSON',
                            data: ItilUtil.jsonStringifyWrapper(payload),
                            success: function (response, status, xhr) {
                                var successMessage = data.isInlineAction 
                                    ? I18n.t('js_translations.manage_user_skills.dissociate.success_inline_msg')
                                    : I18n.t('js_translations.manage_user_skills.dissociate.success_bulk_msg', { count: data.selectedSkills.length });

                                toastr.success(successMessage);
                                modelContext.toggleVisibility(false);
                                self.iframeManager.triggerIframeEvent(self.constant.postEvents.UPDATED, {
                                    updateActionType: 'REFRESH_LIST'
                                });
                            },
                            error: function () {
                                toastr.error(I18n.t('js_translations.common.something_went_wrong'));
                                modelContext.setConfirmButtonDisableState(false);
                            }
                        });
                    }
                }

                new ModalDialogHelper(templateOptions).toggleVisibility(true)
            },

            onShowConfirmModal(data) {
                var self = this;

                if(data.modalType === 'dissociate') {
                    this.onShowBulkDissociateConfirmModal(data);
                } else if(data.modalType === 'enable') {
                    this.onShowBulkEnableConfirmModal(data);
                } else if(data.modalType === 'associate') {
                    // show iframe for new skills
                    this.skillAssociateModal.init(function() {
                        self.skillAssociateModal.toggleDisplay(true);
                    });
                }
            },

            onHandleToastMessage(data) {
               var type = data.type === 'danger' ? 'error' : data.type;

               toastr[type](data.message);
            }
        };
}(window.jQuery));