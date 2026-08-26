/**
 * MODULE : GROUP AGENT PLUGIN
 * 
 * @author: Aseem Aishwarya <aseem.aishwarya@freshworks.com>
 */

(function($){
    "use strict";
    function GroupAgentUtils(){
        function customAjax(payload){
            var defaults = {
                contentType: "application/json",
                beforeSend: function(jqXHR, settings){
                    if(window.APP_ENV === "development"){
                        settings.crossDomain = true;
                        settings.xhrFields = { withCredentials: true }
                    }
                },
                error: function(err){
                    console.log(err);
                }
            };
            $.ajax($.extend(defaults, payload));
        }
        function performSearch(text, scope){
            var $items = scope.find(".group_element,.agent_element").removeClass("search-hidden search-shown");
            scope.find(".no_data_section").removeClass("search-shown");
            if(text.trim().length > 1){
                var regExp = new RegExp(text.trim().replace(/[.*+?^${}()|[\]\\]/g, '\\$&'), 'i');
                $items.addClass("search-hidden").filter(function() {
                    var searchName = $(this).attr('data-search-name') ? $(this).attr('data-search-name') : $(this).attr('data-name');
                    return regExp.test(searchName);
                }).removeClass("search-hidden").addClass("search-shown");
                scope.find(".primary_top_section .sections,.load_more,.section_header .group_arrow,.group_size").addClass("search-hidden");
                if(scope.find(".groups_section .search-shown").length==0){
                    scope.find(".groups_section .no_data_section").addClass("search-shown");
                }
                if(scope.find(".agents_section .search-shown,.top_section .search-shown").length==0){
                    scope.find(".agents_section .no_data_section").addClass("search-shown");
                }
            }else{
                scope.find(".top_section .sections,.load_more,.section_header .group_arrow,.group_size").removeClass("search-hidden");
                scope.find(".no_data_section").removeClass("search-shown");
            }
            if(scope.hasClass("group-agent-primary") && 
                ($(".group-agent-primary .groups_section").find(".selected_value").is(":hidden") || !$(".group-agent-primary .groups_section").find(".selected_value").length)){
                    $(".group-agent-secondary").removeClass("secondary-visible");
                    $(".group_element").removeClass("selected_value");
            }
        }
        function updateElement(element, parentEle, groupId, groupName, agentId, agentName){
            element.attr("data-group-id",groupId).attr("data-group-name",groupName).attr("data-agent-id",agentId).attr("data-agent-name",agentName);
            updateDomElement(element,parentEle,parseInt(groupId),groupName,parseInt(agentId),agentName);
        }
        return{
            customAjax: customAjax,
            performSearch: performSearch,
            updateElement: updateElement
        }
    }

    $.fn.groupAgentSelect = function(){

        this.each(function(i, node){
            var currentNode = $(node);
            var parentNode = $(node).closest(".group-agent-parent").length ? $(node).closest(".group-agent-parent") : currentNode;
            var currentGroupId = currentNode.attr("data-group-id") || 0;
            var currentAgentId = currentNode.attr("data-agent-id") || 0;
            var currentGroupName = currentNode.attr("data-group-name") || "";
            var currentAgentName = currentNode.attr("data-agent-name") || "";
            if(currentNode.is("input")){
                currentNode.val(currentGroupName + "/" + currentAgentName);
            }else{
                updateDomElement(currentNode,parentNode,currentGroupId,currentGroupName,currentAgentId,currentAgentName);
            }
            parentNode.on("click.group_agent_events", function(){
                if(typeof(groupAgentObj) == "object"){
                    groupAgentObj.init(currentNode, parentNode);
                }
            });
        })
    }
    //Function to update the DOM Elements of the module element
    function updateDomElement(currentNode, parentNode, currentGroupId,currentGroupName,currentAgentId, currentAgentName){
        var title = "";
        currentNode.empty();
        currentGroupId = parseInt(currentGroupId);
        currentAgentId = parseInt(currentAgentId);
        if(currentGroupId || currentAgentId){ // when either group or agent are present
            var group = currentGroupId ? "<span class='group-data coupled ellipsis'>"+currentGroupName+"</span>" : "<span class='group-data coupled ellipsis none_data'>"+I18n.t("js_translations.none")+"</span>";
            var agent = currentAgentId ? "<span class='agent-data coupled ellipsis'>"+currentAgentName+"</span>" : "<span class='agent-data coupled ellipsis none_data'>"+I18n.t("js_translations.none")+"</span>";
            currentNode.append(group).append(agent);
            title = (currentGroupId ? currentGroupName : I18n.t("js_translations.none"))  + " / " + (currentAgentId ? currentAgentName:  I18n.t("js_translations.none"));
        }else{      //when none of group and agent are present
            var noAssignee = "<span class='group-agent-data none_data'>"+I18n.t("js_translations.none")+"</span>";
            currentNode.append(noAssignee);
            title = I18n.t("js_translations.none");
        }
        parentNode.attr("title",title).attr("data-template",'<div class="twipsy-arrow"></div><div class="twipsy-inner group_agent_tooltip">'+title+'</div>').addClass("tooltip");
    }
    /**
     * Class: GroupAgent
     * This Class can be used to create group_agent component
     * 
     * @param {*} options 
     *      module:             (String)    Unique Identifier for the module which has to be updated. e.g.ticket/problem/change/release
     *      
    */
    window.GroupAgent = function(options){
        this.utils = GroupAgentUtils.bind(this)();
        this.module = options.module || "";
        this.currentUser = options.currentUser;
        this.rtl = $("html").attr("dir") === "rtl";
        this.cachedData = {};
        this.allData = {};
        this.selectCallback = options.selectCallback || function(){};
        $(".group-agent-parent").toggleClass("editable",this.edit_access);
    }
    window.GroupAgent.prototype = {
        init: function(element, parentEle){
            if(element.hasClass("read_only")){
                return false;
            }
            this.element = element;
            this.container = parentEle.addClass("selected");
            this.objectId = parentEle.attr("data-object-id");
            this.workspaceId = +parentEle.attr("data-workspace-id");
            this.setCurrentValue(this.element.attr("data-group-id"),this.element.attr("data-group-name"),this.element.attr("data-agent-id"),this.element.attr("data-agent-name"));
            if(!this.inited){ 
                this.createOptionsContainer();
                this.attachEvents();
            }else{
                this.showSelectedOptions();
                if(this.currentGroupId && this.currentGroupName){
                    this.fetchAgents(this.currentGroupId);
                }else{
                    $(".group-agent-secondary").removeClass("secondary-visible");
                    this.toggleAgentSection(false);
                    setTimeout($.proxy(function(){
                        this.optsContainer.find(".group_agent_search").focus();
                    },this));
                }
                this.renderOptionsByWorkspace();
            }
            this.optsContainer.removeClass("loading").show().find(".body_section").scrollTop(0);
            this.toggleGroupSection(true);
            this.handleBackDrop(false);
            var containerOffset = this.container.offset();
            if(containerOffset.left+250 > window.innerWidth){
                containerOffset.left = window.innerWidth - 280;
            }
            this.optsContainer.css({top: containerOffset.top + this.container.height(), left: containerOffset.left});
        },
        setCurrentValue: function(group_id,group_name, agent_id,agent_name){
            this.currentGroupId = group_id || 0;
            this.currentGroupName = group_name || "";
            this.currentAgentId = agent_id || 0;
            this.currentAgentName = (agent_id == this.currentUser.id)? this.currentUser.name : (agent_name || "");
        },
        handleBackDrop: function(hideBackdrop){
            if(!this.backdrop){
                this.backdrop = $("<div>",{"class":"group_agent_backdrop"});
                $("body").append(this.backdrop);
            }
            this.backdrop.toggleClass("hide",hideBackdrop);
        },
        createOptionsContainer: function(){
            var optsContainer = this.optsContainer = $(".group-agent-container").length > 0 ?  $(".group-agent-container") : $("<div>",{"class":"group-agent-container"}).html("<div class='sloading loading-small loading-block'></div>");
            $("body").append(optsContainer);
            this.fetchAllGroupAgents();
        },
        fetchAllGroupAgents: function(){
            var group_agent_url = window.API_V2_PATH + "/" + this.module + "/fetch_drop_down_values?assign=agent_group";
            if(this.currentGroupId && this.currentGroupName){
                group_agent_url += "&value="+this.currentGroupId
            }
            this.utils.customAjax({
                url: group_agent_url,
                type: 'GET',
                success: $.proxy(function(data){
                    if(this.workspaceId){
                        this.allData = data;
                        this.renderOptionsByWorkspace();
                    }
                    else{
                        this.renderAllOptions(data);
                    }
                    this.inited = true;
                },this)
            })
        },
        renderAllOptions: function(options){
            var allgroups = options.groups;
            var my_groups = allgroups.filter(function(c){return c.my_group});
            var mygroupcount = my_groups.length;
            var visiblegroups = (mygroupcount > 3 )? 3: mygroupcount;
            var more_opt_count = visiblegroups ? allgroups.length-visiblegroups : 0;
            var template = HBSUtils.getTemplate('group_agent/group_agent')({
                 groups: options.groups, 
                 agents: options.agents,
                 more_opt_count: more_opt_count,
                 logged_user_id: this.currentUser.id, 
                 logged_user_name: this.currentUser.name,
                 rtl: this.rtl
            });
            $(".group-agent-container").html(template);
            this.showSelectedOptions();
            if(options.group_agents){
                this.renderAgentOptions(options.group_agents);
            }else{
                setTimeout($.proxy(function(){
                    this.optsContainer.find(".group_agent_search").focus();
                },this));
            }
            this.toggleGroupSection(true);
        },

        renderOptionsByWorkspace: function(){
            if(this.workspaceId && this.allData.groups && this.allData.agents){
                var workspaceId = this.workspaceId,
                    workspaceGroups = this.allData.groups.filter(function(obj){ return obj.workspace_id === workspaceId }),
                    workspaceAgents = this.allData.agents.filter(function(obj){ return obj.workspace_ids.includes(workspaceId) }),
                    workspaceData = {
                        agents: workspaceAgents,
                        groups: workspaceGroups
                    };
                this.renderAllOptions(workspaceData);
            }
        },

        showSelectedOptions: function(){
            this.optsContainer.find(".group_agent_search,.agent_search").val("").trigger("keyup");
            var selectedContainer = jQuery(".group-agent-primary .top_section .selected_container");
            jQuery(".group-agent-primary .selected_value,.group-agent-primary .current_value").removeClass("selected_value current_value");
            if(this.currentGroupId && this.currentGroupName){
                selectedContainer.removeClass("hide agent_element").addClass("group_element");
                selectedContainer.attr("data-value",this.currentGroupId).find(".selected_element").addClass("current_value").text(this.currentGroupName);
                selectedContainer.find(".group_arrow").removeClass("hide");
            }else if(this.currentAgentId && this.currentAgentName){
                selectedContainer.removeClass("hide group_element").addClass("agent_element");
                selectedContainer.removeClass("hide");
                var currentVal = this.currentUser.id == this.currentAgentId ? (this.currentAgentName+" ("+I18n.t("js_translations.me")+")") : this.currentAgentName;
                selectedContainer.attr("data-value",this.currentAgentId).find(".selected_element").addClass("current_value").html(currentVal);
                selectedContainer.find(".group_arrow").addClass("hide");
            }else{
                selectedContainer.addClass("hide").removeClass("group_element agent_element");
                selectedContainer.find(".group_arrow").addClass("hide");
                jQuery(".top_section .none_value").addClass("current_value");
            }
            
        },
        attachEvents: function(){
            $(document).off(".group_agent_events");
            $(document).on("click.group_agent_events", ".group-agent-primary .group_element", $.proxy(function(e){
                var element = $(e.target).hasClass("group_element")? $(e.target) : $(e.target).closest(".group_element");
                var group_id= element.attr("data-value");
                var group_name = element.text();
                this.setCurrentValue(group_id,group_name,-1,"");
                this.fetchAgents(group_id);
                $(".group-agent-primary .selected_value").removeClass("selected_value");
                element.addClass("selected_value");
                $(".agents_section .search-shown").removeClass("search-shown");
            },this));
            $(document).on("click.group_agent_events", ".group-agent-primary .agent_element", $.proxy(function(e){                var element = $(e.target).hasClass("group_element")? $(e.target) : $(e.target).closest(".group_element");
                var element = $(e.target).hasClass("agent_element")? $(e.target) : $(e.target).closest(".agent_element");
                var agent_id = element.attr("data-value");
                var agent_name = element.text();
                this.updateAssignee("","",agent_id,agent_name);
                $(".group-agent-primary .selected_value").removeClass("selected_value");
                element.addClass("selected_value");
            },this));
            $(document).on("click.group_agent_events", ".group-agent-secondary .agent_element", $.proxy(function(e){
                var element = $(e.target).hasClass("agent_element")? $(e.target) : $(e.target).closest(".agent_element");
                var agent_id = element.attr("data-value");
                var agent_name = element.text();
                this.updateAssignee(this.currentGroupId,this.currentGroupName,agent_id,agent_name);
                this.optsContainer.find(".group-agent-secondary .selected_value").removeClass("selected_value");
                element.addClass("selected_value");
            },this));
            $(document).on("click.group_agent_events",".group-agent-primary .groups_section .section_header,.group-agent-primary .groups_section .load_more", $.proxy(function(e){
                var element = ($(e.target).hasClass("section_header") || $(e.target).hasClass("load_more"))?
                            $(e.target) : ($(e.target).closest(".section_header").length? $(e.target).closest(".section_header") : $(e.target).closest(".load_more"));
                this.toggleAgentSection(!element.hasClass("expanded"));
                this.toggleGroupSection(element.hasClass("expanded"));
            },this));
            $(document).on("click.group_agent_events",".group-agent-primary .agents_section .section_header",$.proxy(function(e){
                var element = $(e.target).hasClass("section_header") ? $(e.target) : $(e.target).closest(".section_header");
                if(!element.hasClass("expanded")){
                    this.toggleGroupSection(true);
                    this.optsContainer.find(".group-agent-secondary").removeClass("secondary-visible");
                    this.optsContainer.find(".groups_section .group_element").removeClass("selected_value");
                }
                this.toggleAgentSection(element.hasClass("expanded"));
            },this));
            $(document).on("keyup.group_agent_events",".group-agent-primary .group_agent_search", $.proxy(function(e){
                var text = $(e.target).val();
                var scope = $(".group-agent-primary");
                this.utils.performSearch(text,scope);
                //$(".group-agent-secondary").removeClass("secondary-visible");
            },this));
            $(document).on("keyup.group_agent_events",".group-agent-secondary .agent_search", $.proxy(function(e){
                var text = $(e.target).val();
                var scope = $(".group-agent-secondary");
                this.utils.performSearch(text,scope);
            },this));
            $(document).on("click.group_agent_events",".group-agent-primary .none_value", $.proxy(function(e){
                $(".group-agent-primary .selected_value").removeClass("selected_value");
                $(e.target).addClass("selected_value");
                this.updateAssignee("","","","");
            },this));
            $(document).on("click.group_agent_events", ".group_agent_backdrop", $.proxy(function(){
                this.close();
            },this));
            $(document).on("pjax:start.group_agent_events", $.proxy(function(e) {
                this.destroy();
            },this));
            $(document).on("keyup.group_agent_events", $.proxy(function(e){
                if(e.which == 27 && this.optsContainer.is(":visible")){
                    this.close();
                }
            },this));
            $(window).on("resize", $.proxy(function(){
                var containerOffset = this.container.offset();
                if(containerOffset.left+250 > window.innerWidth){
                    containerOffset.left = window.innerWidth - 280;
                }
                this.optsContainer.css({top: containerOffset.top + this.container.height(), left: containerOffset.left});
            },this));
        },
        toggleGroupSection: function(hide){
            var $group_section =  $(".group-agent-primary .groups_section");
            //$group_section.find("li:not(.default_show)").toggleClass("hide",hide);
            $group_section.find("li.group_element:not(.default_show)").toggleClass("hide",hide);
            $group_section.find(".section_header").toggleClass("expanded",!hide);
            var group_arrow_hidden_class = this.rtl ? "ficon-caret-left" : "ficon-caret-right";
            $group_section.find(".section_header .group_arrow").toggleClass(group_arrow_hidden_class,hide).toggleClass("ficon-caret-down", !hide);
            $group_section.find(".load_more").toggleClass("hide",!hide);
            if($group_section.find(".selected_value").is(":hidden")){
                $(".group-agent-secondary").removeClass("secondary-visible");
            }
        },
        toggleAgentSection: function(hide){
            var $agent_section =  $(".group-agent-primary .agents_section");
            $agent_section.find("li.agent_element").toggleClass("hide",hide);
            $agent_section.find(".section_header").toggleClass("expanded",!hide);
            var agent_arrow_hidden_class = this.rtl ? "ficon-caret-left" : "ficon-caret-right";
            $agent_section.find(".section_header .group_arrow").toggleClass(agent_arrow_hidden_class,hide).toggleClass("ficon-caret-down", !hide);
            if(!hide){
                $(".group-agent-secondary").removeClass("secondary-visible");
            }
        },
        fetchAgents: function(group_id){
            $(".group-agent-secondary").html('<div class="sloading loading-small loading-block"></div>').addClass("secondary-visible");
            if(this.cachedData[group_id]){
                this.renderAgentOptions(this.cachedData[group_id]);
                return false;
            }
            this.utils.customAjax({
                url: window.API_V2_PATH + "/" + this.module +"/fetch_drop_down_values?assign=group&value="+group_id,
                type: 'GET',
                success: $.proxy(function(data){
                    this.cachedData[group_id] = data;
                    this.renderAgentOptions(data);
                },this)
            })
        },
        renderAgentOptions: function(response){
            var currentUser = this.currentAgentId;
            if(this.currentGroupId == this.element.attr("data-group-id")){
                currentUser = this.element.attr("data-agent-id") || 0;
            }
            var isMyGroup = response.filter($.proxy(function(agent){return agent.id===this.currentUser.id},this)).length;
            var loggedInUserId = isMyGroup ? this.currentUser.id : "";
            var loggedInUserName = isMyGroup ? this.currentUser.name : "";
            var template = HBSUtils.getTemplate('group_agent/agents')({
                 agents: response, 
                 current_user_id: currentUser, 
                 logged_user_id: loggedInUserId, 
                 logged_user_name:loggedInUserName 
            });
            var parent_position = this.rtl? this.container.offset().left : this.container.offset().left + 450; 
            var $secondaryEle = $(".group-agent-secondary");
            var display_on_left = this.rtl? (parent_position < 200) : (parent_position > window.innerWidth);
            $secondaryEle.toggleClass("show-left",display_on_left).toggleClass("show-right",!display_on_left).addClass("secondary-visible").html(template);
            this.toggleAgentSection(true);
            setTimeout($.proxy(function(){
                this.optsContainer.find(".agent_search").focus();
            },this));
            /*if($secondaryEle.find(".current_value").length){
                $secondaryEle.find(".body_section").animate({scrollTop : $secondaryEle.find(".current_value").offset().top+100});
            }*/
        },
        updateAssignee: function(group_id, group_name, agent_id, agent_name){
            this.optsContainer.addClass("loading");
            this.setCurrentValue(group_id,group_name,agent_id,agent_name);
            var payload = {
                "id":this.objectId,
                "assign": "agent_group",
                "value": this.currentGroupId,
                "sub_value": this.currentAgentId
            };
            this.utils.customAjax({
                url: window.API_V2_PATH + "/" + this.module + "/quick_assign",
                type: "PUT",
                contentType: "application/json",
                data: ItilUtil.protoJSONStringify(payload),
                success: $.proxy(function(data){
                    if(data.success){
                        this.optsContainer.hide();
                        this.backdrop.addClass("hide");
                        this.container.removeClass("selected");
                        $("#all-views").data("quickAction", this.container.data('object-id'));
                        this.utils.updateElement(this.element, this.container, this.currentGroupId, this.currentGroupName, this.currentAgentId, this.currentAgentName);
                        this.element.animateHighlight();
                        this.selectCallback.call(this);
                    }else{
                        var err = "";
                        var failed_elements = data.failed_flash;
                        if(typeof failed_elements == "object"){
                            err = "<ul>";
                            for(var i=0; i<failed_elements.length; i++){
                                err += "<li>"+failed_elements[i]+"</li>";
                            }
                            err += "</ul>";
                        }else{
                            err = failed_elements
                        }
                        
                        toastr.error(err);
                        this.optsContainer.removeClass("loading");
                    }
                },this),
                error: $.proxy(function(e){
                    var errorJson = JSON.parse(e.responseText);
                    if(errorJson && errorJson.errors && errorJson.errors.first() && errorJson.errors.first().message){
                      var errorMessage = errorJson.errors.first().message;
                      toastr.error(errorMessage,'',{extendedTimeOut:0,timeOut:0});
                    } else{
                        toastr.error(I18n.t("js_translations.group_agent.error_message"))
                    }
                    this.optsContainer.removeClass("loading");
                },this)
            });
        },
        close: function(){
            this.optsContainer.hide();
            this.backdrop.addClass("hide");
            this.container.removeClass("selected");
        },
        destroy: function(){
            $(document).off(".group_agent_events");
            this.optsContainer.remove();
            this.backdrop.remove();
            this.cachedData = {};
            this.allData = {};
        }
    }
})(jQuery);