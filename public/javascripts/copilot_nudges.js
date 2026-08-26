(function (window) {
    "use strict";

    var globals = {};
    var CONSTANTS = {
        NUDGE_ROUTES: [
            '/a/dashboard',
            '/a/tickets/\\d+',
            '/a/solutions/articles/filters',
            '/a/solutions/articles/new',
            '/a/solutions/articles/\\d+/edit',
            '/a/solutions/categories'
        ],
        AGENT_NUDGES: ['sa_generator', 'reply_suggester', 'ticket_summary', 'resolution_note'],
        ADMIN_NUDGES: ['agent_unassigned_license', 'mandate_resolution_note'],
        AUTO_LAUNCH_KEY: 'copilot_nudge_keys',
        SHOW_AGENT_UNASSIGNED: 'show_agent_unassigned',
        SHOW_MANDATE_RESOLUTION: 'show_mandate_resolution',
        NUDGE_VARIABLES: ['manual_articles', 'unused_license_count', 'show_agent_unassigned', 'show_mandate_resolution'],
        VARIABLE_PREFIX: 'copilot_nudge_',
        ADMIN_NUDGE_HANDLERS: {
            agent_unassigned_license: handleAgentUnassignedLicense,
            mandate_resolution_note: handleMandateResolution
        },
        ADMIN_NUDGE_REDIRECT_URL: {
            agent_unassigned_license: getAgentsRoute,
            mandate_resolution_note: getBusinessRulesRoute
        }
    };

    function initCopilotNudgesTour() {
        if (!window.inline_manual_player) return;

        globals.userAttributes = getCopilotNudgesAttributes();

        globals.activateNudgeOnInit && window.activateNudgeFromUrl();

        if (!window.inlineManualOptions) {
            window.inlineManualOptions = { variables: {} };
            try {
                window.inline_manual_player.setLanguage(globals.userAttributes.userLanguage);
            }
            catch (error) {
                console.error("Error setting language for inline manual player:", error);
            }
        }

        processNudges();
    }

    function processNudges() {
        if (window.isCopilotNudgeVariableUpdated) {
            window.inlineManualCallbacks.updateInlineManualPlayer();
            return;
        }

        var storageKey = "copilot_nudges_" + globals.userAttributes.userId;
        var storedData = getLocalStorageData(storageKey);
        var isAllCompleted = storedData && isAllNudgeCompleted(storedData.nudges);

        if (isAllCompleted) return;

        var isExpiredData = storedData && isNudgesExpired(storedData.expiry);

        if (!storedData || isExpiredData) {
            fetchNudges(storedData || { nudges: {} });
        } else {
            applyNudges(storedData);
        }
    }

    function fetchNudges(storedData) {
        jQuery.ajax({
            type: "GET",
            url: "/api/_/users/" + globals.userAttributes.userId + "/nudges",
            success: function (res) { updateNudgeData(storedData, res); },
            error: function (error) {
                console.error(error, 'unable to fetch nudges data');
            }
        });
    }

    function updateNudgeData(storedData, nudgesData) {
        // storedData might contain isCompleted flag for each nudge

        var storageKey = "copilot_nudges_" + globals.userAttributes.userId;
        var storageData = {
            nudges: Object.assign({}, storedData.nudges, nudgesData),
            expiry: Date.now() + (24 * 60 * 60 * 1000)
        };
        setLocalStorageData(storageKey, storageData);
        applyNudges(storageData);
    }

    function applyNudges(storageData) {
        window.inlineManualTracking[CONSTANTS.AUTO_LAUNCH_KEY] = [];

        updateInlineManualGlobals(CONSTANTS.AGENT_NUDGES, storageData.nudges);

        if (globals.userAttributes.isAdmin) {
            var updatedNudges = handleAdminNudges(storageData.nudges);
            storageData = Object.assign({}, storageData, { nudges: updatedNudges });
            setLocalStorageData("copilot_nudges_" + globals.userAttributes.userId, storageData);
        }

        pushUpdatesToInlineManual();

        window.isCopilotNudgeVariableUpdated = true;
    }

    function updateInlineManualGlobals(nudgeList, nudgesData) {
        nudgeList.forEach(function (nudge) {
            var nudgeData = nudgesData[nudge] || {};
            if (nudgeData.show_nudge && !nudgeData.isCompleted) {
                window.inlineManualTracking[CONSTANTS.AUTO_LAUNCH_KEY].push(nudge);
                updateInlineManualVariables(nudgeData);
            }
        });
    }

    function updateInlineManualVariables(nudgeData) {
        CONSTANTS.NUDGE_VARIABLES.forEach(function (variable) {
            var key = CONSTANTS.VARIABLE_PREFIX + variable;
            if (!window.inlineManualOptions.variables[key] && nudgeData[variable]) {
                window.inlineManualOptions.variables[key] = nudgeData[variable];
            }
        });
        try {
            window.inline_manual_player.push(['setOptions', window.inlineManualOptions]);
        }
        catch (error) {
            console.error("Error setting options for inline manual player:", error);
        }
    }

    function handleAdminNudges(nudges) {
        var updatedNudges = Object.assign({}, nudges);

        CONSTANTS.ADMIN_NUDGES.forEach(function (nudgeKey) {
            updatedNudges[nudgeKey] = processAdminNudge(nudgeKey, updatedNudges);
        });

        updateInlineManualGlobals(CONSTANTS.ADMIN_NUDGES, updatedNudges);

        return updatedNudges;
    }

    function processAdminNudge(nudgeKey, updatedNudges) {
        if (!CONSTANTS.ADMIN_NUDGE_HANDLERS[nudgeKey]) {
            return updatedNudges[nudgeKey];
        }

        updatedNudges[nudgeKey] = updatedNudges[nudgeKey] || {};

        if (!updatedNudges[nudgeKey].isCompleted) {
            updatedNudges[nudgeKey] = CONSTANTS.ADMIN_NUDGE_HANDLERS[nudgeKey](updatedNudges, nudgeKey);
        }

        return updatedNudges[nudgeKey];

    }

    function handleAgentUnassignedLicense(updatedNudges, nudgeKey) {
        var userAttributes = globals.userAttributes;
        var unUsedLicenseCount = userAttributes.totalLicenseCount - userAttributes.usedLicenseCount;
        var unUsedLicensePercent = (unUsedLicenseCount / userAttributes.totalLicenseCount) * 100;
        var showNudge = unUsedLicensePercent >= 20;

        updatedNudges[nudgeKey] = {
            show_nudge: showNudge,
            unused_license_count: unUsedLicenseCount,
            [CONSTANTS.SHOW_AGENT_UNASSIGNED]: showNudge
        };

        return updatedNudges[nudgeKey];
    }

    function handleMandateResolution(updatedNudges, nudgeKey) {
        updatedNudges[nudgeKey][CONSTANTS.SHOW_MANDATE_RESOLUTION] = updatedNudges[nudgeKey].show_nudge
        return updatedNudges[nudgeKey];
    }

    function isNudgesExpired(expiryTime) {
        return Date.now() > expiryTime;
    }

    function isAllNudgeCompleted(nudges) {
        return Object.keys(nudges).every(function (nudge) {
            return nudges[nudge].isCompleted;
        });
    }

    function setLocalStorageData(key, data) {
        localStorage.setItem(key, JSON.stringify(data));
    }

    function getLocalStorageData(key) {
        try {
            return JSON.parse(localStorage.getItem(key) || "null");
        } catch (error) {
            console.error("Error parsing JSON from localStorage:", error);
            return;
        }
    }

    function pushUpdatesToInlineManual() {
        // Using setTimout here to ensure that people attributes gets properly updated in the player instance
        //500 ms is suggested by the inline manual team
        setTimeout(function () {
            try {
                window.inline_manual_player.push(['updateProfile', window.inlineManualTracking]);
            }
            catch (error) {
                console.error("Error updating profile for inline manual player:", error);
            }
        }, 500)
    }

    function onCopilotNudgeDeactivate(playerInstance, customData) {

        var nudgekey = customData.nudgeKey;
        if (!nudgekey) return;

        var storageKey = 'copilot_nudges_' + window.currentUserId;

        var storedData = getLocalStorageData(storageKey);

        if (storedData) {
            var updatedNudges = markItComplete(nudgekey, storedData);
            setLocalStorageData(storageKey, Object.assign({}, storedData, { nudges: updatedNudges }));
        }

        // Using setTimout here to ensure the current topic is deactivated before updating the player instance
        //500 ms is suggested by the inline manual team
        setTimeout(function () {
            try {
                playerInstance.update();
            }
            catch (error) {
                console.error("Error updating inline manual player instance:", error);
            }
        }, 500)
    }

    function markItComplete(nudgeKey, storedData) {
        var nudgesData = Object.assign({}, storedData.nudges);

        var keysToUpdate = nudgeKey === 'admin' ? CONSTANTS.ADMIN_NUDGES : [nudgeKey];

        keysToUpdate.forEach(function (key) {
            nudgesData[key] = Object.assign({}, nudgesData[key], { isCompleted: true });
        });

        return nudgesData;
    }

    function onFERouteChange() {
        /**
         * Race condition fix: Initialize prevLocationPathname on first load to prevent duplicate calls.
         * 
         * Problem: initCopilotNudgesTour() is triggered by both:
         * - 'frontend-app-loaded' event (on route changes)
         * - inlineManualInit (on initial load)
         * 
         * This causes a race condition where updateProfile() gets called multiple times:
         * - updateInlineManualPlayer() (route change) -> calls updateProfile() internally
         * - updateProfile() (initial load) -> called directly
         * 
         * Solution: Track previous pathname to ensure we only process actual route changes and not on initial load.
         */
        globals.prevLocationPathname = globals.prevLocationPathname || window.location.pathname;

        /**
         * Prevent duplicate processing: The 'frontend-app-loaded' event fires multiple times
         * on every route change. Skip processing if we're still on the same route to avoid
         * multiple initializations of the copilot nudges tour and inline manual player updates.
         */
        if (window.location.pathname === globals.prevLocationPathname) return;

        globals.prevLocationPathname = window.location.pathname;

        var isCopilotNudgeRoute = CONSTANTS.NUDGE_ROUTES.some(function (route) {
            var regex = new RegExp('^' + route);
            return regex.test(window.location.pathname);
        });

        isCopilotNudgeRoute && initCopilotNudgesTour();
    }

    function onAdminNudgeClick(nudge, topicId) {
        var redirectUrl = CONSTANTS.ADMIN_NUDGE_REDIRECT_URL[nudge];
        if (!redirectUrl) return;
        var url = redirectUrl() + '?topic_id=' + topicId;
        window.open(url, '_blank', 'noopener,noreferrer');
    }

    function getAgentsRoute() {
        return '/agents';
    }

    function getBusinessRulesRoute() {
        var userAttributes = globals.userAttributes;
        var workspaceId = userAttributes.isSingleWSMode ? userAttributes.primaryWSId : userAttributes.globalWSId;
        return '/ws/' + workspaceId + '/admin/business_rules';
    }

    function activateNudgeFromUrl() {
        if (!window.inline_manual_player) {
            globals.activateNudgeOnInit = true;
            return;
        };

        var params = new URLSearchParams(window.location.search);
        var topicId = params.get("topic_id");

        //Using setTimeout to ensure that the inline manual player options are set before activating the topic else it immediately deactivating the topic
        setTimeout(function () {
            //using .push as this will queue the operation if inline_manual_player is not fully initialized ref inline manual docs - queue actions for more information
            try {
                topicId && window.inline_manual_player.push(['activateTopic', topicId]);
                //removing the query param from the URL after activating the topic
                window.history.replaceState(null, '', window.location.pathname);
            }
            catch (error) {
                console.error("Error activating topic in inline manual player:", error);
            }
        }, 0);
    }

    window.initCopilotNudgesTour = initCopilotNudgesTour;
    window.onCopilotNudgeDeactivate = onCopilotNudgeDeactivate;
    window.addEventListener('frontend-app-loaded', onFERouteChange);
    window.activateNudgeFromUrl = activateNudgeFromUrl;
    window.copilotNudgesOptions = {
        onAdminNudgeClick: onAdminNudgeClick
    };

})(window);
