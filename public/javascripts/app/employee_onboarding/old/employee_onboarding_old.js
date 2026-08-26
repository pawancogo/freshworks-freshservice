
/**
 * MODULE : NEW EMPLOYEE ONBOARDING
 *
 * @author: Vignesh Kumar <vignesh.kumar@freshworks.com>
 */

!(function($){

    /**
     * EmployeeOnboarding Class
     *
     * @param options {Object}
     * @constructor
     */
    window.OldEmployeeOnboarding = function(options) {

        this.eventNamespace = "EMP_ONBRDNG";
        this.strings        = I18n.t("js_translations.employee_onboarding");

        this.templates		= HBSUtils.getSuffixedTemplates('employee_onboarding/old_eob_flow'); // Templates with name camel-cased and suffixed with 'Template'
        this.partials 		= HBSUtils.getSuffixedPartials('employee_onboarding/old_eob_flow');  // Partials with name camel-cased and suffixed with 'Partial'

        this.initData = {
            "1" : options.initData || {} 											// backend can send whose init data is this ?. defaulting to actor='1'
        };

        // Checklist item sidepanel
        this.sidepanel = new sideModal();

        // constants
        this.ACTORS 			= options.ACTORS || {};
        this.ACTORS_BY_TOKEN 	= options.ACTORS_BY_TOKEN || {};
        this.ACTORS_BY_KEY 		= options.ACTORS_BY_KEY || {};

        this.custom_field_type_map 		   = options.custom_field_type_map;
        this.custom_field_type_map_inverse = options.custom_field_type_map_inverse;

        this.fieldTemplate = {
            label			: I18n.t("js_translations.custom_fields.untitled"),
            custom          : true,
            placeholder		: "",
            required        : false,
            field_options   : {
                visible_in_portal : "true",
                date_only         : "true"
            },
            visible          : true,
            required_for_closure : false,
            id               : null,
            choices          : [],
            levels           : [],
            action           : "create" // delete || edit || create
        };

        // contains form data of all actors, (updated on each actor tab click) (grouped by actor)
        this.customFormData   = {};
        this.activationStatus = options.activation_status;
        this.serviceCatalogEnabled = options.service_catalog_enabled;

        // Temporary store used to track items selected across categories, in the 'Add items' modal (grouped by actor)
        this.tempItemsStore = {};

        // DOM variables
        this.$bodyContainer		 = $('body.employee_onboarding');
        this.$container			 = $('#admin-employee-onboarding-page');

        // Tab 1
        this.$stepsTabs			 = this.$container.find("ul#onboarding-tabs");
        this.$actorTab 			 = this.$container.find(".tab-content #setup-forms li.actor-tab");

        // Tab 2
        this.$checkListItems = $('.employee_onboarding #create-checklist .checklist-items');

        // Session store keys
        this._storeKeys = {
            prevActiveActorTab : 'prev_active_actor_tab_id'
        };

        this.actorTabContentAjaxRequest = null;

        var self = this;

        // Namespaced events
        this.nsEvents = {};
        [ 'click', 'keyup', 'scroll', 'change' ].each(function(e){ self.nsEvents[e] = (e + '.' + self.eventNamespace); });

        // Employee Onboarding Requester Groups
        this.onboardingRequesterGroups = null;

        this.urls = {
            solutionArticleLink     : "https://support.freshservice.com/support/solutions/articles/239003-employee-onboarding-in-freshservice",
            toggleFeature           : "/admin/employee_onboarding/toggle",      // enable/disable feature
            getCheckListItemsPath   : '/admin/onboarding_templates',			// list all the checklist items onload
            deleteCheckListItemPath : '/admin/onboarding_templates/{0}',		// delete the checklist item in-place
            editCheckListItemPath   : '/admin/onboarding_templates/{0}/edit',	// opens the side modal for editing
            newCheckListItemPath    : '/admin/onboarding_templates/new',		// opens the side modal for creating
            createCheckListItemPath : '/admin/onboarding_templates',			// create child ticket
            updateCheckListItemPath : '/admin/onboarding_templates/{0}'			// save checklist item properties
        };

        this.custom_fields_type_icon_mapper = {
            "text"      : "sr_text",
            "email"     : "sr_text",
            "para"      : "sr_paragraph",
            "number"    : "sr_numbers",
            "dropdown"  : "sr_dropdown",
            "auto_complete"  : "sr_dropdown",
            "checkbox"  : "sr_checkbox",
            "dependent" : "sr_nested_fields",
            "decimal"   : "sr_decimal",
            "date"      : "sr_calendar",
            "date_time" : "sr_calendar",
            "date_only" : "sr_calendar",
            "big_number": "sr_numbers",
            "paragraph" : "sr_paragraph",
            "url" : "sr_url",
            "lookup_bigint"	: "sr_dropdown"
        };

        // Checklist items sidepane - Separate temporary stores for both selected & available, fields & items
        this.selectedFieldsItems = {};  // format : { 'fields' : [ {} ],         'items': [ {} ] }
        this.availableFieldsItems = {}; // format : { 'fields' : { 'HR': [{}] }, 'items': { 'Hardware Provisioning': [{}] } }

        this.mandateItemsCheckExclusionList = [ 3 ];
    };

    OldEmployeeOnboarding.prototype = {

        init: function() {
            this.detachEvents();
            this.setUpIndex();
            this.attachEvents();
        },

        setUpIndex: function() {
            this.setupSidePanel();
            this.setupStickyHeader();
        },

        // Events common to both tabs
        attachEvents: function(){
            var self = this;

            // Fix min height for the container
            var minHt = this.$bodyContainer.find('#Pagearea').css('min-height');
            this.$container.find('.onboarding-page-content').css({'min-height': parseInt(minHt,10) - 40});

            // Step tabs toggler
            this.$stepsTabs.on(this.nsEvents.click, "a[data-toggle='tab']", function stepsToggler(e) {
                e.preventDefault();
                var $this = $(this);

                // flip tabs
                $this.closest('ul').find('li.active').removeClass('active');
                $this.parent().addClass('active');

                // flip tab content
                var $target = self.$container.find($this.data('href'));
                $target.parent().find('.tab-pane.active').removeClass('active');
                $target.addClass('active');

                // tab specific actions
                if($this.data('type') === 'forms') {
                    self.setupFormsTab();
                    self.preSelectActorTab();
                    self.recalcActorFormStickyButtons($target.find('.actor-tab-content:first div:first'));
                    $this.data("type", "forms-visited");				// prevent re-render & event re-hooks
                } else if($this.data('type') === "checklists") {
                    $.get(self.urls.getCheckListItemsPath, self.setupCheckListTab.bind(self));
                    $this.data("type", "checklists-visited"); 			// prevent remote fetch for subsequent clicks
                }

                return false;
            });

            // Set default step tab = 1
            setTimeout(function() {
                var $stepsTabs = self.$stepsTabs;
                var $activeStepTab = $stepsTabs.find('>li.active');
                !$activeStepTab.length && $stepsTabs.find('li:first-child a').trigger(self.nsEvents.click);
            }, 100);

            // --- Onboarding Toggler ---

            var $toggleButton =  self.$container.find('#employee_onboarding_toggle');

            // Confirmation modal backdrop click handler - reset toggle switch
            $(document).on(self.nsEvents.click, "#empdisable_confirm [data-dismiss='modal'], #empdisable_confirm + .modal-backdrop.in", function(e){
                $toggleButton
                    .prop('checked', true)
                    .trigger('change', { toggle: true });
            });

            // Toggle event handler
            $toggleButton.on(self.nsEvents.change, function(e, data){
                if(data){ // manual trigger
                    return false;
                }
                var toggleValue = $toggleButton.prop('checked');
                if(!toggleValue) { // when user disables
                    ItilUtil.showFDPrompt($("#disable_emp_onboard"));
                    $("#empdisable_confirm [data-submit='modal']")
                        .off(self.nsEvents.click)
                        .on(self.nsEvents.click, function() {
                            toggleAjax(false);
                        });
                } else {
                    toggleAjax(toggleValue);
                }
            });

            function toggleAjax(toggleValue) {
                setTimeout(function() {
                    $.ajax({
                        type: 'PUT',
                        url:  self.urls.toggleFeature,
                        data: { 'activate': toggleValue },
                        success: function() {
                            var statusKey = toggleValue ? 'enabled' : 'disabled';
                            $('#toggle-status-text').text(self.strings.admin_page[statusKey]);
                        }
                    });
                }, 250);
            }
        },

        setupSidePanel: function() {
            // TODO : content needs to change dynamically based on the active tab !! ??
            new OnboardingHelpPane({
                el: "body.employee_onboarding #Sidebar > .sidepanel",
                compiledTemplateFn: this.templates.helpnoteWithoutTourTemplate,
                data: {
                    solutionArticleLink: this.urls.solutionArticleLink
                }
            });
        },

        setupStickyHeader: function() {
            new OnboardingStickyHeader({
                el: "#sticky-header",
                replace: true,
                compiledTemplateFn: this.templates.stickyHeaderTemplate,
                data: {
                    adminHomeUrl : '/admin/home',
                    activationStatus: this.activationStatus
                }
            });
        },

        attachFormsTabEvents: function() {
            var self = this;

            /* --- TAB 1 --- */

            // Actors tab toggle handler
            this.$actorTab.on(this.nsEvents.click, this.onActorTabToggle.bind(this));

            // Actor service items modal
            this.$container.find("[id^='request_item_btn-']").on(this.nsEvents.click, function(){
                ItilUtil.unwrapModal($(this).data('target'));
            });

            // Reset content & temp store on modal close
            function resetItemsModal(e) {
                e.preventDefault();
                var $thisModal = $(e.currentTarget).closest('.modal');
                if(!/^onboarding-new-service-item-/.test($thisModal.attr('id'))) { return; }                  // return if not onboarding modal
                var actorId = $thisModal.data('source').data('roleId');
                var actorName = self.ACTORS_BY_KEY[actorId];											      // 'reporting_manager'

                var $modalBody = self.$bodyContainer.find('#onboarding-new-service-item-' + actorName + ' .modal-body');
                loading_box($modalBody);
                self.tempItemsStore[actorId] = [];														      // Reset temp store; Start fresh for every modal open
                return false;
            }

            // Remote fetch failure
            function onFetchItemsFailure($this, $thisModal, statusText) {
                $thisModal.find(".modal-body .loading-box")
                    .removeClass("loading-box").addClass("error")
                    .text(self.strings["something_went_wrong"]);
                console.error('Error :', $this.attr('href'),  '-', statusText);
            }

            // Enable / disable submit button based on item selection
            function updateItemsModalSubmitState(actorId) {
                var actorName = self.ACTORS_BY_KEY[actorId];
                var $modal    = self.$bodyContainer.find('#onboarding-new-service-item-' + actorName);
                var $submit   = $modal.find('.modal-footer [data-submit="modal"]');
                self.tempItemsStore[actorId].length ? $submit.removeClass('disabled') : $submit.addClass('disabled');
            }

            // Add items link click : remote fetch & render
            var addItemsLink = ".add-items-link-row > a";
            self.$container
                .on('ajax:success', addItemsLink, function(e, data) {
                    var $this = jQuery(e.target);
                    var actorId = $this.data('roleId');
                    var actorName = self.ACTORS_BY_KEY[actorId];
                    var $thisModal =  self.$bodyContainer.find("#onboarding-new-service-item-" + actorName);

                    $thisModal.find("#onboarding_catalog_search").val("");
                    $thisModal.find("#take_to_index_crs").remove();

                    self.processModalItemsBeforeRender(actorId, data);

                    var categoriesAndItemsHtmlStr = self.templates.catalogCategoriesTemplate(data);
                    var $modalBody = $thisModal.find(".modal-body");
                    $modalBody.html(categoriesAndItemsHtmlStr);

                    updateItemsModalSubmitState($(e.target).data('roleId'));

                    self.initItemsModalPageless($this.attr('href'), data["total_pages"], $thisModal, actorId);
                })
                .on('ajax:error', addItemsLink, function(e, xhr, status, statusText) {
                    var $this = jQuery(e.target);
                    var actorId = $this.data("roleId");
                    var actorName = self.ACTORS_BY_KEY[actorId];
                    var $thisModal =  self.$bodyContainer.find("#onboarding-new-service-item-" + actorName);
                    onFetchItemsFailure($this, $thisModal, statusText);
                });

            // Items modal - checkbox event handler
            var itemCheckboxRow = '[id^="onboarding-new-service-item-"] [id^="catalog-show-"]';
            $(document).on(this.nsEvents.click, itemCheckboxRow, function(e) {
                var $this = $(this);
                var currentActorId = $this.closest('#service-catalog-container').data('actorId');
                var isTargetCheckbox = ($(e.target).attr('type') === 'checkbox');
                var $checkbox = $(e.currentTarget).find("input[type='checkbox']");

                if(!isTargetCheckbox) { $checkbox.prop('checked', !$checkbox.prop('checked')); } 	          // toggle checkbox

                var checked = $checkbox.prop("checked");
                var currentItem = $this.data("object");
                var $counter = $this.closest("#service-catalog-container").find("#selected-items-count");
                var count = +$counter.text();

                // push in tempStore if checked, pop otherwise
                if(checked){
                    self.tempItemsStore[currentActorId].push(currentItem);
                    $counter.text(++count);
                } else {
                    var index = self.tempItemsStore[currentActorId].findIndex(function(o){ return o.id === currentItem.id });
                    index !== -1 && self.tempItemsStore[currentActorId].splice(index, 1);
                    count-1 < 0 ? $counter.text('0') : $counter.text(--count);
                }

                /* when in selected items list view  */
                var $container = $this.closest('.items-container');
                if($container.data('view') === 'selected-list') {
                    $this.fadeOut('fast', function(){ $(this).remove(); });
                    $container.find('.catalog-items').length && $this.closest('.modal').find('#selected-items').trigger(self.nsEvents.click);
                }

                updateItemsModalSubmitState(currentActorId);
            });

            // 'Add Items' modal save handler
            var modalSubmit = '[data-submit="modal"]';
            $(document).on(this.nsEvents.click, modalSubmit, function(e) {
                var $thisModal = $(e.currentTarget).closest('.modal');

                if(!/^onboarding-new-service-item-/.test($thisModal.attr('id'))) { return; }

                var actorId = $thisModal.data('source').data('roleId');

                // Update local object (now this contains all selected/saved items for an actor so far)
                Array.prototype.push.apply(self.customFormData[actorId]['items'], self.tempItemsStore[actorId]);

                self.renderItemsSection(actorId, self.tempItemsStore[actorId], true);				  			  // Port selected items as list
                $thisModal.modal('hide');
                resetItemsModal(e);
            });

            // 'Add Items' modal cancel/esc handler
            this.$bodyContainer.on('hidden.bs.modal', '[id^="onboarding-new-service-item-"].modal', resetItemsModal);

            // Items modal - categories toggler
            var modalCategoryLink = ".modal #categories li a";
            this.$bodyContainer
                .on(this.nsEvents.click, modalCategoryLink, function() {									  // switch active tab
                    var $this = $(this);
                    $this.closest("li").siblings().removeClass('active');
                    $this.closest('.catalog-sidebar').find('#selected-items.active').removeClass('active');
                    $this.closest("li").addClass('active');
                })
                .on('ajax:beforeSend', modalCategoryLink, function(e) {								          // show spinner
                    var $thisModal = $(e.target).closest('.modal');
                    $thisModal.find('#onboarding_catalog_search').val('');
                    loading_box($thisModal.find('#onboarding_catalog_items_container'));
                })
                .on('ajax:success', modalCategoryLink, function(e, data) {
                    var $this = $(e.target);
                    var actorId = $this.closest('#service-catalog-container').data('actorId');
                    var $thisModal = $this.closest('.modal');

                    self.processModalItemsBeforeRender(actorId, data);

                    var itemsHtmlStr = self.partials.categoryItemsPartial(data);
                    $thisModal.find('#onboarding_catalog_items_container').html(itemsHtmlStr);

                    self.initItemsModalPageless($this.attr('href'), data['total_pages'], $thisModal, actorId);
                })
                .on('ajax:error', modalCategoryLink, function(e, xhr, status, statusText) {
                    var $this = $(e.target);
                    var $thisModal = $this.closest('.modal');
                    onFetchItemsFailure($this, $thisModal, statusText);
                });

            // 'Add Items' modal - Selected items list view
            var selectedItemsList = ".modal #selected-items";
            this.$bodyContainer
                .on(this.nsEvents.click, selectedItemsList, function() {
                    var $this = $(this);
                    var actorId = $this.closest('#service-catalog-container').data('actorId');
                    var $thisModal = $this.closest('.modal');

                    // update active state
                    $this.closest('.catalog-sidebar').find('li.active').removeClass('active');
                    $this.addClass('active');

                    // mark as checked
                    var data = { items: self.tempItemsStore[actorId], category: { name: self.strings['tabs_text']['selected_items'] }, view: 'selected-list' };
                    self.processModalItemsBeforeRender(actorId, data);

                    var itemsHtmlStr = self.partials.categoryItemsPartial(data);
                    $thisModal.find('#onboarding_catalog_items_container').html(itemsHtmlStr);
                });

            // Add Items Modal Search
            var modalItemsSearch = "#onboarding_catalog_search";
            var closeSearch = "#take_to_index_crs";
            $(document)
                .on(this.nsEvents.keyup, modalItemsSearch, function(e){
                    e.preventDefault();
                    var $this = $(this);
                    var $thisModal = $this.closest('.modal');
                    var containerSelector = "#" + $thisModal.attr('id') + " #service-catalog-container";
                    var $container = $(containerSelector);
                    var actorId = $container.data('actorId');
                    var searchUrl = $this.data('searchUrl');
                    if(e.keyCode === ItilUtil.KEYS.ENTER) {
                        var searchString = $this.val();
                        if(searchString.length > 0) {

                            // update search title
                            var $searchTitle = $container.find('.catalog-mainpage .title');
                            var searchText = $searchTitle.text();
                            searchText = searchText.replace(/"([^"]+)"/g, '\"'+ searchString + '\"');
                            $searchTitle.text(searchText);

                            // fetch search results
                            $.ajax({
                                url: searchUrl,
                                type: "GET",
                                dataType:"json",
                                data: { "search_term": searchString },
                                beforeSend: function() {
                                    $container.addClass('search-mode');
                                    var $wrapper = $container.find('#paginate-items-sr');
                                    $wrapper.find('.catalog-items').remove();
                                    loading_box($wrapper);
                                },
                                success: function (data) {
                                    self.processModalItemsBeforeRender(actorId, data);
                                    data.source = 'es';
                                    data.searchTerm = searchString;

                                    var itemsHtmlStr = self.partials.categoryItemsPartial(data);
                                    $container.find('#onboarding_catalog_items_container').html(itemsHtmlStr);
                                    var pagelessSearchUrl = searchUrl + '?search_term=' + searchString;

                                    data.items.length
                                    && self.initItemsModalPageless(pagelessSearchUrl, data.totalPages, $thisModal, actorId);

                                    if($(closeSearch).length === 0){
                                        $(modalItemsSearch).after("<i class='icon-close2' id='take_to_index_crs'></i>");
                                    }
                                }
                            });
                        }
                    }
                    return false;
                });

            // Add Items Modal Search close click
            $(document)
                .on(this.nsEvents.click, closeSearch, function() {
                    var $this = $(this);
                    var $thisModal = $this.closest('.modal');
                    var $container = $thisModal.find('#service-catalog-container');
                    $this.remove();
                    $thisModal.find("#onboarding_catalog_search").val('');
                    $container.removeClass('search-mode');
                    $container.find('#selected-items').trigger(self.nsEvents.click);
                });

            // Actor form 'cancel' button click handler
            var $eachFormCancelBtns = this.$container.find('.individual-form-cancel');
            $eachFormCancelBtns.on(this.nsEvents.click, function(e){
                e.preventDefault();
                var actorId = $(this).data('roleId');		                                                  // get which actor form is cancelling currently
                self.saveStateAndReload(actorId);
                return false;
            });

            // Actor form 'save' button click handler
            var $eachFormSaveBtns = this.$container.find('.individual-form-submit');
            $eachFormSaveBtns.on(this.nsEvents.click, function(e){
                e.preventDefault();
                var actorId = $(e.currentTarget).closest('.actor-tab-content').data('roleId');
                if(actorId == 1) {
                    self.submitActorForm.call(self, e);
                    return false;
                }
                var email_subject = jQuery("#email_subject"+actorId);
                var subjectval = email_subject.val().trim().length;
                var subjectlabel = jQuery("#subject_error"+actorId);
                if(validatesubject()){
                    self.submitActorForm.call(self, e);
                    return false;
                }
                function validatesubject() {
                    email_subject.toggleClass('error', !subjectval);
                    subjectlabel.toggleClass('display-block', !subjectval);
                    return !!subjectval;
                }
            });

            // Recalc sticky buttons since choice addition/removal causes change in container height
            this.$container.find('#group-list').on(this.nsEvents.change, function() {
                self.recalcActorFormStickyButtons(this);
            });

        },

        attachChecklistTabEvents: function() {
            var self = this;

            /* --- TAB 2 --- */

        },

        // Tab 1
        setupFormsTab: function() {
            //var self = this;

            this.attachFormsTabEvents();

            // System data prefill popover for default empty choices dropdowns
            $('[rel=system-data-prefill-popover]').livequery(function(){
                var placement =	($("html").attr("dir") === "ltr") ? "right" : "left";
                var fieldName = $(this).data('fieldName');
                $(this).popover({
                    delayIn: 500,
                    delayOut: 250,
                    offset: 5,
                    placement: placement,
                    html: true,
                    template: '<div class="dbl_left arrow"></div><div class="hover_card inner prefill-system-text"><div class="content"><p></p></div></div>',
                    content: function(){ return I18n.t('js_translations.custom_fields.auto_complete_dropdown_system_prefill.' + fieldName); }
                });
            });

            // Generate dynamic custom field initers per actor
            this.generateCustomFieldsIniters();

            /* Form fields reload on form save - to be taken in future iterations */

            // var actorsIds = Object.keys(this.ACTORS_BY_KEY);
            // actorsIds.each(function(id) {
            //     var actorName = self.ACTORS_BY_KEY[id];							                              // "hr" | "reporting_manager" | "employee"
            //     var ccActorName= self.getCamelCasedActorName(actorName); 				                          // "hr" | "reportingManager"  | "employee"
            //
            //     self[ccActorName + 'FieldsModalHTML'] = $('#' + actorName +'-custom-fields-dialog').html();   // self.reportingManagerFieldsModalHTML
            //     self[ccActorName + 'FieldPickerHTML'] = $('#actor-' + actorName + '-forms-section #custom_fields_wrapper').html();
            // });
        },

        //concats the keys inside an object into array of objects
        concat: function(s, o) {
            return Array.prototype.concat.apply(s,Object.values(o || {}));
        },

        // checks when to add the "No fields or Items found" card
        checkForNoSelectedFieldsItems: function($el, type) {
            if(this.selectedFieldsItems[type].length === 0) {
                $el.find('.no-selected-fields-items').show();
            }
        },

        //inserts a particular item into the selected object
        insertIntoSelected: function(selected, type) {
            selected["deletable"] = true;
            this.selectedFieldsItems[type].push(selected);
        },

        //removes a particular item from the Selected Object
        removeFromSelected: function(obj, type, $el) {
            var selectedCollection = this.selectedFieldsItems[type];
            var delIndex = selectedCollection.indexOf(_.find(selectedCollection, function(o) { return obj["value"] === o["value"]; }) );
            delIndex > -1 && selectedCollection.splice(delIndex, 1);
        },

        //inserts a particular item into the available object
        insertIntoAvailable: function(obj, type) {
            var val = obj["value"];
            obj["deletable"] = false;
            var key = val.slice(0, val.indexOf('.'));
            key = (type === "fields") ? this.strings['actors'][this.ACTORS_BY_KEY[key]] : key;
            this.availableFieldsItems[type][key].push(obj);
        },

        // removes a collection of objects from the available
        removeFromAvailable: function(collection, searchKey) {
            if(collection && collection.length > 0) {
                var deleteIndex = collection.indexOf(_.find(collection, function(a) { return searchKey === a["value"]}));
                collection.splice(deleteIndex, 1);
            }
        },

        // display the selected fields and items for a particular checklist item or child tickets
        renderSelectedFieldsItems: function(collection, type, $el, isAssociationFlow) {
            var self = this;
            if(collection && collection.length > 0) {
                //render the selected fields or items - render the hbs
                var $noSelectedFieldsOrItems = $el.siblings('.no-selected-fields-items');
                var onFieldItemDelete = function(e) {
                    e.preventDefault();
                    var $delEl = $(this).closest('.onboarding-content-item');
                    //if(!$delEl.data('isDeleting')) {
                    var deletingValue = $delEl.data("object");
                    //$delEl.data('isDeleting', true);
                    var $checklistFormDataFields = $(this).closest('.checklist-item-form-data-fields');
                    var type = $checklistFormDataFields.find('.checklist-associate-fields-items').data("type");
                    self.insertIntoAvailable(deletingValue, type);
                    self.removeFromSelected(deletingValue, type, $checklistFormDataFields);
                    $delEl.fadeOut(100, function(){
                        $delEl.remove();
                        self.checkForNoSelectedFieldsItems($checklistFormDataFields, type);
                    });
                    self.checkIfAvailablePresent(self.availableFieldsItems[type], $checklistFormDataFields.find('.checklist-associate-fields-items'));
                    //}
                    return false;
                };
                var renderFieldItem = function(item) {
                    return new FieldItemTemplate({
                        el: $el,
                        compiledTemplateFn: self.partials.fieldItemTemplatePartial,
                        data: item,
                        append: true
                    });
                };
                _.each(collection, function(item) {
                    var fieldItemTemplate = renderFieldItem(item);
                    isAssociationFlow && fieldItemTemplate.$el.find('.onboarding-content-item').last().blink(1, false);
                });
                $noSelectedFieldsOrItems.hide();
            }
            var section = $el.closest('.checklist-item-form-data-fields').find('.checklist-associate-fields-items');
            self.checkIfAvailablePresent(self.availableFieldsItems[type], section);

            // Delete click handler
            $el.off(self.nsEvents.click, '.onboarding-content-item .remove-item')
                .on(self.nsEvents.click, '.onboarding-content-item .remove-item', onFieldItemDelete);
        },

        // disable the link if there are no fields/items to be shown in the source pane
        checkIfAvailablePresent: function(collection, $el) {
            var self = this;
            var arr = [];
            arr = self.concat([],collection);
            $el.toggleClass('link-disabled', arr.length === 0);
        },

        // Tab 2 - Checklist items tab - displays all the checklist items so far configured
        setupCheckListTab: function(checklistItems) {
            var self = this;

            this.onboardingRequesterGroups = checklistItems.groups;

            var status = {};
            var groupObj = this.getOnboardingRequesterGroups();

            var setAttributesToSelected = function(collection, type, options, viewObject, availableList) {
                if(collection.length > 0) {
                    _(collection).each(function(val) {
                        var selected = _.find(availableList, function(a){
                            return (type === "fields") ? (val == a["value"]) : (val == a["value"].split(".")[1]);
                        });
                        if(selected) {
                            selected["deletable"] = !! options.isSelected;
                            selected["id"] = options.id;
                            selected["name"] = selected["label"];
                            var key, value;
                            if(type === "fields") {
                                selected["icon_name"] = "ficon-" + self.getFieldTypeIcon(selected["type"], selected["field_attr"]);
                                // removes the field from the available object -parameters passed - array from which the element has to be removed and the search value
                                key = self.ACTORS_BY_KEY[val.slice(0, val.indexOf('.'))];
                                key = self.strings['actors'][key];
                                value = val;
                            } else {
                                key = selected["value"].split(".")[0];  // This gets the particular item - splits the value and gets the first element which is the key in availableObject eg: Hardware Provisioning.4
                                value = selected["value"];
                            }
                            viewObject[type].push(selected);
                            self.removeFromAvailable(self.availableFieldsItems[type][key], value);
                        }
                    });
                }
            };

            var setAttributesToAvailable = function(collection, type, options, viewObject) {
                Object.keys(collection).forEach(function(key) {
                    _(collection[key]).each(function(val){
                        val["deletable"] = options.isSelected;
                        val["name"] = val["label"];
                        if(type === "fields") {
                            val["icon_name"] = "ficon-" + self.getFieldTypeIcon(val["type"], val["field_attr"]);
                        }
                        else if(type === "items") {
                            // saving 'id' in value as the existing item id will be replaced with the tickets's id later (common template format)
                            val["value"] = key + "." + val["id"];
                        }
                        val["id"] = options.id; // ticket id
                    });
                    if(type === "fields") {
                        var actorName = self.strings['actors'][self.ACTORS_BY_KEY[key]];
                        collection[actorName] = collection[key];
                        delete options.fields[key];
                    }
                });
                viewObject[type] = collection;
            };

            var populateSelectedViewObject = function(options) {
                var viewObject = {
                    "fields": [],
                    "items": []
                };
                var fieldsArray = [];
                var itemsArray = [];
                if (options.fields && options.items) {
                    fieldsArray = self.concat([], self.availableFieldsItems.fields);
                    itemsArray = self.concat([], self.availableFieldsItems.items);
                    setAttributesToSelected(options.fields, "fields", options, viewObject, fieldsArray);
                    setAttributesToSelected(options.items, "items", options, viewObject, itemsArray);
                }
                return viewObject;
            };

            //populate the selected and available object
            var populateAvailableViewObject = function(options) {
                var viewObject = {};
                // set fields to the object
                if(!options.fields && !options.items) {
                    viewObject["fields"] = {};
                    viewObject["items"] = {};
                } else {
                    setAttributesToAvailable(options.fields, "fields", options, viewObject);
                    setAttributesToAvailable(options.items, "items", options, viewObject);
                }
                return viewObject;
            };

            // construct view object for sideModal
            var constructViewObject = function(response) {
                var wo = jQuery.extend(true, {}, response);
                var template = wo.template && wo.template.employee_onboarding_template;
                var options = {
                    "fields"	: wo.form_config.fields,
                    "items"		: wo.form_config.items,
                    "isSelected": false,
                    "id"		: template && template.id
                };
                self.availableFieldsItems = populateAvailableViewObject(options);
                var templateData = template && template.template_data;
                options = {
                    "fields"	: templateData && templateData.field_data,
                    "items"		: templateData && templateData.custom_data && templateData.custom_data.items,
                    "isSelected": true,
                    "id"		:  template && template.id
                };
                self.selectedFieldsItems = populateSelectedViewObject(options);
            };

            // shift parent item to top
            var shiftParentToTop = function(templates) {
                var parentItemIndex = -1;
                var parentItem = _.find(templates, function(obj,i) {
                    if(obj.employee_onboarding_template.parent_template_id === 1) {
                        parentItemIndex = i;
                        return obj;
                    }
                });
                templates.splice(parentItemIndex, 1);
                templates.unshift(parentItem);
            };

            // opens up the sidemodal
            var openSideModal = function(response) {
                self.setupChecklistSidepane.call(self, response);

                constructViewObject(response);

                var $renderEl = self.$bodyContainer.find('#checklist-selected-fields');
                self.renderSelectedFieldsItems(self.selectedFieldsItems["fields"], "fields", $renderEl);

                $renderEl = self.$bodyContainer.find('#checklist-selected-items');
                self.renderSelectedFieldsItems(self.selectedFieldsItems["items"], "items", $renderEl);

                self.sidepanel.initialize('checklist-item-form');
                $checklistinput = jQuery("#checklistItemName");
                $lengthofinput = $checklistinput.val().length;
                $checklistinput.focus();
                $checklistinput[0].setSelectionRange($lengthofinput, $lengthofinput);
                $checklistinput.focus();
                $checklistinput[0].setSelectionRange($lengthofinput, $lengthofinput);
            };

            //create checklist item function
            var onCreate = function() {
                $.ajax({ url: self.urls.newCheckListItemPath, type: 'GET' }).done(openSideModal);
            };

            // populates the sidemodal with respective checklist item details (edit mode)
            var onShow = function() {
                var $item = $(this).parent('.checklist-item');
                var url = ItilUtil.format(self.urls.editCheckListItemPath, [$item.data('id')]);
                $.ajax({ url: url, type: 'GET'}).done(openSideModal);
            };

            var onDelete = function() {
                var $item = $(this).parent('.checklist-item');
                $.ajax({
                    url: ItilUtil.format(self.urls.deleteCheckListItemPath, [$item.data('id')]),
                    type: 'DELETE'
                })
                    .done(function(response) {
                        if(response.errors) {
                            status = {text: Object.values(response.errors || {}).join(','), error: true};
                        } else {
                            $item.fadeOut('fast', function(){ $item.remove(); });
                            status = { text: I18n.t("js_translations.employee_onboarding.tabs_text.delete_success_status"), error: false };
                        }
                    })
                    .fail(function() {
                        status = { text: I18n.t("js_translations.employee_onboarding.tabs_text.delete_failed_status"), error: true };
                    })
                    .always(function() {
                        status.text && (status.error ? toastr.error(status.text) : toastr.success(status.text));
                    });
            };

            //initialising the sidemodal hbs
            shiftParentToTop(checklistItems.template);

            // Render saved checklist items
            var context = { "template": checklistItems.template, "group": groupObj };
            new OnboardingChecklistItemsList({
                el   : "#checklist-items",
                data : context,
                compiledTemplateFn: this.templates.checklistItemsTemplate,
                onDelete : onDelete,
                onShow   : onShow,
                onCreate : onCreate
            });

            self.initChecklistItemsPageless(self.urls.getCheckListItemsPath, checklistItems.total_pages, "#checklist-items");
        },

        // Checklist items pageless plugin init
        initChecklistItemsPageless: function(url, totalPages, $el) {
            var self = this;
            var page = 1;
            self.$container.find($el).pageless({
                url        : url,
                loaderMsg  : '',
                container  : self.$container.find($el),
                totalPages : totalPages,
                currentPage: 1,
                dataType   : "json",
                params     : { page: page },
                complete : function(data) {
                    var groupObj = self.getOnboardingRequesterGroups();
                    page = page + 1;
                    data.template.each(function(item){
                        var context = { "employee_onboarding_template": item.employee_onboarding_template, "group": groupObj };
                        var itemHtml = self.partials.checklistItemTemplatePartial(context);
                        var $spinner = self.$container.find('#pageless-loader');
                        $(itemHtml).insertBefore($spinner);
                    });
                }
            });
        },

        // Populates the sidemodal when a checklist item is clicked
        setupChecklistSidepane: function(response) {
            var self = this;
            var status = {};
            var context = {
                "response": response,
                "groups": self.onboardingRequesterGroups,
                "selected": this.selectedFieldsItems,
                "available": this.availableFieldsItems,
                "serviceCatalogEnabled": self.serviceCatalogEnabled
            };

            var createOrUpdateChecklistItem = function(options) {
                $.ajax({
                    url: options.url,
                    type: options.requestType,
                    data: options.params
                })
                    .done(function(response) {
                        if(response.errors) {
                            status = { error: true, text: Object.values(response.errors || {}).join(', ') };
                        } else {
                            $('.checklist-item-form .close-sideModal').trigger('click');
                            appendChecklistItem(response);
                            if(options.isEdit && response.template.employee_onboarding_template.parent_template_id === 1) {
                                status = { text: I18n.t("js_translations.employee_onboarding.tabs_text.parent_checklist_item_edit_success") };
                            }else if(!options.isEdit){
                                status = { text: options.successText };
                            }else {
                                status = { text: I18n.t("js_translations.employee_onboarding.tabs_text.child_checklist_item_edit_success") };
                            }

                        }
                    })
                    .fail(function() {
                        status = { error: true, text: self.strings.tabs_text.checklist_item_error };
                    })
                    .always(function() {
                        status.text && (status.error ? toastr.error(status.text) : toastr.success(status.text));
                    });
            };

            // function is invoked when associate button is clicked, selected fields or items are rendered in their respective pane in the previous model
            var associateFieldsItems = function() {
                var checkedFields = [];
                var $checklistSourceFieldsItemsPane = self.$bodyContainer.find('.checklist-source-fields-items-pane');
                var type = self.$bodyContainer.find('.checklist-source-fields-items-pane').data("type");
                var $onboardingContentItem = self.$bodyContainer.find('.onboarding-content-item:visible');
                var $inputChecked = $onboardingContentItem.find("input:checked");

                // iterate through entire fields / items and find the checked ones
                ($inputChecked).each(function (i, input) {
                    var $el = $(input).closest('.onboarding-content-item');
                    var val = $el.data("object");
                    checkedFields.push(val);
                    self.insertIntoSelected(val, type);
                    var key = val["value"].slice(0, val["value"].indexOf('.'));
                    key = (type === "fields") ? self.strings['actors'][self.ACTORS_BY_KEY[key]] : key;
                    $renderEl = self.$bodyContainer.find('#checklist-selected-' + type);
                    self.removeFromAvailable(self.availableFieldsItems[type][key], val["value"]);
                });

                var $renderEl = self.$bodyContainer.find('#checklist-selected-' + type);
                self.renderSelectedFieldsItems(checkedFields, type, $renderEl, true);
                $checklistSourceFieldsItemsPane.find('.back').trigger('click'); // auto navigate back after current association
            };

            var returnToPreviousSection = function() {
                var $checklistSidePane = self.$bodyContainer.find('.checklist-item-pane');
                var $checklistSourceFieldsItemsPane =self.$bodyContainer.find('.checklist-source-fields-items-pane');
                var direc = ItilUtil.isRTL ? "left" : "right";
                $checklistSourceFieldsItemsPane.find('#checklist-item-associate').addClass('disabled');
                $checklistSourceFieldsItemsPane.find('.footer-sideModal').fadeOut(150);
                $checklistSourceFieldsItemsPane.hide('slide',{direction: direc}, 250,function(){
                    $(this).hide();
                    $checklistSidePane.show();
                });
            };

            // Disable 'Associate' button when there are no checked fields or items
            var sideModalCheckboxSelector = '.checklist-source-fields-items-pane .sideModal-content .fields-items-wrapper input[type="checkbox"]';
            self.$bodyContainer
                .on(self.nsEvents.change, sideModalCheckboxSelector, function(){
                    var checkedCount = $(this).closest('.fields-items-wrapper').find('input[type="checkbox"]:checked').length;
                    var associateBtn = $(sideModalCheckboxSelector).closest('.checklist-source-fields-items-pane').find('#checklist-item-associate');
                    associateBtn.toggleClass('disabled', checkedCount === 0);
                });

            var renderAssociateFieldsItemsSection = function(data) {
                var $el = self.$bodyContainer.find('.checklist-source-fields-items-pane .sideModal-content');
                new HBSComponent({
                    el : $el,
                    compiledTemplateFn: self.templates.checklistSourceFieldsItemsTemplate,
                    data: data
                });
            };

            var populateSourceFieldsItems = function() {
                var type = $(this).data('type');
                var $checklistSidePane = self.$bodyContainer.find('.checklist-item-pane');
                var $checklistSourceFieldsItemsPane =self.$bodyContainer.find('.checklist-source-fields-items-pane');

                // Changing the titles of the source pane respective to field or item
                var $childTicketTitle = $checklistSourceFieldsItemsPane.find('.childTicket-title');
                $childTicketTitle.text(self.strings.tabs_text[(type === "fields") ? 'associate_fields_title' : 'associate_items_title']);

                $checklistSourceFieldsItemsPane.data("type", type);
                renderAssociateFieldsItemsSection(self.availableFieldsItems[type]);

                $checklistSidePane.hide();
                $checklistSourceFieldsItemsPane.show('slide',{ direction: (ItilUtil.isRTL ? "left" : "right") }, 250, function slideComplete(){
                    $(this).find('.footer-sideModal').show();
                    $(this).show();
                    $(this).find('.fields-items-wrapper').trigger(self.nsEvents.scroll).animate({ scrollTop: 90 }, 2000);
                });
            };

            var validateTitle = function() {
                var $ticketSubject = self.$bodyContainer.find('#checklistItemName');
                var $tktSubErrorLabel = self.$bodyContainer.find('#checklist_item_name_error');
                var hasValue = $ticketSubject.val().trim().length;
                $tktSubErrorLabel.toggleClass('display-block', !hasValue);
                $ticketSubject.parent().toggleClass('input-error', !hasValue);
                return !!hasValue;
            };

            var appendChecklistItem = function(response) {
                var itemId = response.template.employee_onboarding_template.id;
                var $checklistItem = self.$container.find('#checklist-item-' + itemId);
                var $parentItem = self.$container.find('#checklist-items');
                var context = {
                    "employee_onboarding_template": response.template.employee_onboarding_template,
                    "group": self.getOnboardingRequesterGroups()
                };
                var checklistItemHTML = self.partials.checklistItemTemplatePartial(context);
                ($checklistItem.length > 0)
                    ? $checklistItem.replaceWith(checklistItemHTML) 										            /* mode : edit */
                    : $parentItem.append(checklistItemHTML);  												            /* mode : add */
            };

            var saveCheckListItem  = function() {
                var selectedFieldData = [];
                _(self.selectedFieldsItems["fields"]).each(function(field) { selectedFieldData.push(field["value"]); });

                var selectedItemsData = [];
                _(self.selectedFieldsItems["items"]).each(function(item) { selectedItemsData.push(item["value"].split('.')[1]);});

                var params = {
                    'employee_onboarding_template': {
                        'name': self.itemSidePane.getTitle(),
                        'template_data': {
                            'custom_data' : {
                                'subject' : self.itemSidePane.getTitle(),
                                'group_id': self.itemSidePane.getGroup(),
                                'items'   : selectedItemsData
                            },
                            'field_data': selectedFieldData
                        }
                    }
                };
                var itemId = self.itemSidePane.getItemId();

                if(validateTitle()) {
                    var url;
                    if(itemId) {
                        url = ItilUtil.format(self.urls.updateCheckListItemPath, [itemId]);
                        createOrUpdateChecklistItem({ url : url, requestType: 'PUT', params: params, isEdit: true });
                    } else {
                        url = self.urls.createCheckListItemPath;
                        createOrUpdateChecklistItem({
                            url: url,
                            requestType: 'POST',
                            params: params,
                            successText: I18n.t("js_translations.employee_onboarding.tabs_text.child_checklist_item_create_success"),
                            isEdit: false
                        });

                    }
                }
            };

            // Initialises checklist sidepane hbs
            this.itemSidePane = new OnboardingCheckListSidePane({
                el 	 : "#checklist-item-sidepanel",
                data : context,
                compiledTemplateFn : this.templates.checklistItemSideModalTemplate,
                saveCheckListItem  : saveCheckListItem,
                validateTitle : validateTitle,
                openChecklistFieldsOrItemsSidePane : populateSourceFieldsItems,
                returnToPreviousSection : returnToPreviousSection,
                associateFieldsItems : associateFieldsItems
            });

            this.itemSidePane.$el.find('#static-name-wrapper').off('click').on('click', function () {
                $(this).find('input').trigger('focus');
            });

            self.$container.find('#checklist-item-sidepanel')
                .on(self.nsEvents.click,'.checklist-source-fields-items-pane .onboarding-content-item', function(e) {
                    var $checkbox = $(this).find('input[type="checkbox"]');
                    if(e.target != $checkbox[0]) {
                        $checkbox.prop("checked", !$checkbox.prop("checked"));
                        $checkbox.trigger(self.nsEvents.change);
                    }
                });
        },

        /**
         * Process items to set state as checked or hidden based on already saved values, before getting rendered in the modal
         *
         * @param actorId
         * @param data     (data.items : all catalog items of the selected category)
         * @returns {*}
         */
        processModalItemsBeforeRender: function(actorId, data) {
            var getIds = function(arr){ return arr && arr.map(function(o){ return o.id }); };

            // Already selected items of the current actor in another category tabs
            var alreadySelected = this.tempItemsStore[actorId] || [];
            var alreadySelectedIds = getIds(alreadySelected);
            var alreadySelectedCount = alreadySelected.length;

            var otherActorItems = this.customFormData[actorId]['other_actors_item_ids'] || []; // Saved (temp selections not considered) items for other actors
            var currentActorItems = getIds(this.customFormData[actorId]['items'] || []);       // includes temp additions & removals of current actor
            var otherActorItemIds = _.compact(_.pluck(otherActorItems, 'id'));
            var itemIdsToHide = currentActorItems.concat(otherActorItemIds);
            var itemsToHideCount = itemIdsToHide.length;

            (alreadySelectedCount || itemsToHideCount) && data && data.items.each(function(item) {

                //-- mark the incoming items that are matching with already selected items as checked, (for retaining previous checked items)
                item.checked = !!(alreadySelectedCount && alreadySelectedIds.indexOf(item.id) > -1);

                // -- hide already saved items (self and others), in the modal
                item.hide = !!(itemsToHideCount && itemIdsToHide.indexOf(item.id) > -1);
            });

            data.noVisibleItems = data.items.all(function(i){ return i.hide;});
            data.actorId = actorId;

            return data;
        },

        initItemsModalPageless: function(url, totalPages, modalEl, actorId) {
            var self = this;
            var $thisModal = $(modalEl);
            var page = 1;
            var onEachPage = function(data) {
                page = page + 1;
                data.items.each(function(item){
                    var itemHtml = self.partials.categoryItemPartial(item);
                    var $spinner = $thisModal.find('#pageless-loader');
                    $(itemHtml).insertBefore($spinner);
                });
            };
            var preProcess = function(data) { self.processModalItemsBeforeRender(actorId, data); };
            var options = {
                url        : url,
                loaderMsg  : '',
                container  : $thisModal.find('#paginate-items-sr'),
                totalPages : totalPages,
                currentPage: 1,
                dataType   : "json",
                params     : { page: page },
                scrape     : preProcess,
                complete   : onEachPage
            };

            $thisModal.find('#paginate-items-sr').pageless(options);
        },

        /**
         * Save current active actor-tab before reload
         * @param actorId
         */
        saveStateAndReload: function(actorId){
            ItilUtil.sessionStorage.set(this._storeKeys['prevActiveActorTab'], actorId);
            window.location.reload();
        },

        /**
         * Dynamic generation of actors customFields initer methods, to be called when actor tab is clicked:
         * 		this.init_hrCustomFields,
         * 		this.init_reportingManagerCustomFields,
         * 		this.init_employeeCustomFields
         */
        generateCustomFieldsIniters : function() {
            var self = this;
            var actorsIds = Object.keys(this.ACTORS_BY_KEY); 						                          //  ["1", "2", "3"]

            // attach dynamic initer methods to the class instance, one per actor
            actorsIds.each(function(id) {

                self.tempItemsStore[id] = [];																  // prepare temp store

                var actorName = self.ACTORS_BY_KEY[id];								                          // "hr" | "reporting_manager" | "employee"
                var ccActorName= self.getCamelCasedActorName(actorName); 				                      // "hr" | "reportingManager"  | "employee"

                var _initerFn = function(actorCustomFields, cb) { 					                          // "self.init_reportingManagerCustomFields()"
                    self.initGenericFormBuilder(actorName, actorCustomFields);
                    self[ccActorName + 'CustomFields'] = self.initGenericCustomFields(actorName);             // self.reportingManagerCustomFields = ...
                    cb && cb();
                };

                self['init_' + ccActorName + 'CustomFields'] = _initerFn;			                          // self.init_reportingManagerCustomFields = ...
            });
        },

        getCustomFieldOptions : function(actorName) {
            return {
                "parent_div_class"  : "" ,
                "main_element_type" : "li",									                                  // sub element type (defaults to <div>)
                "label_class"		: "",
                "label_parent_class": "",
                "element_class" 	: "",
                "element_parent_class" : "",
                "container" 		: "#" + actorName + "-form", 		                                      // drop container
                "options_wrapper" 	: true,								                                      // delete icon and hover
                "drag_drop_field" 	: true,								                                      // is draggable-droppable ?
                "dependent_hide" 	: true,									                                  // do not expand nested field while render
                "enabled" 			: false,							                                      // dropdown openable?
                "replace_container" : false,								                                  // replace parent container?
                "level" 			: 1,									                                  // default nested field level
                "dropdown_blank" 	: false,								                                  // blank entry needed in dropdown
                "ignore_required" 	: true,									                                  // ignore mandatory check while submit?
                "hide_visible_in_portal" : true							                                      // to show 'visible_in_portal' checkbox in modal/not
            };
        },

        /**
         * Builds existing form and form field picker via formserv_field_customizer.js
         *
         * @param {String} actorName
         * @param {Object} actorCustomFields
         */
        initGenericFormBuilder: function(actorName, actorCustomFields){
            var self = this;
            $.each(actorCustomFields, function initCf(i, cf){
                // HR Form - 'Date of joining' default specific hack to hide 'Request time information' checkbox in the properties modal
                if(cf["field_class"] === 'actor_1' && cf["name"] === 'doj') {
                    cf["field_options"]["date_only_strict"] = true;
                }

                // Default (non-custom) fields that are marked 'required' - NOT editable, NOT deletable, sortable (Only in HR Form)
                // Default (non-custom) fields that are NOT marked 'required' - editable, deletable, sortable - similar to custom fields
                var hrRequiredFields = cf["required"] && actorName === "initiator";
                cf["editable"] = cf["custom"] || !hrRequiredFields;

                generic_form_builder.init_cf(cf, self.custom_field_type_map, self.getCustomFieldOptions(actorName), "");
            });
        },

        initOnboardingGroups: function(onboardingGroups) {
            var curActorId = $('.actor-tab.active >a').data('role-id');
            (curActorId == 1) && this.$container.find('select#group-list').select2('val', onboardingGroups);
        },

        /**
         * Inits 'GenericCustomFields' class and prepares form to be created dynamically, support for drag-drop and save
         *
         * @param {String} actorName
         * @returns {Window.GenericCustomFields}
         */
        initGenericCustomFields: function(actorName){
            var self = this;
            var customFieldsInitData = {
                formContainer		  : $("form#" + actorName + "UpdateForm"),		   	                      // "form#reporting_managerUpdateForm"
                displayContainer	  : $("ul#" + actorName + "-custom-item-field-form"),                     // "ul#reporting_manager-custom-item-field-form"
                dialogContainer		  : $("#" + actorName + "-custom-fields-dialog"),	   	                  // "#reporting_manager-custom-fields-dialog"
                propertiesContainer   : $("#" + actorName + "-custom-fields-dialog-item-field-properties"),
                custom_field_options  : this.getCustomFieldOptions(actorName),
                fieldTemplate		  : this.fieldTemplate,
                custom_field_type_map : this.custom_field_type_map,
                custom_field_type_map_inverse: this.custom_field_type_map_inverse,
                checkFieldCountCallBack: function(currentForm){ self.recalcActorFormStickyButtons(currentForm); }
            };
            var _genericCustomFields = new GenericCustomFields(customFieldsInitData);
            _genericCustomFields.init();
            return _genericCustomFields;
        },

        /**
         *  Generates JSON data for actor form save
         */
        submitActorForm: function(e) {
            e.preventDefault();
            var $currentTarget = $(e.currentTarget);
            var self = this;
            var msg = null;

            // Disable cancel & save buttons when saving is in-progress
            var $cancelAndSaveBtns = $currentTarget.parent().find('input[type="button"]');
            this.updateBtnState($cancelAndSaveBtns, 'inprogress');

            var actor = $currentTarget.closest('.actor-tab-content').data('actorName');                       // 'reportingManager'
            var actorId = $currentTarget.closest('.actor-tab-content').data('roleId') + '';

            var getActorCustomFieldsJson = function(actorRoleId) { 							                  //  1: 'hr' | 2: 'reportingManager' | 3: 'employee'
                var actorName = self.getCamelCasedActorName(self.ACTORS_BY_KEY[actorRoleId]);
                var actorCustomFields = self[actorName + 'CustomFields'];
                return actorCustomFields ? actorCustomFields.getCustomFieldJson() : self.customFormData[actorRoleId]['fields'];
            };

            var getActorServiceItems = function(actorId) {
                var formatItems = function(item){ return { id: item.id, required: !!item.required }; };
                return self.customFormData[actorId]['items'].map(formatItems) || [];
            };

            var getActorEmail = function(actorId){
                var email_subject = jQuery("#email_subject"+actorId).val();
                var email_descrip = jQuery("#description"+actorId).find(".redactor_editor").html();
                return {actor_id: actorId, requester_template: email_descrip, requester_subject_template: email_subject};
            };

            var submitData = {
                "forms"  : {
                    "fields" : getActorCustomFieldsJson(actorId),
                    "items"  : getActorServiceItems(actorId),
                    "email"  : getActorEmail(actorId)
                },
                "groups" : (this.$container.find('select#group-list').val() || []),
                "actor"	 : actorId
            };

            $.ajax({
                url			: window.location.pathname,     					                              // PUT to self : '/admin/employee_onboarding'
                type		: 'PUT',
                contentType : "application/json",
                dataType	: "json",
                data		: ItilUtil.protoJSONStringify(submitData)
            }).done(onDone).fail(onFail).always(onComplete);

            function onDone(res) {
                if(res.data && res.error.length === 0) {
                    msg = { text: self.strings['save_success'] };
                    self.customFormData[actorId] = res.data;                                                  // Update local object on success

                    self.saveStateAndReload(actorId);														  // Save current tab & reload page

                    /* Will be taken in future iterations */

                    // var actorSnakeCased = this.ACTORS_BY_KEY[actorId];                                     // 'reporting_manager'

                    // Re init form fields section
                    //self[actor + 'CustomFields'].destroy();                                                 // Cleanup existing fields
                    //var modalHTML = self[actor + 'FieldsModalHTML'];
                    //$('#' + actorSnakeCased + '-custom-fields-dialog').html(modalHTML);                     // Cleanup existing field modal

                    //var fieldPickerHTML = self[actor + 'FieldPickerHTML'];                                  // Cleanup field picker toolbox
                    //$('#actor-' + actorSnakeCased + '-forms-section').find('#custom_fields_wrapper').html(fieldPickerHTML);

                    //self['init_' + actor + 'CustomFields'](res.data['fields']);                             // Re-init form fields

                } else {
                    msg = { error: true, text: self.strings.error + ': ' + res.error.join("!! ") };
                }
            }
            function onFail() {
                msg = { error: true, text: self.strings['save_failure'] };
            }
            function onComplete() {
                msg.text && (msg.error ? toastr.error(msg.text) : toastr.success(msg.text));
                self.updateBtnState($cancelAndSaveBtns, 'done');
            }

            return false;
        },

        getCamelCasedActorName: function(str){ 											                      // "reporting_manager" --> "reportingManager"
            return str ? str.replace(/_([a-z])/g, function (m, w) { return w.toUpperCase();}) : "";
        },

        onActorTabToggle: function(e) {
            e.preventDefault();
            var self = this;
            ItilUtil.pageScrollTop();
            var $curActorTab      = $(e.currentTarget);
            var $curTabLink 	  = $curActorTab.find('>a');
            var curActorRoleId    = $curTabLink.data('roleId');
            var curActorName 	  = $curTabLink.data('actorName');
            var curActorTabLinkId = $curTabLink.attr("id").split("-")[0]; 		                              // tab's "#actor_hr-tab" --> tab content's "#actor_hr"
            var $targetTabContent = $("#" + curActorTabLinkId);
            var $rolesTabContent  = self.$container.find('.roles-tab-content');

            $curActorTab.siblings().removeClass("active");
            $curActorTab.addClass("active");
            $rolesTabContent.find('.actor-tab-content').addClass('hide');

            function setActiveTabContent() {
                $rolesTabContent.find('.loading-box').hide();
                self.$container.find('.actor-tab-content.active').removeClass('active').addClass('hide');
                $targetTabContent.find('#custom_fields_wrapper .field-picker').css({ position: 'relative', top: 'auto' });
                $targetTabContent.addClass('active').removeClass('hide');
            }

            function onFetchSuccess(actorFormData) {
                var actorData = {
                    fields : actorFormData["fields"] || [],
                    items  : actorFormData["items"]  || [],
                    groups : actorFormData["groups"] || [],
                    other_actors_item_ids: actorFormData["other_actors_item_ids"] || []
                };
                self.customFormData[curActorRoleId] = actorData; 	                              		       // update local object
                $curTabLink.data("url", null);					                                      		   // prevent remote load for subsequent clicks
                setActiveTabContent();

                self.renderFormsSection.call(self, curActorName, actorFormData['fields'], $targetTabContent);
                self.renderItemsSection.call(self, curActorRoleId, actorFormData['items']);
                if(curActorRoleId != '1'){
                    self.renderEmailSection.call(self, curActorRoleId, actorFormData['email']);
                }
                self.initOnboardingGroups(actorFormData['groups']);
            }

            function onFetchFailure(err, statusText) {
                if(statusText !== 'abort') { 						                                          // Skip error raised from manual ajax aborting
                    console.error(err);
                    $rolesTabContent.find('.loading-box').text(self.strings['something_went_wrong']).css('background', 'none');
                }
            }

            // Skip remote fetch for 1st actor form data since index already sends the data.
            if(this.initData[curActorRoleId]) {
                onFetchSuccess(this.initData[curActorRoleId]);
                this.initData[curActorRoleId] = null;
            } else {
                if ($curTabLink.data("url")) {

                    // add spinner
                    $rolesTabContent.find('.loading-box').remove();
                    $rolesTabContent.append('<div class=\"loading-box\"></div>').show();

                    // remote fetch
                    this.actorTabContentAjaxRequest = $.ajax({
                        url: $curTabLink.data("url"),
                        type: 'GET',
                        dataType: 'json',
                        beforeSend: function () { // always keep latest
                            self.actorTabContentAjaxRequest != null && self.actorTabContentAjaxRequest.abort();
                        },
                        success: onFetchSuccess,
                        error: onFetchFailure
                    });

                } else { // no remote load, content already present, just flip the ui
                    setActiveTabContent();
                    this.floatActorSaveCancelButtons($targetTabContent);
                }
            }

            // adjust left tabs section height
            var actorCustomFields = self[curActorName + 'CustomFields'];
            actorCustomFields && actorCustomFields.checkFieldCount();

            return false;
        },

        /**
         * Renders form fields in the setup-forms tab, for each actor
         *
         * @param curActorName
         * @param fieldsJson
         * @param $targetTabContent
         */
        renderFormsSection: function(curActorName, fieldsJson, $targetTabContent) {

            var $rolesTabContent  = this.$container.find('.roles-tab-content');

            function hideSpinner() {  $rolesTabContent.find('.loading-box').hide(); }

            var initer 	 = this['init_' + curActorName + 'CustomFields'];	                                  // 'init_reportingManagerCustomFields'
            var isInited = (this[curActorName + 'CustomFields'] !== undefined);                               // Check if actor fields are already inited

            !isInited ? (initer && initer.call(this, fieldsJson, hideSpinner)) : hideSpinner();

            var headerHt = this.$bodyContainer.find('#sticky_header').outerHeight();
            var primaryHeaderHt = $('#header-top-bar').outerHeight();
            var $toolbar = $targetTabContent.find('.field-picker');
            $toolbar.stick_in_parent({ offset_top: headerHt + primaryHeaderHt, parent: $targetTabContent.find('[id$="-forms-section"]') });
            this.floatActorSaveCancelButtons($targetTabContent);
        },

        /**
         * Renders catalog items list in the setup-forms tab (TAB 1) , for each actor
         *
         * @param actorId
         * @param itemsJson
         */
        renderItemsSection: function(actorId, itemsJson, newlyAdded) {
            var self = this;
            var actorName = this.ACTORS_BY_KEY[actorId];                                        		      // 'reporting_manager'
            var $itemsContainer = this.$container.find('#actor-' + actorName + '-items-list > .onb-service-items-container');

            var onItemDelete = function() {
                var $item = $(this).closest('.onboarding-content-item');
                var deletingItemId = $item.data('itemId');
                var deletingItemIndex = self.customFormData[actorId]['items'].findIndex(function(o){ return o.id === deletingItemId });
                deletingItemIndex !== -1 && self.customFormData[actorId]['items'].splice(deletingItemIndex, 1);
                $item.fadeOut('fast', function(){
                    var $parent = $(this).parent();
                    $(this).remove();
                    self.recalcActorFormStickyButtons($parent);
                });
            };

            var onItemMarkedAsRequired = function() {
                var $this = $(this);
                var $item = $this.closest('.onboarding-content-item');
                var mandatingItemId = $item.data('itemId');
                var matchingItem = self.customFormData[actorId]['items'].find(function(o){ return o.id === mandatingItemId });
                matchingItem.required = $this.prop('checked');
            };

            var renderItemRow = function(item) {
                new FieldItemTemplate({
                    el: $itemsContainer.selector,
                    compiledTemplateFn: self.partials.fieldItemTemplatePartial,
                    data: item,
                    append: true,                                                                                       // append to parent, instead of replacing
                });
            };

            var setMarkAsRequiredData = function(item){
                item.showMarkAsRequired = true;
                item.class = 'show-mark-as-req';
                if(_.contains(self.mandateItemsCheckExclusionList, actorId)) {
                    item.required = true;
                    item.disabled = true;
                } else {
                    item.required = !!item.required;
                }
            };

            // Group all mandatory items (in turn sorted by name asc) on top of the list
            itemsJson = _.sortBy(itemsJson, function(item){return [!item.required, item.name]});

            itemsJson.each(function (item) {
                item.deletable = true;                                                                                  // show delete icon ?
                setMarkAsRequiredData(item);
                renderItemRow(item);
            });

            // Delete click handler
            $itemsContainer
                .off(self.nsEvents.click, '.onboarding-content-item .remove-item')
                .on(self.nsEvents.click, '.onboarding-content-item .remove-item', onItemDelete);

            // Mark-as-required click handler
            $itemsContainer
                .off(self.nsEvents.click, '.onboarding-content-item .mark-as-required')
                .on(self.nsEvents.click, '.onboarding-content-item .mark-as-required', onItemMarkedAsRequired);

            self.recalcActorFormStickyButtons($itemsContainer);
        },

        /**
         * Renders Email Section in the setup-forms tab (TAB 1) , for each actor
         *
         * @param actorId
         * @param emailJson
         */

        renderEmailSection: function(actorId, emailJson){
            jQuery("#email_subject"+actorId).val(emailJson[0]);
            jQuery("#description"+actorId).find('.redactor_editor').html(emailJson[1]);

        },

        /* Trigger recalc of save-cancel sticky btns whenever page height tends to change.(fields - add/remove, items - add/remove) */
        recalcActorFormStickyButtons: function(refEl) {
            var self = this;
            setTimeout(function() {
                var $btnContainer = $(refEl).closest('.actor-tab-content').find('.save-btn-container');
                $btnContainer.trigger('sticky_kit:recalc');
                self.adjustStickyButtonsPosition();
            }, 0);
        },

        adjustStickyButtonsPosition: function(){
            var $btnsContainer = $('body.employee_onboarding .actor-tab-content:visible').find('.save-btn-container');
            var reachedBottom = ($btnsContainer.css('position') === 'absolute');  // position = 'absolute' at bottom & 'fixed' when scrolling
            var hasClass = $btnsContainer.hasClass('reached-bottom');
            reachedBottom
                ? (!hasClass && $btnsContainer.addClass('reached-bottom'))
                : (hasClass && $btnsContainer.removeClass('reached-bottom'));
        },

        floatActorSaveCancelButtons: function($targetTabContent) {
            var self = this;
            var $buttonsContainer = $targetTabContent.find('.save-btn-container');
            $buttonsContainer.trigger("sticky_kit:detach").addClass('hide').stick_in_parent({
                offset_top: $(window).height() - $buttonsContainer.outerHeight(),
                parent: $targetTabContent
            });
            setTimeout(function(){ $buttonsContainer.removeClass('hide'); }, 100);
            $(window)
                .off(this.nsEvents.scroll, self.adjustStickyButtonsPosition)
                .on(this.nsEvents.scroll, self.adjustStickyButtonsPosition);
        },

        preSelectActorTab: function(){
            var self = this;

            // Delay first sub-tab (HR) click till parent tabs are ready in DOM
            setTimeout(function() {
                // set saved tab as active, if available; else make first actor tab as active
                var _storeKey = self._storeKeys['prevActiveActorTab'];
                var prevActiveActorTabId = ItilUtil.sessionStorage.get(_storeKey);
                if(prevActiveActorTabId) {
                    self.$container.find('a[data-role-id=' + prevActiveActorTabId + "]").parent().trigger(self.nsEvents.click);
                    ItilUtil.sessionStorage.remove(_storeKey);
                } else {
                    var $rolesTabs = self.$container.find(".form-setup-container .roles-tabs");
                    var $activeTab = $rolesTabs.find("li.active");
                    !$activeTab.length && $rolesTabs.find("li:first-child a").trigger(self.nsEvents.click);
                }
            }, 100);
        },

        updateBtnState: function($btns, state){
            // target buttons to have values in 'data-progress-text' & 'data-active-text' attributes
            $btns.each(function(i, btn){
                var $btn = $(btn);
                var progressText = $btn.data('progressText') || $btn.val();
                var activeText   = $btn.data('activeText')   || $btn.val();
                if(state === 'inprogress') { $btn.addClass('disabled').val(progressText); }
                else if(state === 'done')  { $btn.removeClass('disabled').val(activeText); }
            });
        },

        //  Converts an array (this.onboardingRequesterGroups) to an object
        getOnboardingRequesterGroups: function(){
            var checkListItemsGroupsArray = this.onboardingRequesterGroups;

            // Transforming Employee onboarding groups to an object to avoid traversal for each item
            var groupObj = checkListItemsGroupsArray.reduceRight(function(obj, item) {
                obj[item.group.id] = item.group;
                return obj;
            }, {});

            return groupObj;
        },

        // this function gets the field type id and gives the respective ficon name
        getFieldTypeIcon: function(type, field_attr){
            var fieldText = field_attr ? field_attr : this.custom_field_type_map[type].replace("custom_","");
            return this.custom_fields_type_icon_mapper[fieldText];
        },

        detachEvents: function() {
            $(window).off(this.eventNamespace);
            $(document).off(this.eventNamespace);
            this.$bodyContainer.off(this.eventNamespace);
            this.$container.off(this.eventNamespace);
            this.$checkListItems.off(this.eventNamespace);
            this.$bodyContainer.off(this.eventNamespace);
            $("#empdisable_confirm").off(this.eventNamespace);
        }

    }; //-- end of prototype

    /**
     * FieldItemTemplate
     * @constructor
     */
    function FieldItemTemplate(options) {
        HBSComponent.apply(this, arguments);
    }
    ItilUtil.inherits(FieldItemTemplate, HBSComponent);

    /**
     * Component : OnboardingChecklistItemsList (for rendering all the checklist items)
     * @constructor
     */
    function OnboardingChecklistItemsList(options) {
        HBSComponent.apply(this, arguments);
        this.$el
            .off('click', '.remove-checklist-item', options.onDelete)
            .on('click','.remove-checklist-item', options.onDelete);

        this.$el
            .off('click', '.right', options.onShow)
            .on('click','.right', options.onShow);

        this.$el
            .off('click', '.create-checklist-item', options.onCreate)
            .on('click','.create-checklist-item', options.onCreate);
    }
    ItilUtil.inherits(OnboardingChecklistItemsList, HBSComponent);

    /**
     * Component : OnboardingCheckListSidePane
     *
     * options: {Object} - a particular checklist item details (opens the side pane when a particular checklist item is
     * clicked or create child ticket is clicked)
     * @constructor
     */
    function OnboardingCheckListSidePane(options){
        var self = this;
        HBSComponent.apply(this, arguments);

        var template = options.data.response.template;
        if(template && template.employee_onboarding_template.template_data.custom_data){
            var value = options.data.response.template.employee_onboarding_template.template_data.custom_data.group_id;
            this.$el.find('.checklistItem-groups').select2().val(value).trigger("change");
        } else{
            this.$el.find('.checklistItem-groups').select2();
        }

        this.$el.find('#checklist-item-associate')
            .off('click', options.associateFieldsItems)
            .on('click', options.associateFieldsItems);

        this.$el.find('.back')
            .off('click', options.returnToPreviousSection)
            .on('click', options.returnToPreviousSection);

        this.$el.find('.checklist-associate-fields-items')
            .off('click', options.openChecklistFieldsOrItemsSidePane)
            .on('click', options.openChecklistFieldsOrItemsSidePane);

        this.$el.find('#checklist-item-save')
            .off('click', options.saveCheckListItem)
            .on('click', options.saveCheckListItem);

        this.$el.find('#checklistItemName')
            .off('keyup', options.validateTitle)
            .on('keyup', options.validateTitle);

        this.$el.find('#checklistItemName')
            .off('focus input change cut copy paste ', options.onTitleChange)
            .on('focus input change cut copy paste', options.onTitleChange);

        this.$el.find('#checklistItemName')
            .off('blur', options.onTitleBlur)
            .on('blur', options.onTitleBlur);

        jQuery('.link_placeholder').on('click', function(){
            jQuery('#place-dialog').show();
            $checklistinput = jQuery("#checklistItemName");

            $checklistinput.focus();
            jQuery('body').find('#place-dialog').draggable({
                cancel : '.placeholder-list',
                appendTo: 'body'
            });
        });

        this.getItemId = function() {
            var templateId = template && template.employee_onboarding_template.id;
            if(templateId) { return template.employee_onboarding_template.id; }
        };
        this.getTitle = function() { return self.$el.find('#checklistItemName').val(); };
        this.getGroup = function() { return self.$el.find('#checklistItemGroup').val(); }
    }
    ItilUtil.inherits(OnboardingCheckListSidePane, HBSComponent);

        jQuery(document).ready(function($) {
            //placeholder
            jQuery('body').on('click', '#placeholder-list-1 button, .placeholder-list a.ph-btn', function (ev) {
                preventDefault(ev);
                if (jQuery(this).parent().hasClass('ph-more-less')) {
                    return false;
                }
                if (active_email_body) {
                    var placeHolderText = jQuery(this).data("placeholder");
                    if (active_email_body.hasClass("desc_info") || active_email_body.hasClass("ca_content_body")) {
                        active_email_body.data('redactor').insertOnCursorPosition('inserthtml', placeHolderText);
                    } else if (active_email_body.hasClass("paragraph-redactor")) {
                        active_email_body.data('redactor').insertOnCursorPosition('inserthtml', placeHolderText);
                    } else {
                        insertTextAtCursor(active_email_body.get(0), placeHolderText);
                    }
                    var editor = active_email_body.data("CodeMirrorInstance");
                    if (editor) {
                        editor.replaceRange(placeHolderText, editor.getCursor());
                    }
                }
            });
            jQuery('body').on('click', '#placeholder_close', function () {
                jQuery('#place-dialog').hide();
            });
        });
    /**
     * Component : Onboarding Sticky Header
     * @constructor
     */
    function OnboardingStickyHeader(options) {
        HBSComponent.apply(this, arguments);
        window.sticky = new SetupSticky();
    }
    ItilUtil.inherits(OnboardingStickyHeader, HBSComponent);

    /**
     * Component : OnboardingHelpPane
     * @constructor
     */
    function OnboardingHelpPane(options) {
        HBSComponent.apply(this, arguments);
        // TODO: Update content dynamically based on active tab if needed
    }
    ItilUtil.inherits(OnboardingHelpPane, HBSComponent);

})(window.jQuery);
