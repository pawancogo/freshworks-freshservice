window.autoRefreshTicketsRtsUtils = (function () {
  var refreshAlert;
  var updatedTickets = {};
  var newTickets = {};
  var hashedParams = {};
  var channelNameList = [];
  var callbackOptZero = 0;
  var callbackOptType = 513;

  function createRtsInstance(connDetails, hashParams, currentUserId, channelNameList) {
    if(connDetails == null || connDetails.rts_account_id == 0) {
      console.log("TicketDetail AutoRefresh: Disabled. Connection details not available.");
      return;
    }
    this.channelNameList = channelNameList;
    hashedParams = hashParams;
    jQuery("#index_refresh_alert").data("updated", {});
    jQuery("#index_refresh_alert").data("created", {});

    window.rtsInstance = new RTS({
      "accId": connDetails.rts_account_id,
      "userId": currentUserId,
      origin: connDetails.rts_url,
      token: connDetails.rts_token,
      serviceId: 'freshservice',
      onConnect: function () {
        for (var i=0; i< channelNameList.length; i++) {
          subscribeChannelByName(currentUserId, channelNameList[i]);
        }
      }
    })
  }

  function subscribeChannelByName(currentUserId, channelName) {
    //subscribe the notfication based on flag
    var callbackObj = {
      opt: callbackOptType,
      messageHandler: function (data) {
        var datamsg = JSON.parse(data.msg);
        var payload = JSON.parse(datamsg.payload);
        var refreshAlert = jQuery("#index_refresh_alert");
        var updatedTickets = refreshAlert.data("updated");
        var newTickets = refreshAlert.data("created");
        refreshCallBack(payload, hashedParams, currentUserId, updatedTickets, newTickets);
        refreshAlert.data("updated", updatedTickets);
        refreshAlert.data("created", newTickets);
      }
    }
    rtsInstance.subscribeSocket(channelName, function (err, data) {
      if(err != null) {
        console.log("Ticket Listview: subscribeSocket connectivity error: ", err)
      }
    }, callbackObj)
  }

  //unsubscribe a channel by name 
  function unSubscribeChannelByName(channelName) {
    if (typeof (rtsInstance) !== 'undefined')
      rtsInstance.unsubscribeSocket(channelName, function (err, data) {
        //console.log("Ticket Listview: unSubscribeChannel ByName connectivity error: ", err);
      }, {
        opt: callbackOptZero
      })
  }

  //unsubscribe all Channels
  function unSubscribeAllChannels(channelList) {
    if (typeof(channelList) == 'undefined')  {
      return;
    }
    channelList.forEach(function (channel) {
      unSubscribeChannelByName(channel);
    });
  }

  var refreshCallBack = function (payload, hashedParams, currentUserId, updatedTickets, newTickets) {
    var filterOptions = JSON.parse(jQuery("input[name=data_hash]").val());
    var count = 0;
    var ticketsList;
    var divName;
    var message = JSON.parse(payload.extra);
    if (!window.multiWorkspaceMode) {
      var scopeList = ["all_tickets", "group_tickets", "assigned_tickets"];
      if(hashedParams['user_permission'] == scopeList[0] && hashedParams['isSecretGroupsEnabled'] == true) {
        var unaccessible_ticket_groups = hashedParams['unaccessible_ticket_groups'].map(String);
        var emptyOldGroup = message['old_group_id'] == undefined || message['old_group_id'] == '';
        if((message['group_id'] != '' && presentInList(unaccessible_ticket_groups, message['group_id']) >= 0) &&
           (emptyOldGroup || presentInList(unaccessible_ticket_groups, message['old_group_id']) >= 0)){
            return;
          }
      } else if(hashedParams['user_permission'] == scopeList[1]) {
        var filterGrps = hashedParams['groups'].map(String);
        if(message["group_id"] != "" && presentInList(filterGrps, stringToJson(message["group_id"])) == -1) {
          if(message["old_group_id"] != "" && presentInList(filterGrps, stringToJson(message["old_group_id"])) == -1) {
            return;
          }
        }
      } else if (hashedParams['user_permission'] == scopeList[2]) {
        if(message["agent_id"] != "" && presentInList(currentUserId+'', stringToJson(message["agent_id"])) == -1) {
          return;
        }
      }
    }
    if (payload.notification_type === 'ticket_created') {
      ticketsList = newTickets;
      divName = "#new_ticket_message"
    } else {
      ticketsList = updatedTickets;
      divName = "#update_message"
    }    

    if (jQuery("[data-ticket=" + message.display_id + "]").length != 0) {
      return showRefreshAlert(message, divName, ticketsList);
    } else if (window.multiWorkspaceMode && !window.userWorkspacesIdNameMap[message['workspace_id']]) {
      return;
    }
    if (filterOptions.length != 0) {
        for (var i = 0; i < filterOptions.length; i++) {
            var filterValues = filterOptions[i].value.split(',');
            if (filterOptions[i].condition == "due_by") {
              var ndate = new Date(message['due_by']);
              var dateRange = (ndate - Date.now())/3600000;
              var rangeEnum = getDueByValue(dateRange);
              if ( filterValues.indexOf(rangeEnum) >= 0) {
                count++;
              }
            } else if (filterOptions[i].condition == "frDueBy") {
              var fdate = new Date(message['fr_due_by']);
              var fdateRange = (fdate - Date.now())/3600000;
              var frangeEnum = getDueByValue(fdateRange);
              if(filterValues.indexOf(frangeEnum) >= 0) {
                count++;
              }
            } else if (filterOptions[i].condition == "created_at") {
              var createdAt = new Date(message['created_at']);
              var createdAtFilter = filterOptions[i].value;
              if (!isNaN(createdAtFilter) &&
                (((Date.now() - createdAt) / 60000) < ((filterOptions[i].value) - ''))) {
                  count++;
              } else if (createdAtFilter == "yesterday" &&
                (createdAt < Date.today()) &&
                (createdAt > Date.today().add({ days: -1 }))) {
                  count++;
              } else if (createdAtFilter.split("-").length == 2) {
                  var dateSplit = createdAtFilter.split("-");
                  var startDate = Date.parse(dateSplit[0]);
                  var endDate = Date.parse(dateSplit[1]);
                  endDate.setDate(endDate.getDate()+1);
                  if (createdAt >= startDate && createdAt < endDate) {
                    count++;
                  }
              } else if (createdAt > autoRefreshTicketFilterDateOptions[createdAtFilter]) {
                count++;
              }
            }
            else if ((filterOptions[i].ff_name == "default")) {
              var messageKey = "";
              switch (filterOptions[i].condition) {
                case "helpdesk_schema_less_tickets.product_id":
                  messageKey = "product_id";
                  break;
                default:
                  messageKey = filterOptions[i].condition;
              }
              var messageVal = (message[messageKey]) ? message[messageKey] : "-1";
              if( ["responder_id", "internal_agent_id", "any_agent_id"].indexOf(messageKey) >= 0 ){
                if (filterValues.indexOf('0') >= 0) {
                    filterValues[filterValues.indexOf('0')] = currentUserId;
                }
              }
              if( ["group_id", "internal_group_id", "any_group_id"].indexOf(messageKey) >= 0 ){
                if (filterValues.indexOf('0') >= 0) {
                    filterValues[filterValues.indexOf('0')] = undefined;
                    filterValues = filterValues.concat(hashedParams['groups'].map(function(val){ return val+'';}));
                }
              }
              if (filterOptions[i].condition == "status" && filterValues.indexOf('0') >= 0) {
                filterValues[filterValues.indexOf('0')] = undefined;
                if(!(
                  presentInList(hashedParams['resolved_statuses'].map(String), messageVal[0]) >=0 &&
                  presentInList(hashedParams['resolved_statuses'].map(String), messageVal[1]) >=0
                )) {
                  count++;
                  continue;
                }
              }
              if(filterOptions[i].condition == "helpdesk_tags.name"){
                var tagsList = stringToJson(message["tag_names"]);
                for(var t = 0; t < tagsList.length; t++){
                  if(filterValues.indexOf(tagsList[t]['name']) >= 0) {
                    count++;
                    break;
                  }
                } 
              }
              if(filterOptions[i].condition == "sl_skill_id"){
                if(filterValues.indexOf(message["sl_skill_id"]) >= 0){
                    count++;
                    continue;
                } 
              }
              if(filterOptions[i].condition == "any_agent_id"){
                if(presentInList(filterValues, message["internal_agent_id"]) >= 0 ||
                  presentInList(filterValues, message["agent_id"]) >= 0 ){
                  count++;
                  continue;
                }
              }
              if(filterOptions[i].condition == "any_group_id"){
                if(presentInList(filterValues, message["internal_group_id"]) >= 0 ||
                  presentInList(filterValues, message["group_id"]) >= 0 ){
                  count++;
                  continue;
                }
              }
              if (presentInList(filterValues, messageVal) >= 0) {
                count++;
              }
              if(filterOptions[i].condition === "workspace_id"){
                if(presentInList(filterValues, window.userWorkspacesIdNameMap[message['workspace_id']]) > -1){
                  count++;
                  continue;
                }
              } 
            }
            else if (
              (filterOptions[i].ff_name != "default") &&
              Object.keys(message['custom_fields']).length != 0
            ) {
              var messageVal = (message['custom_fields'][filterOptions[i].ff_name]) ?
                message['custom_fields'][filterOptions[i].ff_name]
                : "-1";
                if (presentInList(filterValues, messageVal) >= 0) {
                  count++;
                }
            }
        };
        if (count == filterOptions.length) {
            showRefreshAlert(message, divName, ticketsList);
        }
    } else {
        showRefreshAlert(message, divName, ticketsList);
    }
  };

  var stringToJson = function(inval) {
    var msgType = typeof(inval);
    if (msgType == "string") {
      return JSON.parse(inval);
    }
    return inval;
  }

  var presentInList = function(filterValues, msgVal) {
    var msgType = typeof(msgVal);
    if (msgVal !== 'undefined') {
      if (msgType == "string" || msgType == "number") {
        return filterValues.indexOf(msgVal.toString());
      } else {
        for (var i=0; i < msgVal.length; i++) {
          if(msgVal[i] === null) {
            msgVal[i] = -1
          }
          if (filterValues.indexOf(msgVal[i].toString()) >= 0){
              return 1;
          }
        }
      }
    }
    return -1;
  }

  var getDueByValue = function (time) {
      switch (true) {
      case time <= 0:
          return '1';
      case time <= 8 && time > 0:
          return '4';
      case time <= 24 && time > 8:
          return '2';
      case time <= 48 && time > 24:
          return '3';
      }
      return -1;
  };

  var addToSet = function(set, value) {
    if(!set[value]){
      set[value] = true;
    }
  };

  var ignoreTicketChange = function(ticketId){
    var quickActionTicket = jQuery("#all-views").data("quickAction")
    if(quickActionTicket && quickActionTicket === ticketId) {
      jQuery("#all-views").data("quickAction", 0);
      return true
    }
    return false
  }

  var disableAutoRefresh = function(){
    jQuery("#all-views").attr("data-disable-autorefresh", true);
    hideAutoRefreshBar();
  }

  var hideAutoRefreshBar = function(){
    jQuery("#index_refresh_alert").hide();
  }

  var showAutoRefreshBar = function(){
    if(jQuery("#update_message").data("count") || jQuery("#new_ticket_message").data("count")){
      jQuery("#index_refresh_alert").show();
    }
  }

  var enableAutoRefresh = function(){
    jQuery("#all-views").data("disableAutorefresh", false);
    showAutoRefreshBar();
  }

  var showRefreshAlert = function (message, divToRefresh, updatedTickets) {
      var disableAutoRefresh = jQuery("#all-views").data("disableAutorefresh");
      if(ignoreTicketChange(message.display_id)){
        return false
      }

      addToSet(updatedTickets, message.display_id);
      var count = Object.keys(updatedTickets).length;
      updateCounter(divToRefresh, count);
      if(!disableAutoRefresh) {
        jQuery("#index_refresh_alert").removeClass('hide').show();
        flashTicket(message.display_id);
      }
  };

  // Updates UI with auto-refreshing action count
  var updateCounter = function (id, count) {
    var $el = jQuery(id);
    var newTicketMsgSelector = '#index_refresh_alert #new_ticket_message';
    var updateMsgSelector = '#index_refresh_alert #update_message';
    var $newTicketMsgDiv = jQuery(newTicketMsgSelector);
    var $updateMsgDiv = jQuery(updateMsgSelector);

    // hide non existing divs
    !$newTicketMsgDiv.data('count') && $newTicketMsgDiv.css({'display': 'none'});
    !$updateMsgDiv.data('count') && $updateMsgDiv.css({'display': 'none'});
    var alertText = (count > 1) ? $el.data("textOther") : $el.data("textOne");
    count > 0 && ($el.text(alertText).attr("data-count", count).data("count", count).removeClass('hide').css({'display':'inline'}));
  };

  var flashTicket = function (ticketId) {
    if (jQuery("[data-ticket=" + ticketId + "]")) {
      jQuery("[data-ticket=" + ticketId + "] .status-source").addClass('source-detailed-auto-refresh');
      jQuery("[data-ticket=" + ticketId + "] .auto_refresh_cont").addClass('ficon-reload-counter');
      jQuery("[data-ticket=" + ticketId + "] .status-source").attr("title", '');
    }
  };

  //on window exit unsubscribe both the channels
  jQuery(window).unload(function () {
    autoRefreshTicketsRtsUtils.unSubscribeAllChannels(autoRefreshTicketsRtsUtils.channelNameList);
    autoRefreshTicketsRtsUtils.channelNameList = [];
  });

  //on pjax call unsubscribe both the channels
  jQuery(document).on('pjax:beforeSend', function (event, xhr, settings, options) {
    autoRefreshTicketsRtsUtils.unSubscribeAllChannels(autoRefreshTicketsRtsUtils.channelNameList);
    autoRefreshTicketsRtsUtils.channelNameList = [];
  });

  //on pjax call to ember pages handling socket leave event
  jQuery(window).off('EmberRouteDidChange.socket_agent').on('EmberRouteDidChange.socket_agent',function() {
    autoRefreshTicketsRtsUtils.unSubscribeAllChannels(autoRefreshTicketsRtsUtils.channelNameList);
    autoRefreshTicketsRtsUtils.channelNameList = [];
  });

  return {
    createRtsInstance: createRtsInstance,
    subscribeChannelByName: subscribeChannelByName,
    unSubscribeChannelByName: unSubscribeChannelByName,
    unSubscribeAllChannels: unSubscribeAllChannels
  }
})()

