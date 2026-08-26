/* jslint browser: true, devel: true */
/* global  App, FreshWidget, escapeHtml, window, jQuery, Iris, I18n, CustomEvent, document, pjaxify, Notification, localStorage, _, JST */
/* eslint-disable indent, strict, space-before-function-paren, space-before-blocks, no-param-reassign, no-extra-boolean-cast, keyword-spacing, max-len, vars-on-top, comma-dangle, no-plusplus */

/***** NOTE : Check user_notification.js file for agent side of iris functionality *****/

window.App = window.App || {};
(function($) {
  'use strict';

  function getContextIds() {
    var portal = window.portal;
  // Context ID represents the workspaces mapped to the portal.
  // There are mainly three possible cases:

  // 1. Only the global workspace is mapped:
  //    window.portal provides [1] we send [].
  //    In this case, we initialize IRIS to listen to all global and all workspaces notifications.

  // 2. Specific workspaces are mapped (e.g., [2, 3]):
  //    We pass these as context IDs.
  //    This ensures we receive notifications for both global and the mapped workspaces only.

  // 3. Mapped workspaces are deleted (empty array []):
  //    We send ["global"] as the context ID.
  //    This ensures we receive only global notifications.
    var ids = portal.workspace_ids;
    if (ids && ids.length === 0) return ["global"];
    return ids;
  }

  App.UserNotification = {
    notifications: [],
    allNotifications: [],
    approvalNotifications: [],
    discussionNotifications: [],
    allNotificationsGrouped: [],
    approvalNotificationsGrouped: [],
    discussionNotificationsGrouped: [],
    allNotifNextPage: '',
    approvalNotifNextPage: '',
    discussionNotifNextPage: '',
    preferences: null,
    muteState: false,
    allNotifFirstFetch: true,
    approvalNotifFirstFetch: true,
    discussionNotifFirstFetch: true,
    originalFavicon: "",
    userTypeAgent: null,
    settingsPrefGroup: {
      "service_request_approval": ["ticket_approval_requested", "ticket_approval_rerequested",
        "ticket_approval_requested_by_system", "ticket_approval_rerequested_by_system",
        "ticket_approval_delegated", "ticket_approval_redelegated",
        "ticket_approval_delegated_by_system", "ticket_approval_redelegated_by_system"
      ],
      "service_request_decision": ["ticket_approval_rejected", "ticket_approval_approved",
        "ticket_approval_approved_by_system", "ticket_approval_rejected_by_system",
        "ticket_approval_approved_after_cancellation", "ticket_approval_rejected_after_cancellation"
      ],
      "change_request": ["change_approval_requested", "change_approval_requested_by_system",
        "change_approval_rerequested", "change_approval_rerequested_by_system",
        "change_approval_delegated", "change_approval_redelegated",
        "change_approval_delegated_by_system", "change_approval_redelegated_by_system"
      ],
      "change_request_decision": ["change_approval_approved", "change_approval_rejected",
        "change_approval_approved_by_system", "change_approval_rejected_by_system"
      ],
      "article_request": ["article_approval_requested", "article_approval_delegated"],
      "article_request_decision": ["article_approval_approved", "article_approval_rejected"],
      "contract_request": ["contract_approval_requested", "contract_renewal_approval_requested"],
      "contract_decision": ["contract_approval_approved", "contract_approval_rejected"],
      "ticket_created": ["ticket_created"],
      "ticket_shared": ["ticket_shared"],
      "private_note_created": ["private_note_created"],
      "public_note_created": ["public_note_created"],
      "customer_response_created": ["customer_response_created"],
      "ticket_assigned_to_group": ["ticket_assigned_to_group", "ticket_assigned_to_group_on_update"],
      "ticket_assigned": ["ticket_assigned_to_agent", "ticket_assigned_to_agent_on_update"],
      "ticket_status_updated": ["ticket_resolved_on_update", "ticket_closed_on_update",
        "ticket_resolved", "ticket_closed"
      ],
      "discussion_on_assigned_task": ["discussion_on_assigned_task"],
      "discussion_on_mentioned_task": ["discussion_on_mentioned_task"],
      "restricted_group_approval": ["restricted_group_approval_requested", "restricted_group_approval_rerequested"],
      "journey_request_status": ["journey_request_status"],
      "journey_task_assigned": ["journey_task_assigned"],
      "journey_task_reassigned": ["journey_task_reassigned"],
      "journey_task_status": ["journey_task_status"],
      "journey_task_unassigned": ["journey_task_unassigned"],
      "journey_task_reminder": ["journey_task_reminder"],
      "journey_approval": ["journey_approval_requested"]
    },
    approvalTabPrefGroups: ["service_request_approval", "change_request", "article_request", "contract_request", "restricted_group_approval", "journey_approval"],//Array of approval notification type arrays
    discussionTabPrefGroups: ["discussion_on_assigned_task", "discussion_on_mentioned_task"], // List of discussion notification types
    userNotificationEvents: {},
    approval_notif_arr: [],
    discussion_notif_arr: [],
    approval_notif_type_string: '',
    discussion_notif_type_string: '',
    scrollData: {
      dataLoading: false
    },
    initialize: function(jwt, userType) {
      var self = this;

      // Store the current favicon for later use
      self.originalFavicon = $('[rel="canonical shortcut icon"]').attr("href");

      self.stringifyNotificationTypes();
      self.initIris(jwt, userType);
      self.fetchCounts();
      self.bindDocumentClick();
      self.bindNotification();
      self.bindNotificationClick();
      self.bindLoadMoreNotifications();
      self.bindReadAll();
      self.bindShowPreferencesClick();
      self.bindShowNotificationsClick();
      self.bindPrefClick();
      self.bindEnableDesktopNotifications();
      self.bindMuteChange();
      self.identifyTab();
      self.bindChangeFilter();
    },
    getJwt: function(done) {
      $.get('/notification/user_notification/token', function(result) {
        if (result && result.jwt) {
          done(result.jwt);
        } else {
          console.error('Could not get the JWT.');
        }
      });
    },
    initIris: function(jwt, userType) {
      var self = this, tabType, isApprovalType, isDiscussionType, newNotificationType, emptyNotificationMsg;
      var contextIds = getContextIds();
      self.userTypeAgent = userType;
      if (window.Iris && window.RTS && window.PUBSUBio) {
        self.iris = new Iris({
          jwt: jwt,
          live: true,
          contextIds: contextIds,
          enableContextPipesLiveNotifications:true,
          onNotification: function(data) {
            if (!data.msg) { return; }
            data = JSON.parse(JSON.parse(data.msg).payload);

            if (!!data.system) { self.syncNotificationStates(data.system); return; }

            if (!data.extra) { return; }
            data.extra = JSON.parse(data.extra);
            var actionObj = self.flattenNotificationObject(data);

            actionObj.defaultValue = ''; // When I18n translation is missing.
            actionObj.delegation_start_date = new Date(actionObj.start_date).toString('dd MMM yyyy - h:mm tt');
            actionObj.delegation_end_date = new Date(actionObj.end_date).toString('dd MMM yyyy - h:mm tt');
            if (actionObj.due_date) {
              actionObj.due_date = new Date(actionObj.due_date).toString('dd MMM yyyy');
            }

            self.handleStatus(data.notification_type, actionObj);
            var action = I18n.t('user_notifications.' + data.notification_type, actionObj);
            var actionType = I18n.t('user_notifications.types.' + data.notification_type, actionObj);
            var notifi_subject = (typeof(data.extra.subject) !== 'undefined' && data.extra.subject.indexOf('#{object.') == -1) ? escape(data.extra.subject) : "";
            if (!self.userTypeAgent && (data.notification_type === ("public_note_created" || "public_note_created_by_system"))) {
              action = I18n.t('user_notifications.' + data.notification_type + '_requster', actionObj);
              actionType = I18n.t('user_notifications.types.' + data.notification_type + '_requster', actionObj);
            }
            var actorText = '';
            if (data.actor.length) actorText = data.actor.indexOf('#{') !== -1 ? data.extra.actor_name : data.actor;
            if (parseInt(data.extra.actor_id) === 0) actorText = "System";
            var notification = {
              content: '<span>' + actorText + '</span>' + ' ' + action,
              content_text: actorText + ' ' + action,
              created_at: data.extra.action_date || data.created_at,
              updated_at: data.extra.updated_at,
              notification_type: actionType,
              subject: notifi_subject,
              unreadIds: data.id + '',
              action_url: data.extra.action_url,
              actor_text: data.actor,
              actor_id: data.extra.actor_id,
              notification_type_name: data.notification_type
            };

            self.allNotifications.unshift(data);
            isApprovalType = self.approval_notif_arr.includes(data.notification_type);
            isDiscussionType = self.discussion_notif_arr.includes(data.notification_type);

            if(isApprovalType){
              self.approvalNotifications.unshift(data);
              newNotificationType = 'approval';
            } else if (isDiscussionType) {
              self.discussionNotifications.unshift(data);
              newNotificationType = 'discussion';
            }

            if($("#user-notifications-popover").is(':visible')) {
              tabType = self.getSelectedTab();
              if(tabType == 'all' || tabType == newNotificationType){
                emptyNotificationMsg = $('.no-notification-message');
                if(emptyNotificationMsg.length > 0) {
                  emptyNotificationMsg.remove();
                }
                self.renderOneNotification(notification);
                self.setScrollData();
              }
            }
            
            self.setSeenIndicator(false);
            self.readAllButtonCheck();
            self.fetchCounts(); // to set unseen count 

            // Generate the desktop notification
            self.notify(data.id, notification);

            if (data.notification_type === 'discussion') {
              var collabEvent = new CustomEvent('collabNoti', {
                detail: {
                  ticket_id: data.extra.ticket_id,
                  noti_id: data.id
                }
              });
              document.dispatchEvent(collabEvent);
            }
          }
        });
      }
    },
    // to stringify notifications types to single comma separated string
    stringifyNotificationTypes: function(){
      var notificationTypes = [ "approval", "discussion" ];
      var self = this;
      notificationTypes.forEach(function(category){
        $.each(self[category + "TabPrefGroups"], function(k,v){
          self[category + "_notif_arr"] = self[category + "_notif_arr"].concat(self.settingsPrefGroup[v]);
        });
        self[category + "_notif_type_string"] = self[category + "_notif_arr"].join();
      })
    },

    seenAll: function() {
      var self = this;
      if ($('#user-notification-icon').hasClass('unseen') && self.iris) {
        self.iris.seenAll(function() {
          self.setSeenIndicator(true);
          self.setReadorSeenForNotifiations('seen_at');
        }, false);
      }
    },
    setSeenIndicator: function(bool) {
      $('#user-notification-icon').toggleClass('unseen',!bool);
    },
    setNotificationFavicon: function(bool) {
      if (this.originalFavicon) {
        var link = document.querySelector("link[rel*='icon']") || document.createElement('link');
        link.type = 'image/x-icon';
        link.rel = 'shortcut icon';
        link.href = bool ? '/images/logos/misc/freshservice_notify_favicon.ico' : this.originalFavicon;
        document.getElementsByTagName('head')[0].appendChild(link);
      }
    },
    setUnseenCount: function(unreadCount) {
      if (unreadCount <= 99) {
        $(".unseen-count").text(unreadCount);
      } else {
        $(".unseen-count").text("99+");
      }
    },
    fetchCounts: function() {
      var self = this;
      if (self.iris) {
        self.iris.fetchCounts(function(err, result) {
          if (result && result.unseen > 0) {
            self.setSeenIndicator(false)
            self.setUnseenCount(result.unseen);
          }
        });
      }
    },
    fetchNotifications: function(tabType, done) {
      var self = this, _scrollCont= $("#notification-scroll-container"), _tabNotifList = _scrollCont.find('.notifications-list');
      if(self.iris){
        _scrollCont.addClass("loading");
        _tabNotifList.attr("aria-busy", "true");
        function callbackFromFetch(err, result){
          if(!err){
            if(result){
              if(self[tabType+'NotifFirstFetch']){
                self[tabType+'NotifFirstFetch'] = false;
                self[tabType+'Notifications'] = [];
                self[tabType+'NotificationsGrouped'] = [];
                if(result.notifications.length == 0){
                  _tabNotifList.html("<div class='read no-notification-message'>" + I18n.t('user_notifications.no_new_notifications') + "</div>").attr("aria-busy", "false");
                  _scrollCont.removeClass("loading");
                  return;
                }
              }
              if(result.notifications.length){
                self[tabType+'Notifications'] = self[tabType+'Notifications'].concat(result.notifications);
                self.notifications = result.notifications;
                self[tabType+'NotifNextPage'] = result.next_page;
                self.renderNotifications(tabType);
                !!self[tabType+'NotifNextPage'] ? self.showLoadMoreButton() : self.hideLoadMoreButton();
              }
            }
            self.notifications = []; //reset for next call
          }

          _scrollCont.removeClass("loading");
          _tabNotifList.attr("aria-busy", "false");
          if(done) done();
        }

        if(!self[tabType+'NotifFirstFetch'] && !!self[tabType+'NotifNextPage']){
          if (tabType === "approval" || tabType === "discussion") {
            self.iris.fetchNextNotifications(callbackFromFetch, self[tabType + 'NotifNextPage'], self[tabType + "_notif_type_string"])
          } else {
            self.iris.fetchNextNotifications(callbackFromFetch, self[tabType + 'NotifNextPage'])
          }
        } else {
          if (tabType === "approval" || tabType === "discussion") {
            self.iris.fetchNotifications(callbackFromFetch, self[tabType + "_notif_type_string"])
          } else {
            self.iris.fetchNotifications(callbackFromFetch);
          }
        }
      }
    },
    fetchUserPreferences: function(done) {
      if (!this.iris) { return done('Iris not found.'); }
      this.iris.getUserPreferences(done);
    },
    setUserPreference: function(pref, done) {
      if (!this.iris) { return done('Iris not found.'); }
      this.iris.setUserPreference(pref, done);
    },
    bindDocumentClick: function() {
      var self = this;
      $(document).on('click.usernotification', function(ev) {
        var parentCheck = $(ev.target).parents('#user-notifications-popover');
        if (!parentCheck.get(0)) {
          $('#notification-scroll-container').scrollTop(0);
          self.unbindScroll();
        }
      });
    },
    bindNotification: function() {
      var self = this, tabType;
      $(document).on('click.usernotification', '#user-notification-icon', function(ev) {
        ev.stopPropagation();
        if (!$('#user-notifications-popover').hasClass('open')) {
          self.bindScroll();
          self.seenAll();
        }
        tabType = self.getSelectedTab();
        if(self[tabType+'NotifFirstFetch']) {
          self.fetchNotifications(tabType);
        } else {
          self[tabType+'NotificationsGrouped'] = [];
          self.notifications = self[tabType+'Notifications'];
          self.renderNotifications(tabType);
        }
        self.settingsHelpMsg();
      });
    },
    bindReadAll: function() {
      var self = this;
      $(document).on('click.usernotification', '.user-notifications-read-all', function(ev) {
        ev.preventDefault();
        ev.stopPropagation();
        if (self.iris) {
          self.iris.readAll(function(err) {
            if (!err) {
              $('#user-notifications-popover .notifications-list a').removeClass('unread').addClass('read').data('unreadIds', '');
              self.setReadorSeenForNotifiations('read_at');
              self.readAllButtonCheck();
            }
          }, false);
        }
        self.seenAll();
      });
    },
    // updates the read or seen status of a notification specific to the section like approval | discussion
    setStatusForNotificationCategory: function(prop, readId, current_dateString, category){
      var self = this, shouldUpdate, i;
      for (i = 0; i < self[category + "Notifications"].length; i++) {
          shouldUpdate = (readId === undefined) || (readId && self[category + "Notifications"][i].id === readId);
          if(!self[category + "Notifications"][i][prop] && shouldUpdate){
              self[category + "Notifications"][i][prop] = current_dateString;
          }
      }
    },
    setReadorSeenForNotifiations: function(prop,readId){
        var self = this;
        var current_dateString = new Date().toISOString();

        self.setStatusForNotificationCategory(prop, readId, current_dateString, "all");
        self.setStatusForNotificationCategory(prop, readId, current_dateString, "approval");
        self.setStatusForNotificationCategory(prop, readId, current_dateString, "discussion");
    },
    markNotificationRead: function(elem, cb) {
      var self = this;
      if (elem.hasClass('unread') && !!elem.data('unreadIds')) {
        var unreadIds = elem.data('unreadIds');
        var markReadId = unreadIds;
        unreadIds = (typeof unreadIds === 'number') ? [unreadIds + ''] : unreadIds.split(',');
        if (self.iris) {
          self.iris.readNotification(unreadIds, function(err, res) {
            if (res) {
              elem.addClass('read').removeClass('unread');
              self.setReadorSeenForNotifiations('read_at',markReadId);
              self.readAllButtonCheck();
              cb && cb(err, res);
            }
          }, false);
        }
      } else if (typeof pjaxify == 'undefined') {
        cb(false);
      }
    },
    syncNotificationStates: function(data) {
      var self = this;
      switch (data.event) {
        case 'read':
          {
            if (data.id > 0) { self.syncNotificationRead(data.id); }
            break;
          }
        case 'read_all':
          {
            self.syncNotificationReadAll();
            break;
          }
        case 'seen_all':
          {
            self.syncNotificationSeenAll();
            break;
          }
      }
    },
    syncNotificationRead: function(id) {
      // Get the elements which have unread ids matching the id received
      $('.notifications-list [data-unread-ids*=' + id + ']').each(function() {
        var unreadIds = ($(this).data('unreadIds') + '').split(',');
        // If the id exists in the unreadIds array (doubel check as jQuery selector might have matched part of the notification id)
        if (unreadIds.indexOf(id + '') >= 0) {
          // Remove the id from the unreadIds array
          unreadIds.splice(unreadIds.indexOf(id + ''), 1);
          $(this).data('unreadIds', unreadIds.join(','));

          // If all the notifications are read, change the visual state.
          if (unreadIds.length === 0) {
            $(this).addClass('read').removeClass('unread');
          }
        }
      });
      this.readAllButtonCheck();
    },
    syncNotificationReadAll: function() {
      $('#user-notifications-popover .notifications-list a').removeClass('unread').addClass('read').data('unreadIds', '');
      this.readAllButtonCheck();
    },
    syncNotificationSeenAll: function() {
      this.setSeenIndicator(true);
    },
    bindNotificationClick: function() {
      var self = this;
      $(document).on('click.usernotification', '#user-notifications-popover .notifications-list a', function(ev) {
        var elem = $(this);
        // check for ember route 
        var anchorElement = $(ev.currentTarget).attr('href');
        if (anchorElement && anchorElement.indexOf('/a/') >= 0) {
          window.open(anchorElement, "_blank");
          return true;
        }
        $('main').html('');
        if (ev.ctrlKey || ev.metaKey || ev.shiftKey ) {
          return true;
        } else {
          ev.preventDefault();
          ev.stopPropagation();
          elem.attr("href", elem.attr("href").replace("/helpdesk/tickets/", "/support/tickets/"));
          self.markNotificationRead(elem, function(err, res) {
            if (!err && typeof pjaxify == 'undefined') {
              var href = elem.attr('href');
              $('#user-notification-icon').click();
              if(href.indexOf('/support/') === 0 && !isSkinnedPage())
                page(href);
              else
                window.location.href = href;
            }
          });
        }
      });
    },
    bindLoadMoreNotifications: function() {
      var self = this, curScrollTop, tabType, _scrollElementTop, notifList;

      $("#notification-scroll-container").on("scroll", function(e) {
        _scrollElementTop = (e.target == document) ? document.documentElement.scrollTop : e.target.scrollTop;
        if (((self.scrollData._scrollerHeight + _scrollElementTop) > self.scrollData._distance) && !self.scrollData.dataLoading) {
          self.scrollData.dataLoading = true;
          notifList = $(this);
          curScrollTop = notifList[0].scrollTop;
          tabType = self.getSelectedTab();
          self.fetchNotifications(tabType, function() {
            notifList.animate({ scrollTop: curScrollTop + 300 }, 1000);
          });
        }
      });
    },
    loadMoreNotifications: function(tabType) {
      this.fetchNotifications(tabType);
    },
    bindScroll: function() {
      // Making sure we don't duplicate the bindings.
      this.unbindScroll();
      $(document).on('mousewheel.usernotification', '.notifications-list-wrapper', function(e, d) {
        var notifList = $('.notifications-list-wrapper');
        var scrollHeight = notifList.get(0).scrollHeight;
        var height = notifList.height();
        if ((this.scrollTop === (scrollHeight - height) && d < 0) || (this.scrollTop === 0 && d > 0)) {
          e.preventDefault();
        }
      });
    },
    unbindScroll: function() {
      $(document).off('mousewheel.usernotification');
    },
    bindShowPreferencesClick: function() {
      var self = this;
      $(document).on('click.usernotification', '.show-user-prefs', function() {
        $('.unp-list').addClass('hide');
        $('.notifications-preferences').addClass("loading");
        if (!$(".notif-pref-item").length) {
          var prefData = PARTIALS.notification_prefs({
            notificationPreference: window.IRIS_DATA.user_notification_preference
          });
          $(".notification-options").append($(prefData));
          var _soundToggle = document.getElementById("mute-notifications")
          var soundSwitch = new SimpleSwitch.Switch({
            element: _soundToggle,
          });
          // Add aria-labelledby to the track button for accessibility
          soundSwitch.track.setAttribute('aria-labelledby', 'mute-notifications-label');
        }
        $('.unp-prefs').removeClass('hide');
        self.onPrefsShow();
      });
    },
    bindShowNotificationsClick: function() {
      var self = this;
      $(document).on('click.usernotification', '.show-user-notifications', function() {
        $('.unp-list').removeClass('hide');
        $('.unp-prefs').addClass('hide');
      });
    },
    showTab: function(name) {
      $('.unp-prefs').addClass('hide');
      $('.unp-list').addClass('hide');
      $('.unp-' + name).removeClass('hide');
    },
    bindPrefClick: function() {
      var self = this, elem, isEnabled, ntype, pipe;
      $(document).on('change.usernotification', '.notif-pref-item input[type="checkbox"]', function() {
        elem = $(this);
        isEnabled = !elem.prop('checked');
        ntype = elem.data('ntype');
        pipe = elem.data('pipe');
        $.each(self.settingsPrefGroup, function(key, val) {
          if (key == ntype) {
            for (var i = 0; i < self.settingsPrefGroup[ntype].length; i++) {
              self.setUserPreference({
                notification_type: self.settingsPrefGroup[ntype][i],
                pipe: pipe,
                enabled: !isEnabled
              }, function(err) {
                if (!err) {
                  if (!isEnabled) {
                    elem.prop('checked', true);
                  } else {
                    elem.prop('checked', false);
                  }
                  $.each(self.settingsPrefGroup[ntype], function(k, v) {
                    self.preferences[v] = self.preferences[v] || {}; //New keys will not be present in iris preferences until entry is made
                    self.preferences[v][pipe] = !isEnabled;
                  });
                } else {
                  console.error('Could not set user preference.', err);
                }
              });
            }
          }
        });
      });
    },
    bindEnableDesktopNotifications: function() {
      var self = this;
      // Let's check if the browser supports notifications
      if (!('Notification' in window) || Notification.permission === 'granted') {
        $('.enable-desktop-notifications').addClass('hide');
        return;
      }

      if (Notification.permission === 'default') {
        self.desktopNotificationBtnMsg('default');
      }

      if (Notification.permission === 'denied') {
        self.desktopNotificationBtnMsg('denied');
      }
      $(document).on('click.usernotification', '.browser-notification-enable', function() {
        self.askNotificationPermission();
        self.desktopNotificationBtnMsg('help');
      });
    },
    bindMuteChange: function() {
      var self = this;
      if (localStorage.getItem('irisMuteState') === 'true') {
        self.muteState = true;
        $('#mute-notifications').prop('checked', false);
      } else if(!localStorage.getItem('irisMuteState')) {
        // set irisMuteState localStorage if doesn't exist
        self.fetchUserPreferences(function(err, preferences){
            if(!err){
                var notificationSoundPref = preferences.find(function(pref) {
                    return pref.notification_type == 'notification_sound';
                });
                if(notificationSoundPref && !notificationSoundPref.enabled) {
                    self.muteState = true;
                    $('#mute-notifications').prop('checked', false);
                    localStorage.setItem('irisMuteState', true);
                } else {
                    localStorage.setItem('irisMuteState', false);
                }
                self.mapUserPrefs(preferences);
            } else {
                console.error('Could not fetch user preferences');
            }
        });
      }
      $(document).on('change.usernotification', '#mute-notifications', function() {
		var isMuteState = $(this).prop('checked');
		self.setUserPreference({
			notification_type: 'notification_sound',
			pipe: 'rts',
			enabled: isMuteState
		}, function(err){
		    if(!err){
				self.muteState = isMuteState;
				localStorage.setItem('irisMuteState', !self.muteState);
			} else {
				console.error('Could not set user preference.', err);
			}
		});
      });
    },
    hideLoadMoreButton: function() {
      $("#notification-scroll-container").off("scroll").data("scroll-disabled", true);
    },
    showLoadMoreButton: function() {
      var self = this;
      if ($("#notification-scroll-container").data("scroll-disabled") == true)
        self.bindLoadMoreNotifications();
    },
    handleStatus: function(notification_type, actionObj) {
      const translateStatusForTypes = ['journey_request_status', 'journey_task_status'];
      if (translateStatusForTypes.includes(notification_type)) {
        actionObj.translated_status = I18n.t('js_translations.common.statuses.' + actionObj.status_name);
      }
    },
    getGroupedNotifications: function(tabType) {
      var collapsed = {}, n;
      for (var i = 0; i < this.notifications.length; i++) {
        n = this.notifications[i];
        if (typeof n.extra != "object") {
          n.extra = JSON.parse(n.extra);
        }
        n.extra.collapse_key = n.extra.collapse_key || new Date().getTime() + '' + i;
        collapsed[n.extra.collapse_key] = collapsed[n.extra.collapse_key] || { nArray: [], unreadIds: [], actor_ids: [], actor_names: [] };
        var cObj = collapsed[n.extra.collapse_key];

        cObj.nArray.push(n);

        // For unread notifications
        if (!n.read_at) { cObj.unreadIds.push(n.id); }

        // For multiple actors
        if (cObj.actor_ids.indexOf(n.extra.actor_id) === -1) {
          n.actor.indexOf('#{') !== -1 ? cObj.actor_names.push(n.extra.actor_name) : cObj.actor_names.push(n.actor)
          cObj.actor_ids.push(n.extra.actor_id);
        }

        // Set the seen indicator
        if (!n.seen_at) this.setSeenIndicator(false);
      }
      for (var key in collapsed) {
        var actor_text = '';
        var action_text = '';
        var ngroup = collapsed[key].nArray;
        var actors = collapsed[key].actor_names;
        var last = ngroup[0];
        var oldest = ngroup[0];

        for (var j = ngroup.length - 1; j >= 0; j--) {
          n = ngroup[j];
          if (!n.read_at) {
            var created = n.extra.action_date || n.created_at;
            var oldestCreated = oldest.extra.action_date || oldest.created_at;
            var isOlder = new Date(created) < new Date(oldestCreated);
            if (isOlder) oldest = n;
          }
        }

        actors[0] = this.safe(actors[0]);
        if (actors.length === 1) {
          if (actors[0].length) actor_text = actors[0];
        } else if (actors.length === 2) {
          actors[1] = this.safe(actors[1]);
          actor_text = I18n.t('user_notifications.actor_text_2', {
            actor_name_1: actors[0],
            actor_name_2: actors[1],
            defaultValue: ''
          });
        } else {
          actor_text = I18n.t('user_notifications.actor_text_multi', {
            actor_name_1: actors[0],
            more_actors_count: actors.length - 1,
            defaultValue: ''
          });
        }
        if (parseInt(last.extra.actor_id) === 0) actor_text = "System";

        var actionObj = this.flattenNotificationObject(last);
        actionObj.defaultValue = '';
        var action = 'user_notifications.' + last.notification_type;
        var actionType = I18n.t('user_notifications.types.' + last.notification_type, actionObj);
        var notifi_subject = (typeof(last.extra.subject) !== 'undefined' && last.extra.subject.indexOf('#{object.') == -1) ? escape(last.extra.subject) : "";
        if (!this.userTypeAgent && (last.notification_type === ("public_note_created" || "public_note_created_by_system"))) {
          action = 'user_notifications.' + last.notification_type + '_requster';
          actionType = I18n.t('user_notifications.types.' + last.notification_type + '_requster', actionObj);
        }
        if (typeof(actionObj.start_date) !== 'undefined') {
          actionObj.delegation_start_date = new Date(decodeURIComponent(actionObj.start_date).replace(/[ ]/, 'T').replace(/[ ]/, '')).toString('dd MMM yyyy - h:mm tt');
        }
        if (typeof(actionObj.end_date) !== 'undefined') {
          actionObj.delegation_end_date = new Date(decodeURIComponent(actionObj.end_date).replace(/[ ]/, 'T').replace(/[ ]/, '')).toString('dd MMM yyyy - h:mm tt');
        }
        if (actionObj.due_date) {
          actionObj.due_date = new Date(decodeURIComponent(actionObj.due_date)).toString('dd MMM yyyy');
        }

        this.handleStatus(last.notification_type, actionObj);
        if (ngroup.length > 1) {
          actionObj.count = ngroup.length;
          action_text = I18n.t(action + '_multi', actionObj);
        } else {
          action_text = I18n.t(action, actionObj);
        }
        this[tabType+'NotificationsGrouped'].push({
          content: '<span>' + actor_text + '</span>' + " " + action_text,
          content_text: actor_text + " " + action_text,
          created_at: (last.extra.action_date || last.created_at).replace(/[ ]/, 'T').replace(/[ ]/, ''),
          updated_at: (last.extra.action_date || last.extra.updated_at).replace(/[ ]/, 'T').replace(/[ ]/, ''),
          subject: notifi_subject,
          notification_type: actionType,
          unreadIds: collapsed[key].unreadIds.join(','),
          action_url: oldest.extra.action_url,
          actor_text: actor_text,
          actor_id: last.extra.actor_id,
          notification_type_name: last.notification_type
        });
      }
      return this[tabType+'NotificationsGrouped'].sort(function(a, b) {
        return new Date(b.created_at).getTime() - new Date(a.created_at).getTime();
      });
    },
    renderNotifications: function(tabType) {
      if (this.notifications.length === 0) {
        $("#notification-scroll-container .notifications-list").html("<div class='read no-notification-message'>" + I18n.t('user_notifications.v2.no_notifications') + "</div>");
        this.hideLoadMoreButton();
      } else {
        $("#notification-scroll-container .notifications-list").html('');
        var groupedNotifications = this.getGroupedNotifications(tabType);
        for (var i = groupedNotifications.length - 1; i >= 0; i--) {
          this.renderOneNotification(groupedNotifications[i]);
        }
        if (groupedNotifications.length < 8 && !!this[tabType+'NotifNextPage']) {
          this.loadMoreNotifications(tabType);
        }
        this.setScrollData();
      }
      this.readAllButtonCheck();
    },
    renderOneNotification: function(notification) {
      var updatedAt = new Date(notification.updated_at).toString('dd MMM yyyy - ' + UTIL_DATA.timeFormats.datejs);
      var nItem = PARTIALS.user_notification_item({
        unreadIds: notification.unreadIds,
        isUnRead: notification.unreadIds.length ? true : false,
        notification_type_name: unescape(notification.notification_type_name),
        updated_at: updatedAt,
        actor_text: notification.actor_text && notification.actor_text[0],
        actor_id: notification.actor_id ? notification.actor_id : false,
        actor_url: notification.actor_id ? "/users/" + notification.actor_id + "/profile_image_no_blank" : "",
        action_url: notification.action_url,
        notification_type: unescape(notification.notification_type),
        content: unescape(notification.content),
        subject: unescape(notification.subject)
      });
      $(nItem).prependTo("#user-notifications-popover .notifications-list");

    },
    readAllButtonCheck: function() {
      if (!$('#user-notifications-popover .notifications-list .unread').length) {
        $('.user-notifications-read-all').addClass('hide');
      } else {
        $('.user-notifications-read-all').removeClass('hide');
      }
    },
    flattenNotificationObject: function(notification) {
      var obj = {};
      var self = this;

      // Copy object
      for (var key in notification) {
        if (key !== 'extra') {
          obj[key] = self.safe(notification[key]);
        }
      }

      if (!notification.extra) {
        return obj;
      }

      if (typeof notification.extra === 'string') {
        obj.extra = JSON.parse(notification.extra);
      }

      for (var key2 in notification.extra) {
        obj[key2] = self.safe(notification.extra[key2]);
      }

      // Truncate the subject if it exists
      if (obj.object.length > 70) {
        obj.object = obj.object.substr(0, 67) + '...';
      }

      return obj;
    },
    onPrefsShow: function() {
      var self = this;
      // Check if preferences object exists, else fetch it
      if (!self.preferences) {
        self.fetchUserPreferences(function(err, prefs) {
          if (!err) {
            self.mapUserPrefs(prefs);
            self.renderPrefs();
          } else {
            console.error('Could not fetch user preferences');
          }
        });
      } else {
        self.renderPrefs();
      }
    },
    mapUserPrefs: function(prefs) {
      var self = this;
      // Given an array of prefs, creates the appropriate preference object.
      self.preferences = {};
      for (var i = prefs.length - 1; i >= 0; i--) {
        var p = prefs[i];
        self.preferences[p.notification_type] = self.preferences[p.notification_type] || {};
        if (p.pipe === 'android' || p.pipe === 'ios') p.pipe = 'mobile';
        self.preferences[p.notification_type][p.pipe] = p.enabled;
      }
    },
    renderPrefs: function() {
      // See which ones need to be disabled
      for (var ntype in this.preferences) {
        var pref = this.preferences[ntype];
        var orginalNtype = this.getSettingsName(ntype);
        for (var pipe in pref) {
          if (!pref[pipe]) {
            $('.notif-pref-item .npa-' + pipe + '[data-ntype=' + orginalNtype + '] input[type="checkbox"]').prop("checked", false);
          } else {
            $('.notif-pref-item .npa-' + pipe + '[data-ntype=' + orginalNtype + '] input[type="checkbox"]').prop("checked", true);
          }
        }
      }
      $('.notifications-preferences').removeClass("loading");
    },
    getSettingsName: function(notificationType) {
      for (var settingsGName in this.settingsPrefGroup) {
        for (var ntype in this.settingsPrefGroup[settingsGName]) {
          if (notificationType == this.settingsPrefGroup[settingsGName][ntype]) return settingsGName
        }
      }
    },
    notify: function(id, notification) {
      var self = this;
      var muteState = localStorage.getItem('irisMuteState') === 'true';
      if (!muteState && localStorage.getItem('activeIrisTab') === self.tabId) {
        // Play the notification sound
        $('.user-notification-sound')[0].play();
      }

      if (muteState !== self.muteState) {
        self.muteState = muteState;
        $('#mute_notification_sound').prop('checked', self.muteState);
        $('#mute_notification_sound').siblings('.toggle-button').toggleClass('active',muteState);
      }

      // Let's check if the browser supports notifications
      if (!('Notification' in window)) {
        console.log('This browser does not support desktop notification');
      } else if (Notification.permission === 'granted') {
        // If it's okay let's create a notification
        var n = new Notification(notification.notification_type.split("</i> ")[1], {
          body: notification.content_text,
          data: { url: notification.action_url },
          tag: id
        });
        n.onclick = function(event) {
          event.preventDefault();
          self.iris.readNotification([id], function() {}, false);
          if ((navigator.userAgent.indexOf('Safari') != -1 || /Edge/.test(navigator.userAgent)) && navigator.userAgent.indexOf('Chrome') == -1) {
            window.open(notification.action_url, '_blank');
          } else {
            window.open(event.currentTarget.data.url, '_blank');
          }
          event.currentTarget.close();
        };
      }
    },
    askNotificationPermission: function() {
      var self = this;
      Notification.requestPermission(function(permission) {
        if (permission === 'granted') {
          // Show a notification
          var n = new Notification("Woohoo!", {
            body: I18n.t('user_notifications.desktop_notifications_enabled'),
          });
          $('.enable-desktop-notifications').addClass('hide');
        } else if (permission === 'denied') {
          self.desktopNotificationBtnMsg('denied');
        } else {
          self.desktopNotificationBtnMsg('default');
        }
      });
    },
    desktopNotificationBtnMsg: function(msg) {
      $('.enable-desktop-notifications-button span').addClass('hide');
      $('.enable-desktop-notifications-button span.' + msg).removeClass('hide');
    },
    setDesktopNotificationMsg: function(permission) {
      $('.enable-desktop-notifications').addClass('hide');
      $('.enable-desktop-notifications.' + permission).removeClass('hide');
    },
    settingsHelpMsg: function() {
      if (localStorage.getItem('irisSettingsHelpText')) {
        $('.settings-help').hide();
      } else {
        $('.settings-help').show();
        localStorage.setItem('irisSettingsHelpText', true);
      }
    },
    identifyTab: function() {
      var self = this;

      function s4() {
        return Math.floor((1 + Math.random()) * 0x10000).toString(16).substring(1);
      }
      this.tabId = s4() + s4() + '-' + s4() + '-' + s4() + '-' + s4() + '-' + s4() + s4() + s4();
      this.identifyInterval = setInterval(function() {
        localStorage.setItem('activeIrisTab', self.tabId);
      }, 3000);
    },
    safe: function(str) {
      return escape(str);
    },
    destroy: function() {
      $(document).off('.usernotification');
      clearInterval(this.identifyInterval);
    },
    bindChangeFilter: function(ev) {
      var self = this, _scrollCont = $("#notification-scroll-container");
      $(document).on('click', '.notification-list-filter a', function(e) {
        var current_filter = $("div.notification-list-filter a.selected").attr("data-notify-filter"),
          new_filter = $(this).attr("data-notify-filter"),
          filter_changed = (new_filter != current_filter);
        e.preventDefault();
        $(".notification-list-filter a").removeClass("selected").attr("aria-pressed", false);
        $(this).addClass("selected").attr("aria-pressed", true);
        if(filter_changed) {
          _scrollCont.find(".notifications-list").html('');
          _scrollCont.addClass('loading');
          if(new_filter == 'approval' && self.approvalNotifFirstFetch) {
            self.fetchNotifications('approval');
          } else if (new_filter === 'discussion' && self.discussionNotifFirstFetch) {
            self.fetchNotifications('discussion');
          } else {
            self[new_filter+'NotificationsGrouped'] = [];
            self.notifications = self[new_filter+'Notifications'];
            self.renderNotifications(new_filter);
          }
          !!self[new_filter+'NotifNextPage'] ? self.showLoadMoreButton() : self.hideLoadMoreButton();
          _scrollCont.removeClass('loading').scrollTop(0);
        }
      });
    },
    getSelectedTab: function(){
      return $(".notification-list-filter a.selected").attr("data-notify-filter");
    },
    setScrollData: function() {
      var self = this,
        _container = document.getElementById("notification-scroll-container"),
        _scrollElementTop,
        _distance,
        _scrollerHeight;
      _distance = _container.children[0].offsetHeight;
      _scrollerHeight = _container.offsetHeight;
      self.scrollData = {
        _scrollerHeight: _scrollerHeight,
        _scrollElementTop: _scrollElementTop,
        _distance: _distance
      };
      self.scrollData.dataLoading = false;
    },
    getApprovalNotifications: function(){
      var self = this;
      return self.allNotifications.filter(function(notification) {
        return self.approvalTabPrefGroups.some(function(groupArr){
          return self.settingsPrefGroup[groupArr].indexOf(notification.notification_type) > -1
        })
      });
    }
  };
}(window.jQuery));