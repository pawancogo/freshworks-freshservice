/* This file is no longer used. Earlier used for legacy node socket based agent collision and auto refresh.
 Now we moved to RTS based auto refresh / agent collision. Will be cleanup later */
window.ticket_view = true;

var current_agents = {};
var current_agents_replying = {};

var customer_replies = 0;
var agent_replies = 0;
var private_notes = 0;
var broadcast_notes = 0;
var tasks = 0;
var assoc = 0;
var approvals = 0;
var child_tickets = 0;
var ar_ticket_updated = 0;

var conversations_count = 0;
var update_count = 0;

var ticket_status = {
  connected : false,
  ticket_draft: false
};

var CONVERSATIONS_GROUP = [ 'autorefresh_agent_reply', 'autorefresh_customer_reply', 'autorefresh_private_note', 'autorefresh_broadcast_note' ];
var UPDATES_GROUP = [ 'autorefresh_ticket_update', 'autorefresh_task', 'autorefresh_assoc', 'autorefresh_approval', 'autorefresh_child_ticket' ];

/**
 * Ticket Detail Page Auto refresh socket event handler
 *
 * @param action {String}
 * @param params {Object}
 * @param current_userid {String}
 */
function UpdateARNotification(action, params, current_userid){

  if(params["user_id"] !== +current_userid) {

      if (_.contains(CONVERSATIONS_GROUP, action)) {
          update_ar_counter("#new_conversation_message", ++conversations_count);
      } else if (_.contains(UPDATES_GROUP, action)) {
          
          var incr = (action === "autorefresh_ticket_update") ? params["total_prop_updates"] : 1;
          update_count += incr;

          update_ar_counter("#update_message", update_count);
      }
  }
}

// Updates UI with auto-refreshing action count
var update_ar_counter = function (id, count) {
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

    /*
       Since the notification banner is 'absolute'ly positioned, calculating the exact width manually..
    */

    // // has count ?
    // var nCount = $newConversationMsgDiv.data('count') || "";
    // var uCount = $updateMsgDiv.data('count') || "";

    // // extract count value from pseudo element
    // var nComputedStyleWidth = +getPseudoContent(newConvMsgSelector, 'before');
    // var uComputedStyleWidth = +getPseudoContent(updateMsgSelector, 'before');

    // var nc = nCount ? nComputedStyleWidth : '';
    // var uc = uCount ? uComputedStyleWidth : '';

    // // convert 'count' text & 'message' text into width in pixels
    // var w = (nCount ? (pseudoLength(nc) + pseudoLength($newConversationMsgDiv.text())) : 0)
    //     + (uCount ? (pseudoLength(uc) + pseudoLength($updateMsgDiv.text())) : 0);

    // // add up width for reload icon and spacing
    // var computedWidth = 70 + w;

    // jQuery('#ticket_detail_refresh_alert').width(computedWidth);
};



function AddAgents(params){
  // console.log('going into AddAgents ');
  for(var i=0; i< params.length; i++){
    var socket_id = params[i]["client_socket"] ? params[i]["client_socket"] : params[i]["socket_id"];
    if(params[i]["reply"] && params[i]["reply"]!= undefined){
      // console.log('The value of the replying is ');
      if(!current_agents_replying[params[i]["user_id"]]){
          current_agents_replying[params[i]["user_id"]] = {};
      }
      current_agents_replying[params[i]["user_id"]][socket_id] = {
        "user_name": params[i]["user_name"]
      }    
    }
    else{
      // console.log('not replying')
      if(!current_agents[params[i]["user_id"]]){
          current_agents[params[i]["user_id"]] = {};
      }
      current_agents[params[i]["user_id"]][socket_id] = {
        "user_name": params[i]["user_name"]
      }
    }
  }
}

function RemoveAgents(params){
  // console.log('Going to remove the agent ',params);
  if(params["reply"]){
    if(current_agents_replying[params["user_id"]]){
      if(current_agents_replying[params["user_id"]][params["socket_id"]]){
        delete current_agents_replying[params["user_id"]][params["socket_id"]]
      }
    }
    if(Object.keys(current_agents_replying[params["user_id"]]).length == 0){
        delete current_agents_replying[params["user_id"]]
    }
    if(!current_agents[params["user_id"]]){
      current_agents[params["user_id"]] = {}
    }
    current_agents[params["user_id"]][params["socket_id"]] = {
      "user_name" : params["user_name"]
    }
  }
  else{
    if(current_agents[params["user_id"]]){
      if(current_agents[params["user_id"]][params["socket_id"]]){
        delete current_agents[params["user_id"]][params["socket_id"]]
      }
    }
    if(Object.keys(current_agents[params["user_id"]]).length == 0){
        delete current_agents[params["user_id"]]
    }    
  }
}

function RemoveAgentsSocket(params){
  for(var key in current_agents_replying){
    for(var id in current_agents_replying[key]){
      if(params["socket_id"] == id){
        delete current_agents_replying[key][id];
      }
    }
    if(Object.keys(current_agents_replying[key]).length == 0){
        delete current_agents_replying[key]
    }   
  }
  for(var key in current_agents){
    for(var id in current_agents[key]){
      if(params["socket_id"] == id){
        delete current_agents[key][id];
      }
    }
    if(Object.keys(current_agents[key]).length == 0){
        delete current_agents[key]
    }   
  }
}

var setEvents = function (hashed_params,current_username,current_userid) {   
    // console.log('setting events');      
    
    jQuery(function(){  
      jQuery('#agent_collision_placeholder').append(jQuery('#agent_collision_show').detach());
      jQuery('[data-note-type]').on("click.agent_collsion",function (e) {
        // console.log('clicking reply note');
        if(hashed_params && ticket_status.connected){
          ticket_status.draft = true;
          window.node_socket.emit('agent_collision_reply',{
            "user_name" : current_username,
            "user_id" : current_userid
          });
        }
      });

      jQuery('.reply_agent_collision').on("click.agent_collsion",function () {
        // console.log('clicking reply exit');
        if(hashed_params){
          ticket_status.draft = false;
          window.node_socket.emit('agent_collision_reply_stop',{
            "user_name" : current_username,
            "user_id" : current_userid
          });
        }
      });
    });
};


window.agentcollision = function(server,hashed_params,current_username,current_userid, draft, socket_client)
{
  setEvents(hashed_params,current_username,current_userid,draft);
  ticket_status.draft = draft;
  // console.log('The value of server is ',server);
  var node_socket = socket_client.connect(server, {
      'force new connection'      : true,
      'sync disconnect on unload' : true,
      'reconnectionDelay'         : 9000,
      'reconnectionDelayMax'      : 60000,
      'reconnectionAttempts'      : 5
  });
  window.node_socket = node_socket;
  node_socket.on('connect', function(){
    // console.log('I have ticket_status.connected details page');
  });
  node_socket.on('agent_collision',function(data){
    if(data.action === 'connect'){
      hashed_params['previous_clients'] =[];
      node_socket.emit('agent_collision_connect',hashed_params);
    }
  });

  node_socket.on('connection_complete',function(){
      // console.log('I have connection complete '+draft);
      ticket_status.connected = true;
      if(ticket_status.draft){
        node_socket.emit('agent_collision_reply',{
          "user_name" : current_username,
          "user_id" : current_userid
        });
      }
  });

  node_socket.on('view_event', function(params){
    // console.log('have view here',params);
    // console.log('The current socket_id is '+node_socket.id);
    if(params["user_id"] != current_userid && params['user_name'] != current_username){
     AddAgents([params]);
    }
  });

  node_socket.on('previous_clients',function(params){
      // console.log('The value of the other clients is',params);
      AddAgents(params["concurrent_users"]);
      // console.log('The value of the current agent si s',current_agents);
  });

  node_socket.on('current_agent_leaving',function(params){
    // console.log('We have a current agents leaving');
    RemoveAgentsSocket(params);
  });

  node_socket.on('ticket_reply_event', function(params){
    // console.log('going to reply event ',params);
    if(params["user_id"] != current_userid && params['user_name'] != current_username){
      params["reply"] = true;
      AddAgents([params]);
    }
  });

  node_socket.on('ticket_reply_event_stop', function(params){
    // console.log('have reply stop here',params);
    if(params["user_id"] != current_userid && params['user_name'] != current_username){
      params["reply"] = true;
      RemoveAgents(params);
    }
  });

  //Autorefresh Event Starts here 
  
  node_socket.on('autorefresh_ticket_update', function(params){
    UpdateARNotification("autorefresh_ticket_update", params, current_userid);
  });

  node_socket.on('autorefresh_agent_reply', function(params){
    UpdateARNotification("autorefresh_agent_reply", params, current_userid);
  });

  node_socket.on('autorefresh_customer_reply', function(params){
    UpdateARNotification("autorefresh_customer_reply", params, current_userid);
  });

  node_socket.on('autorefresh_private_note', function(params){
    UpdateARNotification("autorefresh_private_note", params, current_userid);
  });

  node_socket.on('autorefresh_broadcast_note', function(params){
    UpdateARNotification("autorefresh_broadcast_note", params, current_userid);
  });

  // FS related updates
  node_socket.on('autorefresh_task', function(params){
    UpdateARNotification("autorefresh_task", params, current_userid);
  });

  node_socket.on('autorefresh_assoc', function(params){
    UpdateARNotification("autorefresh_assoc", params, current_userid);
  });

  node_socket.on('autorefresh_approval', function(params){
    UpdateARNotification("autorefresh_approval", params, current_userid);
  });

  node_socket.on('autorefresh_child_ticket', function(params){
    UpdateARNotification("autorefresh_child_ticket", params, current_userid);
  });

  node_socket.on('disconnect', function(){  
    // console.log('I am in disconnect');
    current_agents = {};
    current_agents_replying = {};
    ticket_status.connected = false;
  });
};
