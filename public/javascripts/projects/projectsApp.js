/**
 *  Module: Projects
 */
window.App = window.App || {};
window.App.Projects = window.App.Projects || {};

/**
 * Project Utilities
 *
 * @type {{}}
 */
App.Projects.util = {

    scrollToTop: function() {
        jQuery("html, body").animate({ scrollTop: 0 }, "slow");
    },

    setLocationHref: function(_url) {
        window.location.href = _url;
    },

    /**
     * Helper to unwrap modal contents, as a fix for repetitive initialization of the modal on every show.
     */
    unwrapModal: function(modalEl) {
        var $header = jQuery(modalEl).find('.modal-header');
        if ($header.length > 1) {
            $header.first().remove();
            jQuery(modalEl).find('.modal-footer').last().remove();
            if ($header.parent().hasClass("modal fade")) {
                $header.unwrap();
                $header.unwrap();
            }
        }
    },

    /**
     * Flash message helper
     *
     * @param msg: message text
     * @param el:(optional): highlight element
     */
    // flashMsg: function(msg, el) {
    //     ItilUtil.flashMsg(msg, el, 7000);
    // },

    /**
     * Downloads the given file by creating & attaching a new anchor element to the DOM, post feature detection
     *
     * Note:
     * -----
     * Firefox/Safari only allows users to download files of the same origin due to a security concern.
     * The file must come from your own server or domain name, otherwise it will be opened in the browser.
     *
     * While downloading cross-origin files is allowed in Chrome and the latest Opera (with Chromium/Blink),
     * they will both ignore the attribute value. In other words, the downloading file name will remain unchanged.
     *
     * @param data
     * @param cb
     */
    downloadFile: function(data, cb) {
        var link = document.createElement('a');
        if (link.download !== undefined) { // feature detection

            // Browsers that support HTML5 download attribute
            link.setAttribute('href', data['link']);
            link.setAttribute('download', data['name']);
            link.setAttribute('title', data['name']);
            link.setAttribute('target', '_blank');
            link.style.display = 'none';
            document.body.appendChild(link);
            link.click();
            document.body.removeChild(link);
            cb && cb(true);
        } else {

            // Browsers that doesn't support HTML5 download attribute
            cb && cb(false);
        }
    },

    /**
     * Generic error message helper
     *
     * @param errors: String | [String]
     * @param defaultErrorMsg: contextual error message
     * @param el: target flash element
     */
    showError: function(errors, defaultErrorMsg, el) {
        var errorMsg = defaultErrorMsg;
        if (_.isArray(errors) && !_.isEmpty(errors))
            errorMsg = errors.join(', ');
        else if (_.isString(errors))
            errorMsg = errors;

        toastr.error(errorMsg);
    },

    /**
     * Returns the date format string from the current account settings
     *
     * @param dateFormats: <%= AccountConstants::DATEFORMATS.to_json.html_safe %>
     * @param currentAccountFormat: '<%= current_account.account_additional_settings.date_format %>'
     * @param dataFormat: 'moment_date_with_week' | 'datepicker' | 'datepicker_escaped' | 'datepicker_full_date' | 'datetime_placeholder' | 'form_datepicker' | 'filter_format'
     * @returns Date format string ex: MM DDD, YYYY
     */
    getAccountDateFormat: function(dateFormats, currentAccountFormat, dataFormat) {
        return DATE_FORMATS[dateFormats[currentAccountFormat]][dataFormat || 'filter_format'];
    },

    /**
     * Finds & returns the task item with the given id in the parent tasks tree
     *
     * @param taskId: Number
     */
    findTaskInParentTree: function(taskId) {
        return jQuery('#tasks-tree').find('li .task-list-item[data-task-id=' + taskId + ']');
    },

    /**
     * Updates the task counters in the project summary page's side bar
     *
     * @param states: { open: 0, inprogress: 0, completed: 0, unassigned: 0 }
     */
    updateTaskProgressBars: function(states, cb) { // { "open": 0, "inprogress": 0, "completed": 0, "unassigned": 0, "completed_roots": 0, "total_roots": 0 }

        states = App.Projects.Summary.tasksCount || {};

        var open = states['open'] || 0;
        var inprogress = states['inprogress'] || 0;
        var completed = states['completed'] || 0;
        var unassigned = states['unassigned'] || 0;

        var completedRoots = states['completed_roots'] || 0;
        var totalRoots = states['total_roots'];

        var completionPercent = totalRoots > 0 ? Math.round((completedRoots / totalRoots) * 100) : 0;

        var $cntr = jQuery('#project-sidebar .prj-task-completion');
        var $projComplWrapper = $cntr.find('.header-bar');
        var $openStateWrapper = $cntr.find('.open-state');
        var $inprStateWrapper = $cntr.find('.inprogress-state');
        var $compStateWrapper = $cntr.find('.completed-state');
        var $unasStateWrapper = $cntr.find('.unassigned-state');

        App.Projects.util.setUIState($projComplWrapper, null, completionPercent);

        App.Projects.util.setUIState($openStateWrapper, 'open', open);
        App.Projects.util.setUIState($inprStateWrapper, 'inprogress', inprogress);
        App.Projects.util.setUIState($compStateWrapper, 'completed', completed);
        App.Projects.util.setUIState($unasStateWrapper, 'unassigned', unassigned);

        cb && cb();
    },

    /**
     * Update values for the task counter
     *
     * @param el: target counter element
     * @param tag: 'open' | 'unassigned' | 'inprogress' | 'completed'
     * @param value: counter value
     */
    setUIState: function(el, tag, value) {
        if (!el) return;

        !tag && el.find('.value').text(value);
        el.find('.progress-bar').removeClass("open inprogress completed");
        el.find(".progress-bar").addClass(value == 100 ? 'completed' : (value > 0 ? 'inprogress' : 'open'))
        el.find('.progress-bar').css('width', value + '%');

        var canUpdate = tag && el.find('.' + tag + '-value').text() !== value.toString();

        // odometer style rolling numbers
        canUpdate && (function(el, tag, value) {
            var $value = el.find('.' + tag + '-value');
            var seed = $value.text() || 0;
            var dur = $value.text() ? 250 : 4000;
            $value.prop('counter', seed).animate({
                counter: value
            }, {
                duration: dur,
                easing: 'swing',
                step: function(now) {
                    var val = (Math.ceil(now)).toLocaleString('en-US', { minimumIntegerDigits: 1, useGrouping: false });
                    $value.text(val);
                }
            });
        })(el, tag, value);
    },

    /**
     * Toggles the project properties update form and highlight field if needed
     * Accessed by the members list panel to set owner
     *
     * @param state: 'open' | 'close'
     * @param params: { highlight: <row-to-highlight> }
     * @param cb: callback on toggle success
     */
    toggleUpdateForm: function(state, params, cb) {
        var $propSection = jQuery('.prj-sidebar .prop-update-section');
        cb = cb || jQuery.noop;
        if (!state) {
            $propSection.slideToggle('slow', cb);
        }
        if (state === 'open') {
            $propSection.slideDown('slow', cb);
            if (params) {
                var $form = jQuery('#project_props_update_form');
                var $highlightEl = $form.find('.' + params.highlight + '-row') || $form.find('.' + params.highlight + '-col');
                $highlightEl.find('.select2-container').find('.select2-choice').addClass('highlight');
                $highlightEl.find('input').addClass('highlight');
            }
        }
        if (state === 'close') {
            $propSection.slideUp('slow', function() {
                $propSection.find('*').removeClass('highlight');
                cb();
            });
        }
    },

    /**
     * Creates a new node at the given position in the tree
     *
     * @param _task  : row item
     * @param _refEl : position reference element to insert
     * @param _pos   : 'before' | 'after' | 'inside' | 'first' | 'last'
     * @param _state : open | closed
     * @returns createdNode
     */
    createNode: function(_task, _refEl, _pos, _state) {

        var node = _refEl;
        var task = _task || {};
        var position = _pos || 'before';
        var state = _state || 'open';

        var $treeItemsList = jQuery('#tasks-tree').find('>ul').first();

        if ($treeItemsList.find('li').length === 0) {
            jQuery('<li>').appendTo($treeItemsList);
        }

        node = node || $treeItemsList.find('>li').first();

        var js = { attr: '', state: state, data: { attr: '', title: task.data }, metadata: task.metadata };

        var currentTreeInstance = jQuery.jstree._focused();

        return currentTreeInstance && currentTreeInstance.create_node(node, position, js, function($createdNode) {

            //if(position === 'before')
            //$createdNode.blink(2);

            (function(t, $refEl) {
                if (t.children.length > 0) {
                    _.each(t.children, function(childTask) {
                        App.Projects.util.createNode(childTask, $refEl, 'inside');
                    });
                } else {
                    // downwards : remove caret icon in the current node since there are no children
                    $refEl.find('.task-list-item .jstree-icon').addClass('no-caret');

                    // upwards : set caret for immediate parent 'li' element
                    var $parentLi = $refEl.parents('.jstree-open').first();
                    $parentLi.find('.task-list-item').find('.jstree-icon').first().removeClass('no-caret')
                }
            })(task, $createdNode);

        });
    },

    /**
     * Deletes the given node from the tree
     *
     * @param _node : node to delete
     */
    deleteNode: function(_node) {
        jQuery.jstree._focused().delete_node(_node);
    },

    /**
     * Updates the given node with the given new node
     *
     * @param _node : old node to be updated
     * @param _tmpl : new node to update
     */
    updateNode: function(_node, _tmpl) {
        jQuery.jstree._focused().rename_node(_node, _tmpl);
    },

    /**
     * Initializes readmore plugin for the given element
     * @param el: target readmore element
     * @param maxHeight:
     * @param showMoreText
     * @param showLessText
     */
    initReadMore: function(el, maxHeight, showMoreText, showLessText) {
        var options = {
            collapsedHeight: maxHeight,
            moreLink: '<a href="#">' + showMoreText + '</a>',
            lessLink: '<a href="#">' + showLessText + '</a>'  
        };
        ItilUtil.setViewMoreWithAutoHeight(el, options);
    },

    /**
     * Adds the given member ids to the project
     *
     * @param params: Array of member_id strings. ex: ['1', '2']
     * @param url: project add member url
     * @param successCb: callback on success
     * @param failureCb: callback on error
     */
    addMember: function(params, url, successCb, failureCb) {
        var data = '';
        _.each(params, function(val) {
            data += (val + ',');
        });
        data = data.slice(0, -1);
        var payload = {
            project: {
                members_attributes: {
                    user_ids: data // [ '1, 2']
                }
            }
        };
        jQuery.ajax({
            type: 'POST',
            url: url,
            dataType: 'script',
            data: payload
        }).done(function(data, statusText, xhr) {
            successCb && successCb(data);
        }).fail(function(err) {
            failureCb && failureCb(err);
        });
    },

    /**
     * Removes the given member id from the project members list
     *
     * @param params : member_id as string
     * @param url: project member removal url
     * @param successCb: callback on success
     * @param failureCb: callback on error
     */
    removeMember: function(params, url, successCb, failureCb) {
        var payload = {
            project: {
                member_id: params //  '1'
            }
        };
        jQuery.ajax({
            type: 'DELETE',
            url: url,
            dataType: 'script',
            data: payload
        }).done(function(data, statusText, xhr) {
            successCb && successCb(data);
        }).fail(function(err) {
            failureCb && failureCb(err);
        });
    },

    /**
     * Initializes qTip tooltip plugin on the given element
     *
     * @param el: target tooltip element
     * @param template: html template for the tooltip
     * @param extras: optional parameters
     */
    initQTip: function(el, template, extras) {
        extras = extras || {};
        var $el = jQuery(el);
        var _my = (extras.my) || 'bottom center';
        var _at = (extras.at) || 'top center';
        var _classes = (extras.classes) || 'ui-tooltip-rounded ui-tooltip-ticket members-extended-qtip';
        var _hide = extras.hide || { fixed: true, delay: 1000, solo: true };
        $el.qtip({
            content: {
                text: template
            },
            style: {
                position: {
                    my: _my,
                    at: _at,
                    target: $el
                },
                classes: _classes
            },
            show: {
                event: 'click'
            },
            hide: _hide
        });
    }

};

/**
 * Project Summary Helpers
 *
 * @type {{init, bindEvents, preloadData, tabsSection, archiveAlertSection, propUpdateSection, attachmentsSection, membersSection}}
 */
App.Projects.Summary = (function($) {
    "use strict";

    var _dom = {
        $projDescEditable: jQuery('#prj-desc-editable')
    };

    return {
        /**
         * Project summary init section
         *
         * @param opts
         */
        init: function(opts) {
            this.propUpdateSection.initDatePickers();
            this.bindEvents(opts);
        },

        bindEvents: function(opts) {

            // close these on click anywhere outside
            jQuery(document).click(function(e) {
                var $closables = [jQuery('#prj-member-list #member-list-holder'), jQuery('#add-task-member-list-holder')];
                $closables.forEach(function($closable) {
                    if (!$closable.hasClass('_hide'))
                        $closable.addClass('_hide');
                });
            });
        },

        preloadData: function(opts) {},

        /**
         * Project summary tabs related
         */
        tabsSection: {
            init: function(opts) {

                // Main tasks tree loaded !
                jQuery(document).on('tree-loaded', '#tasks-tree', function() {

                    // hide 'ReturnToOpen' | 'MarkAsComplete' tooltips
                    jQuery('#tasks-tree .task-list-item .tooltip').removeClass('tooltip').attr({ title: '' }).hover(function(e) {
                        e.preventDefault();
                        return false;
                    });

                    // prevent default hover icon
                    if (!opts.canEditTask) {
                        jQuery('#tasks').find('li a .task-list-item .item-container .complete-checkbox .checkbox-holder').addClass('no-hover');
                    }
                });

                this.bindEvents(opts);
            },
            bindEvents: function(opts) {

                // Default filter
                App.Projects.Summary.activeFilter = 'all';

                var $projectSummaryTabs = jQuery('.project_summary_container #project_summary_tabs');
                var $tasksContentSection = jQuery('#tasks');

                /*
                 *  Tab selection : | 'Tasks' | 'Associations' | 'Activity' |
                 */
                $projectSummaryTabs.find('.tabs li a').on('click', function(e) {
                    var $this = jQuery(this);
                    $this.next('.indicator').hide().fadeIn().show();

                    // load tab content everytime when active
                    $this.data('remoteLoad', $this.attr('data-remote-load'));

                    // close slide panel on every tab switch
                    closeTaskDetailSidePanel && closeTaskDetailSidePanel();

                    // Hack to prevent unnecessary blink-like effect that happens when replacing the existing tree contents while switching tabs !!
                    if (jQuery(this).attr('id') !== 'tasksTab') {
                        jQuery('#tasks-tree').html('');
                    }
                });
                $projectSummaryTabs.find('ul.tabs li:first-child').removeClass("active");
                $projectSummaryTabs.find('ul.tabs').bind("change", function(e) {
                    jQuery(".itil_tabs_content").removeClass("hide");
                });

                /*
                 *  Default tab selection : From url | 'Tasks'
                 */
                setTimeout(function() {
                    var locationHash = window.location.hash || '#tasks';
                    var navigatedTab = jQuery('a' + DOMPurify.sanitize(locationHash) + 'Tab'); // #tasks | #associations | #project-activity
                    navigatedTab.length ? navigatedTab.click() : jQuery('a#tasksTab').click();
                }, 0);

                // Project tasks filter menu
                $tasksContentSection.on('click', 'div#taskFilterMenu > a.filter_item', function(e) {
                    jQuery(this).parent().slideToggle('fast');

                    /* Used to determine when to the update the tasks tree when subtasks are created. Update should happen only when the active filter is 'all' */
                    App.Projects.Summary.activeFilter = this.id;

                    filterTasks();

                    closeTaskDetailSidePanel && closeTaskDetailSidePanel(); // task.js::closeTaskDetailSidePanel
                });

                /*
                 *  Gets the filtered content based on the current filter
                 */
                function filterTasks() {
                    var filter = App.Projects.Summary.activeFilter;
                    var filterUrl = "/projects/" + opts.projectDisplayId + "/tasks/filter/" + filter;
                    jQuery.ajax({
                        url: filterUrl,
                        type: "GET",
                        success: function(filteredListTmpl) {

                            // Add-task row is available only in :all filter
                            var $taskAddSection = jQuery('div.task-add-section');
                            (filter !== 'all') ? $taskAddSection.fadeOut(0): $taskAddSection.fadeIn('slow');

                            // Replace the tasks parent element with the filtered tree content template
                            jQuery('.tab-content.itil_tabs_content > #tasks > .task-content-container  #filter-list.tasks').html(filteredListTmpl);

                            setTimeout(function() {
                                // update filter menu with selected
                                var filterMenu = $('.dropdown-tasks-filters');
                                filterMenu.find('*').removeClass('selected');
                                filterMenu.find('a#' + filter).addClass("selected");

                                // update filter text
                                jQuery('.tasksFilter  #active_filter').text(opts.filterMenuText[filter]);
                            }, 175);

                            // Update the pageless scroll in the list page with current filter
                            jQuery('#filter-list').pageless({
                                totalPages: App.Projects.Summary.tabsSection.paginationCount["total_pages"], // 'paginationCount':  set from _tasks_content.html.erb
                                url: filterUrl,
                                loaderMsg: opts.strings.loadingProjects,
                                currentPage: 1,
                                dataType: "html",
                                params: {
                                    paginate: true
                                }
                            });

                            // Check for empty states
                            jQuery(".no_task_category,.no_task_category span").addClass('hide');
                            if (App.Projects.Summary.tabsSection.tasks.length === 0) {
                                if (filter === 'all') {
                                    jQuery('.no-tasks-row').removeClass('hide');
                                } else {
                                    jQuery(".no_task_category,.no_task_category span#" + filter).removeClass('hide');
                                    jQuery('.no-tasks-row').addClass('hide');
                                }
                            }
                        },
                        error: function(e) {
                            ItilUtil.showToastr(opts.strings.filterFailure, 'error');
                        }
                    });
                }

                /*
                 *  Task quick complete toggle handler : Complete <--> Open
                 */
                if (opts.canEditTask) {

                    var openCompleteToggleHandler = function(e, args) { // args = { 'trigger': '', 'data': {} }
                        e.preventDefault();
                        var $this = jQuery(this);
                        var $taskOpenCompleteToggleCheckBox = jQuery(e.currentTarget);
                        var $currentTaskListItem = $taskOpenCompleteToggleCheckBox.closest('li');
                        var currentTaskData = $currentTaskListItem.data();

                        // Task status update : Side panel --> (event) --> Main pane tasks tree
                        var fromSidePanel = (args && args.trigger === 'sidepane');
                        var sidePanelData = fromSidePanel && args.data;

                        // Since only a non-completed task can have its duration text in red, toggle 'error' class on every mark-as-complete
                        function toggleOverdueErrorState($checkBoxEl) {
                            var $taskDurationText = $checkBoxEl.closest('.task-list-item .item-container').find('.duration-text');
                            $taskDurationText.hasClass('overdue') && $taskDurationText.toggleClass('error');
                        }

                        function attachToggleEventHandler() {
                            jQuery('#tasks').off('click', 'li a .task-list-item .item-container .complete-checkbox .checkbox-holder')
                                .on('click', 'li a .task-list-item .item-container .complete-checkbox .checkbox-holder', openCompleteToggleHandler);
                        }

                        function detachToggleEventHandler() {
                            jQuery('#tasks').off('click', 'li a .task-list-item .item-container .complete-checkbox .checkbox-holder');
                        }

                        // Update UI - task tree, task counters, task detail side pane 'mark-as-complete', 'status' sections, corresponding subtasks tree node's 'mark-as-complete', etc.,
                        function onToggleCompleted(res, isFromSidePanel) {

                            if (!res) {
                                attachToggleEventHandler();
                                return;
                            }

                            var updatedTask = res['item'];
                            var prevStatus = res['prev_status'];
                            var newStatus = updatedTask['status'];
                            var isTaskCompleted = (newStatus === opts.constants.TASK_STATUS['completed']);
                            toggleOverdueErrorState($taskOpenCompleteToggleCheckBox);

                            // Enable check mark ?
                            var tooltipText = isTaskCompleted ? opts.strings.returnToOpen : opts.strings.markAsComplete;
                            isTaskCompleted ? $taskOpenCompleteToggleCheckBox.addClass('selected').blink(1, true) :
                                $taskOpenCompleteToggleCheckBox.removeClass('selected').blink(2, true);

                            $this.parent().attr('title', tooltipText);
                            var parentEl = $this.parent()[0];
                            if (parentEl._tippy) {
                                parentEl._tippy.setContent(tooltipText);
                                parentEl._tippy.hide();
                            }

                            $currentTaskListItem.data('status', newStatus);

                            updateProgressBars(prevStatus, newStatus, updatedTask, function onUpdateComplete() {
                                attachToggleEventHandler();
                            });

                            // Hide self ?
                            setTimeout(function() {
                                ['all', 'unassigned'].indexOf(App.Projects.Summary.activeFilter) === -1 && $currentTaskListItem.fadeOut("slow");
                            }, 600);

                            // Toggle triggered from sidepanel ?
                            if (!isFromSidePanel) {

                                // Task status update : Main pane --> (dom) --> Side panel title & subtask tree node
                                var $modal = jQuery('#modal_task_container');
                                var $sidePaneHeader = $modal.find('.task_modal_header[data-tid=' + updatedTask['id'] + ']');
                                if ($sidePaneHeader && $sidePaneHeader.length > 0) {

                                    // update quick complete checkbox in title section
                                    var $taskCompletionCheckBox = $modal.find('.total_modal_container #mark_as_complete_task');
                                    isTaskCompleted ? $taskCompletionCheckBox.addClass('selected') : $taskCompletionCheckBox.removeClass('selected');

                                    // update status field
                                    var $status = $modal.find('.total_modal_container .task_modal_status');
                                    $status.data('statusId', newStatus).attr('data-status-id', newStatus);
                                    $status.find('.task_modal_status_text').text(opts.constants.TASK_STATUS_TEXTS[newStatus]);
                                }

                                var $subTaskTreeItem = jQuery('#subtasks-tree').find('li .task-list-item[data-subtask-id=' + updatedTask['id'] + ']');
                                if ($subTaskTreeItem && $subTaskTreeItem.length > 0) {
                                    var $subTaskCheckBox = $subTaskTreeItem.find('.ficon-checkmark-round');
                                    isTaskCompleted ? $subTaskCheckBox.addClass('task_checked') : $subTaskCheckBox.removeClass('task_checked');
                                    toggleOverdueErrorState($subTaskCheckBox);
                                } else {
                                    // update duration text in the sidepanel only for L1 task completion, not for L2 or L3 task completion
                                    var $sidePaneTaskDurationText = $modal.find('.task_datetime_text');
                                    $sidePaneTaskDurationText.hasClass('overdue') && $sidePaneTaskDurationText.toggleClass('due');
                                }

                                (typeof(ganttView) !== "undefined") && ganttView.updateGanttTaskFromModal("updateStatus",{status:opts.constants.TASK_STATUS_TEXTS[newStatus]},updatedTask['id']);
                                ItilUtil.showToastr(opts.strings.taskUpdateSuccess);
                            }
                        }

                        // To avoid state update missing in case of fast-click, turn off the quick-complete checkbox click handler until the update is actually complete !
                        detachToggleEventHandler();

                        fromSidePanel ? onToggleCompleted(sidePanelData, fromSidePanel) : toggleTaskStatus(currentTaskData.id, onToggleCompleted);
                        return false;
                    };

                    // Task quick complete checkbox event hook
                    jQuery('#tasks').on('click', 'li a .task-list-item .item-container .complete-checkbox .checkbox-holder', openCompleteToggleHandler);
                }

                /*
                 *  Toggle task status to: 'completed' | 'open'
                 */
                function toggleTaskStatus(taskId, cb) {
                    var req = jQuery.ajax({
                        type: 'PUT',
                        url: '/projects/' + opts.projectDisplayId + '/tasks/' + taskId + '/mark_as_completed',
                        dataType: 'json'
                    });
                    req.done(function(data, statusText, xhr) {
                        var errors = data && data['errors'];
                        if (!_.isEmpty(errors)) {
                            onToggleError(errors.base || errors); // { errors: { "base":[ "Complete all the predecessors first" ] } }
                            cb && cb(false);
                            return;
                        }
                        cb && cb(data || {});
                    });
                    req.fail(function(err) {
                        onToggleError();
                        cb && cb(false);
                    });
                }

                function onToggleError(errors) {
                    App.Projects.util.showError(errors, opts.strings.taskUpdateFailure);
                }

                /**
                 *   Update task counters in the project summary page sidepane for quick complete
                 */
                function updateProgressBars(prevStatus, newStatus, updatedTask, cb) {

                    var TASK_STATUS_NAMES = _.invert(opts.constants.TASK_STATUS_NAMES);
                    var format = function(s) {
                        return TASK_STATUS_NAMES[s].toLowerCase().split(' ').join('');
                    };
                    var prevStatusName = format(prevStatus);
                    var newStatusName = format(newStatus);

                    var prevStatusCount = App.Projects.Summary.tasksCount[prevStatusName];
                    if (prevStatusCount - 1 >= 0) {
                        App.Projects.Summary.tasksCount[prevStatusName] -= 1;
                    }
                    App.Projects.Summary.tasksCount[newStatusName] += 1;

                    var isRootTask = !updatedTask['parent_id'] && !updatedTask['root_id'];
                    if (isRootTask) {
                        if (newStatus === opts.constants.TASK_STATUS['completed']) {
                            App.Projects.Summary.tasksCount['completed_roots'] += 1;
                        } else if (newStatus === opts.constants.TASK_STATUS['open']) {
                            var completed = App.Projects.Summary.tasksCount['completed_roots'];
                            if (completed - 1 >= 0) {
                                App.Projects.Summary.tasksCount['completed_roots'] -= 1;
                            }
                        }
                    }
                    App.Projects.util.updateTaskProgressBars(null, cb);
                }
            }
        },

        /**
         * Project archive/restore related
         */
        archiveAlertSection: {
            init: function(opts) {
                this.bindEvents(opts);
            },
            bindEvents: function(opts) {
                // Archived projects flash header - with Restore / Delete permanently btns
                if (opts.isProjectArchived) {
                    toastr.success(opts.restoreBannerContent, '', { extendedTimeOut: 0, timeOut: 0 });
                }

                jQuery(document).on('click', '#project-archive-link', function() {
                    var el = this;
                    if (el._tippy) {
                        el._tippy.hide();
                    }
                });

                // Archive project confirmation submit
                jQuery(document).on('click', '#archive-project-modal-submit', function(e) {
                    e.preventDefault();
                    jQuery.ajax({
                        type: 'POST',
                        url: opts.projectPathUrl,
                        dataType: 'json',
                        data: {
                            '_method': 'delete'
                        },
                        success: function(data, statusText, xhr) {
                            if (data.status) {
                                jQuery('#archive-project-modal').modal('hide');
                                App.Projects.util.setLocationHref(data['redirect_to']);
                            } else {
                                jQuery('#archive-project-modal-cancel').click();
                                App.Projects.util.showError(data.errors, opts.prjArchiveFailureText);
                            }
                        },
                        error: function(err) {
                            jQuery('#archive-project-modal-cancel').click();
                            App.Projects.util.showError(null, opts.prjArchiveFailureText);
                        }
                    })
                });

            }
        },

        /**
         * Clone Project
         */
        cloneProjectModal: {
            init: function(opts) {
                this.bindEvents(opts);
                this.strings = opts['strings'] || {};
                this.projectDuration = Math.floor(parseInt(opts.projectDuration));
            },
            bindEvents: function(opts) {
                var self = this,
                    projectStartDOM = ".prj_clone_form input#date_range_from",
                    projectEndVal;
                jQuery("body").off(".projectClone .projectOwner .projectCloneReset");
                // Archived projects flash header - with Restore / Delete permanently btns
                jQuery("body").on("click.project_clone", "#project-clone-link", function() {
                    jQuery(".prj_clone_form #date_range_from, .prj_clone_form #date_range_to").datepicker({
                        dateFormat: window.getDateFormat('form_datepicker'),
                        beforeShow: function(el, obj) {
                            obj && jQuery('#' + obj['id']).addClass('input-active');
                        },
                        onSelect: function(dateText, inst) {
                            if (inst.id === 'date_range_from') { // open end date calendar automatically when start date is selected
                                setTimeout(function() {
                                    projectEndVal = moment(jQuery(projectStartDOM).val(), getDateFormat("datetime_placeholder")).add("Days", self.projectDuration).format(getDateFormat("datetime_placeholder"));
                                    jQuery('#date_range_to').datepicker('option', 'minDate', jQuery(projectStartDOM).val()).val(projectEndVal);
                                }, 0);
                            }
                        },
                        onClose: function(date, obj) {
                            obj && jQuery('#' + obj['id']).removeClass('input-active');
                        }
                    });
                    jQuery('.prj_clone_form #date_range_to').datepicker('option', 'minDate', jQuery(projectStartDOM).val());
                });

                jQuery("body").on("click.projectOwner", "#project_members", function() {
                    jQuery("#task_members").prop("checked", false).parent().toggleClass("disabled", !jQuery(this).prop("checked"))
                });

                jQuery("body").on("submit.projectClone", ".prj_clone_form", function(e) {
                    e.preventDefault();
                    e.stopPropagation();
                    self.submitCloneForm(jQuery(this));
                });

                jQuery('body').on('hidden.bs.modal.projectCloneReset', '#clone-project-modal.modal', function(e) {
                    self.resetCloneModal();
                });
            },
            submitCloneForm: function(_this) {
                var self = this,
                    additionalParams = {
                        'project[start_date]': jQuery(".prj_clone_form #date_range_from").val(),
                        'project[end_date]': jQuery(".prj_clone_form #date_range_to").val()
                    };
                jQuery.each(_this.find("input[type='checkbox']"), function(_i, _e) {
                    if (jQuery(_e).prop("checked"))
                        jQuery(_e).val(true);
                });

                _this.ajaxSubmit({
                    type: 'POST',
                    url: _this.attr('action'),
                    dataType: 'json',
                    processData: false,
                    data: additionalParams,
                    success: function(data, statusText, xhr, $form) {
                        var errors = data && data['errors'];
                        if (!_.isEmpty(errors))
                            self.onProjectCreationFailed(errors);
                        else {
                            jQuery("#clone-project-modal").find("a[data-submit='modal']").removeAttr('disabled').removeClass('disabled').text(self.strings.cloneSubmit);
                            jQuery("#clone-project-modal-cancel").trigger("click");
                            App.Projects.util.setLocationHref('/projects/' + data["object"]["display_id"]);
                        }
                    },
                    error: function(err) {
                        self.onProjectCreationFailed();
                    }
                });
            },

            resetCloneModal: function() {
                jQuery(".prj_clone_form input").each(function(_i, _e) {
                    jQuery(_e).val(jQuery(_e).data("default-value"));
                });
                jQuery(".prj_clone_form input[type='checkbox']").prop("checked", false);
                jQuery("#task_members").parent().addClass("disabled");
            },

            onProjectCreationFailed: function(errors) {
                var self = this,
                    errorMsg = (_.isArray(errors) && !_.isEmpty(errors)) ? self.strings.cloneError + " : " + errors.join(', ') : self.strings.cloneFailure;
                ItilUtil.showToastr(errorMsg, 'error');
                jQuery("#clone-project-modal").find("a[data-submit='modal']").removeAttr('disabled').removeClass('disabled').text(self.strings.cloneSubmit);
            }
        },

        /**
         * Projects attributes update related
         */
        propUpdateSection: {
            init: function(opts) {
                opts = opts || {};
                opts['$propFormExpander'] = jQuery('.prj-sidebar .expander');
                opts['$prjPropUpdateForm'] = jQuery('.prj-sidebar .prop-update-section .proj_props_update_form');

                if (opts.hasDescription) {
                    App.Projects.util.initReadMore('#prj-desc-readonly-content', 50, opts.showMoreText, opts.showLessText);
                    $('#prj-desc-readonly-content').show();
                    $('#prj-desc-readonly a[data-readmore-toggle]').removeClass('invisible');
                    _dom.$projDescEditable.addClass('hide');
                }
                $('#prj-desc-readonly-content').removeClass('hide');

                if (!opts.canEditProject) {
                    jQuery('.title-desc-attachments-row #title-desc-edit,.title-desc-attachments-row .edit-archive-wrapper').hide();
                    $('#prj-desc-readonly-content a.add-desc-link').hide();
                    opts.$propFormExpander.hide(); // sidebar update form
                    return;
                }

                this.bindEvents(opts);
            },
            initDatePickers: function() {

                // Init start date & end date datepicker
                datetime_pair_automation("#project-start-date", "", "#project-end-date", "", { "minStart": false });
                var date_format = window.getDateFormat('datetime_placeholder');

                jQuery("#project-start-date, #project-end-date").datepicker({
                    dateFormat: window.getDateFormat('form_datepicker')
                });

            },
            bindEvents: function(opts) {

                // expander handle
                jQuery('#project-summary-sidebar').on('click', '.expander', function(e) {
                    e.preventDefault();
                    App.Projects.util.toggleUpdateForm();
                    return false;
                });

                // cancel
                jQuery('#proj-prop-update-section').on('click', '#cancel-btn', function(e) {
                    App.Projects.util.toggleUpdateForm('close', null, function() {
                        var $form = jQuery('#proj-prop-update-section #project_props_update_form');
                        $form.resetForm();

                        var resetToDefault = function(elements) {
                            _.each(elements, function(el) {
                                var defaultVal = $form.find(el).attr('data-default');
                                $form.find(el).select2().val(defaultVal).trigger('change');
                            });
                        };
                        resetToDefault(['#project_priority', '#project_status', '#owner']);
                        canProceedWithUpdate = false;
                    });
                });

                var canProceedWithUpdate = false;

                // update
                jQuery('#proj-prop-update-section').on('click', '#update-btn', function(e) {

                    canProceedWithUpdate = true;

                    jQuery('#proj-prop-update-section').on('submit', '#project_props_update_form', function(e) {
                        e.preventDefault();

                        if (!canProceedWithUpdate) {
                            App.Projects.util.toggleUpdateForm('close');
                            return false;
                        }

                        canProceedWithUpdate = false;
                        var $form = jQuery('#proj-prop-update-section #project_props_update_form');
                        var _this = jQuery(this);
                        var $updateBtn = $form.find('#update-btn');
                        $updateBtn.attr('disabled', 'disabled').text(opts.updatingText);

                        _this.ajaxSubmit({
                            type: 'PUT',
                            url: _this.attr('action'),
                            dataType: 'script',
                            data: {
                                'project[start_date]': $form.find('#project-start-date').val(),
                                'project[end_date]': $form.find('#project-end-date').val(),
                                'project[owner_id]': $form.find('#owner').val(),
                                'trigger': 'sidebar'
                            },
                            success: function(rjsTmpl) { // rjsTmpl - RJS template of the summary panel
                                !projectUpdateErrorMsg && App.Projects.util.toggleUpdateForm('close');
                                $updateBtn.removeAttr('disabled').text(opts.updateText);
                            },
                            error: function(err) {
                                App.Projects.util.showError(err && err.responseText && JSON.parse(err.responseText).errors, opts.prjUpdateFailureText);
                                $updateBtn.removeAttr('disabled').text(opts.updateText);
                            }
                        });
                        return false;
                    });
                });

                // Edit project title & description
                var $projectTitle = jQuery('.title-desc-attachments-row #title-inline-text');
                var $projectDescription = jQuery('.title-desc-attachments-row #prj-desc-readonly-content');
                var $editTitleDescModal = jQuery('#title-desc-edit-modal');


                // init redactor
                var $desc = $editTitleDescModal.find('#edit_project_desc_html');

                invokeRedactor('edit_project_desc_html');
                $desc.setCode($desc.data('content'));

                $desc.prev('.redactor_editor')
                    .focus(function(e) {
                        jQuery(e.currentTarget).closest('.redactor_box').addClass('input-active');
                    })
                    .blur(function(e) {
                        jQuery(e.currentTarget).closest('.redactor_box').removeClass('input-active');
                    });

                // fill description on modal hide
                jQuery(document).on('hide', '#title-desc-edit-modal', function() {
                    jQuery(this).find('#updateStatus').text('').hide();
                    var $this = jQuery(this);
                    var $desc = $this.find('#edit_project_desc_html');
                    $desc.setCode($desc.data('content'));
                    var $title = $this.find('#edit_project_title');
                    $title.val($title.data('val'));

                    // Fix for overflow getting set as 'hidden' by the insert-link popup over the title edit popup
                    setTimeout(function() {
                        jQuery('body.project_summary').css({ overflow: 'auto' })
                    }, 0);
                });

                // add description link
                $projectDescription.on('click', 'a.add-desc-link', function() {
                    jQuery('.title-desc-attachments-row #title-desc-edit').click();
                });

                jQuery(document).on('click', '#title-desc-edit', function() {
                    var el = this;
                    if (el._tippy) {
                        el._tippy.hide();
                    }
                });

                // edit title & desc form submit
                $editTitleDescModal.find('#title-desc-edit-form').on('submit', function(e) {
                    e.preventDefault();
                    var $this = jQuery(this);
                    var title = $this.find('input#edit_project_title').val().trim();

                    if (title.length === 0) { // submit event triggered by hitting enter key in the title input box
                        return;
                    }

                    var $updateBtn = $editTitleDescModal.find('#title-desc-edit-modal-submit');
                    $updateBtn.attr('disabled', 'disabled');

                    $this.ajaxSubmit({
                        type: 'PUT',
                        url: $this.attr('action'),
                        dataType: 'json',
                        data: {
                            'project[title]': title,
                            'project[description_html]': $this.find('#edit_project_desc_html').val()
                        },
                        success: function(data, statusText, xhr, $form) {
                            var errors = data && data['errors'];
                            var updatedProject = data && data['object'];
                            jQuery('#title-desc-edit-modal #title-desc-edit-modal-submit').removeAttr('disabled').removeClass('disabled').text(opts.updateText);

                            if (!_.isEmpty(errors)) {
                                App.Projects.util.showError(errors, opts.prjUpdateFailureText, '#updateStatus');
                                return;
                            }

                            var updatedTitle = updatedProject['title'];
                            var updatedDescHtml = updatedProject['description_html'];

                            // update new title & desc
                            $projectTitle.html(updatedTitle);

                            $this.find('#edit_project_title').data('val', $projectTitle.text());
                            $this.find('#edit_project_desc_html').setCode(updatedDescHtml);
                            $this.find('#edit_project_desc_html').data('content', updatedDescHtml);

                            // can show add description link ?
                            var hasDescription = updatedProject['description'].trim().length > 0;
                            if (hasDescription)
                                $projectDescription.html(updatedDescHtml);
                            else
                                $projectDescription.html('<a class="add-desc-link">+ ' + opts.addDescText + '</a>');
                            App.Projects.util.initReadMore('#prj-desc-readonly-content', 50, opts.showMoreText, opts.showLessText);
                            jQuery('#title-desc-edit-modal').modal('hide');
                            ItilUtil.showToastr(opts.prjUpdateSuccessText);
                        },
                        error: function(err) {
                            jQuery('#title-desc-edit-modal #title-desc-edit-modal-submit').removeAttr('disabled').removeClass('disabled').text(opts.updateText);
                            ItilUtil.showToastr(opts.prjUpdateFailureText, 'error');
                        }
                    });

                    return false;
                });
            }
        },

        /**
         * Project attachments related
         */
        attachmentsSection: {
            init: function(opts) {
                var self = this;
                opts = opts || {};
                this.strings = opts['strings'] || {};
                this.canEditProject = opts['canEditProject'];
                this.removeFilePathUrl = opts['removeFilePathUrl'];

                var $projAttachmentSection = jQuery('.title-desc-attachments-row #project-attachments-section');
                var $fileUploadForm = $projAttachmentSection.find('form#file-upload-form');
                var $fileUploadSaveBtn = $projAttachmentSection.find('button#file-upload-save');

                this.attachmentToggleHandler = function(e) {
                    e.preventDefault();
                    if (parseInt(jQuery(this).find('.attachment-count').text()) > 0) {
                        jQuery('.title-desc-attachments-row #project-attachments-section .attachment-row .thumbnail-wrapper').slideToggle();
                    }
                    return false;
                };

                this.attachmentDownloadHandler = function(e) {
                    var data = jQuery(this).data();
                    App.Projects.util.downloadFile({ link: data['link'], name: data['name'] }, function(canDownload) {
                        if (canDownload) {
                            e.preventDefault();
                            e.stopImmediatePropagation();
                            return false;
                        } else { /* do nothing, simply allow the event to bubble up, so that the file will get opened in a new tab, instead of getting downloaded !! */ }
                    });
                };

                // show thumbnail previews on count click
                $projAttachmentSection.find('.attachment-section').off('click').on('click', '.count-wrapper', this.attachmentToggleHandler);

                // download attachment
                $projAttachmentSection.find('.thumbnail-wrapper').off('click').on('click', '.image-thumbnail .download-file > span.ficon', this.attachmentDownloadHandler);

                this.removingAttachmentIds = [];

                // overlay on the attachments
                $projAttachmentSection.off('mousenter mouseleave').on({
                    mouseenter: function(e) {
                        jQuery(this).find('.overlay').show();
                    },
                    mouseleave: function(e) { // retain the overlay with spinner for the attachments being removed
                        var id = jQuery(e.currentTarget).attr('data-image-id');
                        if (self.removingAttachmentIds.indexOf(parseInt(id)) === -1)
                            jQuery(this).find('.overlay').hide();
                    }
                }, '.image-thumbnail');

                // priv checks
                if (!this.canEditProject) {
                    $projAttachmentSection.find('#attach-files').hide();
                    $fileUploadSaveBtn.hide();
                    $fileUploadForm.hide();
                    return;
                }

                this.bindEvents();
            },
            bindEvents: function() { // invoked once on page load AND for every attachment addition
                var self = this;

                var $attachmentSection = jQuery('.title-desc-attachments-row #project-attachments-section');
                var $fileUploadForm = $attachmentSection.find('form#file-upload-form');

                // show thumbnail previews on count click
                $attachmentSection.find('.attachment-section').off('click').on('click', '.count-wrapper', self.attachmentToggleHandler);

                // download attachment
                $attachmentSection.find('.thumbnail-wrapper').off('click').on('click', '.image-thumbnail .download-file > span.ficon', self.attachmentDownloadHandler);

                // initialize thumbnail section's height on-load based on the content
                updateAttachmentsRow();

                // adjust height for thumbnails
                function updateAttachmentsRow() {
                    var $row = jQuery('.title-desc-attachments-row');
                    var $count = $row.find('.count-wrapper');
                    var $countVal = $count.find('.attachment-count');
                    if (parseInt($countVal.text()) === 0) {
                        $count.hide();
                        $row.find('.attachment-row').height('auto');
                        $row.find('.attachment-row .thumbnail-wrapper').height('auto');
                    } else {
                        $count.show();
                        $row.find('.attachment-row').height('auto'); // 160
                        $row.find('.attachment-row .thumbnail-wrapper').height(110);
                    }
                }

                // Open attachment/browse file dialog [ NOTE: 'Attach file(s)' link is hidden for IE9/10 in CSS ]
                $attachmentSection.find('.attachment-section').on('click', '#attach-files', function() {
                    $attachmentSection.find('.attachments-wrapper').removeClass('hide');
                    $attachmentSection.find('.attachment-row').show();
                    updateAttachmentsRow();
                    var $attachWrapper = $fileUploadForm.find('.attachments-container .attach-wrapper');
                    $attachWrapper.find('.hidden_upload input[type="file"]').first().click();
                    $attachWrapper.addClass('hide');
                });

                // show/hide 'Save' button based on file selection/removal
                App.Projects.Summary.attachmentsSection.prepareAttachmentUpdate({
                    formEl: "#project-attachments-section form#file-upload-form",
                    saveBtnEl: "#project-attachments-section button#file-upload-save"
                });

                // check and trigger file upload submit
                var canProceedWithUpload = false;
                $attachmentSection.find('.attachment-row').off('click').on('click', '#file-upload-save', function(e) {
                    var hasAttachments = jQuery('#file-upload-form').find('.attachment_list .item').length > 0;
                    if (hasAttachments) {
                        canProceedWithUpload = true;
                        $fileUploadForm.submit();
                    } else {
                        canProceedWithUpload = false;
                        ItilUtil.showToastr(self.strings.selectFileAlertText, 'warning');
                    }
                });

                // add attachments call
                $attachmentSection.find('#file-upload-form').off('submit').on('submit', function(e) {
                    e.preventDefault();

                    // to handle unexpected auto submit event triggers
                    if (!canProceedWithUpload)
                        return;

                    canProceedWithUpload = false;
                    App.Projects.Summary.attachmentsSection.addAttachment({
                        contextEl: this,
                        wrapperEl: '#project-attachments-section',
                        saveBtnEl: '#file-upload-save',
                        fileBrowseLink: '#attach-files',
                        flashEl: '',
                        texts: {
                            btn: self.strings.saveBtnText,
                            progress: self.strings.savingProgressText,
                            success: self.strings.attachmentSaveSuccessText,
                            failure: self.strings.attachmentSaveFailureText,
                            delete: self.strings.deleteText,
                            download: self.strings.downloadText
                        }
                    }, function cb(errors, content) {
                        if (errors && _.size(errors)) {
                            App.Projects.util.showError(errors, self.strings.attachmentSaveFailureText);
                            jQuery("#project-container .shared_attachment_list .item .attachment-close").trigger('click');
                            jQuery("#project-attachments #file-upload-save").addClass('hide');
                            return;
                        }
                        content && jQuery('#project-attachments-section').html(content);
                        ItilUtil.showToastr(self.strings.attachmentSaveSuccessText);
                        updateAttachmentsRow();
                        self.bindEvents(); // re bind events for the reloaded attachments section
                        $attachmentSection.find('.attachment-row .thumbnail-wrapper').slideUp();
                    });
                    return false;
                });

                var removingId = null;

                // remove attachment cross icon click
                $attachmentSection.on('click', '.remove-attachment-link', function() {
                    removingId = jQuery(this).data('id');
                    self.removingAttachmentIds.indexOf(removingId) === -1 && self.removingAttachmentIds.push(removingId);
                });

                // remove attachment confirmation - cancel
                $(document).on('hidden', '#remove-attachment-modal', function() {
                    var id = self.removingAttachmentIds.pop();

                    // trigger mouseleave action on the overlay to hide it, unless removal is in progress
                    var $image = $attachmentSection.find('.thumbnail-wrapper .image-thumbnail[data-image-id=' + id + ']');
                    if ($image.find('.spinner').length === 0)
                        $image.trigger('mouseleave');
                });

                $(document).on('shown', '#remove-attachment-modal', function() {
                    jQuery('#remove-attachment-modal-submit').text(self.strings.removeAttachmentSubmitText).removeClass('disabled');
                    App.Projects.util.unwrapModal(this);
                });

                // remove attachment confirmation - submit
                jQuery(document).off('click', '#remove-attachment-modal #remove-attachment-modal-submit').on('click', '#remove-attachment-modal #remove-attachment-modal-submit', function(e) {
                    e.preventDefault();

                    if (!removingId)
                        return;

                    jQuery(this).text(self.strings.removingText).addClass('disabled');
                    var attachmentId = removingId;
                    self.removingAttachmentIds.indexOf(attachmentId) === -1 && self.removingAttachmentIds.push(attachmentId);

                    var $imageThumbnail = $attachmentSection.find('.thumbnail-wrapper .image-thumbnail[data-image-id=' + attachmentId + ']');
                    $imageThumbnail.find('.remove-attachment-link').removeClass('ficon-delete').addClass('sloading loading-small');
                    $imageThumbnail.find('.download-file > span.ficon[data-id=' + attachmentId + ']').hide();

                    App.Projects.Summary.attachmentsSection.removeAttachment({
                        url: self.removeFilePathUrl,
                        data: { 'project[attachment_id]': attachmentId },
                        tileToDelete: jQuery('[data-image-id=' + attachmentId + ']'),
                        counterEl: jQuery('.title-desc-attachments-row .count-wrapper > .attachment-count'),
                        flashEl: '',
                        texts: {
                            progress: self.strings.removeAttachmentProgressText,
                            success: self.strings.attachmentRemoveSuccessText,
                            failure: self.strings.attachmentRemoveFailureText
                        }
                    }, function cb(success) {
                        if (success) {
                            self.removingAttachmentIds.splice(self.removingAttachmentIds.indexOf(attachmentId), 1);
                            updateAttachmentsRow();
                        } else {
                            $imageThumbnail.find('.remove-attachment-link').addClass('ficon-delete').removeClass('sloading loading-small');
                            $imageThumbnail.find('.download-file > span.ficon[data-id=' + attachmentId + ']').show();
                            $imageThumbnail.find('.overlay').hide();
                        }
                        jQuery('#remove-attachment-modal-submit').text(self.strings.removeAttachmentSubmitText).removeClass('disabled');
                        jQuery('#remove-attachment-modal').modal('hide');
                    });

                    return false;
                });
            },
            prepareAttachmentUpdate: function(params) {

                function showUploadSaveBtn(canShow) {
                    if (canShow) {
                        jQuery(params.saveBtnEl).removeClass('hide');
                        var $list = jQuery(params.formEl).find('.attachment_list');
                        $list.find(params.saveBtnEl).remove();
                        $list.append(jQuery(params.saveBtnEl)); // keep the save button to the end attachment pills always
                    } else {
                        jQuery(params.saveBtnEl).addClass('hide');
                        jQuery(params.formEl).find('.attachment_list .item .invalid_attachment').parent('.item').hide();
                    }
                }

                // Show file upload save button when atleast one attachment is selected
                jQuery(params.formEl).find('.attach-wrapper').off('change').on('change', '.hidden_upload input[type="file"]', function(e) {
                    var valid = jQuery(params.formEl).find('.attachment_list .item .valid_attachment').length;
                    showUploadSaveBtn(valid > 0);
                });

                // Hide file upload save button when there is no attachment selected
                jQuery(params.formEl).find('.attachment_list').on('attachment-closed', '.item', function(e) {
                    var valid = jQuery(params.formEl).find('.attachment_list .item .valid_attachment').length - 1;
                    showUploadSaveBtn(valid > 0);
                });
            },
            addAttachment: function(params, cb) {
                var $this = jQuery(params.contextEl);
                var $wrapper = jQuery(params.wrapperEl);
                var $saveBtn = $wrapper.find(params.saveBtnEl);
                var $fileBrowseLink = $wrapper.find(params.fileBrowseLink);

                $saveBtn.addClass('disabled').text(params.texts.progress).blur();
                $fileBrowseLink.addClass('disabled');
                var $close = $wrapper.find('.item .valid_attachment').next('span').find('.attachment-close');
                $close.addClass('disabled');
                var $ieCheck = jQuery.browser.msie;
                $this.ajaxSubmit({
                    type: 'POST',
                    url: $this.attr('action'),
                    dataType: 'json',
                    data: {
                        isIE: $ieCheck
                    },
                    success: function(res, statusText, xhr, $form) {
                        var errors = res.errors;
                        var content = res.content;

                        $saveBtn.removeClass('disabled').text(params.texts.btn);
                        $fileBrowseLink.removeClass('disabled');
                        $close.removeClass('disabled');

                        if (!errors || errors.length === 0) {
                            $saveBtn.addClass('hide');
                        }
                        cb && cb(errors, content);
                    },
                    error: function(err) {
                        $saveBtn.removeClass('disabled').text(params.texts.btn);
                        $fileBrowseLink.removeClass('disabled');
                        $close.removeClass('disabled');
                        App.Projects.util.showError(null, params.texts.failure, params.flashEl);
                        cb && cb(err);
                    }
                });
            },
            removeAttachment: function(params, cb) {
                jQuery.ajax({
                    type: 'DELETE',
                    url: params.url,
                    dataType: 'json',
                    data: params.data,
                    success: function(data, statusText, xhr, $form) {
                        var errors = data && data['errors'];
                        var success = data && data['success'];
                        if (!_.isEmpty(errors)) {
                            App.Projects.util.showError(errors, params.texts.failure, params.flashEl);
                            cb && cb(false);
                            return;
                        }
                        var $tileToDelete = jQuery(params.tileToDelete);
                        $tileToDelete.addClass('fadeOut');
                        setTimeout(function() {
                            $tileToDelete.remove();
                        }, 750);

                        var $count = jQuery(params.counterEl);
                        var currentAttachmentCount = parseInt($count.html());
                        $count.text(currentAttachmentCount - 1);
                        ItilUtil.showToastr(params.texts.success);
                        cb && cb(true);
                    },
                    error: function(err) {
                        App.Projects.util.showError(params.texts.failure, params.flashEl);
                        cb && cb(false);
                    }
                });

            }
        },

        /**
         * Project members related
         */
        membersSection: {
            init: function(opts) {
                opts = opts || [];
                opts['$addLinks'] = jQuery('#prj-member-list #initial-add-btn, #prj-member-list #header-add-btn');
                opts['$statusRow'] = jQuery('#prj-member-list .status-row');

                // privilege check for UI elements
                if (!opts.canAddMember) {
                    opts.$addLinks.hide();
                }

                // update AddTask row owner selection list in ViewTasks page, with new / removed members
                var memberList = jQuery('#add-task-member-list-holder').find('#member-list');
                var el = memberList.get(0);
                if (el)
                    el.innerHTML = jQuery('#temp-member-list').get(0).innerHTML;

                // members list tooltips & extended members list
                /**
                 * @param params { type : 'owner' | 'member', title, memberId }
                 */
                var getTooltipTemplate = function(params) {
                    if (!params) return;
                    var $container = jQuery('<div/>');

                    // member name as link for both owner & members
                    var attrs = { title: params.title };
                    var $el = null;
                    $el = jQuery('<a/>');
                    $el.attr(attrs).addClass('member-name ellipsis').text(params.title).appendTo($container);

                    if (params.type === 'member') {
                        $container.attr('data-member-id', params.memberId);

                        if (opts.canRemoveMember) {
                            var $removeMemberLinkSpan = jQuery('<span/>').addClass('remove-member ellipsis')
                                .text(opts.removeText)
                                .attr({
                                    'data-backdrop': 'static',
                                    'data-title': opts.removeMemberText,
                                    'data-target': '#remove-member-modal',
                                    'data-submit-label': opts.removeText,
                                    'data-close-label': opts.cancelText,
                                    'data-loading-text': opts.removingText,
                                    'data-classes': 'itil_new_dialog',
                                    'data-close-on-submit': true,
                                    'data-width': '550',
                                    'rel': 'freshdialog'
                                });
                            var $closeIconSpan = jQuery('<span/>').addClass('ficon ficon-close-filled');
                            var $removeContainer = jQuery('<span/>').addClass('remove-member-container');
                            $container.append($removeContainer);
                            $removeContainer.append($closeIconSpan);
                            $removeContainer.append($removeMemberLinkSpan);
                        }
                    }
                    return $container.get(0).outerHTML;
                };

                // prepare tooltip for owner avatar tile
                var $ownerAvatarImage = jQuery('.members-display-section > .owner-avatar').find('div.preview_pic');
                var $ownerAvatar = $ownerAvatarImage.parent();
                var ownerTitle = $ownerAvatar.attr('data-owner-name') || opts.noOwnerText;
                var ownerTemplate = getTooltipTemplate({
                    type: 'owner',
                    title: ownerTitle,
                    memberId: $ownerAvatar.attr('data-owner-id') + ''
                });

                // qtip is not needed for no-owner case, since clicking the empty avatar will open up the update form & highlight the owner field.
                if (ownerTitle !== opts.noOwnerText) {
                    App.Projects.util.initQTip($ownerAvatarImage, ownerTemplate);
                }

                // prepare tooltips for member avatar tiles
                jQuery('.member-avatar-list-4 div.preview_pic').each(function() {
                    var $memberAvatar = jQuery(this);
                    var $memberAvatarWrapper = $memberAvatar.parent();
                    var title = $memberAvatarWrapper.attr('title');
                    var memberId = $memberAvatarWrapper.data('member-id').toString();
                    var memberTemplate = getTooltipTemplate({ type: 'member', title: title, memberId: memberId });

                    App.Projects.util.initQTip($memberAvatar, memberTemplate);
                });

                // hide default tooltip when an avatar is clicked, to show qTip tooltip with remove button
                jQuery('.prj-sidebar .members-display-section').on('click', '.preview_pic img', function(e) {
                    const parentTooltipEl = jQuery(this).parents('.tooltip').get(0);
                    if (parentTooltipEl && parentTooltipEl._tippy) {
                        parentTooltipEl._tippy.hide();
                    }
                });

                // prepare list of possible members --- { global users - current members }
                var globalUserList = opts.allAgents;
                var globalUserIds = [];
                var list = {};
                _.each(globalUserList, function(obj, id) {
                    obj['text'] = obj['name'];
                    list[id] = obj;
                    globalUserIds.push(parseInt(id));
                });
                globalUserList = list;

                // owner is also a member
                var memberIds = opts.memberIds;
                var possibleMemberList = _.difference(globalUserIds, memberIds);

                var dropDownList = [];
                _.each(possibleMemberList, function(memberId) {
                    dropDownList.push(globalUserList[memberId]);
                });

                // init select2 dropdown list
                var $memberDropDownList = jQuery("#prj-member-list #member-list-drop-down");

                $memberDropDownList.select2({
                        data: _.map(_.sortBy(dropDownList, 'name'), function(item) {
                            return { 'id': item.id, 'text': item.name }
                        }),
                        multiple: true,
                        allowClear: true,
                        placeholder: ''
                    })
                    .on('select2-close', function(e) { // adding 'title' attribute manually for all pills
                        var $pills = jQuery('.members-add-section .select2-choices .select2-search-choice div');
                        _.each($pills, function(pill) {
                            jQuery(pill).attr({ 'title': jQuery(pill).text() });
                        });
                    })
                    .on('select2-focus', function(e) { // e.val = ['1','2']
                        opts.$statusRow.text('');
                    })
                    .on('change', function(e) {
                        var $submit = jQuery('#prj-member-list #add-members-submit');
                        (e.val && e.val.length) ? $submit.removeClass('disabled').removeAttr('disabled'): $submit.addClass('disabled').attr('disabled', 'disabled');
                    });

                // highlight addition / removal errors in UI
                var errors = opts.errors;
                if (errors) {
                    jQuery('.members-add-section').show();

                    var privErrors = errors && errors['priv_errors']; // highlight only these failed entries
                    var genericError = errors; // [ "Access Denied" ] - highlight all
                    var failedIds;
                    var errorMsg = opts.updateMembersFailedText;

                    if (privErrors && privErrors.length > 0) {
                        failedIds = privErrors && privErrors instanceof Array && _.map(privErrors, String); // ["1","2","3"]
                        errorMsg = opts.visibilityErrorText;
                        $memberDropDownList.val(failedIds.join(',')).trigger("change");
                    } else if (genericError.length > 0) {
                        errorMsg = genericError.join('. ') + '. ' + opts.tryAgainText;
                    }
                    jQuery('.status-row').text(errorMsg).addClass('error');
                    jQuery('.members-add-section').parent().find('ul li.select2-search-choice').addClass('list-error');
                } else {
                    // raise event on task addition row in view_tasks page to hook event for set owner dropdown
                    jQuery('#task-addition-form').trigger('update', { memberIds: memberIds });
                }

                this.bindEvents(opts);
            },
            bindEvents: function(opts) {

                jQuery('div.qtip:visible').qtip('hide');

                var $expandedList = jQuery('#prj-member-list #member-list-holder');
                var $membersAddSection = jQuery('#prj-member-list .members-add-section');
                var $memberDropDownList = jQuery("#prj-member-list #member-list-drop-down");

                jQuery('.dotted').off('click').on('click', function(e) {
                    e.stopPropagation();
                    $expandedList.toggleClass('_hide');
                    setTimeout(function() {
                        jQuery(window).trigger('scroll');
                    }, 0); // fix: images were getting loaded only on page scroll
                });

                // Fix for repetitive initialization of the remove-member-confirmation modal on every reload of this partial
                jQuery(document).off('shown', '#remove-member-modal').on('shown', '#remove-member-modal', function(e) {
                    jQuery('div.qtip:visible').qtip('hide'); // qtip overlaps on modal backdrop, so hide immediately
                    App.Projects.util.unwrapModal(this);
                });

                if (opts.canAddMember) {

                    jQuery('#prj-member-list .members-display-section').find('.owner-avatar').off().on('click', function() {
                        if (jQuery(this).attr('data-owner-name').length === 0) {
                            jQuery(document).scrollTop(0);
                            App.Projects.util.toggleUpdateForm('open', { highlight: 'owner' }); // show page method to open prop update form
                        }
                    });

                    opts.$addLinks.off('click').on('click', function() {
                        opts.$statusRow.text('');
                        $membersAddSection.slideToggle();
                        jQuery(this).hide();
                    });

                    // Add members submit
                    jQuery('#prj-member-list #add-members-submit').off().on('click', function() {
                        var idsToAdd = $memberDropDownList.select2('val'); // ['1', '2']
                        jQuery(this).attr('disabled', 'disabled').text(opts.addingText);

                        App.Projects.util.addMember(idsToAdd, opts.addMembersPathUrl,
                            function onSuccess(data) {
                                jQuery(this).removeAttr('disabled').text(opts.addText);
                            },
                            function onError(err) {
                                jQuery(this).removeAttr('disabled').text(opts.addText);
                                ItilUtil.showToastr(opts.projectMemberUpdateFailureText, 'error');
                            });
                    });

                    // Add members cancel
                    jQuery('#prj-member-list #add-members-cancel').off().on('click', function() {
                        $memberDropDownList.val(null).trigger("change");
                        $membersAddSection.slideUp();
                        opts.$addLinks.fadeIn(250);
                    });
                }

                if (opts.canRemoveMember) {

                    var memberIdToDelete = null;

                    // remove clicked in the member tooltip
                    jQuery(document).off('click', '.remove-member').on('click', '.remove-member', function() {
                        memberIdToDelete = jQuery(this).closest('div').data('member-id') || jQuery(this).closest('li').data('member-id');
                    });

                    // remove member confirmation dialog is in the show page
                    jQuery(document).off('click', '#remove-member-modal-submit').on('click', '#remove-member-modal-submit', function() {
                        jQuery('div.qtip:visible').qtip('hide');
                        memberIdToDelete && App.Projects.util.removeMember(memberIdToDelete, opts.removeMemberPathUrl,
                            function onSuccess(rjsTmpl) {

                                // Find all task nodes of the deleted owner & reset avatars, names in the tasks tree
                                var $matchingOwners = jQuery('#tasks-tree').find('.task-list-item .owner-avatar[data-owner-id=' + memberIdToDelete + ']');
                                $matchingOwners.find('.task-list-profile-avatar').attr({
                                    'title': opts.noOwnerAssignedText,
                                    'data-original-title': opts.noOwnerAssignedText
                                });
                                $matchingOwners.find('img').attr({ 'alt': '', 'data-src': '', 'src': '' });

                                memberIdToDelete = null;
                                jQuery('#remove-member-modal').modal('hide');
                            },
                            function onError() {
                                ItilUtil.showToastr(opts.projectMemberUpdateFailureText, 'error');
                            });
                    });

                    jQuery(document).off('click', '#remove-member-modal-cancel').on('click', '#remove-member-modal-cancel', function() {
                        memberIdToDelete = null;
                    });
                }
            }
        }
    }
})(jQuery);