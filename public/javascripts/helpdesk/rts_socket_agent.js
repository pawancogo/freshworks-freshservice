window.detailsPageRtsUtils = (function () {
  var currentAgentId;
  var currentAgentViewing = {};
  var currentAgentReplying = {};
  this.agentsListCache = null;
  this.channelViewTicket = '';
  this.channelReplyWithTicket = '';
  this.channelAutoRefreshTicket = '';

  function createRtsInstance(
    connDetails, userId, ticketDisplayId, channelAutoRefreshTicket,
    channelViewTicket, channelReplyWithTicket, availableCacheAgents
  ) {

    this.agentsListCache = availableCacheAgents;
    currentAgentId = userId;
    this.channelViewTicket = channelViewTicket;
    this.channelReplyWithTicket = channelReplyWithTicket;
    this.channelAutoRefreshTicket = channelAutoRefreshTicket;

    var onConnectCallback = function () {
      subscribeChannelByName(channelViewTicket, false);
      subscribeChannelByName(channelViewTicket, true);
      subscribeChannelByName(channelReplyWithTicket, true);
      window.autoRefreshTicketDetailRtsUtils.subscribeChannelByName(channelAutoRefreshTicket, userId, ticketDisplayId);
      _initDomEvents();
    };

    window.rtsInstance = new RTS({
      accId: connDetails.rts_account_id,
      userId: userId,
      origin: connDetails.rts_url,
      token: connDetails.rts_token,
      serviceId: "freshservice",
      onConnect: onConnectCallback
    });

    // console.info('LOG: RTS Instance & socket ready :', window.rtsInstance);
  }

  function subscribeChannelByName(channelName, isNotify) {
    if (!window.rtsInstance) return;

    var callbackObj = {};
    //subscribe the notification based on flag
    if (isNotify) {
      callbackObj = {
        opt: 0,
        messageHandler: function (data) {
          if (window.rtsInstance) {
            var channelWhoChannelName = channelName;
            window.rtsInstance.channelWho(channelName, function (err, data) {
              if (data && data.msg) {
                var userListChannel = JSON.parse(data.msg);
                if (typeof (userListChannel.UserList) !== 'undefined') {
                  _addAgent(userListChannel.UserList, channelName)
                }
              }
            }, { "End": 10 });
          }
        }
      }
    } else {
      callbackObj = {
        opt: 513 //subscribe the notification 
      }
    }

    // console.info(`LOG: Subscribing channel ... (${isNotify ? channelName + '.notify' : channelName})`);

    window.rtsInstance.subscribeSocket(isNotify ? channelName + '.notify' : channelName, function () {
      if (isNotify) {
        if (window.rtsInstance) {
          var channelWhoChannelName = channelName;
          window.rtsInstance.channelWho(channelName, function (err, data) {
            if(data && data.msg) {
              var userListChannel = JSON.parse(data.msg);
              if (typeof (userListChannel.UserList) !== 'undefined') {
                _addAgent(userListChannel.UserList, channelName)
              }
            }
          }, { "End": 10 });
        }
      }
    }, callbackObj)
  }

  function _updateNotificationUiTicket(agentObj, channelType) {
    if (channelType === 'reply') {
      var currentAgentReplyflag = false;
      agentObj.forEach(function (i, k) {
        if (i[0] === currentAgentId) {
          currentAgentReplyflag = true;
        }
      })

      var currentReply = currentAgentReplyflag ? agentObj.length - 1 : agentObj.length;

      jQuery("#agents_replying").toggleClass("active", ((currentReply) > 0)).effect("highlight", {
        color: "#fffff3"
      }, 400);
      jQuery("#agents_replying .flip-back").html(currentReply);

    } else if (channelType === 'view') {

      // Deleting/changing agent to requester shows new agent in agent collision, Can use below code after permanent fix.
      // var currentAgentViewflag = false;
      // agentObj.forEach(function (agentId) {
      //   if (agentId[0] === currentAgentId) {
      //     currentAgentViewflag = true;
      //   }
      // })
      //
      // var currentView = currentAgentViewflag ? agentObj.length - 1 : agentObj.length
      // Temp fix
      var currentView = 0;
      agentObj.forEach(function (agentId) {
        if (agentId[0] !== currentAgentId && typeof (detailsPageRtsUtils.agentsListCache[agentId[0]]) !== 'undefined')
          currentView++;
      })

      // Temp fix end
      jQuery("#agents_viewing").toggleClass("active", ((currentView) > 0)).effect("highlight", {
        color: "#fffff3"
      }, function () {
        jQuery("#agents_viewing .flip-back").html(String(currentView));
      });
    }
  }

  function unSubscribeChannelByName(channelName, callback) {
    if (!window.rtsInstance) return;

    callback = callback || function () { };
    window.rtsInstance.unsubscribeSocket(channelName, callback, { opt: 0 });
    // console.log(`LOG: unSubscribeChannelByName... (${channelName})`);
  }

  function unSubscribeAllChannels(channelList, canCloseSocket) {
    if (!window.rtsInstance) return;

    // console.info(`LOG: unSubscribeAllChannels... (count=${channelList.length}, canCloseSocket=${canCloseSocket})`);
    // console.info('LOG: channelList :', channelList);

    var unsubscribedChannelCount = 0;
    channelList.forEach(function (channelName) {
      var counterCallBack = function () {
        unsubscribedChannelCount++;
        if (unsubscribedChannelCount === channelList.length) {
          // console.info('LOG: All channels unsubscribe complete, checking on socket closure now ..');
          if (canCloseSocket) {
            // console.info(`LOG: canCloseSocket=${canCloseSocket}`);
            _closeRTSSocket();
          }
        }
      };

      unSubscribeChannelByName(channelName, counterCallBack);
    });
  }

  function _closeRTSSocket() {
    window.rtsInstance && window.rtsInstance.close(function () {
      // console.log(`LOG: Socket close complete !!`);
    });
    window.rtsInstance = null;
  }

  //add Agents to channel based on channel name
  function _addAgent(agentObj, channelName) {
    var channelType = channelName.indexOf('reply') > 0 ? 'reply' : 'view';
    if (channelType === 'reply') {
      currentAgentReplying = agentObj
    } else if (channelType === 'view') {
      currentAgentViewing = agentObj;
    }
    _updateNotificationUiTicket(agentObj, channelType);
  }

  function _initDomEvents() {
    //attach view and reply icons as per socket agent view
    jQuery('#agent_collision_placeholder').append(jQuery('#agent_collision_show').detach());

    //on hover both view and reply icon show names 
    jQuery("[rel=notice-popover]").popover({
      html: true,
      trigger: "manual",
      content: function () {
        var container = "";
        if (jQuery(this).data("object") === "viewing") {
          currentAgentViewing.forEach(function (agentObj, elem) {
            //extract agent id from agent object check if current agent is active
            if (agentObj[0] !== currentAgentId && typeof (detailsPageRtsUtils.agentsListCache[agentObj[0]]) !== 'undefined') // Temp Fix
              container += "<div>" + (detailsPageRtsUtils.agentsListCache[agentObj[0]]) + "</div>";
            // Old Flow Below, L2 - Removing New agent show in Agent collision  ticket details page - FS-68400 - Deleting/changing agent to requester shows new agent in agent collision
            // Can use below code after Permanent fix
            // if (agentObj[0] !== currentAgentId)
            //   container += "<div>" + ((typeof (detailsPageRtsUtils.agentsListCache[agentObj[0]]) === 'undefined') ? "new agent" : detailsPageRtsUtils.agentsListCache[agentObj[0]]) + "</div>";
          })
        } else if (jQuery(this).data("object") === "replying") {
          currentAgentReplying.forEach(function (agentObj, elem) {
            if (agentObj[0] !== currentAgentId)
              container += "<div>" + detailsPageRtsUtils.agentsListCache[agentObj[0]] + "</div>";
          })
        }
        return container;
      },
      template: '<div class="arrow notice-arrow"></div><div class="ticket-notice-popover"><div class="title"></div><div class="content"><p></p></div></div>'
    }).on({
      mouseenter: function () {
        if (jQuery(this).hasClass("active")) {
          jQuery(this).popover('show');
        }
      },
      mouseleave: function () {
        jQuery(this).popover('hide');
      }
    });

    //on clicking on reply buttons
    jQuery('[data-note-type]').on("click.agent_collsion", jQuery.proxy(function () {
      detailsPageRtsUtils.subscribeChannelByName(detailsPageRtsUtils.channelReplyWithTicket, false);
      detailsPageRtsUtils.unSubscribeChannelByName(detailsPageRtsUtils.channelViewTicket);
    }, this));

    //on clicking on save or cancel reply 
    jQuery('.reply_agent_collision').on("click.agent_collsion", jQuery.proxy(function () {
      detailsPageRtsUtils.subscribeChannelByName(detailsPageRtsUtils.channelViewTicket, false);
      detailsPageRtsUtils.unSubscribeChannelByName(detailsPageRtsUtils.channelReplyWithTicket);
    }, this));

    function _onPageExit(options) {
      if (!window.rtsInstance) return;

      var unSubChannelList = [
        detailsPageRtsUtils.channelReplyWithTicket,
        detailsPageRtsUtils.channelViewTicket,
        detailsPageRtsUtils.channelViewTicket + '.notify',
        detailsPageRtsUtils.channelReplyWithTicket + '.notify'
      ];

      unSubChannelList.push(detailsPageRtsUtils.channelAutoRefreshTicket);

      detailsPageRtsUtils.unSubscribeAllChannels(unSubChannelList, options.canCloseSocket);
    }

    //on window exit unsubscribe both the channels 
    jQuery(window)
      .off('unload.socket_agent')
      .on('unload.socket_agent', function () {
        // console.info(`LOG: 'window.unload' detected. ${window.rtsInstance ? 'Unsubscribing all channels now and close socket' : ''}`);
        _onPageExit({ canCloseSocket: true });
      });

    //on pjax call unsubscribe both the channels 
    jQuery(document)
      .off('pjax:beforeSend.socket_agent')
      .on('pjax:beforeSend.socket_agent', function (event, xhr, settings, options) {
        // console.info(`LOG: 'pjax:beforeSend.socket_agent' detected. ${window.rtsInstance ? 'Unsubscribing all channels now and DO NOT close socket' : ''}`);
        _onPageExit({ canCloseSocket: false });
      });
    
    // on pjax-success, check the url and close the socket if navigating out to another page, else retain. !
    jQuery(document)
      .off('pjax:success.socket_agent')
      .on('pjax:success.socket_agent', function (event, xhr, settings, options) {
        // console.info(`LOG: 'pjax:success.socket_agent' detected. ${window.rtsInstance ? 'Unsubscribing all channels now, deciding on socket closure' : ''}`);

        if (window.location.href.indexOf('/helpdesk/tickets/') > -1) { 
          // navigation happens in the same ticket details page - for adjacent tickets, do not close the socket, do nothing
          // console.log(`LOG: Detected adjacent ticket navigation --> Not closing the socket`);
        } else {
          // navigating out of the page, close the socket !!
          // console.log(`LOG: Detected navigation out of the page --> Closing the socket`);
          _closeRTSSocket();
        }
      });

    //on pjax call to ember pages handling socket leave event
    jQuery(window)
      .off('EmberRouteDidChange.socket_agent')
      .on('EmberRouteDidChange.socket_agent', function () {
        // console.info(`LOG: 'EmberRouteDidChange.socket_agent' detected. ${window.rtsInstance ? 'Unsubscribing all channels now and close socket' : ''}`);
        _onPageExit({ canCloseSocket: true });
      });
  }

  return {
    createRtsInstance: createRtsInstance,
    subscribeChannelByName: subscribeChannelByName,
    unSubscribeChannelByName: unSubscribeChannelByName,
    unSubscribeAllChannels: unSubscribeAllChannels
  };
})();
