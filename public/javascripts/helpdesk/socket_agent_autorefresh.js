/* This file is no longer used. Earlier used for legacy node socket based auto refresh.
    Now we moved to RTS based auto refresh. Will be cleanup later */
var get_due_by_value = function (time) {
    switch (true) {
    case time < 0:
        return '1';
    case time < 8 && time > 0:
        return '4';
    case time < 24 && time > 8:
        return '2';
    case time < 48 && time > 48:
        return '3';
    }
};

var addToSet = function(set,value){
  if(!set[value]){
    set[value] = true;
  }
};

var ignoreTicketChange = function(ticket_id){
  var quick_action_ticket = jQuery("#all-views").data("quickAction")
  if(quick_action_ticket && quick_action_ticket === ticket_id) {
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

var show_refresh_alert = function (message, div_to_refresh, updated_tickets) {
    var disable_autorefresh = jQuery("#all-views").data("disableAutorefresh");
    if(ignoreTicketChange(message.display_id)){
      return false
    }
    addToSet(updated_tickets, message.id);

    var count = Object.keys(updated_tickets).length;

    update_counter(div_to_refresh, count);

    if(!disable_autorefresh) {
      jQuery("#index_refresh_alert").removeClass('hide').show();
      flash_ticket(message.display_id);
    }
};

// Updates UI with auto-refreshing action count
var update_counter = function (id, count) {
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

    /*
        Since the notification banner is 'absolute'ly positioned, calculating the exact width manually..
     */

    // Most fonts are not proportionally spaced. "WWWWW" is wider than "iiiii", therefore counting characters will not work.
    // Hence, measure the length of the given text from actual rendered pixels
    // var pseudoLength = function(str){
    //     var $ruler = jQuery('<span />').attr({'id':'ruler'}).css({'visibility': 'hidden', 'white-space': 'nowrap'}).appendTo('body');
    //     $ruler[0].innerHTML = str + '';
    //     $ruler[0].style.fontSize = '14px';
    //     var offsetWidth = $ruler[0].offsetWidth || 0;
    //     $ruler.remove();
    //     return +offsetWidth;
    // };

    // // Returns the value of 'content' property of the given pseudo element (before | after) of the given element
    // var getPseudoContent = function(selector, pseudo) {
    //     return window.getComputedStyle(document.querySelectorAll(selector)[0], ':'+pseudo).getPropertyValue('content')
    // };

    // // has count ?
    // var nCount = $newTicketMsgDiv.data('count') || "";
    // var uCount = $updateMsgDiv.data('count') || "";

    // // extract count value from pseudo element
    // var nComputedStyleWidth = +getPseudoContent(newTicketMsgSelector, 'before');
    // var uComputedStyleWidth = +getPseudoContent(updateMsgSelector, 'before');

    // var nc = nCount ? nComputedStyleWidth : '';
    // var uc = uCount ? uComputedStyleWidth : '';

    // // convert 'count' text & 'message' text into width in pixels
    // var w = (nCount ? (pseudoLength(nc) + pseudoLength($newTicketMsgDiv.text())) : 0)
    //             + (uCount ? (pseudoLength(uc) + pseudoLength($updateMsgDiv.text())) : 0);

    // // add up width for reload icon and spacing
    // var computedWidth = 70 + w;

    // jQuery('#index_refresh_alert').width(computedWidth);
};

var flash_ticket = function (ticket_id) {
    if (jQuery("[data-ticket=" + ticket_id + "]")) {
        jQuery("[data-ticket=" + ticket_id + "] .status-source").addClass('source-detailed-auto-refresh');
        jQuery("[data-ticket=" + ticket_id + "] .auto_refresh_cont").addClass('ficon-reload-counter');
        jQuery("[data-ticket=" + ticket_id + "] .status-source").attr("title", '');
        // updated_tickets.push("[data-ticket=" + ticket_id + "] td");
    }
};

var refreshCallBack = function (message, hashed_params, current_userid,updated_tickets,new_tickets) {
    var filter_options = JSON.parse(jQuery("input[name=data_hash]").val());
    var count = 0;
    var tickets_list;
    var div_name;

    if (message.type === 'create'){
      tickets_list = new_tickets;
      div_name = "#new_ticket_message"
    }
    else {
      tickets_list = updated_tickets;
      div_name = "#update_message"
    }

    if (jQuery("[data-ticket=" + message.display_id + "]").length != 0) {
          show_refresh_alert(message, div_name, tickets_list);
    } else if (filter_options.length != 0) {
        // console.log('The filter_options is not 0', filter_options);
        for (var i = 0; i < filter_options.length; i++) {
            var filter_values = filter_options[i].value.split(',');
            
            if (filter_options[i].condition == "due_by" &&
              filter_values.indexOf(get_due_by_value((message['due_by']*1000 - Date.now())/3600000)) >= 0){
              count++;
            }
            else if (filter_options[i].condition == "created_at"){
              var created_at = Array.isArray(message['created_at']) ? message['created_at'].pop() : message['created_at']*1000;
              created_at = new Date(created_at);
              var created_at_filter = filter_options[i].value;
              if (!isNaN(created_at_filter) &&
                (((Date.now() - created_at) / 60000) < ((filter_options[i].value) - ''))) {
                  count++;
              } else if (created_at_filter == "yesterday" &&
                (created_at < Date.today()) && 
                (created_at > Date.today().add({ days: -1 }))) {
                  count++;
              } else if (created_at_filter.split("-").length == 2) {
                  var date_split = created_at_filter.split("-");
                  var start_date = Date.parse(date_split[0]);
                  var end_date = Date.parse(date_split[1]);
                  end_date.setDate(end_date.getDate()+1);
                  if (created_at >= start_date && created_at < end_date) {
                    count++;
                  }
              } else if (created_at > auto_refresh_ticketFilterDateoptions[created_at_filter]) {
                count++;
              }
            }
            else if ((filter_options[i].ff_name == "default")) {
              var message_key = "";
              switch (filter_options[i].condition) {
                case "helpdesk_schema_less_tickets.product_id":
                  message_key = "product_id";
                  break;
                default:
                  message_key = filter_options[i].condition;
              }

              var message_val = (message[message_key]) ? 
                message[message_key]
                : "-1";
              if( ["responder_id", "internal_agent_id", "any_agent_id"].indexOf(message_key) >= 0 ){
                if (filter_values.indexOf('0') >= 0) {
                    filter_values[filter_values.indexOf('0')] = current_userid;
                }
              }
              if( ["group_id", "internal_group_id", "any_group_id"].indexOf(message_key) >= 0 ){
                if (filter_values.indexOf('0') >= 0) {
                    filter_values[filter_values.indexOf('0')] = undefined;
                    filter_values = filter_values.concat(hashed_params['groups'].map(function(val){ return val+'';}));
                }
              }
              if (filter_options[i].condition == "status" && filter_values.indexOf('0') >= 0) {
                filter_values[filter_values.indexOf('0')] = undefined;
                if(!(
                  presentInList(hashed_params['resolved_statuses'].map(String), message_val[0]) >=0 &&
                  presentInList(hashed_params['resolved_statuses'].map(String), message_val[1]) >=0
                )) {
                  count++;
                  continue;
                }
              }

              if(filter_options[i].condition == "helpdesk_tags.name"){
                for(var t = 0; t < message["tag_names"].length; t++){
                  if(filter_values.indexOf(message["tag_names"][t]) >= 0){
                    count++;
                    break;
                  }
                } 
              }

              if(filter_options[i].condition == "sl_skill_id"){
                if(filter_values.indexOf(message["sl_skill_id"]) >= 0){
                    count++;
                    continue;
                } 
              }

              if(filter_options[i].condition == "any_agent_id"){
                if(presentInList(filter_values, message["internal_agent_id"]) >= 0 ||
                  presentInList(filter_values, message["agent_id"]) >= 0 ){
                  count++;
                  continue;
                }
              }

              if(filter_options[i].condition == "any_group_id"){
                if(presentInList(filter_values, message["internal_group_id"]) >= 0 ||
                  presentInList(filter_values, message["group_id"]) >= 0 ){
                  count++;
                  continue;
                }
              }

              if (presentInList(filter_values, message_val) >= 0) {
                count++;
              } 
            }
            else if (
              (filter_options[i].ff_name != "default") &&
              Object.keys(message['custom_fields']).length != 0
            ) {
              var message_val = (message['custom_fields'][filter_options[i].ff_name]) ? 
                message['custom_fields'][filter_options[i].ff_name]
                : "-1";
                if (presentInList(filter_values, message_val) >= 0) {
                  count++;
                }
            }
        };
        if (count == filter_options.length) {
            show_refresh_alert(message, div_name, tickets_list);
        }
    } else {
        show_refresh_alert(message, div_name, tickets_list);
    }
};

var presentInList = function(filter_values, msg_val){
  var msg_type = typeof(msg_val);
  if (msg_val){
    if (msg_type == "string" || msg_type == "number"){
      return filter_values.indexOf(msg_val.toString());
    }else{
      for (var i=0; i < msg_val.length; i++){
        if(msg_val[i] === null) {
          msg_val[i] = -1
        }
        if (filter_values.indexOf(msg_val[i].toString()) >= 0){
            return 1;
        }
      }
    }
  }
  return -1;
}

window.autoRefresh = function(server, hashed_params, current_username, current_userid, socket_client){
  var node_socket = socket_client.connect(server, {
      'force new connection'      : true,
      'sync disconnect on unload' : true,
      'reconnectionDelay'         : 9000,
      'reconnectionDelayMax'      : 60000,
      'reconnectionAttempts'      : 5
  });
  window.node_socket = node_socket;
  jQuery("#index_refresh_alert").data("updated", {});
  jQuery("#index_refresh_alert").data("created", {});

  node_socket.on('connect', function(){
    console.log('I have ticket_status.connected');
  });
    
  node_socket.on('connection_complete',function(){
    ticket_status.connected = true;
  });

  node_socket.on('message',function(data){
    var refresh_alert = jQuery("#index_refresh_alert");
    var updated_tickets = refresh_alert.data("updated");
    var new_tickets = refresh_alert.data("created");
    refreshCallBack(data, hashed_params, current_userid, updated_tickets, new_tickets);
    refresh_alert.data("updated", updated_tickets);
    refresh_alert.data("created", new_tickets);
  });

  node_socket.on('auto_refresh',function(data){
    if(data.action === 'connect'){
      node_socket.emit('auto_refresh_connect', hashed_params);
    }
  });

  node_socket.on('disconnect', function() {  
    ticket_status.connected = false;
  });

};
