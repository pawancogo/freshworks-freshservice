var CONDITION_OPERATORS = {
    text: [
        "is",
        "is_not",
        "contains",
        "does_not_contain",
        "starts_with",
        "ends_with",
        "is_empty",
        "is_not_empty",
    ],
    paragraph: [
        "is",
        "is_not",
        "contains",
        "does_not_contain",
        "starts_with",
        "ends_with",
    ],
    choicelist: [
        "is",
        "is_not",
        "includes",
        "does_not_include",
        "is_empty",
        "is_not_empty",
    ],
    nestedlist: [
        "is",
        "is_not",
        "includes",
        "does_not_include",
        "is_empty",
        "is_not_empty",
    ],
    numeric: [
        "is",
        "is_not",
        "greater_than",
        "less_than",
        "greater_than_or_eql",
        "less_than_or_eql",
        "is_empty",
        "is_not_empty",
    ],
    date: ["is_in_the_range"],
    checkbox: ["is"],
    multiselect_choicelist: [
        "includes",
        "does_not_include",
        "is_empty",
        "is_not_empty",
    ],
    ws_operator_list: ["includes", "does_not_include"],
};

var SEARCHABLE_FIELDS = {
    ticket: [
        "agent",
        "department_id",
        "department_ids",
        "requester_id",
        "responder_id",
        "requested_parent_catalog_item",
        "requested_parent_catalog_category",
    ],
    change: [
        "agent",
        "department_id",
        "department_ids",
        "requester_id",
        "requesters",
        "assets",
        "agents",
        "departments",
        "all_users",
        "locations"
    ],
    problem: [
        "department_id"
    ],
};

var LOOKUP_FIELD_TYPES = ["custom_lookup_bigint", "custom_multi_lookup", "custom_lookup"];

var BUSINESS_DAYS = {
    monday: 1,
    tuesday: 2,
    wednesday: 3,
    thursday: 4,
    friday: 5,
    saturday: 6,
    sunday: 0,
};

window.bhPolicyConfig = {
        policyList: {},
        bhList: null,
        selectedModule: "ticket",
        conditionDataSource: [],
        metaData: null,
        hasNext: {},
        policyPage: { ticket: 1, change: 1, problem: 1 },
        esmPolicyPage: {},
        esmPolicyCount: {},
        policyMeta: {},
        lookupFields: {},
        isMSP: window.account_attributes.mode === 'msp',
        createFormBreadCrumbs: function(selectedPolicy) {
            var formTitle = selectedPolicy ? I18n.t("js_translations.business_hrs_policy.edit_form_title") : I18n.t("js_translations.business_hrs_policy.new_form_title");
            
            var breadCrumbs = '<div class="breadcrumb-item">' +
                    '<a class="bh-breadcrumb" href="#">' + I18n.t("js_translations.business_hrs_policy.title") + '</a>' +
                '</div>' +
                '<i class="ficon-arrow-right delimiter"></i>' +
                '<div class="breadcrumb-item">' +
                    '<span>' + formTitle + '</span>' +
                '</div>';
            
            var $headerMenu = jQuery('.header-opt-menu');
            if ($headerMenu.find('.breadcrumb-item').length > 0) {
                var firstBreadcrumb = $headerMenu.find('.breadcrumb-item').first()[0].outerHTML;
                $headerMenu.html(firstBreadcrumb + '<i class="ficon-arrow-right delimiter"></i>' + breadCrumbs);
            } else {
                $headerMenu.html(breadCrumbs);
            }
            
        },
        
        listActionEvents: function() {
            var self = this;
            jQuery(".item-actions button.delete-btn").on(
                "click",
                function (e) {
                    jQuery('.twipsy :visible').hide();
                    taskRowId = jQuery(e.target)
                        .parents("tr")
                        .data("row-id");
                    privateApiAjax({
                        url:
                            API_V2_PATH +
                            ESM_UTILS.url_generator(
                                self.metaData.current_workspace_id,
                                "/business_hour_policies/" + taskRowId
                            ),
                        type: "delete",
                        success: jQuery.proxy(function () {
                            var policyName;
                            var multiWs = self.metaData.is_multi_workspace_mode && !self.metaData.is_global_workspace;
                            var policyList = multiWs ? self.policyList[self.selectedModule][self.metaData.current_workspace_id]
                                : self.policyList[self.selectedModule];
                            var modifiedList = policyList.filter(
                                function(policy){
                                    if (policy.id !== taskRowId) {
                                        return true;
                                    } else {
                                        policyName = policy.name;
                                        return false;
                                    }
                                }
                            );
                            if (multiWs) {
                                self.policyList[self.selectedModule][
                                    self.metaData.current_workspace_id
                                ] = modifiedList;
                                self.esmPolicyCount[self.selectedModule][self.metaData.current_workspace_id]--;
                            } else {
                                self.policyList[self.selectedModule] =
                                    modifiedList;
                            }
                            ItilUtil.showToastr(
                                I18n.t(
                                    "js_translations.business_hrs_policy.policy_deleted",
                                    {
                                        policy: escapeHtml(policyName),
                                    }
                                ),
                                "success"
                            );
                            self.paintListPage(
                                self.policyList[self.selectedModule]
                            );
                        }, this),
                        error: self.errorHandler,
                    });
                }
            );
            
            jQuery(".item-actions .edit-btn").on("click", function (e) {
                jQuery('.twipsy :visible').hide();
                var taskRowId = jQuery(e.target)
                    .parents("tr")
                    .data("row-id");
                
                window.history.pushState({}, document.title, window.location.pathname + '?edit_policy=' + taskRowId);

                jQuery(".list-page .bh-tabs").hide();
                self.getSelectedPolicy(taskRowId);
            });
        },
        attachFormEvents: function (selectedPolicy) {
            var self = this;

			jQuery("#bh-policy .row-fluid .business_hrs").on("change", function (e) {
					jQuery(".view-bh").show();
				}
			);

            jQuery("#bh-policy #add-desc").on("click", function (e) {
                e.preventDefault();
                jQuery(e.target).hide();
                jQuery("#bh-policy-desc").show();
            });

            jQuery("#bh-policy").submit(function (e) {
                e.preventDefault();
                e.stopImmediatePropagation();
                var validForm = jQuery(this).valid();
                var isBHSelected = jQuery("#business_hr").valid();

                jQuery("#bh_condition_error .fs-banner").remove();

                var conditionData = jQuery(
                    "#bh_policy_filter"
                ).conditionFilter({
                    get_data: true,
                    fieldsJSON: self.conditionDataSource,
                    meta_data: this.lookupFields
                });
                
                if(jQuery('.filter-error').length > 0){
                    return;
                }

                if (conditionData && conditionData.length > 50) {
                    jQuery("#bh_condition_error").fsBanner({
                        content: I18n.t(
                            "js_translations.business_hrs_policy.condition_limit_err",
                            { count: conditionData.length - 50 }
                        ),
                        canClose: false,
                        type: "error",
                        multiple: false,
                    });
                } else if (validForm && isBHSelected) {
                    var type = jQuery("#condition_choicelist :checked").val();
                    
                    var formattedCond = conditionData && conditionData.map(function(condition){
                                        var condObj = {
                                            name: condition.name,
                                            operator: condition.operator,
                                            value: condition.value,
                                            evaluate_on: condition.parent_name,
                                        };
                                        if(LOOKUP_FIELD_TYPES.includes(condition.field_type)) {
                                            var getter = (condition.field_type == 'custom_lookup') ? 'lookup_fields' : 'multi_select_fields';
                                          condObj = jQuery.extend(condObj, { getter: getter, column_name : condition.column_name, data_source : condition.data_source, field_type : condition.field_type });
                                        } else if (condition.field_type == 'custom_multi_select_dropdown') {
                                            condObj = jQuery.extend(condObj, {
                                                getter: 'multi_select_fields',
                                                column_name: condition.column_name,
                                                field_type: condition.field_type
                                            });
                                        }
                                        return condObj;
                                    });
                  
                  	var conditions = {};
                    conditions[type] = formattedCond || [];
                      
                    var payload = {
                        name: jQuery("#bh-policy-name").val(),
                        description: jQuery("#policy-desc").val(),
                        module_type: self.selectedModule,
                        data: {
                            conditions: conditions
                        },
                        business_calendar_id: Number(
                            jQuery(
                                "#bh-policy .row-fluid .business_hrs :selected"
                            ).val()
                        ),
                    };

                    var req = {
                        url:
                            API_V2_PATH +
                            ESM_UTILS.url_generator(
                                self.metaData.current_workspace_id,
                                "/business_hour_policies".concat(
                                    selectedPolicy ? "/" + selectedPolicy.id : ""
                                )
                            ),
                        type: selectedPolicy ? "PUT" : "POST",
                        data: ItilUtil.jsonStringifyWrapper(payload),
                        success: jQuery.proxy(function () {
                            jQuery(".list-page .bh-tabs").show();
                            ItilUtil.showToastr(
                                I18n.t(
                                    "js_translations.business_hrs_policy.".concat(
                                        selectedPolicy ? "policy_updated" : "policy_created"
                                    ),
                                    {
                                        policy: escapeHtml(payload.name),
                                    }
                                ),
                                "success"
                            );
                            self.policyList[self.selectedModule] = null;
                            self.loadListItems();
                        }, this),
                        error: self.errorHandler,
                    };

                    privateApiAjax(req);
                }
            });

            jQuery(".bh-policy-form .form-action-buttons .bh-policy-cancel, .header-opt-menu .bh-breadcrumb").on(
                "click",
                function (e) {
                    e.preventDefault();
                    self.loadListItems();
                    jQuery(".list-page .bh-tabs").show();
                }
            );

            jQuery(".bh-policy-form .form-action-buttons .bh-policy-save").on(
                "click",
                function (e) {
                    jQuery("#bh-policy").submit();
                }
            );

            jQuery(".bh-policy-form .view-bh").on("click", function (e) {
                e.preventDefault();

                var selectedBHId = Number(
                    jQuery(
                        "#bh-policy .row-fluid .business_hrs :selected"
                    ).val()
                );

                var modal = HBSUtils.getTemplate("components/hbs_modal")({
                    modal_id: "bh-policy-slider",
                    modal_title: "Business Hours",
                    modal_body_content: HBSUtils.getTemplate("loading"),
                    showBackdrop: true,
                    classes: "side-modal",
                    footer_class: "hide",
                    body_class: "view-bh-slider-body",
                });
				
                jQuery("#wrap").append(modal);
				
				var slider = jQuery("#bh-policy-slider");
				
				function closeSlider() {
                    slider.removeClass("in");
                    slider.remove();
                    jQuery(".modal-backdrop").remove();
                }
				
                slider.removeClass("hide");
				slider.fadeIn(100);
                slider.addClass("in");
				
				

                jQuery("#bh-policy-slider .modal-header .close").on(
                    "click",
                    function (e) {
                        e.preventDefault();
                        closeSlider();
                    }
                );

                privateApiAjax({
                    url:
                        API_V2_PATH +
                        ESM_UTILS.url_generator(
                            self.metaData.current_workspace_id,
                            "/business_hours/" + selectedBHId
                        ),
                    type: "get",
                    success: function (response) {
                        self.showBHModal(response.business_hours);
                    },
                    error: function (resp) {
                        self.errorHandler();
                        closeSlider();
                    },
                });
            });

            window.onbeforeunload = function() {
                var locationArr = window.location.pathname.split("/");
                var module = locationArr[locationArr.length - 1];
                
                if(module === 'business_calendars') {
                    return true;
                }
            };
        },
        attachListPageEvents: function (reorder) {
            var self = this;

            jQuery(".module-tabs").on("click", "li", function (e) {
                dataModule = jQuery(e.currentTarget).attr("data-module");
                self.selectedModule = dataModule;
                self.loadListItems();
            });

            window.onbeforeunload = function(){
              return undefined;
            }; 

            jQuery(".view-more-policy").on("click", function (e) {
                jQuery(e.target).hide();
                var isReorder = jQuery(e.target).data("reorder");
                var ws = jQuery(e.target).data("ws");
                var wsId =
                    ws === "global" ? 1 : self.metaData.current_workspace_id;
                var wsLoaderClass = ws ? "." + ws : "";
                jQuery(".loader-container" + wsLoaderClass).removeClass("hide");
                self.loadMorePolicies.call(self, isReorder, wsId);
            });

            if (reorder) {
                jQuery(".bh-policy-reorder .reorder-cancel").on(
                    "click",
                    function () {
                        self.paintListPage(
                            self.policyList[self.selectedModule]
                        );
                    }
                );

                jQuery(".bh-policy-reorder .reorder-save").on(
                    "click",
                    function (e) {
                        var reorderlist = {};
                        jQuery.each(
                            jQuery(".sortable-list li"),
                            function (index, item) {
                                itemId = jQuery(item).data("item-id");
                                reorderlist[itemId] = index + 1;
                            }
                        );
                        privateApiAjax({
                            url:
                                API_V2_PATH +
                                ESM_UTILS.url_generator(
                                    self.metaData.current_workspace_id,
                                    "/business_hour_policies/reorder"
                                ),
                            type: "PUT",
                            data: ItilUtil.protoJSONStringify({
                                module_type: self.selectedModule,
                              	reorderlist: reorderlist,
                            }),
                            success: jQuery.proxy(function () {
                                self.policyList[self.selectedModule] = null;
                                self.loadListItems();
                            }, this),
                            error: self.errorHandler,
                        });
                    }
                );
            } else {
                jQuery("#bh_policy_sort_cancel").on("click", function () {
                    jQuery(".bh-policy-new-btn").show();
                });

                jQuery("#bh_policy_reorder_button").on("click", function (e) {
                    jQuery(".bh-policy-new-btn").hide();
                    self.paintListPage(
                        self.policyList[self.selectedModule],
                        true
                    );
                    jQuery(".sortable-list").sortable({
                        containment: "parent",
                        tolerance: "pointer",
                        items: "li",
                    });
                });
                
                jQuery("#new_policy_types a").on("click", function (e) {
                    var moduleName = jQuery(e.target).data("module");
                    self.selectedModule = moduleName;
                    window.history.pushState({}, document.title, window.location.pathname + '?add_policy=' + moduleName);
                    jQuery(".list-page .bh-tabs").hide();
                    self.loadFormItems();
                });

                self.listActionEvents();

                if (self.metaData.is_multi_workspace_mode) {
                    ESM_UTILS.toggleList(
                        ".bh-policies-table tr.toggle-workspace-list",
                        ".bh-policies-table"
                    );
                    jQuery(".bh-policies-table tr.toggle-workspace-list").on(
                        "click",
                        function (e) {
                            jQuery(e.target)
                                .parents(".ws-table-wrp")
                                .children(".view-more-policy")
                                .toggleClass("hide");
                        }
                    );
                }
            }
        },
        errorHandler: function (resp) {
            if (resp.status === 404) {
                ItilUtil.handleCommonAjaxErrorsHbs(resp.status);
            }
            var respText = jQuery.parseJSON(resp.responseText);
            var toastMsg;
            if (respText.errors) {
                toastMsg = respText.errors[0].message;
            } else {
                toastMsg = respText.message;
            }
            ItilUtil.showToastr(escapeHtml(toastMsg), "error");
        },
        getPolicies: function (policies) {
            var policiesByWs = {};
            policies.forEach(function(policy){
                (policiesByWs[policy.workspace_id] =
                    policiesByWs[policy.workspace_id] || []).push(policy);
            });
            return policiesByWs;
        },
        showBHModal: function (selectedBH) {
            var holidayData = selectedBH.list_of_holidays.map(function (holiday) {
                var day = I18n.t('js_translations.datepicker.abbr_months')[parseInt(holiday.holiday_date.substring(2, 4)) - 1] + " " + holiday.holiday_date.substring(5);
                return [day, holiday.holiday_name];
            });
            var template = HBSUtils.getTemplate("bh_policies/bh_details")({
                bh: selectedBH,
                businessDaysMap: Object.keys(BUSINESS_DAYS).reduce(function (ac, i) {
                    ac[i] = I18n.t("js_translations.days")[BUSINESS_DAYS[i]];
                    return ac;
                }, {}),
                businessDays: Object.keys(BUSINESS_DAYS),
              	holidayData: holidayData,
                timeZoneWithGMT: this.metaData.time_zones_with_gmt[selectedBH.time_zone],
                bhLink: ESM_UTILS.url_generator(
                    this.metaData.current_workspace_id,
                    "/admin/business_calendars/" + selectedBH.id + "/edit"
                ),
            });
            jQuery(".modal-body").html(template);
        },
        paintListPage: function (policies, reorder) {
            var showMultiWs = this.metaData.is_multi_workspace_mode &&
                !this.metaData.is_global_workspace &&
                Object.keys(policies).length;

            var bhPolicy = jQuery(".business-hrs-policy-list-page");
            var template = HBSUtils.getTemplate("bh_policies/index")({
                policies: policies,
                isMspMode: window.account_attributes.mode === 'msp',
                moduleName: this.selectedModule,
              	reorder: reorder,
                metaData: this.metaData,
              	showMultiWs: showMultiWs,
                showReorderBtn: Boolean(
                    showMultiWs && policies[this.metaData.current_workspace_id] ? policies[this.metaData.current_workspace_id].length > 1
                        : policies.length > 1
                ),
                hasNext: this.hasNext[this.selectedModule],
                policyCount: this.esmPolicyCount[this.selectedModule],
            });
            bhPolicy.html(template);
            this.attachListPageEvents(reorder);
        },
        paintFormPage: function (selectedPolicy) {
            var savedCondition =
                selectedPolicy &&
                (selectedPolicy.data.conditions.all ||
                    selectedPolicy.data.conditions.any);
            var formattedCond =
                savedCondition &&
                savedCondition.map(function(condition){
                  return {
                    name: condition.name,
                    operator: condition.operator,
                    value: condition.value,
                    parent_name: condition.evaluate_on,
                  };
                });

            var bhPolicy = jQuery(".business-hrs-policy-list-page");
            var template = HBSUtils.getTemplate("bh_policies/form")({
                bhList: this.bhList,
                policy: selectedPolicy,
            });
            bhPolicy.html(template);
            this.attachFormEvents(selectedPolicy);
            this.loadConditionData(formattedCond);

            if (selectedPolicy) {
                jQuery("#business_hr").val(selectedPolicy.business_calendar_id);
                jQuery(".view-bh").show();

                if (selectedPolicy.data.conditions.any) {
                    jQuery("#any_radio").attr("checked", "checked");
                } else {
                    jQuery("#all_radio").attr("checked", "checked");
                }
            }
        },
        renderConditionWidget: function (data, savedCondition) {                
            var searchableFields = SEARCHABLE_FIELDS[this.selectedModule];
            metaData = Object.assign({}, this.policyMeta);
            metaData.lookupFields = this.lookupFields;
            metaData.current_workspace_id = this.metaData.current_workspace_id
		    var allSearchableFields = (this.isMSP ? ItilUtil.MSP_SEARCHABLE_FIELDS : searchableFields).concat(Object.keys(this.lookupFields));
            jQuery("#bh_policy_filter").replaceWith(
                '<div id="bh_policy_filter"></div>'
            );
            var currentWorksaceId = this.metaData.current_workspace_id;
            jQuery("#bh_policy_filter").conditionFilter({
                fieldsJSON: data,
                no_value_ops_list: ["is_empty", "is_not_empty"],
                add_new_label: I18n.t(
                    "js_translations.business_rules.add_condition"
                ),
                ops_list: CONDITION_OPERATORS,
                set_data: savedCondition || [],
                searchable_fields: allSearchableFields,
                search_urls: this.isMSP ? ItilUtil.getMspSearchUrls(currentWorksaceId) : {
                    agent: "/search/autocomplete/agents?q=",
                    department_id: "/search/autocomplete/departments?q=",
                    department_ids: "/search/autocomplete/departments?q=",
                    reporting_manager_id: "/search/autocomplete/requesters?q=",
                    requester_id: "/search/autocomplete/requesters?q=",
                    responder_id: "/search/autocomplete/itil_agents?q=",
                    requested_parent_catalog_item: "/search/autocomplete/catalog_items?q=",
                    requested_parent_catalog_category: "/search/autocomplete/catalog_item_categories?q=",
                },
                constructOptionsWithModuleInfo: this.isMSP ? ItilUtil.constructOptionsWithClientInfo : null,
                getModuleStatusAndName: this.isMSP ? ItilUtil.getclientStatusAndName : null,
                generateCustomLabelForSavedConditions: this.isMSP ? ItilUtil.handleDeactivatedClient : null,
                globalWorkspaceId: globalWorkspaceId,
                isMspModule: this.isMSP ? true : false,
                showFullTextForSelectedPill: this.isMSP ? true : false,
                removeIdsSuffix: true,
                allowEmptyRhs: this.isMSP,
                meta_data: metaData,
                lookup_fields: LOOKUP_FIELD_TYPES
            });
        },
        loadConditionData: function (savedCondition) {
            privateApiAjax({
                url:
                    API_V2_PATH +
                    ESM_UTILS.url_generator(
                        this.metaData.current_workspace_id,
                        "/business_hour_policies/filter_component_source_data?modules[]=" +
                            this.selectedModule
                    ),
                type: "get",
                success: jQuery.proxy(function (response) {
                    this.conditionDataSource = response;
                    this.lookupFields = _.find(response, (function(obj) {
                        return obj.name == this.selectedModule;
                    }).bind(this)).lookup_fields || {};
                    this.renderConditionWidget(response, savedCondition);
                }, this),
                error: this.errorHandler,
            });
        },
        loadListItems: function () {
            if(window.location.href.indexOf('?edit_policy=') > -1 || window.location.href.indexOf('?add_policy=') > -1) {
                window.history.replaceState({}, document.title, window.location.pathname);
                jQuery(".list-page .bh-tabs").removeClass('hide-bh-tabs');
            }
            var $headerMenu = jQuery('.header-opt-menu');
            if ($headerMenu.find('.breadcrumb-item').length > 0) {
                var firstBreadcrumb = $headerMenu.find('.breadcrumb-item').first()[0].outerHTML;
                var listPageBreadcrumb = firstBreadcrumb + 
                    '<i class="ficon-arrow-right delimiter"></i>' +
                    '<div class="breadcrumb-item">' +
                        '<span>' + I18n.t('js_translations.business_hrs_policy.title') + '</span>' +
                    '</div>';
                $headerMenu.html(listPageBreadcrumb);
            }
            this.policyPage[this.selectedModule] = 1;
            this.esmPolicyPage[this.selectedModule] = {
                1: 1,
            };
          	this.esmPolicyPage[this.selectedModule][this.metaData.current_workspace_id] = 1;
            if (!this.policyList[this.selectedModule]) {
                var pendingReq = 1;
                var policyResArr = [];
                                
                privateApiAjax({
                    url:
                        API_V2_PATH +
                        ESM_UTILS.url_generator(
                            this.metaData.current_workspace_id,
                            "/business_hour_policies?module_type=" +
                                this.selectedModule +
                                "&total_entries=true"
                        ),
                    type: "get",
                    success: jQuery.proxy(function (response) {
                        handleResponse.call(this, response);
                    }, this),
                    error: this.errorHandler,
                });
                if (
                    this.metaData.is_multi_workspace_mode &&
                    this.metaData.current_workspace_id !== "1"
                ) {
                    pendingReq++;
                        privateApiAjax({
                            url:
                                API_V2_PATH +
                                "/business_hour_policies?module_type=" +
                                this.selectedModule +
                                "&total_entries=true&view=global",
                            type: "get",
                            success: jQuery.proxy(function (response) {
                                handleResponse.call(this, response);
                            }, this),
                            error: this.errorHandler,
                        });
                }
                
                function handleResponse(response) {
                    policyResArr.push(response);
                    pendingReq--;
                    if(pendingReq === 0) {
                        formatPolicyResponse.call(this);
                    }
                }
                
                function formatPolicyResponse() {
                    if (policyResArr.length > 1) {
                        var multiWsPolicy = {};
                        var displayPolicy = {};
                        this.hasNext[this.selectedModule] = {};
                        this.esmPolicyCount[this.selectedModule] = {};
                        policyResArr.forEach(jQuery.proxy(function(wsRes){
                            if (
                                wsRes.business_calendar_policies.length > 0
                            ) {
                                var workspaceId =
                                    wsRes.business_calendar_policies[0]
                                        .workspace_id + "";
                                multiWsPolicy[workspaceId] =
                                    wsRes.business_calendar_policies;
                                displayPolicy[workspaceId] =
                                    wsRes.business_calendar_policies.slice(
                                        0,
                                        10
                                    );
                                this.hasNext[this.selectedModule][
                                    workspaceId
                                ] =
                                    wsRes.business_calendar_policies
                                        .length > 10 || wsRes.meta.has_next;
                                this.esmPolicyCount[this.selectedModule][workspaceId] =
                                    wsRes.meta.total_entries;
                            }
                        }, this));
                        this.policyList[this.selectedModule] =
                            multiWsPolicy;
                        this.paintListPage(displayPolicy);
                    } else {
                        this.policyList[this.selectedModule] =
                            policyResArr[0].business_calendar_policies || [];
                        this.hasNext[this.selectedModule] =
                            policyResArr[0].meta.has_next;
                        this.paintListPage(
                            this.policyList[this.selectedModule]
                        );
                    }
                }
                
            } else {
                this.paintListPage(this.policyList[this.selectedModule]);
            }
        },
        loadFormItems: function (selectedPolicy) {
            this.createFormBreadCrumbs(selectedPolicy);
            privateApiAjax({
                url:
                    API_V2_PATH +
                    ESM_UTILS.url_generator(
                        this.metaData.current_workspace_id,
                        "/business_hours/all_calendars"
                    ),
                type: "get",
                success: jQuery.proxy(function (response) {
                    this.bhList = response.business_hours;
                    this.paintFormPage(selectedPolicy);
                }, this),
                error: this.errorHandler,
            });
        },
        loadMorePolicies: function (isReorder, wsId) {
            var page;
            if (this.metaData.is_multi_workspace_mode) {
                page = ++this.esmPolicyPage[this.selectedModule][wsId];
            } else {
                page = ++this.policyPage[this.selectedModule];
            }
            privateApiAjax({
                url:
                    API_V2_PATH +
                    ESM_UTILS.url_generator(
                        wsId,
                        "/business_hour_policies?module_type=" +
                            this.selectedModule +
                            "&page=" +
                            page
                    ),
                type: "get",
                success: jQuery.proxy(function (response) {
                    if (isReorder) {
                        var html = "";
                        response.business_calendar_policies.forEach(
                            function(policy){
                                html +=
                                    "<li data-item-id=" +
                                    "'" +
                                    policy.id +
                                    "'" +
                                    "class='reorder-row'><span class='ficon-rearrange'></span><span class='reorder-name'>" +
                                    policy.name +
                                    "</span></li>";
                            }
                        );
                        jQuery(".sortable-list").append(html);
                        
                        if (response.meta.has_next) {
                            var btnClass = this.metaData.is_multi_workspace_mode && !this.metaData.is_global_workspace ? ".local-ws.view-more-policy" : ".view-more-policy"
                            jQuery(btnClass).show();
                        }
                    } else {
                        if (
                            this.metaData.is_multi_workspace_mode &&
                            !this.metaData.is_global_workspace
                        ) {
                            var updatedPolicies;
                            if(page > 2) {
                                updatedPolicies = response.business_calendar_policies;
                            }
                            else {
                                // we show the remaining policies loaded from page 1 and the policies of page 2 on load of page 2
                                var remainingPolicies = this.policyList[this.selectedModule][wsId].slice(10, this.policyList[this.selectedModule][wsId].length);
                                updatedPolicies = remainingPolicies.concat(response.business_calendar_policies);
                            }
                            var template = HBSUtils.getTemplate(
                                "bh_policies/pagination_list"
                            )({
                                policies: updatedPolicies,
                                showActions:
                                    wsId === this.metaData.current_workspace_id,
                            });
                            if (wsId === this.metaData.current_workspace_id) {
                                jQuery(
                                    ".bh-policies-table.local-ws-table"
                                ).append(template);
                                this.listActionEvents();
                                if (response.meta.has_next) {
                                    jQuery(".local-ws.view-more-policy").show();
                                }
                            } else {
                                jQuery(
                                    ".bh-policies-table.global-ws-table"
                                ).append(template);
                                if (response.meta.has_next) {
                                    jQuery(
                                        ".global-ws.view-more-policy"
                                    ).show();
                                }
                            }
                        } else {
                            var template = HBSUtils.getTemplate(
                                "bh_policies/pagination_list"
                            )({
                                policies: response.business_calendar_policies,
                                showActions: true,
                            });
                            jQuery(".bh-policies-table").append(template);
                            this.listActionEvents();
                            if (response.meta.has_next) {
                                jQuery(".view-more-policy").show();
                            }
                        }
                    }
                    
                    if ( 
                        this.metaData.is_multi_workspace_mode &&
                        !this.metaData.is_global_workspace
                    ) {
                        this.policyList[this.selectedModule][wsId] = 
                        this.policyList[this.selectedModule][wsId].concat(
                            response.business_calendar_policies || []
                        );
                        this.hasNext[this.selectedModule][wsId] =
                        response.meta.has_next;
                    }
                    else {
                        this.policyList[this.selectedModule] = 
                        this.policyList[this.selectedModule].concat(
                            response.business_calendar_policies || []
                        );
                        this.hasNext[this.selectedModule] =
                            response.meta.has_next;
                    }
                    
                    jQuery(".loader-container").addClass("hide");
                }, this),
                error: this.errorHandler,
            });
        },
        getSelectedPolicy: function(id) {
            privateApiAjax({
                url:
                    API_V2_PATH +
                    ESM_UTILS.url_generator(
                        this.metaData.current_workspace_id,
                        "/business_hour_policies/" + id
                    ),
                type: "get",
                success: jQuery.proxy(function (response) {
                    var selectedPolicy = response.business_calendar_policy;
                    this.policyMeta = response.meta;
                    this.selectedModule = selectedPolicy.module_type;
                    this.loadFormItems(selectedPolicy);
                }, this),
                error: this.errorHandler,
            });
        },
        load: function (metaData, editId, formModule) {
            jQuery("#Pagearea").css("min-height", "");
            this.metaData = metaData;
            
            if(editId) {
                jQuery(".list-page .bh-tabs").addClass('hide-bh-tabs');
                this.getSelectedPolicy(editId);
            }
            else if(formModule) {
                jQuery(".list-page .bh-tabs").addClass('hide-bh-tabs');
                this.selectedModule = formModule;
                this.loadFormItems();
            }
            else {
                this.loadListItems();
            }
        },
    };