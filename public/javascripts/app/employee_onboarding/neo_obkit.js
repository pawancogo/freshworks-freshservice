jQuery(document).ready(function($){

    //TODO: execute this only on this tab selection.
    //Constant variable
    var KIT_FIELD_VALID_STATE = {
        name: false,
        conditions: true,
        items: false,
        actor_id: false,
    };
    var TOTAL_COLORS = 10;

    window.Obkit = function (EMP_OBD){
        this.templatePartials = HBSUtils.getSuffixedPartials('employee_onboarding/onboarding_kit');
        this.templates = HBSUtils.getSuffixedTemplates('employee_onboarding/onboarding_kit');

        this.buildKitContainerRef;
        this.obkitMainSection;
        this.apiLayer = new createObkitApiLayer();
        this.strings = I18n.t("js_translations.employee_onboarding");
        this.EMP_OBD = EMP_OBD;
        this.fieldTypeMap = this.EMP_OBD.custom_field_type_map_inverse;

        this.kitFieldValidState = _.clone(KIT_FIELD_VALID_STATE);
        this.state = {
            lazypage: 1,
            per_page : 30,
            buildKit: {
                name: "",
                conditions:{data:[]},
                items: [],
                disableActionButton: false,
                actorList: [],
                actor_id: null,
                actionBtnText: 'Create',
            }
        };
        this.isCreateNewKit = false;
        this.conditionsData = {}; // Store user selected conditions
        this.lookupFields = {}; // store only dropdown field form fields data
        this.inputPlaceholderText = this.strings.kits.enter_or_select_placeholder;
        this.operatorList = [{
            label: this.strings.kits.side_modal.conditions.includes,
            name: 'includes',
        }, {
            label: this.strings.kits.side_modal.conditions.does_not_include,
            name: "does_not_include",
        }];

        this.iconList = ['hr-icon', 'reporting-manager-icon', 'team-lead-icon'];
        this.$stepTabs = $('ul#onboarding-tabs');

        this.saveState = function( stateName,data ){
            this.state[stateName] = data;
            return data;
        };

        //Constructor
        this.init = function(){
            _.bindAll(this,'renderList','loadMore','renderBuildKit','showBuildKit', 'setLookupFields', 'renderServiceCatalogItem', 'updateOnboardingKitList', 'stickyFooter');
            var self = this;
            this.initHooks();
            this.listAllKits();
            this.setLookupFields();
            this.$sideModalLink = $('#obkit-side-modal-link');
            this.renderKitBuildingGuide();
            this.buildKitContainerRef = '#obkit-detail-content';
        };

        this.renderVisibilitySettings = function (actors) {
            if (actors.length > 1) {
                if (!jQuery("#visibility-link").length) {
                    jQuery(".visibility-settings").append("<a href='javascript:void(0)' id='visibility-link'>\n" +
                      "                <span>"+ I18n.t('js_translations.employee_onboarding.kit.visibility_settings') + "</span>\n" +
                      "            </a>");
                }
            } else {
                jQuery("#visibility-link").remove();
            }

        }
        this.listAllKits = function() {
            var self = this;
            $.when(this.apiLayer.getAllKits(), this.apiLayer.getActorList())
                .then(function(res1, res2) {
                    var kitList = {'onboarding_kits': self.setAdditionalKitDetails(res1[0].onboarding_kits, res2[0].actors)};
                    self.saveState('actors', self.setActorsIconClass(res2[0].actors));
                    self.saveState('list', kitList);
                    self.renderList(self.state.list);
                    self.renderVisibilitySettings(res2[0].actors);
                    self.setupLoadMoreOnScrollHook();
                })
                .then(self.stickyFooter);
        };

        this.setupLoadMoreOnScrollHook = function () {
            var self = this;
            $('#obkit-list-container').scroll(_.debounce(function() {
                var scrolledHeight = $(this).scrollTop() + $(this).outerHeight();
                var delta = 150;
                var overallHeight = $(this)[0].scrollHeight;

                if (scrolledHeight + delta >= overallHeight) {
                    self.loadMore();
                }
            }, 100));
        }

        this.loadMore = function() {
            var lazypage = this.state.lazypage;
            if(lazypage == null) return;
            this.state.lazypage = lazypage+1;
            var self = this;
            this.apiLayer.getAllKits(lazypage+1, self.state.per_page)
                .then(function(data){
                    if(!data.onboarding_kits.length) self.state.lazypage = null;
                    self.setAdditionalKitDetails(data.onboarding_kits, self.state.actors);
                    self.state.list.onboarding_kits = self.state.list.onboarding_kits.concat(data.onboarding_kits);
                    return data;
                })
                .then(self.updateOnboardingKitList);

        }

        /**
         * Calling this method on 2nd and subsequent click on obkit tab
         * To update fields and actors list in case of addition/deletion on setup actor tab.
         */
        this.reFetchFieldsActorData = function() {
            var self = this;
            this.setLookupFields();
            this.apiLayer.getActorList().then(function(res) {
                self.saveState('actors', self.setActorsIconClass(res.actors))
                self.renderVisibilitySettings(res.actors);
            });
        }

        this.showBuildKit = function(){
            this.initializeBuildKitElements();
            this.setupServiceCatalogSearch();
            this.onClickEditKitName();
            this.initConditionFilter();
            this.onStakeholderChange();
            this.onKitCreateBtnClick();
            this.preventModalCloseOnBlur();
            this.checkFieldValidation();
            this.buildKitStickyFooter();
        };

        this.setAdditionalKitDetails = function(kits, actors) {
            var self = this;
            return kits.map(function(kit) {
                var i = self.EMP_OBD.findIndex(actors, function(actor) { return actor.id == kit.actor_id});
                var iconIndex = self.iconList.indexOf(actors[i]['name'].replace(' ', '-').toLowerCase() + '-icon');
                kit['iconClass'] = kit.actor_id == 1 ? self.iconList[0] : (iconIndex !== -1 ? self.iconList[iconIndex] : self.iconList[i]);
                kit['actorName'] = actors[i]['name'];
                return kit; 
            });
        }

        this.setActorsIconClass = function(actors) {
            var self = this;
            return actors.map(function(actor, i) {
                var iconIndex = self.iconList.indexOf(actor.name.replace(' ', '-').toLowerCase() + '-icon');
                actor['iconClass'] = actor.id == 1 ? self.iconList[0] : (iconIndex !== -1 ? self.iconList[iconIndex] : self.iconList[i]);
                return actor;
            });
        }

        this.initializeBuildKitElements = function() {
            this.obkitMainSection = $('.obkit-main-section');
        }

        /**
         * Method to prevent side-modal close on press esc key from input element
         */
        this.preventModalCloseOnBlur = function() {
            $(this.buildKitContainerRef).on('keydown', 'input', function(e) {
                var key = e.keyCode || e.charCode;
                if(key === ItilUtil.KEYS.ESC) {
                    e.stopPropagation();
                }
            })
            .on('keyup', 'input', function(e) {
                var key = e.keyCode || e.charCode;
                if(key === ItilUtil.KEYS.ESC) {
                    e.stopPropagation();
                    $(this).trigger('blur');
                    return;
                }
            });
        }

        this.setLookupFields = function() {
            var self = this,
            fieldTypeConstants = [self.fieldTypeMap["custom_dropdown"], self.fieldTypeMap["custom_lookup_bigint"], self.fieldTypeMap["custom_multi_lookup"], self.fieldTypeMap["custom_multi_select_dropdown"]],
            fields;
            self.lookupFields = {};
            
            self.EMP_OBD.EobApi.getActor(1).form.load(true).then(function(resp) {
                fields = resp.fields || [];
                fields.forEach(function(field) {
                    setFieldValues(field);
                    // skip dependent field sub categories
                    if(field.field_options && field.field_options.dependent !== 'true') {
                        field.fields.forEach(function(field) {
                            setFieldValues(field);
                        });
                    }
                });
            });

            var setFieldValues = function(field) {
                if(fieldTypeConstants.indexOf(field.type) != -1) {
                    self.lookupFields[field.id] = {
                        label: field.label,
                        value: _.pluck(field.choices,'value'),
                        type: field.type,
                        name: field.name,
                        field_options: field.field_options
                    }
                }
            }
        };

        /**
         * Common Method for add/remove .active-li class on li
         * For condition filter dropdown and service items dropdown
         * @param listContainer: dropdown container element
         * @param key: keyCode
         */
        this.toggleActiveClass = function(listContainer, key) {
            var $cElem = listContainer.find('li.active-li');
            var $elem = key === ItilUtil.KEYS.UP ? $cElem.prev() : $cElem.next();
            if ($elem.length) {
                $cElem.removeClass('active-li');
                $elem.addClass('active-li');
                listContainer.scrollTop($elem[0].offsetTop);
            }
        }

        this.setupServiceCatalogSearch = function () {
            var self = this;
            var previousSearchResult = {};
            var $serviceSection = $('.service-section')
                $catalogSearchElm = $('#obkit_catalog_search')
                $dropdownContainer = $('#obkit_catlog_result');

            var onClickServiceItemRow = function(e) {
                var $this = $(this);
                var $target = $(e.target);
                var itemId = $this.data('itemId');
                if($target.attr('type') === 'checkbox') {
                    var item = _.find(self.state.buildKit.items, function(item){ return parseInt(item.id) === itemId });
                    item['required'] = $target.prop("checked");
                } else if($target.hasClass('remove-item')) {
                    var itemIndex = self.EMP_OBD.findIndex(self.state.buildKit.items, function(item){ return parseInt(item.id) === itemId });
                    itemIndex !== -1 && self.state.buildKit.items.splice(itemIndex, 1);
                    $this.closest('.item-row-container').remove();
                    self.checkFieldValidation('items');
                }
            }

            var onCatalogItemSelect = function(e) {
                if ($(this).hasClass('no-match')) return;
                $serviceSection.find('.dropdown-list').hide();
                $serviceSection.find('#obkit_catalog_search').val('');
                var itemData = $(this).data();
                var item = {
                    name: $(this).text(),
                    id: parseInt(itemData.id),
                    icon_url: itemData.icon_url,
                    required: false
                }
                self.renderServiceCatalogItem(item);
                self.apiLayer.getCatalogItemFields(itemData.id).then(function(data) {
                    item.item_fields = data.item_fields;
                    self.state.buildKit.items.push(item);
                    self.checkFieldValidation('items');
                    setupPrefill(item);
                });
            }

            var setupPrefill = function(item) {
                
                if(item.item_fields.length > 0) {
                    var prefillData = {
                        'fieldsJSON': self.createPrefillItemFilter(item.item_fields),
                        'text_placeholder': false,
                        'unique_selection': true,
                        'handle_unique_selection_btn': true,
                        'add_new_label': '<p class="btn-text">'+I18n.t("js_translations.employee_onboarding.prefill_fields")+'</p>',
                        'nestedLocations': self.getNestedLocations(item.item_fields)
                    }
                    var $itemPrefillContainer = $('.prefill-container-'+item.id);
                    $itemPrefillContainer.removeClass('hide').conditionFilter(prefillData);
                    if(!$(self.buildKitContainerRef).hasClass('edit-kit-details') && $('.add-filter-row').length == 1 && $('.prefill-hint-container').length == 0) {
                        $('<span class="prefill-hint-container"><span class="ficon-help_new"></span><span class="hint-text">'+I18n.t("js_translations.employee_onboarding.prefill_fields_info")+'</span></span>').insertAfter($itemPrefillContainer.find('.add-filter-row'));
                    }
                }
            }

            var renderSearchCatalogList = function(data) {
                $dropdownContainer.empty();
                if(data.length > 0) {
                    //filter data - show only non selected items
                    var existingItems = self.state.buildKit.items || [];
                    data.forEach(function(item) {
                        if(existingItems.every(function(existingItem) { return existingItem.id != item.id;})) {
                            $('<li/>').text(item.name).data({
                                'id': item.id,
                                'icon_url': item.icon_url
                            }).appendTo($dropdownContainer);
                        };
                    });
                } else {
                    $('<li class="no-match">'+self.strings.no_match_found+'</li>').appendTo($dropdownContainer);
                }

                $dropdownContainer.find('li:first').addClass('active-li');
                $dropdownContainer.show().scrollTop(0);
            };

            var onCatalogSearch = function(e) {
                e.preventDefault();
                var searchString = $(this).val().trim();
                if(searchString === '') {
                    $serviceSection.find('.dropdown-list').hide();
                    return;
                }
                if(previousSearchResult[searchString] !== undefined) {
                    renderSearchCatalogList(previousSearchResult[searchString]);
                } else {
                    self.apiLayer.searchCatalog(searchString).then(function(data) {
                        previousSearchResult[searchString] = data.items || []; //Store the search result;
                        renderSearchCatalogList(data.items);
                    });
                }
            }

            //Add all service catalog related event listener here.
            $catalogSearchElm
                .on('input', _.debounce(onCatalogSearch, 300))
                .on('keyup', function(e) {
                    var key = e.keyCode || e.charCode;
                    if (key === ItilUtil.KEYS.DOWN || key === ItilUtil.KEYS.UP)
                        self.toggleActiveClass($dropdownContainer, key);
                    else if(key === ItilUtil.KEYS.ENTER)
                        $dropdownContainer.find('.active-li').trigger('click');
                    else if(key === ItilUtil.KEYS.ESC) {
                        $dropdownContainer.hide();
                    }
                })
                .on('blur', function(e) {
                    $(this).val('');
                });
            $dropdownContainer
                .on('click', 'li', onCatalogItemSelect)
                .on('mouseenter mouseleave', 'li', function() {
                    $dropdownContainer.find('li').removeClass('active-li');
                    $(this).addClass('active-li');
                });
            $('#obkit_service_list').on('click', '.service-item', onClickServiceItemRow);
        }

        this.createPrefillItemFilter = function(itemFields) {
            $.each(itemFields, function(index, field) {
                switch(field.field_dom_type) {
                    case 'custom_text':
                        field.field_dom_type = 'text';
                        break;
                    case 'custom_paragraph':
                        field.field_dom_type = 'paragraph';
                        break;
                    case 'custom_number':
                        field.field_dom_type = 'text';
                        field.field_class = 'number_text_field';
                        break;
                    case 'custom_decimal':
                        field.field_dom_type = 'text';
                        field.field_class = 'decimal_text_field';
                        break;
                    case 'custom_dropdown':
                        /**
                         * eg:
                         * field.choices = {
                         *  'choice1': 'choice1',
                         *  'choice2': 'choice2'
                         *  ...
                         * }
                         */
                        if (field.choices && typeof field.choices === 'object') {
                            // escape every key/value of the choices
                            var escapedChoices = {};
                            Object.keys(field.choices).forEach(function(choice) {
                                var escapedChoice = escape_tags(choice);
                                var escapedValue = escape_tags(field.choices[choice]);
                                escapedChoices[escapedChoice] = escapedValue;
                            });
                            field.choices = escapedChoices;
                        }
                        break;
                }
            });
            return itemFields;
        }

        this.getNestedLocations = function(itemFields) {
            var nestedLocations = [];
            $.each(itemFields, function(index, field) {
                if(field.data_source && field.data_source === 'locations') {
                    nestedLocations.push(field.name);
                }
            });
            return nestedLocations;
        }

        this.onClickEditKitName = function() {
            var self = this;
            self.obkitMainSection.on('blur', '.kit-name-input', function() {
                var $this = $(this);
                var kitName = $this.val();
                if(!kitName.length) {
                    kitName = self.state.buildKit['name'];
                    $this.val(kitName);
                }
                self.state.buildKit['name'] = kitName;
                self.checkFieldValidation('name');
            });
        }

        this.onStakeholderChange = function() {
            var self = this;
            var $stackholderElm = $('#stakeholder_list');
            //Show the info msg for 'Hr stackholder'
            function toogleStackholderInfo(actorId) {
                $stackholderElm.find('#initiator-info').toggleClass('hide', actorId != 1);
            }

            $stackholderElm.on('click', '.actor-tab', function() {
                var actorId = parseInt($(this).data('actor-id'));
                $(this).addClass('active').siblings().removeClass('active');
                self.state.buildKit.actor_id = actorId;
                toogleStackholderInfo(actorId);
                self.checkFieldValidation('actor_id');
            });
            toogleStackholderInfo(self.state.buildKit.actor_id);
			$('#initiator-info').fsBanner({
				content: self.strings.kits.side_modal.hr_lm_hint,
				canClose: false,
				type: 'warning'
			});
        }

        this.initHooks = function() {
            var self = this;

            jQuery('#obkit-tab-content').on('click','.add-new-kit', function(e) {
                // Add new kit button click
                self.isCreateNewKit = true;
                self.state.buildKit = {
                    name: self.strings.kits.default_kit_name,
                    conditions: {data:[]},
                    items:[],
                    disableActionButton: true,
                    actorList: self.state.buildKit.actorList,
                    actionBtnText: self.strings.kits.create,
                    isCreateNewKit: true,
                };
                self.$sideModalLink.data('submit-label', self.strings.kits.create);
                self.kitFieldValidState = _.clone(KIT_FIELD_VALID_STATE);
                $('#kit-building-guide').click();
            })
            .on('click','.edit_kit',function(e){
                // fetch the data of exisiting kit and Show.
                self.isCreateNewKit = false;
                var id = $(this).parents('.obkit-item').data('id');
                $('#obkit-tab-content').addClass('hide');
                $(self.buildKitContainerRef).html('<div class="loading-box"></div>').removeClass('hide');
                self.apiLayer.getKit(id).then(function(data){
                    self.state.buildKit = _.extend(self.state.buildKit, data.onboarding_kit);
                    //Set label corresponding to name of condition data
                    self.state.buildKit.conditions.data.forEach(function(condition) {
                        var operator = _.find(self.operatorList, function(operatorObj){ return condition['operator'] === operatorObj.name});
                        condition['label'] = self.lookupFields[condition.field] ? self.lookupFields[condition.field]['label'] : self.strings.kits.deleted_condition;
                        condition['errorClass'] = self.lookupFields[condition.field] ? '' : 'invalid-condition';
                        condition['operatorLabel'] = operator['label'];
                    });
                    self.state.buildKit.isCreateNewKit = false;
                    self.state.buildKit.disableActionButton = false;
                    self.state.buildKit.actionBtnText = self.strings.kits.update;
                    _.keys(self.kitFieldValidState).forEach(function(fName) { self.kitFieldValidState[fName] = true;});
                    self.$sideModalLink.data('submit-label', self.strings.kits.update);
                    return self.state.buildKit;
                })
                .then(function(buildKit){
                    self.renderBuildKit(buildKit);
                    $.each(buildKit.items, function(index, item) {
                        self.renderServiceCatalogItem(item);
                        if(item.item_fields.length > 0) {
                            var prefillData = {
                                'fieldsJSON': self.createPrefillItemFilter(item.item_fields),
                                'text_placeholder': false,
                                'unique_selection': true,
                                'handle_unique_selection_btn': true,
                                'add_new_label': '<p class="btn-text">'+I18n.t("js_translations.employee_onboarding.prefill_fields")+'</p>',
                                'nestedLocations': self.getNestedLocations(item.item_fields),
                                "set_data": item.prefillData
                            }
                            $('.prefill-container-'+item.id).removeClass('hide').conditionFilter(prefillData);
                        }
                    });
                    $(self.buildKitContainerRef).addClass('edit-kit-details');
                })
                .then(self.showBuildKit);
            })
            .on('click','.delete_kit',function(e){
                // Delete on kit
                e.stopPropagation();
                e.preventDefault();
                var $obkit = $(this).parents('.obkit-item');
                var id = $obkit.data('id');
                var onConfirmDeletion = function() {
                    $obkit.addClass('loading');
                    self.apiLayer.deleteKit(id)
                        .done( function( data, textStatus, xhr ){
                            if(xhr.status === 204) {
                                var kitIndex = self.EMP_OBD.findIndex(self.state.buildKit.items, function(kit){ return parseInt(kit.id) === id });
                                kitIndex !== -1 && self.state.list.onboarding_kits.splice(kitIndex, 1);
                                $obkit.hide('slow', function() { $obkit.remove(); });
                            }
                        })
                        .fail(function(){
                            $obkit.removeClass('loading');
                        });
                }
                // TODO [CLEANUP_CLASSIC_UI]: Remove width from the modal config below
                ItilUtil.createConfirmModal({
                    "title": self.strings.delete_confirm_dialog.title,
                    "backdrop": "static",
                    "content": self.strings.delete_confirm_dialog.warning_msg_kit,
                    "width": "500",
                    "classes": "fulfil_delete_confirm_dialog modal-medium",
                    confirmCallback: onConfirmDeletion
                });
            })
            .on('click', '.proceed-btn', function() {
                $('#onboarding-tabs a[data-type="checklists"]').trigger('click');
            })
            .on('click', '.visibility-settings', function (e) {
                e.preventDefault();
                var actors = self.state.actors;
                var checklist = function () {
                    var content = ""
                    actors.each(function (actor) {
                        if (actor["id"] != 1) {
                            visibility = (actor["items_visible"] == true) ? "checked" : ""
                            content += "<li id='li_" + actor["id"] + "' style='padding-bottom: 15px;'><input id='visibility_" + actor["id"] + "' type='checkbox' multiple='multiple'" + visibility + "><label for='" + actor["id"] + "' class='check_box checkbox'>" + actor["name"] +
                              "</label>"

                        }
                    })
                    return content;
                }
                var saveVisibility = function () {
                    actor_ids = []
                    jQuery("#itil_confirm_target-content input:checked").each(function () {
                        actor_ids.push(parseInt(jQuery(this).attr('id').split('_')[1]))
                    })
                    actors.each(function (actor) {
                        if (actor.id != 1) {
                            var actorObj = self.EMP_OBD.EobApi.getActor(actor.id)
                            actorObj.items_visible = (actor_ids.includes(actor.id))
                            actor["items_visible"] = (actor_ids.includes(actor.id))
                            actorObj.save()
                        }
                    })
                    self.saveState('actors', actors);
                }
                ItilUtil.createConfirmModal({
                    "title": I18n.t("js_translations.employee_onboarding.kit.visibility_settings"),
                    "content": "<p class='lead-desc'>" + I18n.t('js_translations.employee_onboarding.kit.visibility_info') + "</p>" + "<ul class='unstyled' >" + checklist() + "</ul>",
                    "submit_label": I18n.t("js_translations.employee_onboarding.save"),
                    "confirmCallback": saveVisibility,
                });
                jQuery("#itil_confirm_target").attr("style", function (i, s) {
                    return (s || '') + 'top: 100px !important;'
                });
            });

            $('#obkit-detail-content').on('click', '.back-step-link, #cancel-kit', function() {
                self.showKitsList();
            });

            $('#kit-building-guide-modal').on('click', '.start-building-btn button', function() {
                $('#kit-building-guide-modal').modal('hide');
                $('#obkit-tab-content').addClass('hide');
                $('#obkit-detail-content').removeClass('hide edit-kit-details');
                self.renderBuildKit();
                self.showBuildKit();
                _.defer(function() { self.obkitMainSection.find('.kit-name-input').select(); });
            });

            $('body').mouseup(function(e) {
                // hide text/paragraph popup from prefill filter on click outside
                var container = $('.custom-input-filter:visible').parent();
                if (container.length > 0 && !container.is(e.target) && container.has(e.target).length === 0) {
                    $(container).siblings('.filter-autosuggest').trigger($.Event('keydown.conditionFilter', { keyCode: ItilUtil.KEYS.ESC }));
                }
            });

            $.validator.addMethod('dom-value-input', function(value, element) {
                var isNumberField = $(element).hasClass('number_text_field'),
                    regExPattern = isNumberField ? /^\d*(\.\d{1,})*$/ : /^\d{1,8}(\.\d{1,2})*$/,
                    $parentElement = jQuery(element).parents('.filter');
                $parentElement.siblings(isNumberField ? '.invalid-number' : '.invalid-decimal').remove();
                return isValidField(value, isNumberField, regExPattern, $parentElement);
            }, '');

            var isValidField = function(value, isNumberField, regExPattern, $parentElement) {
                if(value == '' || regExPattern.test(value)) {
                    return true;
                } else {
                    if(isNumberField) {
                        jQuery("<label class='invalid-number error'>"+I18n.t("js_translations.error_heading.invalid_number")+"</label>").insertAfter($parentElement);
                    } else {
                        jQuery("<label class='invalid-decimal error'>"+I18n.t("js_translations.error_heading.invalid_decimal")+"</div>").insertAfter($parentElement);
                    }
                    return false;
                }
            }
        };

        this.showKitsList = function() {
            $('#obkit-detail-content').addClass('hide');
            $('#obkit-tab-content').removeClass('hide');
            this.stickyFooter();
        }

        /**
         * @param conditionRowId: Dynamic id of condition row
         * @param dataObj: JSON data which contains fieldName and conditionData for existing condition
         *                 Empty json object for new condition(i.e {})
         */
        this.onConditionChange = function(conditionRowId, dataObj) {
            var self = this, dataObj = dataObj || {};
            var $filterElm = $(conditionRowId + ' .right'),
                dropdownMenuList = $filterElm.find('.dropdown-list'),
                selectedFieldName = dataObj.fieldName || undefined,
                conditionData = dataObj.conditionData || {
                    name: undefined,
                    label: undefined,
                    operator: undefined,
                    value: []
                };


            function getConditionList() {
                var labelList = [];
                _.keys(self.lookupFields).forEach(function(field) {
                    if(!self.conditionsData[field]) {
                        labelList.push({name: field, label: self.lookupFields[field]['label']});
                    }
                });
                return labelList;
            }

            function renderDropDownList(list, attrType) {
                var domListString = '';
                dropdownMenuList.empty();
                $('.condition-section').find('.dropdown-list').hide();

                if(list.length) {
                    if (attrType === 'name' || attrType === 'operator') {
                        list.forEach(function(element) {
                            domListString+= '<li type="' + attrType + '" name="' + element.name + '">'+ element.label +'</li>';
                        }); 
                    } else {
                        if([self.fieldTypeMap["custom_lookup_bigint"], self.fieldTypeMap["custom_multi_lookup"]].indexOf(self.lookupFields[selectedFieldName].type) != -1) {
                            list.forEach(function(element) {
                                domListString+= '<li type="' + attrType + '" data-value="'+ element.id +'">'+ element.value +'</li>';
                            });
                        }
                        else {
                            list.forEach(function(element) {
                                domListString+= '<li type="' + attrType + '" data-value="'+ element +'">'+ element +'</li>';
                            });
                        }
                    }
                    dropdownMenuList.append(domListString);
                    dropdownMenuList.find('li:first').addClass('active-li');
                } else {
                    $filterElm.find('input').attr('placeholder', '');
                    $('<li class="no-match">'+self.strings.no_match_found+'</li>').appendTo(dropdownMenuList);
                }
                dropdownMenuList.show().scrollTop(0);
            }

            function onFilterInputChanged(searchval) {
                var isNonEmptyList = false; 
                if([self.fieldTypeMap["custom_lookup_bigint"], self.fieldTypeMap["custom_multi_lookup"]].indexOf(self.lookupFields[selectedFieldName].type) != -1) {
                    if(searchval.length > 1) {
                        self.apiLayer.searchLookupField(searchval, self.lookupFields[selectedFieldName]).then(function(response) {
                            var filterConditionValue = response.results.filter(function(lookupField) {
                                return !_.contains(conditionData.value, lookupField.id + '');
                            });
                            renderDropDownList(filterConditionValue, 'value');
                        });
                    }
                } else {
                    $(dropdownMenuList).find('li').filter(function() {
                        var $this = $(this);
                        if($this.hasClass('no-match')) {
                            $this.remove();
                        } else {
                            var flag = $this.text().toLowerCase().indexOf(searchval) > -1;
                            $this.toggle(flag);
                            isNonEmptyList = isNonEmptyList || flag;
                        }
                    });
                    if(!isNonEmptyList) $('<li class="no-match">'+self.strings.no_match_found+'</li>').appendTo(dropdownMenuList);
                }
            }

            $filterElm
                .on("focus", 'input' ,function(e) {
                    $(this).closest('.right').addClass('active');
                    $filterElm.find('input').attr('placeholder', self.inputPlaceholderText).val('');

                    if(!conditionData.name) {
                        renderDropDownList(getConditionList(), 'name');
                    } else if(!conditionData.operator){
                        renderDropDownList(self.operatorList, 'operator');
                    } else {
                        if([self.fieldTypeMap["custom_lookup_bigint"], self.fieldTypeMap["custom_multi_lookup"]].indexOf(self.lookupFields[selectedFieldName].type) != -1) {
                            $filterElm.find('input').attr('placeholder', 'Search & Select');
                            dropdownMenuList.empty().append('<li class="no-match">Please type 2 or more letter</li>').show();
                        }
                        else {
                            conditionValue = self.lookupFields[selectedFieldName] ? self.lookupFields[selectedFieldName]['value'] : [];
                                var filterConditionValue = conditionValue.filter(function(val) {
                                return !_.contains(conditionData.value, val);
                            });
                            renderDropDownList(filterConditionValue, 'value');
                        }
                    }
                })
                .on('keydown', 'input', function(e) {
                    var key = event.keyCode || event.charCode;
                    var value = $(this).val();
                    if( (key == ItilUtil.KEYS.BACKSPACE || key == 46) && !value) {
                        dropdownMenuList.hide().empty();
                        var el = $(this).parent().prev();
                        var type = el.attr('type');
                        if(type === 'name') {
                            delete self.conditionsData[selectedFieldName];
                            selectedFieldName = undefined;
                            conditionData[type] = undefined;
                        } else if(type === 'operator') {
                            conditionData[type] = undefined;
                            self.conditionsData[selectedFieldName][type] = undefined;
                        } else if(type === 'value') {
                            conditionData[type].pop();
                            self.conditionsData[selectedFieldName][type] = conditionData[type];
                        }
                        $(this).parent().prev().remove();
                        self.checkFieldValidation('conditions');
                        _.defer(function() { $filterElm.find('input').focus();})
                    } else if(key === ItilUtil.KEYS.DOWN || key === ItilUtil.KEYS.UP) {
                        self.toggleActiveClass(dropdownMenuList, key);
                    } else if(key === ItilUtil.KEYS.ENTER) {
                        dropdownMenuList.find('li.active-li').trigger('click');
                    } else if(key === ItilUtil.KEYS.ESC || key === ItilUtil.KEYS.TAB) {
                        dropdownMenuList.hide();
                    }
                })
                .on('input', 'input', function(e) {
                    var searchval = $(this).val().toLowerCase().trim();
                    var conditionObject = self.conditionsData[$filterElm.find('[type=name]').attr('name')];
                    if (conditionObject && conditionObject['operator']) {
                        onFilterInputChanged(searchval);
                    }
                })
                .on('blur', 'input', function(e) {
                    $(this).val('');
                    $(this).closest('.right').removeClass('active');
                })
                .on('click', '.ficon-cross', function() {
                    var lableVal = self.escapeLessOrGreaterSym($(this).parent().data('value').toString());
                    var index = self.EMP_OBD.findIndex(conditionData['value'], function(value) { return value === lableVal;})
                    if(index !== -1) {
                        var conditionRowId = $(this).closest('.item-row').attr('id');
                        conditionData['value'].splice(index, 1);
                        $(this).parent().remove();
                        self.invalidConditionFilterError(conditionData['name'], conditionRowId);
                        self.checkFieldValidation('conditions');
                    }
                });

            dropdownMenuList.on('click', 'li', function() {
                var $this = $(this),
                    text = $this.text(),
                    type = $this.attr('type'),
                    name = $this.attr('name'),
                    value = $this.attr('data-value');
                dropdownMenuList.hide();
                switch(type) {
                    case 'name':
                        selectedFieldName = name;
                        conditionData[type] = name;
                        conditionData['label'] = text;
                        self.conditionsData[selectedFieldName] = {label: text, operator: '', value: []};
                        $filterElm.find('.filter-input').before('<label type=' + type + ' name="' + selectedFieldName + '">' + escape_tags(text) + '</label>');
                        break;
                    case 'operator':
                        conditionData[type] = name;
                        self.conditionsData[selectedFieldName][type] = name;
                        $filterElm.find('.filter-input').before('<span type="' + type + '">' + text + '</span>');
                        break;
                    case 'value':
                        conditionData[type].push(self.escapeLessOrGreaterSym(value));
                        self.conditionsData[selectedFieldName][type] = conditionData[type];
                        text = text + '';
                        $filterElm.find('.filter-input').before('<label type="' + type + '" data-value="' + value + '">' + escape_tags(text) + '<span class="ficon-cross"></span> </label>');
                        self.invalidConditionFilterError(selectedFieldName, $filterElm.parent().attr('id'));
                        break;
                }
                self.checkFieldValidation('conditions');
                _.defer(function() { $filterElm.find('input').focus();})
            })
            .on('mouseenter mouseleave', 'li', function() {
                dropdownMenuList.find('li').removeClass('active-li');
                $(this).addClass('active-li');
            });
        }

        this.escapeLessOrGreaterSym = function(value) {
            return value.replace(/</g,'&lt;').replace(/>/g,'&gt;')
        }

        this.initConditionFilter = function() {
            var self = this,
                idCounter = 1,
                validConditionRowCount = 0,
                $conditionSection = $('.condition-section');
            this.conditionsData = {}; // reset the value.
            

            function mapExistingConditionData() {
                //Map the conditions data from existing kit ;
                var conditions = self.state.buildKit.conditions.data;
                conditions.forEach(function(condition) {
                    self.conditionsData[condition.field] = {
                        label: condition.label, 
                        operator: condition.operator, 
                        value: condition.value,
                        value_mapping: condition.value_mapping || null
                    };
                });
                validConditionRowCount = _.keys(self.conditionsData).length;
            }

            function attachedEventToExistingCondition() {
                var $conditionsRow = $conditionSection.find('.dynamic-c-row');
                $conditionsRow.each(function(i, elm) {
                    var filterWrapperId = 'condition_filter_' + idCounter;
                    var dropdownId = 'dropdown_list_' + idCounter++;
                    $(elm).attr('id', filterWrapperId);
                    $(elm).find('ul.dropdown-list').attr('id', dropdownId);
                    var fieldName = $(elm).find('label[type="name"]').attr('name');
                    var isValidCondition = !!self.conditionsData[fieldName]['errorClass'];
                    var dataObj = {
                        fieldName : fieldName,
                        conditionData : {
                            name: fieldName,
                            label: self.conditionsData[fieldName]['label'],
                            operator: self.conditionsData[fieldName]['operator'],
                            value: self.conditionsData[fieldName]['value'],
                            value_mapping: self.conditionsData[fieldName]['value_mapping'],
                        }
                    };
                    validConditionRowCount = isValidCondition ? validConditionRowCount : validConditionRowCount - 1;
                    if(isValidCondition && dataObj.conditionData.value.length < self.lookupFields[fieldName]['value'].length) {
                        $(elm).find('.filter-input input').attr('placeholder', self.inputPlaceholderText);
                    }
                    if(!_.keys(self.lookupFields).length ||  validConditionRowCount >= _.keys(self.lookupFields).length) {
                        $conditionSection.find('a.add-item').addClass('disabled');
                    }
                    self.invalidConditionFilterError(fieldName, filterWrapperId);
                    self.onConditionChange('#' + filterWrapperId, _.clone(dataObj));
                })
            }

            function createNewConditionRow(filterWrapperId, dropdownId) {
                return '<div class="item-row dynamic-c-row" id=' + filterWrapperId + '>'
                            +'<div class="left">'
                                +'<i class="ficon-minus remove-item"></i>'
                            +'</div>'
                            +'<div class="right">'
                                +'<div class="filter-input">'
                                    +'<input type="text"/>'
                                    +'<ul class="dropdown-list" id=' + dropdownId + '>'
                                    +'</ul>'
                                +'</div>'
                            +'</div>'
                        +'<div>';
            }

            $conditionSection.on('click', 'a.add-item', function() {
                if(_.keys(self.lookupFields).length === validConditionRowCount) return;
                if(_.keys(self.lookupFields).length === ++validConditionRowCount) $(this).addClass('disabled');
                var filterWrapperId = 'condition_filter_' + idCounter;
                var dropdownId = 'dropdown_list_' + idCounter++;
                $(this).parent('.item-row').before(createNewConditionRow(filterWrapperId, dropdownId));
                self.onConditionChange('#' + filterWrapperId, {});
                _.defer(function() { $('#' + filterWrapperId).find('input').focus(); })
            }).on('click', '.remove-item', function() {
                $conditionSection.find('a.add-item').removeClass('disabled');
                var $itemrow = $(this).closest('.item-row');
                var fieldName = $itemrow.find('label[type="name"]').attr('name');
                delete self.conditionsData[fieldName];
                validConditionRowCount--;
                $itemrow.remove();
                self.checkFieldValidation('conditions');
            });

            mapExistingConditionData();
            attachedEventToExistingCondition();
        }
        
        /**
         * This method is used to validate the condition filter if the saved value is modified
         * @param fieldName: string
         * @param filterWrapperId: string
         */
        this.invalidConditionFilterError = function(fieldName, filterWrapperId) {
            var self = this;
            var filterId  = '#' + filterWrapperId;

            if (!self.lookupFields[fieldName]) return; // If the field is deleted then return

            var isDropDownField = [self.fieldTypeMap["custom_lookup_bigint"], self.fieldTypeMap["custom_multi_lookup"]].indexOf(self.lookupFields[fieldName].type) === -1;

            // If the saved value is modified then show an error message    
            var filterError = false;
            var choices = self.lookupFields[fieldName]['value']; // Choices for user created dropdown fields
            var valueMapping = self.conditionsData[fieldName]['value_mapping']; // Value mappings for lookup fields/ custom objects fields
            var setOptionAsError = function(value) {
                filterError = true;
                $(filterId + ' .right label[data-value="'+value+'"]').addClass('invalid-choice'); // Highlight the invalid choice
            }
            _.each(self.conditionsData[fieldName]['value'], function(value) {
                if(isDropDownField && !_.contains(choices, value)) {
                    setOptionAsError(value);
                } else if (valueMapping && Object.keys(valueMapping).includes(value)) {
                    // If the field is a lookup field and if the mapped field is deleted, the value will be 'deleted' (custom_objects) or '' (lookup_fields)
                    // Also the newly added value wont be present in the saved value mapping. So we need to check for that as well
                    if (!valueMapping[value] || valueMapping[value] === 'deleted') {
                        setOptionAsError(value);
                    }
                }
            });

            $(filterId + ' .error').remove();
            $(filterId).removeClass('invalid-condition');
            if(filterError) {
                $(filterId).addClass('invalid-condition');
                var errorMsg = I18n.t('js_translations.filter_component.placeholders.invalid_filter');
                var $div = $('<div>', {'class': 'error'}).text(errorMsg);
                $(filterId).append($div);
            }
        }

        this.onKitCreateBtnClick = function() {
            var self = this;
            var $modalSubmitAction = $(this.buildKitContainerRef).find('#submit-kit');
            $modalSubmitAction.on('click', function(e) {
                e.preventDefault();
                var items = [], conditionData = [], kitData = {}, isValidPrefillItems = true, prefillFilterOptions, prefillData, serviceItem;
                // validate all prefill service item fields
                $.each($('div[class^="prefill-container-"]'), function(i, container) {
                    if(!$(container).conditionFilter('validate')) {
                        isValidPrefillItems = false;
                    }
                });
                // validate custom validation written for number and decimal field
                $('#service-item-form').validate();
                if(!$('#service-item-form').valid() || !isValidPrefillItems) {
                    return false;
                }
                //Disabled the submit button to prevent multiple click;
                $modalSubmitAction.addClass('disabled');
                e.preventDefault();

                //construct kit data
                _.keys(self.conditionsData).forEach(function(conditionName) {
                    conditionData.push({
                        field: conditionName,
                        operator: self.conditionsData[conditionName]['operator'],
                        value: self.conditionsData[conditionName]['value'].map(unescapeHtml)
                    });
                });
                self.state.buildKit['items'].forEach(function(item) {
                    prefillFilterOptions = {
                        'fieldsJSON': self.createPrefillItemFilter(item.item_fields),
                        'nestedLocations': self.getNestedLocations(item.item_fields),
                        'get_data': true
                    }
                    prefillData = $('.prefill-container-'+item['id']).conditionFilter(prefillFilterOptions);
                    prefillData.forEach(function(field){ delete field.operator });
                    serviceItem = {id: item['id'], required: item['required'], prefillData: prefillData}
                    items.push(serviceItem);
                });
                kitData = {
                    name: self.state.buildKit['name'],
                    items: items,
                    conditions: {data: conditionData},
                    actor_id: self.state.buildKit.actor_id,
                }

                function onFail(error) {
                    var errorMsg = self.isCreateNewKit ? JSON.parse(error.responseText).description : self.strings.errors.kit_update_fail;
                    $modalSubmitAction.removeClass('disabled');
                    toastr.error(errorMsg);
                }

                if (self.isCreateNewKit) {
                    self.apiLayer.createKit(kitData).then(function(response) {
                        var kitData = {onboarding_kits: self.setAdditionalKitDetails([response.onboarding_kit], self.state.actors)};
                        self.state.list.onboarding_kits.push(response.onboarding_kit);
                        self.showKitsList();
                        toastr.success(self.strings.success.kit_creation);
                        self.updateOnboardingKitList(kitData);
                    }).fail(onFail);
                } else {
                    self.apiLayer.updateKit(self.state.buildKit.id, kitData).then(function(response) {
                        var $kitElm = $('#obkit_list').find('li[data-id='+ self.state.buildKit.id + ']');
                        var onboarding_kit = self.setAdditionalKitDetails([response.onboarding_kit], self.state.actors);
                        $kitElm.replaceWith(self.templatePartials.obkitExistingListPartial({onboarding_kits: onboarding_kit, isUpdate: true}));
                        toastr.success(self.strings.success.kit_updation);
                        self.showKitsList();
                    }).fail(onFail);
                }
                
            });
        }

        /**
         * Call this validation logic on sideModal fields value changed
         * Enable/Disabled action button based on kitData
         * @param fieldName: string
         */
        this.checkFieldValidation = function(fieldName) {
            var self = this;
            var flag = true;
            var kitData = _.clone(self.state.buildKit);
            switch(fieldName) {
                case 'name':
                    flag = !!kitData.name.length;
                    break;
                case 'conditions':
                    _.keys(self.conditionsData).forEach(function(condition) {
                        flag = self.kitFieldValidState['conditions'] = (self.conditionsData[condition]['value']).length ? true : false ;
                    });
                    break;
                case 'items':
                    flag = !!kitData.items.length;
                    break;
                case 'actor_id':
                    flag = !!kitData.actor_id;
                    break;
                default:
            }

            self.kitFieldValidState[fieldName] = flag;
            var isValidKit = _.keys(self.kitFieldValidState).every(function(k) { return self.kitFieldValidState[k] });
            $(self.buildKitContainerRef).find('#submit-kit').toggleClass('disabled', !isValidKit);
            self.initBuildKitStickyFooter();
        }

        this.buildKitStickyFooter = function() {
            var isScrollBarAtBottom;
            this.obkitMainSection.on('scroll', function() {
                isScrollBarAtBottom = $(this).scrollTop() + $(this).innerHeight() >= $(this)[0].scrollHeight;
                $('.obkit-footer').toggleClass('footer-shadow', !isScrollBarAtBottom);
            });
            this.initBuildKitStickyFooter();
        }

        this.initBuildKitStickyFooter = function() {
            $('.obkit-footer').toggleClass('footer-shadow', this.obkitMainSection[0].scrollHeight > this.obkitMainSection[0].clientHeight);
        }

        this.stickyFooter = function(){
            var $targetTabContent = $('.obkit-tab-wrapper');
            var $obkitFooterConatiner = $targetTabContent.find('.save-btn-container');
            $obkitFooterConatiner.trigger('sticky_kit:detach').addClass('hide').stick_in_parent({
                offset_top: $(window).height() - $obkitFooterConatiner.outerHeight(),
                parent: $targetTabContent
            });
            setTimeout(function(){ $obkitFooterConatiner.removeClass('hide'); }, 100);
        }

    };

    /**
     * @param item: Object
    */
   Obkit.prototype.renderServiceCatalogItem = function(item) {
        new HBSComponent({
            el   : "#obkit_service_list",
            data : item,
            compiledTemplateFn: this.templatePartials.obkitServiceListPartial,
            append: true,
        });
    };

    //call it in case of new kit creation
    Obkit.prototype.updateOnboardingKitList = function(data) {
        return new HBSComponent({
            el: "#obkit-tab-content #obkit_list",
            compiledTemplateFn: this.templatePartials.obkitExistingListPartial,
            data: data,
            append: true
        });
    }

    Obkit.prototype.renderBuildKit = function(data) {
        data = this.state;
        new HBSComponent({
            el   : this.buildKitContainerRef,
            data : data,
            compiledTemplateFn: this.templates.obkitChecklistBuildKitTemplate,
        });
    };

    Obkit.prototype.renderList = function(data) {
        return new HBSComponent({
            el: "#obkit-tab-content",
            compiledTemplateFn: this.templates.obkitListTemplate,
            data: data
        });
    };

    Obkit.prototype.renderKitBuildingGuide = function() {
        return new HBSComponent({
            el: "#kit-building-guide-modal",
            compiledTemplateFn: this.templatePartials.kitBuildingGuidePartial
        });
    };
    
}).on('click', function(e) {
    var filterDropdwon = '.filter-input';
    var searchDropdown = '.catalog-search';
    if(!jQuery(e.target).closest(filterDropdwon).length) {
        jQuery(filterDropdwon).find('.dropdown-list').hide();
    }
    if(!jQuery(e.target).closest(searchDropdown).length) {
        jQuery(searchDropdown).find('.dropdown-list').hide();
    }

});