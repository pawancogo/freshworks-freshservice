!(function($){
  window.select2RowConstruct = function(options){
    this.temp_agent_list_obj = [],
    this.$addAgentButton = jQuery('#add_agents_list'),
    this.defaults = {
      observer_list:[],
      member_list:[],
      leader_list:[],
      all_selected_list:[],
      list_of_saved_ids:[],
      pending_approval: [],
      awaiting_approval: [],
      isAgentPage: false
    }
  }

  select2RowConstruct.prototype = {

    init: function(options) {
      var self = this;
      jQuery.each(options.all_selected_options, function(i, obj) {
        if(!obj.awaiting_approval || obj.grant_leader){
          self.defaults.list_of_saved_ids.push(obj.id);
        }
      });
      this.options = $.extend({}, this.defaults, options);
      if(!options.isAgentPage){
        this.initial_options = {leader_list: options.leader_list.map(user_id => user_id)}
      }
      this.constructTableOnLoad();
      this.bindEvents();
      this.initSelect2();
    },

    constructTableOnLoad: function() {
      var self = this;

      if(self.options.isNested) {
        if(self.options.selected_member_options.length !== 0) {
          if(self.options.intelligentAssignmentflagEnabled && self.options.isAgentGroupPage) {
                var memberGroupedByWorkSchedule = self.options.selected_member_options.reduce(function (r, a) {
                        r[a.work_schedule_name] = r[a.work_schedule_name] || [];
                        r[a.work_schedule_name].push(a);
                        return r;
                }, {})
                Object.keys(memberGroupedByWorkSchedule).forEach(function(workSchedule) {
                        self.generateLabel(workSchedule, memberGroupedByWorkSchedule[workSchedule].length ,'#member_table_list');
                        jQuery.each(memberGroupedByWorkSchedule[workSchedule], function(i, v){
                                self.options.member_list.push(v.id);
                                self.generateDOM(v, '#member_table_list');
                                self.updatePendingAwaitingList(v, 'add');
                        })
                })
          }
          else {
            jQuery.each(self.options.selected_member_options, function(i,v){
                    self.options.member_list.push(v.id);
                    self.generateDOM(v,'#member_table_list');
                    self.updatePendingAwaitingList(v, 'add');
            });
          }
          self.setGroupSectionCount('member');
          self.checkIsNonEmpty("#member_table");
        }

        if(self.options.selected_observer_options.length !== 0) {
          jQuery.each(self.options.selected_observer_options, function(i,v){
            self.options.observer_list.push(v.id);
            self.generateDOM(v,'#observer_table_list');
            self.updatePendingAwaitingList(v, 'add');
          });
          self.setGroupSectionCount('observer');
          self.checkIsNonEmpty("#observer_table");
        }
      } else {
        if(self.options.all_selected_options.length !== 0) {
          jQuery.each(self.options.all_selected_options, function(i,v){
            self.options.all_selected_list.push(v.id);
            self.generateDOM(v,'#all_groups_table_list');
            self.updatePendingAwaitingList(v, 'add');
          });
          self.checkIsNonEmpty("#all_groups_table");
        }
      }
      ItilUtil.handleEllipsis();
    },
    
    generateLabel: function(workSchedule, count, id) {
      var formattedWsName = workSchedule.toLowerCase().replace(/[^a-zA-Z0-9]/g, '--');
      var label = "<div id='" + formattedWsName +"-member-section'><div class='work-schedule-label " + formattedWsName + "'><span class='ws-name'>" 
                  +  workSchedule + " (" + count + ")</span>" + "<hr></hr></div><div id='" + formattedWsName + "-member-list'></div></div>";
      jQuery(id).append(label);
    },
    
    handleLabelCount: function(workSchedule, op, id) {
      var formattedWsName = workSchedule.toLowerCase().replace(/[^a-zA-Z0-9]/g, '--');
      var wsId = "#" + formattedWsName + "-member-list";
      var wsElement = jQuery(wsId);
      var label = jQuery('.work-schedule-label.' + formattedWsName).find('.ws-name');
      if (!wsElement.length) {
        this.generateLabel(workSchedule, 1, id);
      }
      else {
        var count = wsElement.find('.member-row').length;
        if(op === 'add') {
          count += 1;
        } else {
           count -= 1;
           if (count === 0) {
            jQuery('#' + formattedWsName + '-member-section').remove();
            return;
           }
        }
        label.text(workSchedule + " (" + count + ")");
      }
    },

    generateDOM: function(obj, id, unsavedRow) {
      var isMemberGroup = id === '#member_table_list';
      var groupSearchInput = jQuery(id).find('.agent_group_search');
      if(this.options.isNested && groupSearchInput.length > 0 && this.getGroupSearchValue(groupSearchInput).length > 0 ) {
        return;
      }
      var memberElement = this.buildSelect2RowDOM(obj, unsavedRow, isMemberGroup);
      var groupByWorkSchedule =  this.options.intelligentAssignmentflagEnabled && this.options.isAgentGroupPage && isMemberGroup;
      var parentId = groupByWorkSchedule ? "#" + obj.work_schedule_name.toLowerCase().replace(/[^a-zA-Z0-9]/g, '--') + "-member-list" : id;
      if(unsavedRow){
        if(groupByWorkSchedule) {
          this.handleLabelCount(obj.work_schedule_name, 'add', id);
        }
          jQuery(parentId).prepend(memberElement);
        }
        else {
          jQuery(parentId).append(memberElement);
        }
    },

    buildSelect2RowDOM: function(obj, unsavedRow, isMemberGroup) {
      var data = {
         dataStringify: ItilUtil.jsonStringifyWrapper(obj),
         data: obj,
         isNested: this.options.isNested,
         isSecretGroupsEnabled: this.options.isSecretGroupsEnabled,
         isSecretGroupsOptionChecked: this.secretGroupsOptionChecked(),
         isGroupLeader: this.isLeader(obj.id),
         isAgentPage: this.options.isAgentPage,
         showLeaderConvertionOptions: this.secretGroupsOptionChecked() && !this.options.isAgentPage && !obj.awaiting_approval,
         showMemberConvertionOptions: this.showMemberConvertionOptions(obj),
         isPendingApproval: unsavedRow ? this.pendingApproval(obj) : false,
         unsavedRow: unsavedRow,
         group_id: this.options.isAgentPage ? obj.id : this.options.group_id,
         awaitingApprovalTooltipKey: this.awaitingApprovalToolTip(obj),
         isMemberGroup: isMemberGroup,
         disableRemoveAndConvert: this.options.disableRemoveAndConvert,
         isGroupedByWs: this.options.intelligentAssignmentflagEnabled && this.options.isAgentGroupPage
      }
      if(this.options.isAgentPage) {
        jQuery.extend(data, {
                    isSoleLeader: this.isIdPresent(this.options.onlyLeaderGroups, obj.id),
                    isRestrictedGroup: JSON.parse(obj.restricted || false) });
      }
      return HBSUtils.getTemplate('agents/construct_row')(data);
    },

    secretGroupsOptionChecked: function() {
      return this.options.isSecretGroupsEnabled && jQuery('#group_restricted').is(':checked');
    },

    showMemberConvertionOptions: function(obj){
      if(!this.options.isNested){
        return false;
      }
      if(this.options.isAgentPage){
        return !obj.awaiting_approval;
      }
      else{
        return !(obj.awaiting_approval && !obj.grant_leader);
      }
    },

    awaitingApprovalToolTip: function(obj) {
      if(!obj.awaiting_approval){
        return;
      }
      if(obj.grant_leader){
        return 'awaiting_grant_leader_approval_tooltip';
      }else if(obj.is_leader){
        return 'awaiting_member_leader_approval_tooltip';
      }else{
        return 'awaiting_member_approval_tooltip';
      }
    },

    groupRestrictedApprovalEnabled: function() {
      return jQuery('#group_approval_required').is(':checked');
    },

    pendingApproval: function(obj) {
      if(this.options.isAgentPage){
        return JSON.parse((!obj.awaiting_approval && obj.approval_required) || false);
      }else{
        restrictedApprovalCurrent = this.groupRestrictedApprovalEnabled();
        if(this.options.isApprovalRequired == true && restrictedApprovalCurrent == true){
          // Show pending approval for newly added and granted leader agents
          return !obj.awaiting_approval && (!this.isSavedUser(obj.id) || this.isGrantedLeader(obj.id));
        }else if(this.options.isApprovalRequired == false && restrictedApprovalCurrent == true){
          // Show pending approval only for newly added agents
          return !this.isSavedUser(obj.id) && !this.isMemberLeaderAdded(obj);
        }else{
          return false;
        }
      }
    },

    isSavedUser: function(user_id){
      return _.include(this.options.list_of_saved_ids, user_id.toString());
    },

    updatePendingAwaitingList: function(obj, operation){
      var operationArray;
      if(obj.awaiting_approval){
        operationArray = this.options.awaiting_approval;
      }else if(this.pendingApproval(obj)){
        operationArray = this.options.pending_approval;
      }
      if (!operationArray) { return; }
      if(operation == 'add'){
        operationArray.push(obj.id);
      }else{
        var objectIndex = $.inArray(obj.id, operationArray);
        if(objectIndex > -1){
          operationArray.splice(objectIndex, 1);
        }
      }
    },

    isLeader: function(agentOrGroupId) {
      return this.options.isAgentPage ? this.isIdPresent(this.options.leaderGroups, agentOrGroupId) : this.secretGroupsOptionChecked() && this.isIdPresent(this.options.leader_list, agentOrGroupId);
    },

    isIdPresent: function(leadersListOrGroups, agentOrGroupId) {
      return this.options.isSecretGroupsEnabled && leadersListOrGroups.indexOf(Number(agentOrGroupId)) >= 0;
    },

    isInArray: function(array, id) {
      return $.inArray(id, array) > -1;
    },

    isMemberLeaderAdded: function(obj) {
      return $.inArray(obj.id, this.options.pending_approval) > -1 && this.isLeader(obj.id);
    },

    isGrantedLeader: function(id) {
      return this.isSavedUser(id) && !this.isInArray(this.initial_options.leader_list, Number(id)) && this.isLeader(id);
    },

    savedLeaderList: function() {
      if(this.groupRestrictedApprovalEnabled() == true && this.options.isApprovalRequired == true){
        var unApprovedMembers = this.options.pending_approval.concat(this.options.awaiting_approval);
        var self = this;
        return this.options.leader_list.filter(function(item) {
          return (!(unApprovedMembers.indexOf(item.toString()) > -1 || self.isGrantedLeader(item)));
        });
      }else{
        return this.options.leader_list;
      }
    },

    pushValue: function(pushTo, selectedOptionsList) {
      var self = this;
      jQuery.each(self.temp_agent_list_obj,function(key, val){
        pushTo.push(val.id);
        if(selectedOptionsList) {
          selectedOptionsList.push(val);
        }
      });
      self.temp_agent_list_obj.length = 0;
    },

    setPendingStatusOnLeaderChange: function(memberRow) {
      var isPendingApproval = this.pendingApproval(memberRow.data('agent'));
      var unsavedRow = memberRow.children('div.member-approval-status').children('span.pending-approval');
      unsavedRow.toggleClass('hide', !isPendingApproval);
    },

    searchGroups: function(searchText, selectedGroups, listContainerId) {
      var filteredData = selectedGroups.filter(function(member){
        return member.name.toLowerCase().includes(searchText.toLowerCase());
      });
      this.renderGroups(listContainerId, filteredData);
    },

    getGroupSearchValue: function($searchInputElm) {
      return $searchInputElm.val().trim();
    },

    searchGroupsSection: function(groupName) {
      var $groupSearchElm = jQuery('#'+groupName+'_table .agent_group_search');
      if($groupSearchElm.length && this.getGroupSearchValue($groupSearchElm).length > 0) {
        this.searchGroups(this.getGroupSearchValue($groupSearchElm), this.options['selected_'+groupName+'_options'], '#'+groupName+'_table_list');
      }
    },

    setGroupSectionCount: function(groupName) {
      var $groupsSectionTitle = jQuery('#' + groupName + '_table .groups_section_title');
      if ($groupsSectionTitle.length) {
        var count = this.options['selected_' + groupName + '_options'].length;
        var translationKey = groupName === 'member'
          ? 'js_translations.workspace.agents.member_of_groups_with_count'
          : 'js_translations.workspace.agents.observer_of_groups_with_count';

        $groupsSectionTitle.text(I18n.t(translationKey, { count: count }));
      }
    },

    searchOrResetGroup: function(searchText, groupName) {
      if(searchText.length > 1) {
        jQuery('#'+groupName+'_table_list').addClass('group_search_list');
        this.searchGroups(searchText, this.options['selected_'+groupName+'_options'], '#'+groupName+'_table_list');
      } else {
        jQuery('#'+groupName+'_table_list').removeClass('group_search_list');
        this.renderGroups('#'+groupName+'_table_list', this.options['selected_'+groupName+'_options']);
      }
    },

    renderGroups: function(listContainerId, selectedGroups) {
      var $groupsContainer = jQuery(listContainerId),
      $noResultsElm = $groupsContainer.siblings('.groups-no-results');
      if(selectedGroups.length > 0) {
        $noResultsElm.addClass('hide');
        $groupsContainer.removeClass('hide');
        $groupsContainer.find('li').addClass('hide');
        selectedGroups.each(function(group){
          $groupsContainer.find('.member-row-wrapper[data-id="'+group.id+'"]').removeClass('hide');
        });
      } else {
        $noResultsElm.removeClass('hide');
        $groupsContainer.addClass('hide');
      }
    },
    bindEvents: function() {
      var self = this;
      var $convertMember, $convertObserver, $setLeader, $removeLeader, $convertBtn, $convertMenu, hasDropdownOpen, $setLeaderMemberRow, $removeLeaderMemberRow,
          $groupApprovalRequired = jQuery('#group_approval_required'), 
          $disableBanner = jQuery("#restrict-mode-disable-banner"),
          $groupApproval = jQuery('#group-approval');
      jQuery(document).off('click.select2_row_construct').on('click.select2_row_construct', '.convert_observer', function(){
        self.changeType(this,self.options.observer_list,"observer",self.options.member_list, self.options.selected_observer_options, self.options.selected_member_options);
      });

      jQuery(document).on('click.select2_row_construct', '.convert_member', function(){
        self.changeType(this,self.options.member_list,"member", self.options.observer_list, self.options.selected_member_options, self.options.selected_observer_options);
      });

      jQuery(document).on('click.select2_row_construct', '.group-approval-reminder-link',function(){
        var memberRowData = jQuery(this).data();
        payload = {approval_mapping_id: memberRowData['approvableMappingId']}
        privateApiAjax({
          context: this,
          url: API_V2_PATH + `/groups/${memberRowData['groupId']}/restricted_group_approval_remainder`,
          type: 'put',
          dataType: 'json',
          data: ItilUtil.protoJSONStringify(payload),
          success: function() {
            reminder_btn = jQuery(this);
            if(!reminder_btn.hasClass('delete-approval-wrapper')){
              jQuery('.group-approval-reminder-tooltip').closest('.twipsy').hide();
              reminder_btn.removeClass('tooltip');
              reminder_btn.children('.ficon-send-reminder').addClass('hide');
              reminder_btn.children('.approval-sent').removeClass('hide');
            }
            else{
              reminder_btn.addClass('hide');
              jQuery('.delete-approval-reminder-sent').removeClass('hide');
            }
          }
        });
      });

      jQuery(document).on('click.select2_row_construct', '.group-approval-cancel-link',function(){
        var memberRowData = jQuery(this).data();
        payload = {approval_mapping_id: memberRowData['approvableMappingId']}
        privateApiAjax({
          context: this,
          url: API_V2_PATH + `/groups/${memberRowData['groupId']}/restricted_group_approval_cancel`,
          type: 'put',
          dataType: 'json',
          data: ItilUtil.protoJSONStringify(payload),
          success: function() {
            jQuery('.group-approval-cancel-tooltip').closest('.twipsy').hide();
            $setLeaderMemberRow = jQuery(this).parents('li.member-row-wrapper');
            var rowContainer = '';
            var selectedGroups = [];
            var isMemberGroup = false;
            if(self.options.isNested) {
              isMemberGroup = $setLeaderMemberRow.closest('#member_table_list').length > 0;
              rowContainer = isMemberGroup ? 'member' : 'observer';
              selectedGroups = isMemberGroup ? self.options.selected_member_options : self.options.selected_observer_options;
            }
            var leaderRowData = $setLeaderMemberRow.data('agent');
            leaderRowData['awaiting_approval'] = false;
            leaderRowData['is_leader'] = false;
            self.removeLeader($setLeaderMemberRow.data('id'));
            if(self.options.isAgentPage){
              self.removeAgent(self.options.leaderGroups, $setLeaderMemberRow.data('id'), selectedGroups);
            }else{
              self.removeAgent(self.initial_options.leader_list, $setLeaderMemberRow.data('id'), selectedGroups);
            }
            if(self.options.isNested) {
              self.searchGroupsSection(rowContainer);
            }
            jQuery(this).parents('li.member-row-wrapper').replaceWith(self.buildSelect2RowDOM(leaderRowData, false, isMemberGroup));
            ItilUtil.showToastr(I18n.t("js_translations.withdraw_grant_leader_permission_approval_request"), "success");
          }
        });
      });

      jQuery(document).on('click.select2_row_construct', '.disable-restricted-mode-approval-cancel-link',function(){
        var memberRowData = jQuery(this).data();
        var actionType = memberRowData.approvableType;
        var groupDeleteMsg = "";
        payload = {approval_mapping_id: memberRowData['approvableMappingId']}
        privateApiAjax({
          context: this,
          url: API_V2_PATH + `/groups/${memberRowData['groupId']}/restricted_group_approval_cancel`,
          type: 'put',
          dataType: 'json',
          data: ItilUtil.protoJSONStringify(payload),
          success: function() {
            jQuery('.approval-actions').addClass('hide');
            jQuery('.delete-approval-actions').addClass('hide');
            jQuery('[name="group[approval_required]"],[name="group[restricted]"]').removeAttr('disabled');
            jQuery('.group-management .toggle-button').removeClass('toggle-disabled');
            switch(actionType) {
              case 'disable':
                groupDeleteMsg = I18n.t("js_translations.withdraw_disable_approval_request");
                break;
              case 'disable_restriction':
                groupDeleteMsg = I18n.t("js_translations.withdraw_disable_restriction_approval_request");
                break;
              case 'delete_restricted_group':
                groupDeleteMsg = I18n.t("js_translations.withdraw_delete_restricted_group_approval_request");
                break;
            }
            ItilUtil.showToastr(groupDeleteMsg, "success");
          }
        });
      });

      self.$addAgentButton.on('click', function(){
        self.$addAgentButton.toggleClass('disabled',true);
        var $group_member = jQuery('#group_member');
        if(self.options.isNested){
          if($group_member.is(':checked')) {
            jQuery.each(self.temp_agent_list_obj, function(k,agent) {
              self.generateDOM(agent, '#member_table_list', true);
              self.updatePendingAwaitingList(agent, 'add');
            });
            self.checkIsNonEmpty("#member_table");
            self.pushValue(self.options.member_list, self.options.selected_member_options);
            self.setGroupSectionCount('member');
            self.searchGroupsSection('member');
          } else {
            jQuery.each(self.temp_agent_list_obj, function(k,agent) {
              self.generateDOM(agent, '#observer_table_list', true);
              self.updatePendingAwaitingList(agent, 'add');
            });
            self.checkIsNonEmpty("#observer_table");
            self.pushValue(self.options.observer_list, self.options.selected_observer_options);
            self.setGroupSectionCount('observer');
            self.searchGroupsSection('observer');
          }
        } else {
          jQuery.each(self.temp_agent_list_obj, function(k,agent) {
            self.generateDOM(agent, '#all_groups_table_list', true)
            self.updatePendingAwaitingList(agent, 'add');;
          });
          self.checkIsNonEmpty("#all_groups_table");
          self.pushValue(self.options.all_selected_list);
        }
        ItilUtil.handleEllipsis();
        self.initRolesFilter();
        $group_member.attr('checked',true);
        jQuery(self.options.elementId).select2('val','');
      });

      jQuery(document).on('click.select2_row_construct', '.remove-agent:not(.disabled)', function(){
        var $this = jQuery(this).parents('li.member-row-wrapper');
        var agentOrGroupObj = {
          agentData: $this.data('agent'),
          isMemberTable: self.options.intelligentAssignmentflagEnabled ? $this.closest('ul').hasClass('member_list_table')  : $this.parent('ul').hasClass('member_list_table')
        }
        if(self.options.intelligentAssignmentflagEnabled && self.options.isAgentGroupPage) {
          self.handleLabelCount(agentOrGroupObj.agentData.work_schedule_name);
        }
        if(self.isSavedUser($this.data('id'))) {
          //Show confirmation pop up only if agent is already associated(saved) with the group
          agentGroupModalData = {
            agent_name: self.options.agent_name || $this.data('agent').text,
            group_name: self.options.group_name || $this.data('agent').text,
            email: self.options.agent_email || ''
          }
          agentGroupModalTitle = I18n.t('js_translations.deactivation.remove_group_title', agentGroupModalData)
          $("#group-detach-info-unassign").html(I18n.t('js_translations.deactivation.remove_group_unassigned_note', agentGroupModalData))
          $("#group-detach-info-assign").html(I18n.t('js_translations.deactivation.remove_group_assigned_note', agentGroupModalData))
          
          jQuery("#group-detach-info").data(agentOrGroupObj);
          if(self.options.isSidemodal){ // groups rendered in sidemodal 
            jQuery("#group-detach-model-title").html(agentGroupModalTitle);
            jQuery('#detach-group-layer').show();
          }
          else{
            if(jQuery("#group-detach-model-title").length) {
              jQuery("#group-detach-model-title").html(agentGroupModalTitle);
            } else {
              jQuery("#detach-agent-group-confirm").data('template-header', "<div class='modal-header'><h3 id='group-detach-model-title'>" + agentGroupModalTitle + "</h3></div>");
            }
            jQuery("#detach-agent-group-confirm").click();
          }
        } else {
          self.removeAgentOrGroup(agentOrGroupObj);
          self.updatePendingAwaitingList(agentOrGroupObj['agentData'], 'remove');
        }
      });

      jQuery(document).on('click.select2_row_construct', '#detach-agent-group-confirm-modal-submit', function(){
        self.removeAgentOrGroup(jQuery("#group-detach-info").data());
        jQuery("#detach-agent-group-confirm-modal").modal("hide");
      });

      var handleGroupField = function(e) {
        var isGroupRestrictedChecked = jQuery('#group_restricted').is(':checked');
        if(self.options.isNested) {
          jQuery('#observer_list').val(self.options.observer_list);
          jQuery('#combined_list').val(self.options.member_list.concat(self.options.observer_list));
        } else {
          jQuery('#combined_list').val(self.options.all_selected_list);
        }
        if(self.options.isSecretGroupsEnabled && !self.options.isAgentPage) {
          if(isGroupRestrictedChecked || (!isGroupRestrictedChecked && $groupApprovalRequired.is(':checked') )) {
            if(self.options.leader_list.length > 0) {
              jQuery('#leader_list').val(self.options.leader_list);
            } else {
              jQuery('.leader-error').removeClass('hide');
              e.preventDefault();
            }
          }
        }
      }
      jQuery(self.options.formName).on("submit", function(e) {
        handleGroupField(e);
      });
      jQuery(self.options.formName).on("agentFormSubmit", function(e) {
        handleGroupField(e);
      });

      jQuery(self.options.elementId).select2("val",[]);

      jQuery(document).on('click.select2_row_construct', function(e) {
        $convertBtn = jQuery(e.target);
        if($convertBtn.is('.convert-btn-menu')) {
          $convertMenu = $convertBtn.siblings('.convert-agents-type');
          $convertMember = $convertMenu.find('.convert_member');
          $convertObserver = $convertMenu.find('.convert_observer');
          hasDropdownOpen = $convertBtn.hasClass('open')
          jQuery('.convert-btn-menu').removeClass('open');
          $convertBtn.toggleClass("open", !hasDropdownOpen);
          $isMemberListTable = $convertBtn.parents('ul').hasClass('member_list_table');
          $convertMember.toggleClass('hide', $isMemberListTable);
          $convertObserver.toggleClass('hide', !$isMemberListTable);
        } else {
          jQuery('.convert-btn-menu').removeClass("open");
        }
      });

      if(self.options.isSecretGroupsEnabled && !self.options.isAgentPage) {
        jQuery(document).on('click.select2_row_construct', '.set-leader', function(e) {
          $setLeader = jQuery(e.target);
          $setLeaderMemberRow = $setLeader.parents('li.member-row-wrapper');
          jQuery('<span class="group-leader" data-ellipsis="true">'+I18n.t('js_translations.group_leader')+'</span>').insertBefore($setLeader.parents('.convert-btns'));
          $setLeaderMemberRow.children('div.member-row').addClass('grant-leader');
          $setLeader.addClass('hide').siblings('.remove-leader').removeClass('hide');
          self.options.leader_list.push(Number($setLeaderMemberRow.data('agent').id));
          self.setPendingStatusOnLeaderChange($setLeaderMemberRow);
          jQuery('.leader-error').addClass('hide');
          self.updateLeaderRequired();
          ItilUtil.handleEllipsis($setLeaderMemberRow);
        });

        jQuery(document).on('click.select2_row_construct', '.remove-leader', function(e) {
          $removeLeader = jQuery(e.target);
          $removeLeaderMemberRow = $removeLeader.parents('li.member-row-wrapper');
          $removeLeaderMemberRow.find('.group-leader').remove();
          $removeLeaderMemberRow.children('div.member-row').removeClass('grant-leader').find('.selected-opt-name').removeAttr('data-original-title');
          $removeLeader.addClass('hide').siblings('.set-leader').removeClass('hide');
          self.removeLeader($removeLeaderMemberRow.data('agent').id);
          self.setPendingStatusOnLeaderChange($removeLeaderMemberRow);
          ItilUtil.handleEllipsis($removeLeaderMemberRow);
        });

        jQuery('#group_restricted').on('change', function() {
          if(jQuery('#group_restricted').is(':checked')) {
            self.updateLeaderRequired();
            jQuery('.member-row:not(".grant-leader")').find('.set-leader').removeClass('hide');
            if(!self.options.isNested) {
              jQuery('.convert-btns').removeClass('hide');
            }
            jQuery('#ticket-create-notify').removeClass('hide');
            if(!$groupApprovalRequired.is(':checked')) {
              $groupApproval.removeClass('hide');
            }
            else{
              $groupApprovalRequired.attr('disabled', false);
              $disableBanner.addClass('hide');
            }
          } else {
            jQuery("#disable-restricted-group").click();
          }
        });

        $groupApprovalRequired.on('change', function() {
          self.updateLeaderRequired();
          if($groupApprovalRequired.is(':checked')) {
            jQuery("#enable-restricted-group-approval").click();
          }else{
            $disableBanner.fsBanner({
              content: "<ul class='disable-restricted-mode-text'><li>"+ I18n.t('js_translations.deactivation.disable_add_agent_approval_mode_approval_info') + "</li><li>" + I18n.t('js_translations.deactivation.disable_add_agent_approval_mode_after_approval_info') + "</li></ul>",
              canClose: false,
              type: 'warning'
            });
            $disableBanner.removeClass('hide');
            jQuery('[name="group[restricted]"]').attr('disabled',true);
            jQuery('.restrict-group-approval-container .toggle-button').addClass('toggle-disabled');
            jQuery('.pending-approval').addClass('hide');
          }
        });

        jQuery(document).on('click.select2_row_construct','#enable-restricted-group-approval-confirm-cancel', function() {
          $groupApprovalRequired.attr('checked', false);
        });

         jQuery(document).on('click.select2_row_construct','#enable-restricted-group-approval-confirm-submit', function() {
          jQuery('#enable-restricted-group-approval-confirm').modal('hide');
          $disableBanner.addClass('hide');
          jQuery('[name="group[restricted]"]').removeAttr('disabled');
          jQuery('.restrict-group-approval-container .toggle-button').removeClass('toggle-disabled');
          if(!self.options.isAgentPage){
            jQuery.each(jQuery('.pending-approval'), function(){
              var agentData = jQuery(this).parents('.member-row-wrapper').data('agent');
              self.updatePendingAwaitingList(agentData, 'add');
              if(self.pendingApproval(agentData)){
                jQuery(this).removeClass('hide');
              }
            });
          }
        });

        jQuery(document).on('click.select2_row_construct','#disable-restrict-group-confirm-cancel', function() {
          jQuery('#group_restricted').prop('checked', true).trigger('change');
        });

        jQuery(document).on('click.select2_row_construct','#disable-restrict-group-confirm-submit', function() {
          if(!$groupApprovalRequired.is(':checked')) {
            self.options.leader_list = [];
            jQuery('#leader-info-banner, #ticket-create-notify, .leader-error, .set-leader, .remove-leader').addClass('hide');
            jQuery('.member-row').removeClass('grant-leader');
            jQuery('.group-leader').remove();
            $groupApprovalRequired.attr('checked', false)
            $groupApproval.addClass('hide');
            jQuery('.pending-approval').addClass('hide');
            if(!self.options.isNested) {
              jQuery('.convert-btns').addClass('hide');
            }
          }
          else{
            $groupApprovalRequired.attr('disabled', true);
            $disableBanner.fsBanner({
              content: "<ul class='disable-restricted-mode-text'><li>"+ I18n.t('js_translations.deactivation.disable_restriction_mode_approval_info') + "</li><li>" + I18n.t('js_translations.deactivation.disable_restriction_mode_after_approval_info') + "</li></ul>",
              canClose: false,
              type: 'warning'
            });
            $disableBanner.removeClass('hide');
          }
          jQuery('#disable-restrict-group-confirm').modal('hide');
        });
      }
      jQuery(document).on('keyup.select2_row_construct','.agent_group_search', _.debounce(function(e) {
        var $searchInput = jQuery(e.target),
            searchText = self.getGroupSearchValue($searchInput),
            groupType = $searchInput.data('group-type');
        self.searchOrResetGroup(searchText, groupType);
      }, 200));
      jQuery(document).on("pjax:start.select2_row_construct", function() {
        jQuery(document).off(".select2_row_construct");
      });
    },

    initSelect2: function() {
      var self = this;
      jQuery(self.options.elementId).select2({
        multiple: true,
        data: self.options.all_non_selected_options,
        initSelection: ''
      });

      jQuery(self.options.elementId).on("select2-selecting", function(agent) {
        self.temp_agent_list_obj.push(agent.choice);
        self.$addAgentButton.toggleClass('disabled',false);
        self.removeObj(self.options.all_non_selected_options, agent.choice.id);
      });

      jQuery(self.options.elementId).on("select2-removing", function(e) {
        self.options.all_non_selected_options.push(e.choice);
        self.removeObj(self.temp_agent_list_obj, e.choice.id);
        if(self.temp_agent_list_obj.length === 0) {
          self.$addAgentButton.toggleClass('disabled',true);
        }
      });
    },

    checkIsNonEmpty: function(dom){
      var $memberDOM = jQuery(dom);
      var containerName =  dom == '#member_table' ? 'member' : 'observer';
      var isSearchAndGroupDataExist = this.options.isNested && $memberDOM.find('.agent_group_search').length > 0 && this.options['selected_'+containerName+'_options'].length > 0;
      if(jQuery(dom +'_list').has('.member-row').length === 0 ){
        if(!isSearchAndGroupDataExist) {
          $memberDOM.find('.agent_group_search').val('');
          $memberDOM.find('.groups-no-results').addClass('hide');
          $memberDOM.find('.agent_list_table').removeClass('group_search_list hide');
        }
        $memberDOM.toggleClass('hide', !isSearchAndGroupDataExist);
      } else {
        $memberDOM.toggleClass('hide', false);
      }
    },

    changeType: function( _this, addIdToArray, toType,removeIdFrmArray, addToSelectedGroup, removeFromSelectedGroup){
      var selected_row = jQuery(_this).parents('li.member-row-wrapper'),
          agentData = selected_row.data('agent'),
          agentId = agentData.id,
          fromType = (toType == 'member') ? 'observer' : 'member',
          toTypeTableId = '#'+toType+'_table_list',
          toTypeSearchInputElm = jQuery('#'+toType+'_table .agent_group_search');
      
      addIdToArray.push(agentId);
      addToSelectedGroup.push(agentData);
      this.removeAgent(removeIdFrmArray, agentId, removeFromSelectedGroup);
      if(this.options.intelligentAssignmentflagEnabled && this.options.isAgentGroupPage) {
        var wsId = '#' + agentData.work_schedule_name.toLowerCase().replace(/[^a-zA-Z0-9]/g, '--') + '-member-list';
        this.handleLabelCount(agentData.work_schedule_name, fromType === 'observer' && 'add', '#member_table_list');
        var appendTo = fromType === 'observer' ? wsId : toTypeTableId;
        jQuery(appendTo).append(selected_row);
      }
      else {
        jQuery(toTypeTableId).append(selected_row);
      }
      selected_row.find('.convert-btn-container').html('<div class="convert_agent convert_'+fromType+'" id="convert_observer">'+I18n.t('js_translations.convert_as_'+fromType)+'</div>');
      if(toTypeSearchInputElm.length && this.getGroupSearchValue(toTypeSearchInputElm).length > 0) {
        selected_row.addClass('hide');
        this.searchGroups(this.getGroupSearchValue(toTypeSearchInputElm), this.options['selected_'+toType+'_options'], toTypeTableId);
      }
      this.setGroupSectionCount('member');
      this.setGroupSectionCount('observer');
      this.searchGroupsSection(fromType);
      this.checkIsNonEmpty("#member_table");
      this.checkIsNonEmpty("#observer_table");
    },

    removeObj: function(objList, agentId) {
      jQuery.each(objList, function(index,val){
        if(val && val.id === agentId) {
          objList.splice(index,1);
        }
      });
    },

    removeAgent: function(arrayList, agentId, groupListWithDetails) {
      jQuery.each(arrayList, function(k,v){
        if(v === agentId) {
          arrayList.splice(k,1);
          if(groupListWithDetails && groupListWithDetails.length > 0) {
            index = groupListWithDetails.findIndex(function( data ) {
              return data.id == agentId;
            });
            groupListWithDetails.splice(index, 1);
          }
        }
      });
    },

    removeLeader: function(agentId) {
      var leadersList = this.options.leader_list;
      var removeAgentIndex = leadersList.indexOf(Number(agentId));
      leadersList.splice(removeAgentIndex, 1);
      this.updateLeaderRequired();
    },

    updateLeaderRequired: function(){
      var showLeaderWarining = this.savedLeaderList().length == 0;
      jQuery('#leader-info-banner').toggleClass('hide', !showLeaderWarining);
    },

    removeAgentOrGroup: function(agentGroupDataObj) {
      var $agentOrGroupEle = jQuery(".member-row-wrapper[data-id="+agentGroupDataObj.agentData.id+"]");
      if(!agentGroupDataObj.agentData.awaiting_approval || agentGroupDataObj.agentData.is_leader || !this.options.isSecretGroupsEnabled) {
        // Don't show awaiting approval member or group in the add agent or group search box after it is removed.
        this.options.all_non_selected_options.push(agentGroupDataObj.agentData);
      }
      $agentOrGroupEle.remove();
      if(this.options.isNested) {
        if(agentGroupDataObj.isMemberTable) {
          this.removeAgent(this.options.member_list, agentGroupDataObj.agentData.id, this.options.selected_member_options);
          this.searchGroupsSection('member');
          this.setGroupSectionCount('member');
          this.checkIsNonEmpty("#member_table");
        } else {
          this.removeAgent(this.options.observer_list, agentGroupDataObj.agentData.id, this.options.selected_observer_options);
          this.searchGroupsSection('observer');
          this.setGroupSectionCount('observer');
          this.checkIsNonEmpty("#observer_table");
        }
      } else {
        this.removeAgent(this.options.all_selected_list, agentGroupDataObj.agentData.id);
        this.checkIsNonEmpty("#all_groups_table");
      }
      if(this.options.isSecretGroupsEnabled && $agentOrGroupEle.children('div.member-row').hasClass('grant-leader')) {
        this.removeLeader(agentGroupDataObj.agentData.id);
      }
      this.initRolesFilter();
    },

    getListData: function(){
      if(this.options.isNested){
        return { 'member_of': jQuery.map(this.options.member_list, function(id, i){ return +id }),
        'observer_of' : jQuery.map(this.options.observer_list, function(id, i){ return +id })
      }
      }
      else{
        return { 'member_of': jQuery.map(this.options.all_selected_list, function(id, i){ return +id }),
      }
      }
      
    },

    initRolesFilter: function(){
      var self = this;
      var filterOpts = self.options.filterOpts;
      if( typeof(filterOpts) === "undefined" || self.options.formName != '#agent_form' || self.options.isSameAgent) {
        return false;
      }
      var selectedGroups = [];
      var selectedGroupsLocal = [];
      var existingData = [];
      var $agentCondition = jQuery('#agent-condition-criteria');
      var isRoleAdded = $agentCondition.find('.filter-row').length;
      var groupslist = self.options.filterOpts.un_selected_choices;

      if(self.options.isNested) {
        self.options.all_selected_options.forEach(function (item) {
          var index = self.options.pending_approval.indexOf(item.id);
          if(index > -1){
            self.options.pending_approval.splice(index, 1);
          }
        });
        var unapprovedList = self.options.awaiting_approval.concat(self.options.pending_approval);
        var allGroups = self.options.member_list.concat(self.options.observer_list);
        selectedGroupsLocal = allGroups.filter(function (item) {
          return unapprovedList.indexOf(item) === -1;
        });
      } else {
        selectedGroupsLocal = self.options.all_selected_list;
      }

      // To show without group option on re-rendering
      if( filterOpts.isAdvanceAccessEnabled && selectedGroupsLocal.length != 0 ) {
        self.options.filterOpts.ops_list.choicelist = ['0','1','2','3'];
      } else {
        self.options.filterOpts.ops_list.choicelist = _.without(self.options.filterOpts.ops_list.choicelist, '2');
      }

      if(groupslist.length > 0){
        jQuery.each(selectedGroupsLocal, function(key,value){
         selectedGroups.push(_.find(groupslist, function(group){ return group.id === value }));
        });
      }

      if(isRoleAdded) {
        var getDataOpts = {
          'get_data': true,
          'fieldsJSON': self.options.filterOpts.fieldsJSON,
          'requiredUnSelectedOpts': true,
          'multiSelectOps_list': self.options.filterOpts.multiSelectOps_list,
          'skip_validation': true,
          'no_value_ops_list': self.options.filterOpts.no_value_ops_list,
        };
        existingData = $agentCondition.conditionFilter(getDataOpts);
        self.options.filterOpts.set_data = existingData;
      } else if(self.options.filterOpts.set_data.length !== 0 ) {
        self.options.filterOpts.set_data = [];
      }
      jQuery.each(self.options.filterOpts.fieldsJSON, function(key,val){
        val.choices = selectedGroups;
      });
      $agentCondition.conditionFilter(self.options.filterOpts);
    }
  }
}(window.jQuery));
