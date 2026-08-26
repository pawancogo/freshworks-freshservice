    var FcIntegrationUtils = {
        agents:[],
        currentAgent:{}
	}
	
	FcIntegrationUtils.init = function(isFcExist, baseDomain){
		this.baseDomain = baseDomain;
		jQuery(document).ready(function() {
			FcIntegrationUtils.renderFCTemplateByStatus(isFcExist);
			FcIntegrationUtils.bindActions(isFcExist);
		});
	
		jQuery(window).load(function() {
			if (isFcExist != "true") {
				FcIntegrationUtils.prepareSearchAgents();
			}
		});
	};

    FcIntegrationUtils.resetMsgs = function() {
        jQuery('.fc-msg-error').hide()
    };

    FcIntegrationUtils.prepopulateFcAccountDetails = function(data) {
        jQuery(".listpage-caller-img h3").html(DOMPurify.sanitize(data.freshcaller_account.domain_name))
        var prepopulateUsers = data.freshcaller_account.users;
         prepopulateUsers.forEach(function(curAgent) {
                    if(typeof(curAgent.image)=='undefined'){
                       curAgent.avatarLetter = curAgent.value.slice(0, 1).toUpperCase()
                    }   
        });
        jQuery(".fc-unlink-container").removeClass("hide");
        FcIntegrationUtils.agents = prepopulateUsers;
		FcIntegrationUtils.renderAgentBycurrentList();
        var fc_modal_template_options = {
            modal_id: "fc_delete_modal",
            modal_title: I18n.t('js_translations.freshcaller.unlink_account'),
            cancel_button_class: "btn",
            submit_button_class: "btn btn-primary",
            cancel_button_id: "fc_unlink_cancel",
            submit_button_id: "fc_unlink_confirm",
            cancel_text: I18n.t('js_translations.cancel'),
            submit_text: I18n.t('js_translations.freshcaller.unlink'),
            modal_body_content: I18n.t("js_translations.freshcaller.unlink_text",{account_name: data.freshcaller_account.domain_name}),
            submit_url : "javascript:void(0);"
        };
        var fc_modal_template = HBSUtils.getTemplate('components/hbs_modal');
        jQuery("body").append(fc_modal_template(fc_modal_template_options));
        jQuery("#fc_unlink_confirm").off("click").on("click",function(){
            FcIntegrationUtils.resetMsgs();
            FcIntegrationUtils.genericAjaxHandler("/integrations/installed_applications/"+ data.freshcaller_account.id +"/uninstall", 'DELETE', '');
        });
    }
    FcIntegrationUtils.bindActions = function() {
            jQuery(".submitbtn").on('click', function() {
                jQuery("#existing_account").submit();
            })

            jQuery(".subtextscontainer a,.purchase_licence").off('click').on('click', function() {
                FcIntegrationUtils.genericAjaxHandler("/api/_/channel/phone/settings/redirect_to_fc", 'GET', 'redirect_to_fc', '')
            })

            jQuery("#existing_account").on('submit', function(event) {
                event.preventDefault();
                var form = jQuery('#existing_account')
                if (form.valid()) {
                    var signdata = ItilUtil.protoJSONStringify({
                        "domain": jQuery("[name=domain]").val(),
                        "email": jQuery("[name=email]").val(),
                        "password": jQuery("[name=password]").val()
                    })
                    FcIntegrationUtils.genericAjaxHandler("/api/_/channel/phone/settings/link_account", 'POST', 'fc_create_new', signdata)
                }
            });

            jQuery("#existing_account").validate({
                onkeyup: false,
                focusCleanup: false,
                focusInvalid: true,
                errorPlacement: function(error, element) {
                    if (element.hasClass("labelcombined")) {
                        error.insertAfter(jQuery('.basedomain-icon').parent());
                    } else {
                        error.insertAfter(element);
                    }
                }
            })

            jQuery(".fc-cancel").on('click', function() {
                FcIntegrationUtils.resetMsgs();
                jQuery("#freshcaller-buttons").show();
                jQuery(".fc-controls-buttons").hide();
                jQuery("#form_block").hide();
            })

            jQuery(".create_new").on('click', function() {
                FcIntegrationUtils.resetMsgs();
                FcIntegrationUtils.genericAjaxHandler("/api/_/channel/phone/settings/signup_account", 'POST', 'fc_link_aleady', '')
            })

            jQuery(".link_btn").on('click', function() {
                FcIntegrationUtils.resetMsgs();
                jQuery(".fc-controls-buttons").show();
                jQuery("#freshcaller-buttons").hide();
                jQuery("#form_block").show();
            });
            jQuery(".remove-icon").off('click').on('click', function() {
                var removeid = jQuery(this).attr('id')
                FcIntegrationUtils.removeAgent(removeid);
            })

        },

        FcIntegrationUtils.removeAgent = function(id) {
            FcIntegrationUtils.genericAjaxHandler("/api/_/channel/phone/settings/remove_member?user_id=" + id, 'DELETE', 'remove_member',{} ,{id : id})
        },

        FcIntegrationUtils.renderAgentBycurrentList = function() {
            function FCaddedAgentList(options) {
                HBSComponent.apply(this, arguments);
            }
            var agenTemplates = HBSUtils.getTemplates('fresh_caller')
            new FCaddedAgentList({
                el: ".fc-ag-allusers",
                compiledTemplateFn: agenTemplates['fc_added_agent_list'],
                data: {
                    users: FcIntegrationUtils.getMembers()
                }
            });

            FcIntegrationUtils.bindActions();
        }

    FcIntegrationUtils.sendAddAgent = function(selObj) {
        FcIntegrationUtils.currentAgent = selObj;
        var addobj = ItilUtil.protoJSONStringify({
            user_id: selObj.id,
            email: selObj.email,
            name: selObj.value
        })
        var urls = "/api/_/channel/phone/settings/add_member"
        FcIntegrationUtils.genericAjaxHandler(urls, "POST", "add_member", addobj)
    }

    FcIntegrationUtils.renderFCTemplateByStatus = function(isnew) {
        var templates = HBSUtils.getTemplates('fresh_caller/');
        var fc_landing_buttons_template = templates['fc_landing_buttons']
        var fc_connect_exisiting_template = templates['fc_connect_exisiting']
        var fc_manage_accounts_template = templates['fc_manage_accounts']
        var fc_addagent_tab_template = templates['fc_addagent_tab']

        function FCIndex(options) {
            HBSComponent.apply(this, arguments);
        }

        function FCsecond(options) {
            HBSComponent.apply(this, arguments);
        }

        function FCthird(options) {
            HBSComponent.apply(this, arguments);
        }

        function FCforth(options) {
            HBSComponent.apply(this, arguments);
        }

        function FCfifth(options) {
            HBSComponent.apply(this, arguments);
        }

        function FCaddedAgentList(options) {
            HBSComponent.apply(this, arguments);
        }

        ItilUtil.inherits(FCaddedAgentList, HBSComponent);

        var forthEl = new FCforth({
            el: ".fc-head-navigation",
            compiledTemplateFn: templates['fc_sticky_navigation'],
            data: {
                hasAdminNewUxChanges: window.hasAdminNewUxChanges
            }
        })

        if (isFcExist == "true") {
            new FCIndex({
                el: ".fc-hbs-view-container",
                compiledTemplateFn: fc_landing_buttons_template,
            })			
            new FCsecond({
                el: "#existing_account",
                compiledTemplateFn: fc_connect_exisiting_template,
                data: {
                    baseDomain: this.baseDomain
                }
            })
            /*pre populate user email*/
            jQuery(".email").val(account_attributes.email)
        } else {
            new FCthird({
                el: ".fc-manage-accounts-tab",
                compiledTemplateFn: fc_manage_accounts_template,
            })

            new FCfifth({
                el: ".fc-add-agent-wrapper",
                compiledTemplateFn: fc_addagent_tab_template,
            })

        }

    }
    FcIntegrationUtils.getAlreadyAddedIds = function() {
        return _.pluck(FcIntegrationUtils.getMembers(), 'id');
    }

    FcIntegrationUtils.formatAgentoption = function(agent) {
        return "<div class='select2-result-agent clearfix'>" + "<span class='select2-result-aganet__meta'>" + agent.value + "</span>" + "<span class='option-agent-email'>" + agent.email + "</span></div>";
    }
    
    FcIntegrationUtils.getMembers = function() {
        return this.agents;
    }

    FcIntegrationUtils.addMember = function(addedAgent) {
        addedAgent.avatarLetter = addedAgent.value.slice(0, 1).toUpperCase();
        this.agents.push(addedAgent)
        return this.agents;
    }

    FcIntegrationUtils.removeMember = function(id) {
		this.agents=this.agents.filter(function(ele) {
            return ele.id !=parseInt(id);
        });
        return this.agents;
    }
    FcIntegrationUtils.completeLoading = function(id) {
        jQuery(".fc-caller-loader").hide();
        jQuery(".fc-manage-accounts-tab,.fc-add-agent-wrapper").show();
    }

    FcIntegrationUtils.prepareSearchAgents = function() {
        FcIntegrationUtils.completeLoading();
        jQuery("#agentsearch").select2({
            dropdownCssClass: 'agent-search',
            containerCssClass: 'agent-search-container',
            minimumInputLength: 2,
            ajax: {
                url: '/search/autocomplete/itil_agents',
                dataType: 'json',
                data: function(params) {
                    return {
                        q: params, // search term
                        user_id: FcIntegrationUtils.getAlreadyAddedIds().join(',')
                    };
                },
                results: function(data, params) {
                    return {
                        results: data.results
                    };
                }
            },
            placeholder: I18n.t("js_translations.freshcaller.agent_search_txt"),
            allowClear: true,
            closeOnSelect: true,
            triggerChange: true,
            initSelection: function(element, callback) {
                jQuery("#agentsearch").select2("val", "");
            },
            escapeMarkup: function(markup) {
                return markup;
            },
            minimumInputLength: 2,
            formatResult: FcIntegrationUtils.formatAgentoption,
        }).on("select2-selecting", function(e) {
            jQuery("#agentsearch").select2("enable", false);
            FcIntegrationUtils.sendAddAgent(e.choice);
            jQuery("#agentsearch").empty().trigger('change')
        });

		FcIntegrationUtils.genericAjaxHandler("/api/_/channel/phone/settings/get_fc_account", 'GET', 'get_fc_account', '')

    }


    FcIntegrationUtils.genericAjaxHandler = function(url, type, purpose, dataObj,contextObj) {
		contextObj=contextObj || {}
        this.resetMsgs();
        jQuery.ajax({
            type: type,
            contentType: "application/json",
            data: dataObj,
            url: url,
            success: function(data, status, xhr) {
                if (purpose == "get_fc_account") {	
                    FcIntegrationUtils.prepopulateFcAccountDetails(data)
                } else if (purpose == "add_member") {
                    jQuery("#agentsearch").select2("enable", true).trigger('change');
                    FcIntegrationUtils.currentAgent=data;
                    FcIntegrationUtils.addMember(FcIntegrationUtils.currentAgent)
                    FcIntegrationUtils.renderAgentBycurrentList(FcIntegrationUtils.currentAgent)
                } else if (purpose == "redirect_to_fc") {
                    window.location.href = DOMPurify.sanitize(data.freshcaller_account.account_url)
                } else if (purpose == "remove_member") {
                    FcIntegrationUtils.removeMember(contextObj.id)
                    FcIntegrationUtils.renderAgentBycurrentList(FcIntegrationUtils.currentAgent)
                } else {
                    location.reload()
                }
            },
            error: function(err) {
				var restext = {}
                if (purpose == "add_member") {
                    jQuery("#agentsearch").select2("enable", true).trigger('change');
                }
                try {
                    restext = jQuery.parseJSON(DOMPurify.sanitize(err.responseText));
                } catch (error) {
                    restext.message = I18n.t("js_translations.freshcaller.unknown_error")
                }
                if (typeof(restext.message) == 'undefined'){
                	jQuery('.fc-msg-error').html(restext.errors[0].message).show()
                }else{
	                jQuery('.fc-msg-error').html(restext.message).show()
                }
            }
        });
    }
 