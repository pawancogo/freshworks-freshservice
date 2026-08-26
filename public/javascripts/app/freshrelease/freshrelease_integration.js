var FrIntegrationUtils = {
    doms: {
        currentForm: "createNew",
        frErrorMsg: ".fr-msg-error",
        frHeadNavigationBar: ".fr-head-navigation",
        frLandingPageContainer: ".fr-landing-page-container",
        frExistingAccountContainer: "#fr-existing-account",
        frCreateNewAccountContainer: "#fr-create-new-account",
        frLandingPageContent: "#landing-page",
        frControlBtns: ".fr-controls-buttons",
        frFormBlock: "#form_block",
        frInputContainer: ".freshrelease-input-container",
        frFormContainers: "#fr-existing-account",
        frMangeAccountsContainer: "#fr-manage-accounts-container",
        frAddAgentsContainer: "#fr-add-agents-wrapper",
        frAgentsList: ".fr-agents-list",
        frUnlinkAgent: ".fr-agent .agent-details .ficon-minus-o"
    },
    globals: {
        addedAgentList: [],
        accountAgentsList: [],
        selectedAgentsList: {},
        currentAccountPlan: "",
        PROMISE_TIMEOUT: 10000,
        URL_BASE_PATH: "/api/_/freshrelease/settings/",
        REST_URLS: {
            "createNewAccount": "signup_account",
            "linkAcount": "link_account",
            "unlinkAccount": "unlink_account",
            "addAgent": "add_agents",
            "unlinkAgent": "remove_agents",
            "getAddedAgents": "retrieve_agents",
            "processModels": "process_models"
        },
        frImages: {},
        translations: {},
        frUrl: ""
    }
};

FrIntegrationUtils.init = function(params){
	jQuery(document).ready(function() {
        FrIntegrationUtils.globals.currentAccountPlan = params.currentAccountPlan;
        FrIntegrationUtils.globals.frImages = params.frImages;
        FrIntegrationUtils.globals.translations = params.translations;
		FrIntegrationUtils.renderFRTemplate(params.isFrIntegrationAllowed, params.isFreshreleaseLinked);
        if(params.isFreshreleaseLinked) {
            FrIntegrationUtils.postFrAccountLink(params.linkedDomain, params.agentsList);
        }
        FrIntegrationUtils.unBindActions();
        FrIntegrationUtils.bindActions();
	});
};

FrIntegrationUtils.renderFRTemplate = function(isFrIntegrationAllowed, isFreshreleaseLinked) {
        var templates = HBSUtils.getTemplates('freshrelease/');
        var fr_header_navigation = templates['fr_sticky_navigation'];
        var fr_lower_plan_template = templates['fr_lower_plan'];
        var fr_landing_buttons_template = templates['fr_landing_buttons'];
        var fr_connect_exisiting_template = templates['fr_connect_exisiting'];
        var fr_manage_accounts_template = templates['fr_manage_accounts'];
        var fr_add_agents_template = templates['fr_add_agents'];
        var imageElement = '';

        this.callRenderTemplate(fr_header_navigation, this.doms.frHeadNavigationBar);

        if (isFrIntegrationAllowed) {
            imageElement = '<img src="' + this.globals.frImages["landingPageImage"] +'" /> ';
            this.callRenderTemplate(fr_landing_buttons_template, this.doms.frLandingPageContainer, imageElement);

            imageElement = '<img src="' + this.globals.frImages["frIcon"] +'" /> ';
            this.callRenderTemplate(fr_connect_exisiting_template, this.doms.frExistingAccountContainer, imageElement);

            if(isFreshreleaseLinked) {
                this.callRenderTemplate(fr_manage_accounts_template, this.doms.frMangeAccountsContainer, imageElement);
                this.callRenderTemplate(fr_add_agents_template, this.doms.frAddAgentsContainer, imageElement);
            }
        } 
        else { 
            var renderLocation = isFreshreleaseLinked ? this.doms.frMangeAccountsContainer : this.doms.frLandingPageContainer;
            imageElement = '<img src="' + this.globals.frImages["landingPageImage"] +'" /> ';
            this.callRenderTemplate(fr_lower_plan_template, renderLocation, imageElement);
        }

    }

    FrIntegrationUtils.callRenderTemplate = function(template, container, imageElement, listData) {
        function renderTemplate(options) {
            HBSComponent.apply(this, arguments);
        }
        new renderTemplate({
            el: container,
            compiledTemplateFn: template,
            data: {
                imageData: imageElement,
                listData: listData
            }
        })
    }

    FrIntegrationUtils.unBindActions = function() {
        jQuery(document).off('.freshrelease_events');
    }

    FrIntegrationUtils.bindActions = function() {
        var self = this;

        jQuery(".fr-cancel").on('click.freshrelease_events', function() {
            jQuery(self.doms.frLandingPageContent).show();
            jQuery(self.doms.frControlBtns).hide();
            jQuery(self.doms.frFormBlock).hide();
        })

     	jQuery(".create_new").on('click.freshrelease_events', function() {
            jQuery(self.doms.frLandingPageContent).hide();
            jQuery(self.doms.frFormBlock).show();
            jQuery(self.doms.frExistingAccountContainer).hide();
            jQuery(self.doms.frCreateNewAccountContainer).show();
            var url = self.globals.URL_BASE_PATH + self.globals.REST_URLS["createNewAccount"];
            var accountData = {
                "email": account_attributes.email,
                "product_full_domain": current_account_full_domain.domainName,
                "product_cname": current_account_full_domain.cname,
                "plan": FrIntegrationUtils.globals.currentAccountPlan,
                "name": account_attributes.account_name.replace(/\s+/g, '')
            };
            self.genericAjaxHandler(url, 'POST', ItilUtil.jsonStringifyWrapper(accountData), {})
            .then(
                function(data) {
                    window.open(data.body.freshrelease_url, '_blank');
                    setTimeout(function(){
                       location.reload();
                    }, 1000);
                },
                function(errorResponse) {
                    self.handleError(errorResponse);
                    jQuery(self.doms.frLandingPageContent).show();
                    jQuery(self.doms.frFormBlock).hide();
                }
            );
        });

        jQuery(".link_btn").on('click.freshrelease_events', function(e) {
            e.preventDefault();
            jQuery(self.doms.frControlBtns).show();
            jQuery(self.doms.frLandingPageContent).hide();
            jQuery(self.doms.frFormBlock).show();
            jQuery(self.doms.frCreateNewAccountContainer).hide();
            jQuery(self.doms.frExistingAccountContainer).show();
            jQuery(".submit-btn").html(I18n.t("js_translations.freshrelease.authenticate"));
            self.doms.currentForm = "linkExisting";
        });

        jQuery(".submit-btn").on('click.freshrelease_events', function() {
            if(self.doms.currentForm == "createNew") {
                jQuery(self.doms.frCreateNewAccountContainer).submit();
            }
            else {
                jQuery(self.doms.frExistingAccountContainer).submit();
            }
        });

        jQuery("#fr_unlink_confirm").on("click.freshrelease_events",function(event){
            url = self.globals.URL_BASE_PATH + self.globals.REST_URLS["unlinkAccount"];
            var unlinkBtn = jQuery(this);
            unlinkBtn.attr("disabled", "disabled");
            self.genericAjaxHandler(url, 'POST', {}, {})
            .then(
                function(data) {
                    toastr.success(I18n.t('js_translations.freshrelease.unlink_success_msg'));
                    location.reload();
                },
                function(errorResponse) {
                    self.handleError(errorResponse);
                    unlinkBtn.removeAttr("disabled");
                }
            );
        });

        jQuery(self.doms.frFormContainers).on('submit.freshrelease_events', function(event) {
            event.preventDefault();
            var form = jQuery(this);
            if (form.valid()) {
                var submitBtn = jQuery(".fr-controls-buttons .submit-btn");
                submitBtn.attr("disabled", "disabled");
                var accountData = {
                    "email": account_attributes.email,
                    "product_full_domain": current_account_full_domain.domainName,
                    "product_cname": current_account_full_domain.cname,
                    "plan": FrIntegrationUtils.globals.currentAccountPlan,
                    "subdomain": jQuery("[name=freshrelease-domain-name-link]").val() + ".freshrelease.com",
                    "api_key": jQuery("[name=freshrelease-api-key]").val()
                };
                var url = self.globals.URL_BASE_PATH + self.globals.REST_URLS["linkAcount"];
                self.genericAjaxHandler(url, 'POST', ItilUtil.jsonStringifyWrapper(accountData), {})
                .then(
                    function(data) {
                        toastr.success(I18n.t('js_translations.freshrelease.linked_success_msg'));
                        setTimeout(function(){
                           location.reload();
                        }, 1000);
                    },
                    function(errorResponse) {
                        self.handleError(errorResponse);
                        submitBtn.removeAttr("disabled");
                    }
                );
            }
        });

        jQuery(this.doms.frExistingAccountContainer).validate({
            errorPlacement: function(error, element) {
                error.insertAfter(element.parents(self.doms.frInputContainer));
            }
        });
    }

    FrIntegrationUtils.attachEvents = function() {
        var self = this;
        jQuery(document).off('.fr_manage_account_events');

        jQuery(document).on('click.fr_manage_account_events', self.doms.frUnlinkAgent, function(event) {
            var url = self.globals.URL_BASE_PATH + self.globals.REST_URLS["processModels"];
            var agentEmail = jQuery(this).parents('li.fr-agent').data('agent-email');
            var params = ItilUtil.jsonStringifyWrapper({
                key: "email",
                query: agentEmail,
                model: 'agents',
                operation: 'remove',
                data: [{"email": agentEmail}]
            });
            self.genericAjaxHandler(url, 'POST', params, {})
            .then(
                function(data) {
                    var removedAgent;
                    self.globals.addedAgentList = self.globals.addedAgentList.filter(function(obj) {
                        if(obj.email == agentEmail) {
                            removedAgent = obj;
                        }
                        return obj.email != agentEmail;
                    });
                    self.globals.accountAgentsList.push({
                        "id": removedAgent.id,
                        "text": removedAgent.name,
                        "name": removedAgent.name,
                        "email": removedAgent.email,
                    });
                    self.reloadAgentDropdown();
                    self.renderAddedAgentListTemplate();
                    toastr.success(I18n.t('js_translations.freshrelease.agentRemovedSuccessfully'))
                },
                function(errorResponse) {
                    self.handleError(errorResponse);
                }
            );
        });

        jQuery("#fr-add-agent-btn").on('click.fr_manage_account_events', function() {
            if(!jQuery.isEmptyObject(self.globals.selectedAgentsList)) {
                jQuery(this).addClass('disabled');
                var url = self.globals.URL_BASE_PATH + self.globals.REST_URLS["processModels"];
                var agentListToSend = [];
                var agentDetailsMap = {};
                for(agentId in self.globals.selectedAgentsList) {
                    agentData = self.globals.selectedAgentsList[agentId];
                    agentDetailsMap = {
                        id : agentData.id,
                        email: agentData.email,
                        name: agentData.name
                    }
                    agentListToSend.push(agentDetailsMap);
                };
                var params = {
                    data: agentListToSend,
                    model: 'agents',
                    operation: 'add',
                }
                self.genericAjaxHandler(url, 'POST', ItilUtil.jsonStringifyWrapper(params), {})
                .then(
                    function(data) {
                        jQuery("#fr-agent-search").select2("close");
                        jQuery.map(agentListToSend, function(selectedUser){
                            self.globals.addedAgentList.unshift(selectedUser);
                        });
                        self.removeAddedAgentsFromList(agentListToSend);
                        self.renderAddedAgentListTemplate();
                        self.globals.selectedAgentsList = {};
                        toastr.success(I18n.t('js_translations.freshrelease.agentsAddedSuccessfully'))
                    },
                    function(errorResponse) {
                        jQuery("#fr-agent-search").select2("close");
                        self.globals.selectedAgentsList = {};
                        self.handleError(errorResponse);
                    }
                );
            }
        });
    }

    FrIntegrationUtils.formatAgentSearchOption = function(agent, selectedAgentsList) {
        var checkAgent = "";
        if(agent.id in selectedAgentsList) {
            checkAgent = "checked";
        }
        else {
            checkAgent = "";
        }
        return "<div class='select2-result-agent clearfix' id=fr_agent_"+ agent.id +">" + 
                    "<div class='select2-result-agent-checkbox'> <input type='checkbox'" + checkAgent +"/> </div>" +
                    "<div class='select2-result-agent-name'>" + agent.name + "</div>" + 
                    "<div class='select2-result-agent-email'>" + agent.email + "</div>" +
                "</div>";
    }

    FrIntegrationUtils.postFrAccountLink = function(linkedDomain, agentsList) {
        var self = this;
        var linkedDomainUrl = "https://"+linkedDomain;
        var $frAccountLink = jQuery(".fr-account-detail #fr-account-link");
        var url,
            params;

        self.globals.accountAgentsList = agentsList;
        $frAccountLink.attr("href",linkedDomainUrl);
        $frAccountLink.find("#fr-account-name").text(linkedDomain);

        jQuery(".fr-unlink-container").removeClass("hide");
        
        url = self.globals.URL_BASE_PATH + self.globals.REST_URLS["processModels"];
        params = ItilUtil.jsonStringifyWrapper({
            model: "agents",
            operation: "retrieve"
        });
        self.genericAjaxHandler(url, 'POST', params, {})
        .then(
            function(data) {
                self.globals.addedAgentList = data;
                self.prepareAgentSearch();
                self.renderAddedAgentListTemplate();
            },
            function(errorResponse) {
                self.handleError(errorResponse);
            }
        );

        var fr_modal_template_options = {
            modal_id: "fr-delete-modal",
            modal_title: I18n.t('js_translations.freshrelease.unlink_account'),
            cancel_button_class: "btn",
            submit_button_class: "btn btn-primary",
            cancel_button_id: "fr_unlink_cancel",
            submit_button_id: "fr_unlink_confirm",
            cancel_text: I18n.t('js_translations.cancel'),
            submit_text: I18n.t('js_translations.freshrelease.unlink'),
            submit_url : "javascript:void(0);"
        };

        fr_modal_template_options.modal_body_content = jQuery('#unlink_modal_text').html();

        var fr_modal_template = HBSUtils.getTemplate('components/hbs_modal');
        jQuery("body").append(fr_modal_template(fr_modal_template_options));
    }

    FrIntegrationUtils.removeAddedAgentsFromList = function(agentArray) {
        var self = this;
        agentArray.forEach(function(item, index) {
            self.globals.accountAgentsList = _.reject(self.globals.accountAgentsList, function(obj) {
                return obj.email === item.email;
            });
        });

        self.reloadAgentDropdown();
    }

    FrIntegrationUtils.reloadAgentDropdown = function() {
        var self = this;
        jQuery('#fr-agent-search').select2({
            data: self.globals.accountAgentsList,
            dropdownCssClass: 'fr-agent-search-dd',
            formatResult: function(agent) {
                return self.formatAgentSearchOption(agent, self.globals.selectedAgentsList)
            }
        });
    }

    FrIntegrationUtils.renderAddedAgentListTemplate = function() {
        var self = this;
        var fr_added_agents_list_template = HBSUtils.getTemplate('freshrelease/fr_added_agents');
        var imageElement = '<img src="' + this.globals.frImages["emptyDataImg"] +'" /> ';
        self.callRenderTemplate(fr_added_agents_list_template, self.doms.frAgentsList, imageElement, self.globals.addedAgentList);
        self.disableCurrentAgentUnlink();
        self.globals.selectedAgentsList = {};
        jQuery(".fr-agent-empty-text").toggleClass('hide', self.globals.addedAgentList.length != 0);
        self.attachEvents();
    }

    FrIntegrationUtils.disableCurrentAgentUnlink = function(){
        var self = this;
        var agentElements = jQuery(self.doms.frAgentsList).find('.fr-agent');
        var currentAgentElement;
        agentElements.each(function(index){
            if(jQuery(this).attr("data-agent-email") == account_attributes.email){
                currentAgentElement = jQuery(this);
            }
        });
        if(currentAgentElement)
            currentAgentElement.find('.agent-details .ficon-minus-o').addClass('disabled');
    }

    FrIntegrationUtils.prepareAgentSearch = function() {
        var self = this;
        jQuery.map(self.globals.accountAgentsList, function (obj) {
            obj.id = obj.agent.id;
            obj.text = obj.agent.user.name;
            obj.name = obj.agent.user.name;
            obj.email = obj.agent.user.email;
            return obj;
        });
        self.removeAddedAgentsFromList(self.globals.addedAgentList);
        jQuery("#fr-agent-search").select2({
            dropdownCssClass: 'fr-agent-search-dd',
            data: self.globals.accountAgentsList,
            closeOnSelect: false,
            triggerChange: true,
            formatResult: function(agent) {
                return self.formatAgentSearchOption(agent, self.globals.selectedAgentsList)
            },
            escapeMarkup: function(markup) {
                return I18n.t("js_translations.freshrelease.agent_search_placeholder");
            }
        })
        .on("select2-open", function (e) {
            if(! jQuery("#fr-add-agent-btn").length) {
                var $addAgentBtn = '<div class="btn btn-primary disabled" id="fr-add-agent-btn">Add</div>';
                jQuery(".fr-agent-search-dd").append($addAgentBtn);
                self.attachEvents();
            }
        })
        .on("select2-selecting", function(e) {
            e.preventDefault();
            var $currentSelection = jQuery("#fr_agent_"+ e.choice.id ).find(".select2-result-agent-checkbox input");
            var $addAgentBtn = jQuery("#fr-add-agent-btn");
            if($currentSelection.prop("checked") == true) {
                $currentSelection.prop("checked", false).trigger('change');
                if(e.choice && e.choice.id in self.globals.selectedAgentsList) {
                    delete self.globals.selectedAgentsList[e.choice.id];
                    if(jQuery.isEmptyObject(self.globals.selectedAgentsList)) {
                        $addAgentBtn.addClass('disabled');
                    }
                }
            }
            else {
                $currentSelection.prop("checked", true).trigger('change');
                self.globals.selectedAgentsList[e.choice.id] = e.choice;
                if(!jQuery.isEmptyObject(self.globals.selectedAgentsList) && $addAgentBtn.hasClass('disabled')) {
                    $addAgentBtn.removeClass('disabled');
                }
            }
        });
    }

    FrIntegrationUtils.handleError = function(errorResponse) {        
        var errorMessage = this.globals.translations.somethingWentWrong;
        if(errorResponse.responseText){
            var responseText = JSON.parse(errorResponse.responseText);
            if(responseText && responseText.error && responseText.error[0]){
                switch(responseText.error[0].error_code){
                    case 405:
                        if(responseText.error[0].message == 'ModelExtensions::FdSubscription::SubscriptionExtension::RestrictedAccessError')
                            errorMessage = I18n.t("js_translations.freshrelease.plan_expired");
                        break;
                    case 'users_limit_reached':
                        errorMessage = I18n.t("js_translations.freshrelease.users_limit_reached");
                        break;    
                    default:
                        errorMessage = responseText.error[0].message;
                }
            }
        }
        toastr.error(errorMessage);
    }

    FrIntegrationUtils.genericAjaxHandler = function(_url, _type, _data, _header) {
        var self = this;
        var ajaxOpts = {
            url: _url,
            contentType: 'application/json',
            type: (_type || 'GET'),
            data: _data
        };
        ajaxOpts.headers = _header || {};

        return new Promise(function(resolve, reject) {
            ajaxOpts.success = function(data) {
                resolve(data);
            };
            ajaxOpts.error = function(err) {
                reject(err);
            };
            jQuery.ajax(ajaxOpts);
        })
    }
