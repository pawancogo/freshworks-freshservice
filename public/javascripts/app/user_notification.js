/* jslint browser: true, devel: true */
/* global  App, FreshWidget, escapeHtml, window, jQuery, Iris, I18n, CustomEvent, document, pjaxify, Notification, localStorage, _, JST */
/* eslint-disable indent, strict, space-before-function-paren, space-before-blocks, no-param-reassign, no-extra-boolean-cast, keyword-spacing, max-len, vars-on-top, comma-dangle, no-plusplus */

/***** NOTE : Check iris_notifications.js file for portal v2 side of iris functionality *****/

window.App = window.App || {};
(function ($) {
    'use strict';

    function getContextIds() {
        var portal = window.portal;
        // Context ID represents the workspaces mapped to the portal.
        // There are mainly three possible cases:

        // 1. Only the global workspace is mapped:
        //    window.portal provides [1].
        //    In this case, we initialize IRIS to listen to all global and workspace notifications.

        // 2. Specific workspaces are mapped (e.g., [2, 3]):
        //    We pass these as context IDs.
        //    This ensures we receive notifications for both global and the mapped workspaces only.

        // 3. Mapped workspaces are deleted (empty array []):
        //    We send ["global"] as the context ID.
        //    This ensures we receive only global notifications.
        var ids =  (portal && portal.workspace_ids) || window.agentIrisContextIds || []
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
        isAgentPortal: false,
        originalFavicon: "",
        userTypeAgent: null,
        settingsPrefGroup: {
            "service_request_approval": ["ticket_approval_requested", "ticket_approval_rerequested",
                "ticket_approval_requested_by_system", "ticket_approval_rerequested_by_system",
                "ticket_approval_delegated", "ticket_approval_redelegated",
                "ticket_approval_delegated_by_system", "ticket_approval_redelegated_by_system"],
            "service_request_decision": ["ticket_approval_rejected", "ticket_approval_approved",
                "ticket_approval_approved_by_system", "ticket_approval_rejected_by_system",
                "ticket_approval_approved_after_cancellation", "ticket_approval_rejected_after_cancellation"],
            "change_request": ["change_approval_requested", "change_approval_requested_by_system",
                "change_approval_rerequested", "change_approval_rerequested_by_system",
                "change_approval_delegated", "change_approval_redelegated",
                "change_approval_delegated_by_system", "change_approval_redelegated_by_system"],
            "change_request_decision": ["change_approval_approved", "change_approval_rejected",
                "change_approval_approved_by_system", "change_approval_rejected_by_system"],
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
                "ticket_resolved", "ticket_closed"],
            "discussion_on_assigned_task": ["discussion_on_assigned_task"],
            "discussion_on_mentioned_task": ["discussion_on_mentioned_task"],
            "knowledge_cue_refreshed": ["knowledge_cue_refreshed"],
            "collab_hk": ["collab_hk_notify", "collab_hk_invite", "collab_hk_group_notify"],
            "restricted_group_approval": ["restricted_group_approval_requested", "restricted_group_approval_rerequested"],
            "journey_request_assigned": ["journey_request_assigned"],
            "journey_request_status": ["journey_request_status"],
            "journey_task_assigned": ["journey_task_assigned"],
            "journey_task_reassigned": ["journey_task_reassigned"],
            "journey_task_status": ["journey_task_status"],
            "journey_request_unassigned": ["journey_request_unassigned"],
            "journey_task_unassigned": ["journey_task_unassigned"],
            "journey_task_reminder": ["journey_task_reminder"],
            "journey_approval": ["journey_approval_requested"]
        },
        approvalTabPrefGroups: ["service_request_approval", "change_request", "article_request", "contract_request", "restricted_group_approval", "journey_approval"],//Array of approval notification type arrays
        discussionTabPrefGroups: ["discussion_on_assigned_task", "discussion_on_mentioned_task","collab_hk"], // List of discussion notification types
        userNotificationEvents: {},
        approval_notif_arr: [],
        discussion_notif_arr: [],
        approval_notif_type_string: '',
        discussion_notif_type_string: '',
        initialize: function (jwt, userType) {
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
        getJwt: function (done) {
            $.get('/notification/user_notification/token', function (result) {
                if (result && result.jwt) {
                    done(result.jwt);
                } else {
                    console.error('Could not get the JWT.');
                }
            });
        },
        initIris: function (jwt, userType) {
            var self = this, tabType, isApprovalType, isDiscussionType, newNotificationType, emptyNotificationMsg;
            var contextIds = getContextIds();
            self.isAgentPortal = $("#user-notifications-popover").hasClass('agent-portal-notif');
            self.userTypeAgent = userType;
            if (window.Iris && window.RTS && window.PUBSUBio) {
                self.iris = new Iris({
                    jwt: jwt,
                    live: true,
                    contextIds: contextIds,
                    enableContextPipesLiveNotifications: true,
                    onNotification: function (data) {
                        if (!data.msg) { return; }
                        data = JSON.parse(JSON.parse(data.msg).payload);

                        if (!!data.system) { self.syncNotificationStates(data.system); return; }

                        if (!data.extra) { return; }
                        data.extra = JSON.parse(data.extra);
                        var actionObj = self.flattenNotificationObject(data);

                        actionObj.defaultValue = ''; // When I18n translation is missing.
                        actionObj.delegation_start_date = moment(actionObj.start_date).format('DD MMM YYYY - h:mm a');
                        actionObj.delegation_end_date = moment(actionObj.end_date).format('DD MMM YYYY - h:mm a');
                        if (actionObj.due_date) {
                            actionObj.due_date = moment(actionObj.due_date).format('DD MMM YYYY');
                        }

                        self.handleStatus(data.notification_type, actionObj);
                        var action = I18n.t('user_notifications.' + data.notification_type, actionObj);
                        var actionType = I18n.t('user_notifications.types.' + data.notification_type, actionObj);
                        var notifi_subject = (typeof (data.extra.subject) !== 'undefined' && data.extra.subject.indexOf('#{object.') == -1) ? escape_tags(data.extra.subject) : "";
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
                            notification_type_name: data.notification_type,
                            is_agent_portal: self.isAgentPortal,
                            is_conv_portal: typeof (botSettings) != "undefined"
                        };

                        self.allNotifications.unshift(data);
                        isApprovalType = self.approval_notif_arr.includes(data.notification_type);
                        isDiscussionType = self.discussion_notif_arr.includes(data.notification_type);

                        if (isApprovalType) {
                            self.approvalNotifications.unshift(data);
                            newNotificationType = 'approval';
                        } else if (isDiscussionType) {
                            self.discussionNotifications.unshift(data);
                            newNotificationType = 'discussion';
                        }

                        if ($("#user-notifications-popover").is(':visible')) {
                            tabType = self.getSelectedTab();
                            if (tabType == 'all' || tabType == newNotificationType) {
                                emptyNotificationMsg = $('.no-notification-message');
                                if (emptyNotificationMsg.length > 0) {
                                    emptyNotificationMsg.remove();
                                }
                                self.renderOneNotification(notification);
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
        stringifyNotificationTypes: function () {
            var notificationTypes = ["approval", "discussion"];
            var self = this;
            notificationTypes.forEach(function (category) {
                $.each(self[category + "TabPrefGroups"], function (k, v) {
                    self[category + "_notif_arr"] = self[category + "_notif_arr"].concat(self.settingsPrefGroup[v]);
                });
                self[category + "_notif_type_string"] = self[category + "_notif_arr"].join();
            })
        },
        seenAll: function () {
            var self = this;
            if ($('#user-notification-icon').hasClass('unseen') && self.iris) {
                self.iris.seenAll(function () {
                    self.setSeenIndicator(true);
                    self.setReadorSeenForNotifiations('seen_at');
                }, false);
            }
        },
        setSeenIndicator: function (bool) {
            $('#user-notification-icon').toggleClass('unseen', !bool);
        },
        setNotificationFavicon: function (bool) {
            if (this.originalFavicon) {
                var link = document.querySelector("link[rel*='icon']") || document.createElement('link');
                link.type = 'image/x-icon';
                link.rel = 'shortcut icon';
                link.href = bool ? '/images/logos/misc/freshservice_notify_favicon.ico' : this.originalFavicon;
                document.getElementsByTagName('head')[0].appendChild(link);
            }
        },
        setUnseenCount: function (unreadCount) {
            if (unreadCount <= 99) {
                $(".unseen-count").text(unreadCount);
            } else {
                $(".unseen-count").text("99+");
            }
        },
        fetchCounts: function () {
            var self = this;
            if (self.iris) {
                self.iris.fetchCounts(function (err, result) {
                    if (result && result.unseen > 0) {
                        self.setSeenIndicator(false);
                        self.setUnseenCount(result.unseen);
                    }
                });
            }
        },
        fetchNotifications: function (tabType, done) {
            var self = this;
            if (self.iris) {
                function callbackFromFetch(err, result) {
                    if (!err) {
                        if (result) {
                            if (self[tabType + 'NotifFirstFetch']) {
                                self[tabType + 'NotifFirstFetch'] = false;
                                self[tabType + 'Notifications'] = [];
                                self[tabType + 'NotificationsGrouped'] = [];
                                if (result.notifications.length == 0) {
                                    $('#notifications-container .notifications-list').html("<a class='read no-notification-message'>" + I18n.t('user_notifications.no_new_notifications') + "</a>");
                                    return;
                                }
                            }
                            if (result.notifications.length) {
                                self[tabType + 'Notifications'] = self[tabType + 'Notifications'].concat(result.notifications);
                                self.notifications = result.notifications;
                                self[tabType + 'NotifNextPage'] = result.next_page;
                                self.renderNotifications(tabType);
                                self.setloadMoreButton(!!self[tabType + 'NotifNextPage']);
                            }
                        }
                        self.notifications = []; //reset for next call
                    }
                    if (done) done();
                }
                if (!self[tabType + 'NotifFirstFetch'] && !!self[tabType + 'NotifNextPage']) {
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
        fetchUserPreferences: function (done) {
            if (!this.iris) { return done('Iris not found.'); }
            this.iris.getUserPreferences(done);
        },
        setUserPreference: function (pref, done) {
            if (!this.iris) { return done('Iris not found.'); }
            this.iris.setUserPreference(pref, done);
        },
        bindDocumentClick: function () {
            var self = this;
            $(document).on('click.usernotification', function (ev) {
                var parentCheck = $(ev.target).parents('#user-notifications-popover');
                if (!parentCheck.get(0)) {
                    $('#notifications-container').scrollTop(0);
                    $('#user-notifications-popover').addClass('hide');
                    $('#user_notify_header').removeClass('open');
                    self.unbindScroll();
                }
            });
        },
        bindNotification: function () {
            var self = this, tabType, notifPopover = $('#user-notifications-popover');
            $(document).on('click.usernotification', '#user-notification-icon', function (ev) {
                ev.stopPropagation();
                notifPopover.toggleClass('hide');
                $('#user_notify_header').toggleClass('open');
                if (!notifPopover.hasClass('hide')) {
                    self.bindScroll();
                    self.seenAll();
                }
                tabType = self.getSelectedTab();
                if (self[tabType + 'NotifFirstFetch']) {
                    self.fetchNotifications(tabType);
                } else {
                    self[tabType + 'NotificationsGrouped'] = [];
                    self.notifications = self[tabType + 'Notifications'];
                    self.renderNotifications(tabType);
                }
                self.settingsHelpMsg();
            });
        },
        bindReadAll: function () {
            var self = this;
            $(document).on('click.usernotification', '.user-notifications-read-all', function (ev) {
                ev.preventDefault();
                ev.stopPropagation();
                if (self.iris) {
                    self.iris.readAll(function (err) {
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
        setStatusForNotificationCategory: function (prop, readId, current_dateString, category) {
            var self = this, shouldUpdate, i;
            for (i = 0; i < self[category + "Notifications"].length; i++) {
                shouldUpdate = (readId === undefined) || (readId && self[category + "Notifications"][i].id === readId);
                if (!self[category + "Notifications"][i][prop] && shouldUpdate) {
                    self[category + "Notifications"][i][prop] = current_dateString;
                }
            }
        },
        setReadorSeenForNotifiations: function (prop, readId) {
            var self = this;
            var current_dateString = new Date().toISOString();

            self.setStatusForNotificationCategory(prop, readId, current_dateString, "all");
            self.setStatusForNotificationCategory(prop, readId, current_dateString, "approval");
            self.setStatusForNotificationCategory(prop, readId, current_dateString, "discussion");

        },
        markNotificationRead: function (elem, cb) {
            var self = this;
            if (elem.hasClass('unread') && !!elem.data('unreadIds')) {
                var unreadIds = elem.data('unreadIds');
                var markReadId = unreadIds;
                unreadIds = (typeof unreadIds === 'number') ? [unreadIds + ''] : unreadIds.split(',');
                if (self.iris) {
                    self.iris.readNotification(unreadIds, function (err, res) {
                        if (res) {
                            elem.addClass('read').removeClass('unread');
                            self.setReadorSeenForNotifiations('read_at', markReadId);
                            self.readAllButtonCheck();
                            cb && cb(err, res);
                        }
                    }, false);
                }
            } else if (typeof pjaxify == 'undefined') {
                cb && cb(false);
            }
        },
        syncNotificationStates: function (data) {
            var self = this;
            switch (data.event) {
                case 'read': {
                    if (data.id > 0) { self.syncNotificationRead(data.id); }
                    break;
                }
                case 'read_all': {
                    self.syncNotificationReadAll();
                    break;
                }
                case 'seen_all': {
                    self.syncNotificationSeenAll();
                    break;
                }
            }
        },
        syncNotificationRead: function (id) {
            // Get the elements which have unread ids matching the id received
            $('.notifications-list [data-unread-ids*=' + id + ']').each(function () {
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
        syncNotificationReadAll: function () {
            $('#user-notifications-popover .notifications-list a').removeClass('unread').addClass('read').data('unreadIds', '');
            this.readAllButtonCheck();
        },
        syncNotificationSeenAll: function () {
            this.setSeenIndicator(true);
        },
        parseEmberActionUrl: function (url) {
            // TODO: remove regex and get all nessasary info from backend iris config service
            var baseRegex = '/helpdesk/tickets/([0-9]+)';
            var queryParam = '', subRegex = '';
            if (url.includes('#note')) {
                queryParam = '?focus_conversation=';
                subRegex = '.*#note([0-9]+)';
            } else if (url.includes('message=')) {
                queryParam = '?highlight=';
                subRegex = '.*message=([0-9]+)';
            }

            if (queryParam && subRegex) {
                var ticketIdRegex = new RegExp(baseRegex + subRegex)
                var result = ticketIdRegex.exec(url)
                if (result) {
                    var ticketId = result[1] || ''; // ticketId
                    // based on current url, either noteId or messageId
                    var noteOrMsgId = result[2] || '';
                    return '/a/tickets/' + ticketId + queryParam + noteOrMsgId;
                }
            }
            return null;
        },
        bindNotificationClick: function () {
            var self = this;
            $(document).on('click.usernotification', '#user-notifications-popover .notifications-list a', function (ev) {
                var elem = $(this);
                /* TODO: handle ember route for all urls, for now handling for helpdesk/tickets only

                   opening helpdesk/ticket urls in new tab, as backend middleware will redirect to /a/ticket
                   based on feature enable, as pjax approach will not work with ember pages, and ember transition will
                   be handled after GA. 
                   also constructing ember url in frontend for some urls, becasue when backend middleware will
                   redirect from helpdesk to ember, it will remove hash and queryparams from url.
                   after GA, BE needs to handle.
                   refer FS-91052 
                */
                // check for ember route
                var url = $(ev.currentTarget).attr('href');
                var newTabUrls = ['/post-incident-reports/'];
                const cmdKey = ev.ctrlKey || ev.metaKey || ev.shiftKey;
                /**
                 * if approval url, we will open in new tab, since we can't identify where it need to land in FE
                 * if ticket details url, and if iris config contain route info, to do ember transition, else open in new tab
                 */
                if (!cmdKey) {
                    var notificationId = $(ev.currentTarget).attr('data-notification-id');
                    var notification = self.allNotifications.find(function (x) {
                        return x.id === +notificationId
                    });
                    var emberRouteExist = Boolean(notification && notification.extra && notification.extra.route);
                    var isApprovalNotification = self.approvalTabPrefGroups.some(function (pref) {
                        return self.settingsPrefGroup[pref].includes(ev.currentTarget.dataset.notificationType)
                    })
                    var isTicketDetails = url.includes('/a/tickets') || url.includes('/helpdesk/tickets');
                    function closeNotificationPopup() {
                        var popoverElement = $('#user-notifications-popover');
                        if (popoverElement) {
                            popoverElement.toggleClass('hide');
                        }
                        return false;
                    }
                    if (isTicketDetails && emberRouteExist) {
                        // in iris config new property created with queryParams. prefix
                        // so we can construct queryParam hash here.
                        var queryParamKeyList = Object.keys(notification.extra)
                            .filter(function (e) {
                                return e.includes('queryParams.');
                            });
                        // iris configs contain different keys for display id
                        var displayId = notification.extra.ticket_display_id
                            || notification.extra.ticket_id
                            || notification.extra.display_id;

                        var queryParams;
                        if (queryParamKeyList.length > 0) {
                            queryParams = {};
                            queryParamKeyList.forEach(function (key) {
                                var queryParamName = key.split('.')[1];
                                queryParams[queryParamName] = notification.extra[key];
                            })
                        }

                        ev.preventDefault();
                        ev.stopPropagation();
                        var transitionOption = {
                            name: notification.extra.route,
                            models: displayId,
                        };
                        if (queryParams !== undefined) {
                            transitionOption.options = { queryParams: queryParams };
                        }
                        var jsnStringifyFn = (typeof ItilUtil !== 'undefined') ? ItilUtil.protoJSONStringify : JSON.stringify;
                        ev.currentTarget.dataset.emberTransition = jsnStringifyFn(transitionOption);

                        if ($ && $.pjax) {
                            $.pjax.click(ev, {
                                url: url,
                                container: '#ember-body-content',
                                timeout: -1
                            });
                            self.markNotificationRead(elem);
                            return closeNotificationPopup();
                        }
                    }
                    if (isTicketDetails || isApprovalNotification) {
                        window.open(url, '_blank')
                        self.markNotificationRead(elem);
                        return closeNotificationPopup(); // prevent current navigation
                    }
                }

                if (!cmdKey) {
                    var notificationId = $(ev.currentTarget).attr('data-notification-id');
                    var notification = self.allNotifications.find(function (x) {
                        return x.id === +notificationId
                    });
                    var emberRouteExist = Boolean(notification && notification.extra && notification.extra.route);
                    var isApprovalNotification = self.approvalTabPrefGroups.some(function (pref) {
                        return self.settingsPrefGroup[pref].includes(ev.currentTarget.dataset.notificationType)
                    })
                    var isChangeDetails = url.includes('/a/changes') || url.includes('/itil/changes');
                    function closeNotificationPopup() {
                        var popoverElement = $('#user-notifications-popover');
                        if (popoverElement) {
                            popoverElement.toggleClass('hide');
                        }
                        return false;
                    }
                    if (isChangeDetails && emberRouteExist) {
                        // in iris config new property created with queryParams. prefix
                        // so we can construct queryParam hash here.
                        var queryParamKeyList = Object.keys(notification.extra)
                            .filter(function (e) {
                                return e.includes('queryParams.');
                            });
                        // iris configs contain different keys for display id
                        var displayId = notification.extra.change_display_id
                            || notification.extra.change_id
                            || notification.extra.display_id;
                
                        var queryParams;
                        if (queryParamKeyList.length > 0) {
                            queryParams = {};
                            queryParamKeyList.forEach(function (key) {
                                var queryParamName = key.split('.')[1];
                                queryParams[queryParamName] = notification.extra[key];
                            })
                        }
                
                        ev.preventDefault();
                        ev.stopPropagation();
                        var transitionOption = {
                            name: notification.extra.route,
                            models: displayId,
                        };
                        if (queryParams !== undefined) {
                            transitionOption.options = { queryParams: queryParams };
                        }
                        var jsnStringifyFn = (typeof ItilUtil !== 'undefined') ? ItilUtil.protoJSONStringify : JSON.stringify;
                        ev.currentTarget.dataset.emberTransition = jsnStringifyFn(transitionOption);
                
                        if ($ && $.pjax) {
                            $.pjax.click(ev, {
                                url: url,
                                container: '#ember-body-content',
                                timeout: -1
                            });
                            self.markNotificationRead(elem);
                            return closeNotificationPopup();
                        }
                    }
                    if (isChangeDetails || isApprovalNotification) {
                        window.open(url, '_blank');
                        self.markNotificationRead(elem);
                        return closeNotificationPopup(); // prevent current navigation
                    }
                    // NOTE: It will be better if we move to array for scalability.
                    // In future, if any other urls need to be opened in new tab, we can add them to the array.
                    // And please move ember route url to above array if your touch any changes in ember route urls.
                    if (newTabUrls.some(tabUrl => url.includes(tabUrl))) {
                        window.open(url, '_blank');
                        self.markNotificationRead(elem);
                        return closeNotificationPopup();
                    }
                }

                if (ev.ctrlKey || ev.metaKey || ev.shiftKey || (url && url.indexOf('/a/') >= 0)) {
                    return true;
                } else {
                    var notificationType = $(ev.currentTarget).attr('data-notification-type');
                    const usehrefForTypes = ['journey_request_status',
                        'journey_task_assigned', 'journey_task_reassigned', 'journey_task_status', 'journey_task_unassigned', 'journey_task_reminder'
                    ];
                    if (usehrefForTypes.includes(notificationType)) {
                        // handled support portal urls here.
                        // With pjax, support pages are opened inside agent portal layout.
                        // So, doing full page refresh with anchor tag default behaviour by returning here.

                        // Before that, marking the notification as read.
                        self.markNotificationRead(elem);

                        return;
                    }

                    ev.preventDefault();
                    ev.stopPropagation();
                    
                    if (typeof (botSettings) != "undefined" && botSettings.bot_hash && !self.userTypeAgent) {
                        elem.attr("href", elem.attr("href").replace('#note', '/note').replace("/helpdesk/tickets/", "#tickets/show/"));
                    }
                    else if (typeof pjaxify !== 'undefined') {
                        if(window.location.pathname.includes('/itam/') && window.FSVueAppReady && window.setRefreshVueRoot) {
                            window.setRefreshVueRoot(false);
                            setTimeout(() => {
                                pjaxify(elem.attr('href'));
                            }, 1000);
                        } else {
                            pjaxify(elem.attr('href'));
                        }
                        $('#user-notifications-popover').toggleClass('hide');
                    }
                    self.markNotificationRead(elem, function (err, res) {
                        if (typeof (botSettings) != "undefined" && botSettings.bot_hash && !self.userTypeAgent) {
                            window.location.href = elem.attr("href");
                        }
                        else if (!err && typeof pjaxify == 'undefined') {
                            window.open(elem.attr('href'), "_self");
                        }
                    });
                }
            });
        },
        bindLoadMoreNotifications: function () {
            var self = this, loadButton, tabType, curScrollTop, notifContainer, noOfNotifications;
            $(document).on('click.usernotification', '#load-more-notifications', function (ev) {
                ev.stopPropagation();
                tabType = self.getSelectedTab();
                loadButton = $(this);
                loadButton.addClass('loading');
                notifContainer = $('#notifications-container');
                curScrollTop = notifContainer[0].scrollTop;
                noOfNotifications = self.allNotifications.length;

                self.fetchNotifications(tabType, function () {
                    notifContainer.animate({ scrollTop: curScrollTop + 300 }, 1000);
                    loadButton.removeClass('loading');
                    // Focus on the newly loaded notification
                    $('#notifications-container .notifications-list a').get(noOfNotifications).focus();
                });
            });
        },
        loadMoreNotifications: function (tabType) {
            this.fetchNotifications(tabType, function () {
                $('#notifications-container #load-more-notifications').removeClass('loading');
            });
        },
        bindScroll: function () {
            // Making sure we don't duplicate the bindings.
            this.unbindScroll();
            $(document).on('mousewheel.usernotification', '.notifications-list-wrapper', function (e, d) {
                var notifList = $('.notifications-list-wrapper');
                var scrollHeight = notifList.get(0).scrollHeight;
                var height = notifList.height();
                if ((this.scrollTop === (scrollHeight - height) && d < 0) || (this.scrollTop === 0 && d > 0)) {
                    e.preventDefault();
                }
            });
        },
        unbindScroll: function () {
            $(document).off('mousewheel.usernotification');
        },
        bindShowPreferencesClick: function () {
            var self = this;
            $(document).on('click.usernotification', '.show-user-prefs', function () {
                $('.unp-list').addClass('hide');
                $('.unp-prefs').removeClass('hide');
                self.onPrefsShow();
            });
        },
        bindShowNotificationsClick: function () {
            $(document).on('click.usernotification', '.show-user-notifications', function () {
                $('.unp-list').removeClass('hide');
                $('.unp-prefs').addClass('hide');
            });
        },
        showTab: function (name) {
            $('.unp-prefs').addClass('hide');
            $('.unp-list').addClass('hide');
            $('.unp-' + name).removeClass('hide');
        },
        bindPrefClick: function () {
            var self = this, elem, isEnabled, ntype, pipe;
            $(document).on('click.usernotification', '.notif-pref-item input', function (ev) {
                ev.preventDefault();
                elem = $(this);
                isEnabled = $(elem).is(':checked');
                ntype = elem.data('ntype');
                pipe = elem.data('pipe');
                $.each(self.settingsPrefGroup, function (key, val) {
                    if (key == ntype) {
                        for (var i = 0; i < self.settingsPrefGroup[ntype].length; i++) {
                            self.setUserPreference({
                                notification_type: self.settingsPrefGroup[ntype][i],
                                pipe: pipe,
                                enabled: isEnabled
                            }, function (err) {
                                if (!err) {
                                    if (!isEnabled) {
                                        elem.attr('aria-checked', false).prop('checked', false);
                                    } else {
                                        elem.attr('aria-checked', true).prop('checked', true);
                                    }
                                    $.each(self.settingsPrefGroup[ntype], function (k, v) {
                                        self.preferences[v] = self.preferences[v] || {}; //New keys will not be present in iris preferences until entry is made
                                        self.preferences[v][pipe] = isEnabled;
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
        bindEnableDesktopNotifications: function () {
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
            $(document).on('click.usernotification', '.browser-notification-enable', function () {
                self.askNotificationPermission();
                self.desktopNotificationBtnMsg('help');
            });
        },
        bindMuteChange: function () {
            var self = this;
            if (localStorage.getItem('irisMuteState') === 'true') {
                self.muteState = true;
                $('.mute-notifications').addClass('muted').attr('aria-pressed', true);
            } else if (!localStorage.getItem('irisMuteState')) {
                // set irisMuteState localStorage if doesn't exist
                self.fetchUserPreferences(function (err, preferences) {
                    if (!err) {
                        var notificationSoundPref = preferences.find(function (pref) {
                            return pref.notification_type == 'notification_sound';
                        });
                        if (notificationSoundPref && !notificationSoundPref.enabled) {
                            self.muteState = true;
                            $('.mute-notifications').addClass('muted').addClass('muted').attr('aria-pressed', true);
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

            $(document).on('click.usernotification', '.mute-notifications', function () {
                $(this).toggleClass('muted');
                $(this).attr('aria-pressed', $(this).hasClass('muted'));
                var isMuteState = $(this).hasClass('muted');
                self.setUserPreference({
                    notification_type: 'notification_sound',
                    pipe: 'rts',
                    enabled: !isMuteState
                }, function (err) {
                    if (!err) {
                        self.muteState = isMuteState;
                        localStorage.setItem('irisMuteState', isMuteState);
                    } else {
                        console.error('Could not set user preference.', err);
                    }
                });
            });
        },
        setloadMoreButton: function (bool) {
            $('#notifications-container #load-more-notifications').toggleClass('hide', !bool);
        },
        handleStatus: function(notification_type, actionObj) {
          const translateStatusForTypes = ['journey_request_status', 'journey_task_status'];
          if (translateStatusForTypes.includes(notification_type)) {
            actionObj.translated_status = I18n.t('js_translations.common.statuses.' + actionObj.status_name);
          }
        },
        getgroupedNotifications: function (tabType) {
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
                var notifi_subject = (typeof (last.extra.subject) !== 'undefined' && last.extra.subject.indexOf('#{object.') == -1) ? escape_tags(last.extra.subject) : "";
                if (!this.userTypeAgent && (last.notification_type === ("public_note_created" || "public_note_created_by_system"))) {
                    action = 'user_notifications.' + last.notification_type + '_requster';
                    actionType = I18n.t('user_notifications.types.' + last.notification_type + '_requster', actionObj);
                }
                if (typeof (actionObj.start_date) !== 'undefined') {
                    actionObj.delegation_start_date = moment(actionObj.start_date.replace(/[ ]/, 'T').replace(/[ ]/, '')).format('DD MMM YYYY - h:mm a');
                }
                if (typeof (actionObj.end_date) !== 'undefined') {
                    actionObj.delegation_end_date = moment(actionObj.end_date.replace(/[ ]/, 'T').replace(/[ ]/, '')).format('DD MMM YYYY - h:mm a');
                }
                if (actionObj.due_date) {
                    actionObj.due_date = moment(actionObj.due_date).format('DD MMM YYYY');
                }

                this.handleStatus(last.notification_type, actionObj);
                if (ngroup.length > 1) {
                    actionObj.count = ngroup.length;
                    action_text = I18n.t(action + '_multi', actionObj);
                } else {
                    action_text = I18n.t(action, actionObj);
                }
                const notificationWithoutUser = ['knowledge_cue_refreshed', 'ticket_approval_approved_after_cancellation', 'ticket_approval_rejected_after_cancellation'];
                if (notificationWithoutUser.includes(last.notification_type)) actor_text = '';
                var actionUrl = oldest.extra.action_url;

                // Check if occasional agent without daypass in support portal
                var dayPassConfigEl = $('.daypass-configs');    
                var isOccasionalAgentWithoutDaypass = dayPassConfigEl.length ? dayPassConfigEl.data().occasionalAgentWithoutDaypass : false;
                // need to handle this specific helpdesk/tickets case to all other notifications
                if (!isOccasionalAgentWithoutDaypass && actionUrl && actionUrl.includes('helpdesk/tickets')) {
                    /**  if iris config dont have ember_action_url, will try to parse action url,
                     * and at last changing helpdesk to a in url like => /helpdesk/tickets/<id> => /a/tickets/<id>
                    */
                    actionUrl = oldest.extra.ember_action_url
                        || this.parseEmberActionUrl(oldest.extra.action_url)
                        || oldest.extra.action_url.replace("helpdesk", "a");
                } else if (actionUrl && actionUrl.includes('itil/changes')) {
                    actionUrl = oldest.extra.ember_action_url || oldest.extra.action_url.replace("itil", "a");
                }
                this[tabType + 'NotificationsGrouped'].push({
                    content: '<span>' + actor_text + '</span>' + " " + action_text,
                    content_text: actor_text + " " + action_text,
                    created_at: (last.extra.action_date || last.created_at).replace(/[ ]/, 'T').replace(/[ ]/, ''),
                    updated_at: (last.extra.action_date || last.extra.updated_at).replace(/[ ]/, 'T').replace(/[ ]/, ''),
                    subject: notifi_subject,
                    notification_type: actionType,
                    unreadIds: collapsed[key].unreadIds.join(','),
                    action_url: actionUrl,
                    extra: oldest.extra,
                    id: oldest.id,
                    actor_text: actor_text,
                    actor_id: last.extra.actor_id,
                    notification_type_name: last.notification_type,
                    is_agent_portal: this.isAgentPortal,
                    is_conv_portal: typeof (botSettings) != "undefined"
                });
            }
            return _.sortBy(this[tabType + 'NotificationsGrouped'], function (a) {
                return -(new Date(a.created_at)).getTime();
            });
        },
        renderNotifications: function (tabType) {
            var notifListContainer = $('#notifications-container .notifications-list');
            if (this.notifications.length === 0) {
                notifListContainer.html("<a class='read no-notification-message'>" + I18n.t('user_notifications.no_new_notifications') + "</a>");
                this.setloadMoreButton(false);
            } else {
                notifListContainer.html('');
                var groupedNotifications = this.getgroupedNotifications(tabType);
                for (var i = groupedNotifications.length - 1; i >= 0; i--) {
                    this.renderOneNotification(groupedNotifications[i]);
                }
                if (groupedNotifications.length < 8 && !!this[tabType + 'NotifNextPage']) {
                    this.loadMoreNotifications(tabType);
                }
            }
            this.readAllButtonCheck();
        },
        renderOneNotification: function (notification) {
            var jstUrl = 'app/user_notifications/templates/user_notification_item';
            var nItem = JST[jstUrl](notification);
            $(nItem).prependTo('#user-notifications-popover .notifications-list');
        },
        readAllButtonCheck: function () {
            $('.user-notifications-read-all').toggleClass('hide', !$('#user-notifications-popover .notifications-list .unread').length);
        },
        flattenNotificationObject: function (notification) {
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
        onPrefsShow: function () {
            var self = this;
            // Check if preferences object exists, else fetch it
            if (!self.preferences) {
                self.fetchUserPreferences(function (err, prefs) {
                    if (!err) {
                        self.mapUserPrefs(prefs);
                        self.renderPrefs();
                        $('.notifications-preferences loader').addClass('hide');
                    } else {
                        console.error('Could not fetch user preferences');
                    }
                });
            } else {
                self.renderPrefs();
                $('.notifications-preferences loader').addClass('hide');
            }
        },
        mapUserPrefs: function (prefs) {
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
        renderPrefs: function () {
            // See which ones need to be disabled
            for (var ntype in this.preferences) {
                var pref = this.preferences[ntype];
                var orginalNtype = this.getSettingsName(ntype);
                for (var pipe in pref) {
                    $('.notif-pref-item .npa-' + pipe + '[data-ntype=' + orginalNtype + ']').attr('aria-checked', pref[pipe]).prop('checked', pref[pipe]);
                }
            }
            $('.notifications-preferences .loader').addClass('hide');
        },
        getSettingsName: function (notificationType) {
            for (var settingsGName in this.settingsPrefGroup) {
                for (var ntype in this.settingsPrefGroup[settingsGName]) {
                    if (notificationType == this.settingsPrefGroup[settingsGName][ntype]) return settingsGName
                }
            }
        },
        notify: function (id, notification) {
            var self = this;
            var muteState = localStorage.getItem('irisMuteState') === 'true';
            if (!muteState && localStorage.getItem('activeIrisTab') === self.tabId) {
                // Play the notification sound
                $('.user-notification-sound')[0].play();
            }

            if (muteState !== self.muteState) {
                self.muteState = muteState;
                $('#mute_notification_sound').prop('checked', self.muteState);
                $('#mute_notification_sound').siblings('.toggle-button').toggleClass('active', muteState);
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
                n.onclick = function (event) {
                    event.preventDefault();
                    self.iris.readNotification([id], function () { }, false);
                    if ((navigator.userAgent.indexOf('Safari') != -1 || /Edge/.test(navigator.userAgent)) && navigator.userAgent.indexOf('Chrome') == -1) {
                        window.open(notification.action_url, '_blank');
                    } else {
                        window.open(event.currentTarget.data.url, '_blank');
                    }
                    event.currentTarget.close();
                };
            }
        },
        askNotificationPermission: function () {
            var self = this;
            Notification.requestPermission(function (permission) {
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
        desktopNotificationBtnMsg: function (msg) {
            $('.enable-desktop-notifications-button > *').addClass('hide');
            $(".enable-desktop-notifications-button ." + msg).removeClass('hide');
        },
        setDesktopNotificationMsg: function (permission) {
            $('.enable-desktop-notifications').addClass('hide');
            $('.enable-desktop-notifications.' + permission).removeClass('hide');
        },
        settingsHelpMsg: function () {
            if (localStorage.getItem('irisSettingsHelpText')) {
                $('.settings-help').hide();
            } else {
                $('.settings-help').show();
                $('.help-text-close').click(function () {
                    $('.settings-help').hide();
                });
                localStorage.setItem('irisSettingsHelpText', true);
            }
        },
        identifyTab: function () {
            var self = this;
            function s4() {
                return Math.floor((1 + Math.random()) * 0x10000).toString(16).substring(1);
            }
            this.tabId = s4() + s4() + '-' + s4() + '-' + s4() + '-' + s4() + '-' + s4() + s4() + s4();
            this.identifyInterval = setInterval(function () {
                localStorage.setItem('activeIrisTab', self.tabId);
            }, 3000);
        },
        safe: function (str) {
            return escapeHtml(str);
        },
        destroy: function () {
            $(document).off('.usernotification');
            clearInterval(this.identifyInterval);
        },
        bindChangeFilter: function (ev) {
            var self = this;
            $(document).on('click', '.notification-list-filter a', function (e) {
                var current_filter = $("div.notification-list-filter a.selected").attr("data-notify-filter"),
                    new_filter = $(this).attr("data-notify-filter"),
                    filter_changed = (new_filter != current_filter),
                    loadMoreContainer = $('#notifications-container #load-more-notifications');
                e.preventDefault();
                $(".notification-list-filter a").removeClass("selected").attr("aria-selected", false);
                $(this).addClass("selected").attr("aria-selected", true);
                if (filter_changed) {
                    $('#notifications-container .notifications-list').html('');
                    loadMoreContainer.addClass('loading');
                    if (new_filter == 'approval' && self.approvalNotifFirstFetch) {
                        self.fetchNotifications('approval');
                    }
                    else if (new_filter === 'discussion' && self.discussionNotifFirstFetch) {
                        self.fetchNotifications('discussion');
                    }
                    else {
                        self[new_filter + 'NotificationsGrouped'] = [];
                        self.notifications = self[new_filter + 'Notifications'];
                        self.renderNotifications(new_filter);
                    }
                    loadMoreContainer.removeClass('loading');
                    self.setloadMoreButton(!!self[new_filter + 'NotifNextPage']);
                    $('#notifications-container').scrollTop(0);
                }
            });
        },
        getSelectedTab: function () {
            return $(".notification-list-filter a.selected").attr("data-notify-filter");
        }
    };
}(window.jQuery));