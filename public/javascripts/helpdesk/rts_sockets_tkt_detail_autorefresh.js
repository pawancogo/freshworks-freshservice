window.autoRefreshTicketDetailRtsUtils = (function () {
  var hashedParams = {};
  var channelUpdateTicket = '';
  var conversationsCount = 0;
  var updateCount = 0;
  var arTaskUpdate = 'task_update';
  var arTicketAsset = 'ticket_asset';
  var arTicketAssoc = 'ticket_assoc';
  var arTicketUpdate = 'ticket_update';
  var arTicketApproval = 'ticket_approval';
  var arTicketChildAssoc = 'ticket_childassoc';
  var arAgentReply = 'agent_reply';
  var arPrivateNote = 'private_note';
  var arCustomerReply = 'customer_reply';
  var arBroadcastNote = 'broadcast_note';
  var arAlertUpdate = 'alert_update';
  var arAlertDestroy = 'alert_destroy';
  var arWorkspaceChange = 'workspace_change';
  var CONVERSATIONS_GROUP = [ arAgentReply, arCustomerReply, arPrivateNote, arBroadcastNote ];
  var UPDATES_GROUP = [ arTicketUpdate, arTaskUpdate, arTicketAsset, arTicketAssoc, arTicketApproval, arTicketChildAssoc ];
  var callbackOptZero = 0;
  var callbackOptType = 513;

  function subscribeChannelByName(channelUpdateTkt, currentUserId, ticketDisplayId) {
    //subscribe the notfication based on flag
    var callbackObj = {
      opt: callbackOptType,
      messageHandler: function (data) {
        var dataMsg = JSON.parse(data.msg);
        var payload = JSON.parse(dataMsg.payload);
        refreshCallBack(payload, currentUserId, ticketDisplayId);
      }
    }
    window.rtsInstance.subscribeSocket(channelUpdateTkt, function (err, data) {
      if(err != null) {
        console.log("TicketDetail AutoRefresh: subscribeSocket error: ", err)
      }
    }, callbackObj);
  }

  var refreshCallBack = function (payload, currUserId, ticketDisplayId) {
    var message = JSON.parse(payload.extra);
    var payloadType = payload.notification_type;
    if ((payloadType == arAlertUpdate) || (payloadType == arAlertDestroy)) {
      updateARNotification(arAlertUpdate);
      return;
    }
    if ( ticketDisplayId != message.display_id || currUserId == message.actor_id) {
      return;
    }
    var modelChanges = JSON.parse(message.model_changes);
    if (payloadType === arTicketUpdate && modelChanges.workspace_id != null) {
      updateARNotification(arWorkspaceChange);
      return;
    }
    var systemChanges = JSON.parse(message.system_changes);
    var miscChanges = JSON.parse(message.misc_changes);
    var action = arTicketUpdate;
    if (payloadType == 'ticket_update') {
      //Ticket forwarding email is coming as ticket update and note create. returning to avoid duplicate notification
      var changeCnt = Object.keys(modelChanges).length;
      if (changeCnt == 2 && modelChanges.hasOwnProperty('cc_email') && modelChanges.hasOwnProperty('updated_at') ) {
        return;
      }
    }
    if (payloadType == 'note_create' || payloadType == 'note_update') {
      if(message.category == 'public') {
        action = arBroadcastNote;
      } else {
        action = arPrivateNote;
      }
    } else if(systemChanges.length > 0 && systemChanges[0].changes != null ) {
      if (systemChanges[0].changes.add_task != null || systemChanges[0].changes.update_task != null) {
        action = arTaskUpdate;
      } else if (systemChanges[0].changes.send_email_to_agent != null) {
        action = arAgentReply;
      }
    } else if (payloadType == 'task_create' || payloadType == 'task_update') {
      action = arTaskUpdate;
    } else if (modelChanges.attached != null || modelChanges.detached != null) {
      action = arTicketAssoc;
    } else if (modelChanges.assets != null) {
      action = arTicketAsset;
    } else if (modelChanges.approval_status != null) {
      action = arTicketApproval;
    } else if (modelChanges.minor_ticket_properties != null) {
      action = arTicketChildAssoc;
    }  else if (modelChanges.from_email != null) {
      action = arCustomerReply;
    }
    updateARNotification(action, modelChanges, currUserId);
  };

  /**
   * Ticket Detail Page Auto refresh socket event handler
   *
   * @param action {String}
   * @param params {Object}
   * @param currUserId {String}
   */
  function updateARNotification(action, params, currUserId) {
    if (_.contains(CONVERSATIONS_GROUP, action)) {
      updateArrCounter("#new_conversation_message", ++conversationsCount);
    } else if (_.contains(UPDATES_GROUP, action)) {
      var incr = (action === arTicketUpdate) ? actualChangesCount(params) : 1;
      updateCount += incr;
      updateArrCounter("#update_message", updateCount);
    } else if (_.contains([arAlertUpdate, arAlertDestroy, arWorkspaceChange], action)) {
      updateCount += 1;
      updateArrCounter("#update_message", updateCount);
    }
  }

  var actualChangesCount = function (params) {
    var changeCnt = Object.keys(params).length;
    var dupList = [ 'updated_at', 'frDueBy', 'restore', 'custom_fields', 'flexifield_changes'];
    var attList = [['priority', 'priority_name'], ['status', 'status_name'], ['urgency', 'urgency_name'], ['source', 'source_name'],
                    ['ticket_type', 'type_name'], ['impact', 'impact_name'], ['group_id', 'group_name'],  ['agent_id' ,'agent_name'],
                    ['responder_id', 'responder_name'], ['department_id', 'department_name'], ['category', 'category_name'],
                    ['sub_category', 'sub_category_name'], ['item_category', 'item_category_name'], ['tags', 'tags_added'],
                    ['tags','tags_removed'], ['spam','mark_spam'], ['deleted','soft_delete'] ];
    for (m = 0; m < dupList.length; m++) {
      if (params.hasOwnProperty(dupList[m])) {
        changeCnt--;
      }
    }
    for (i = 0; i < attList.length; i++) {
      if (params.hasOwnProperty(attList[i][0]) && params.hasOwnProperty(attList[i][1])) {
        changeCnt--;
      }
    }
    var diffCount = actualCategoryCount(params);
    if(diffCount > 0) {
      changeCnt -= diffCount;
    }
    if(agentResponderExist(params)) {
      changeCnt--;
    }
    return (changeCnt>0) ? changeCnt : 1;
  }

  var agentResponderExist = function (params) {
    if(params.hasOwnProperty('responder_id') && params.hasOwnProperty('agent_id')) {
      if(params.responder_id[1] == params.agent_id[1]) {
        return true;
      }
    }
    return false;
  }

  var actualCategoryCount = function (params) {
    var diffCount = 0;
    if(params.hasOwnProperty('category') && params.hasOwnProperty('sub_category') && params.hasOwnProperty('item_category')) {
      diffCount = 2;
    } else if((params.hasOwnProperty('category') && params.hasOwnProperty('sub_category')) ||
              (params.hasOwnProperty('category') && params.hasOwnProperty('item_category')) ||
              (params.hasOwnProperty('sub_category') && params.hasOwnProperty('item_category')) ) {
      diffCount = 1;
    }
    return diffCount;
  }

  // Updates UI with auto-refreshing action count
  var updateArrCounter = function (id, count) {
      var $el = jQuery(id);
      var newConvMsgSelector = '#ticket_detail_refresh_alert #new_conversation_message';
      var updateMsgSelector = '#ticket_detail_refresh_alert #update_message';
      var $newConversationMsgDiv = jQuery(newConvMsgSelector);
      var $updateMsgDiv = jQuery(updateMsgSelector);

      // hide non existing divs
      !$newConversationMsgDiv.data('count') && $newConversationMsgDiv.css({'display': 'none'});
      !$updateMsgDiv.data('count') && $updateMsgDiv.css({'display': 'none'});

      var alertText = (count > 1) ? $el.data("textOther") : $el.data("textOne");
      if(count > 0) {
          jQuery('#ticket_detail_refresh_alert').removeClass('hide');
          $el.text(alertText).attr("data-count", count).removeClass('hide').css({'display':'inline'});
      }
  };

  return {
    subscribeChannelByName: subscribeChannelByName
  }
})()

