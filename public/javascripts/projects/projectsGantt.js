var ProjectGantt = ProtoClass.create({
    initialize: function(opts) {
        var doms = {
            viewToggle: ".ganttToggle button",
            gridContainer: ".projects-grid-container",
            taskListContainer: "#projectTaskListView",
            ganttContainer: ".projectsGanttContainer",
            ganttTaskContainer: ".tasksGanttContainer",
            ganttTaskFullScreen: ".maximiseGantt",
            ganttViewToggle: "#ganttViewOptions li a",
            timelineTaskBar: ".gantt_task_line.gantt_bar_task",
            timelineLightBox: ".customLightBox",
            taskViewFilter: ".view_filters",
            loader: "#loaderGantt",
            controls: ".ganttControls",
            ganttParentContainer: "#ganttChart",
            maximiseGantt: "button.maximiseGantt",
            assignTask: "h4[title='Unassigned']",
            taskMembersList: "#taskMembersContainer .memberListItem",
            ganttTaskDataArea: "#taskGanttChart .gantt_data_area"
        };
        var globals = {
            isInitialised: false,
            functionMap: {
                gridView: this.initGridView,
                ganttView: this.initGanttView,
                taskGanttView: this.initTaskGanttView,
                taskListView: this.initListView
            },
            dependencyLinkData: {},
            gantViewConfig: {
                week: {
                    scale: "week",
                    subScale: "day",
                    columnWidth: 55,
                    scaleMethod: "getWeekScaleFormat",
                    subScaleMethod: "daySubscaleTemplate"
                },
                month: {
                    scale: "month",
                    subScale: "week",
                    columnWidth: 45,
                    scaleMethod: "getMonthScaleFormat",
                    subScaleMethod: "weekSubscaleTemplate"
                },
                quarter: {
                    scale: "quarter",
                    subScale: "month",
                    columnWidth: 50,
                    scaleMethod: "getQuarterScaleFormat",
                    subScaleMethod: "monthSubscaleTemplate"
                },
                year: {
                    scale: "year",
                    subScale: "quarter",
                    columnWidth: 55,
                    scaleMethod: "getYearScaleFormat",
                    subScaleMethod: "quarterSubscaleTemplate"
                }
            },
            ganttDataConfig: {
                start_date: "",
                end_date: "",
                pageNo: 1,
                data: {
                    data: [],
                    links: []
                },
                dependencyMap: {}
            },
            currentView: opts.ganttViewType == "timeline" ? "month" : "week",
            lightBoxCache: {},
            ganttArrowMap: {
                "gantt_link_line_right": "ganttRightLink",
                "gantt_link_line_left": "ganttLeftLink",
                "gantt_link_line_up": "ganttUpLink",
                "gantt_link_line_down": "ganttDownLink"
            },
            expandedTasks: [],
            paginationCacheObject: {
                maxEnd: null,
                minStart: null,
                recentOperation: ""
            },
            isScrolled: false,
            enableInteraction: false,
            taskToBeShown: "",
            DATE_SCALE_HEIGHT: 60,
            ROW_HEIGHT: 60,
            REST_DATE_FORMAT: "YYYY-MM-DD HH:mm:ss",
            PROMISE_TIMEOUT: 10000,
            LIGHTBOX_HEIGHT: 300,
            TASK_LIGHTBOX_HEIGHT: 150,
            isRtlEnabled: jQuery("html").attr("dir") == "rtl",
            MAX_TOP_POSITION: "-145px",
            MIN_TOP_POSITION: "30px",
            COLOR_GREY: "#727681",
            REST_URLS: {
                "projects": "/projects/load_project_timeline?start_date=#{startDate}&end_date=#{endDate}",
                "projectHoverCard": "/projects/#{projectId}/get_project_card_info",
                "tasks": "/projects/#{projectId}/get_timeline_tasks",
                "bulkUpdateTasks": "/projects/#{projectId}/tasks/bulk_update_tasks",
                "updateTask": "/projects/#{projectId}/tasks/#{taskId}",
                "taskLinkAdd": "/projects/#{projectId}/tasks/#{taskId}/add_dependency"
            },
            TIMELINE_OFFSET_DURATION: 18,
            LIGHBOX_SHOW_DEBOUNCE_DURATION: 250,
            LIGHBOX_HIDE_DEBOUNCE_DURATION: 350,
            PAGINTATION_DEBOUNCE_DURATION: 1000
        };
        this.options = jQuery.extend({}, globals, doms, opts);
        this.attachHandlers();
    },

    initGridView: function(_this) {
        jQuery(_this.options.ganttContainer).addClass("hide");
        jQuery(_this.options.gridContainer).removeClass("hide");
        jQuery("body").removeClass("preventScroll");
    },

    initListView: function(_this) {
        jQuery(_this.options.ganttTaskContainer + "," + _this.options.ganttTaskFullScreen).addClass("hide");
        jQuery(_this.options.taskListContainer + "," + _this.options.taskViewFilter).removeClass("hide");
        jQuery("body").removeClass("preventScroll");
    },

    initGanttView: function(_this) {
        _this.initLoader(true);
        !_this.options.isInitialised && _this.getProjectData();
        jQuery(_this.options.gridContainer).addClass("hide");
        jQuery(_this.options.ganttContainer).removeClass("hide");
        if (_this.options.isInitialised)
            _this.initLoader(false);
        jQuery("html,body").scrollTop(0);
        jQuery("body").addClass("preventScroll");
    },

    initTaskGanttView: function(_this) {
        _this.initLoader(true);
        !_this.options.isInitialised && _this.getTasksData(_this.options.project);
        jQuery(_this.options.ganttTaskContainer + "," + _this.options.taskListContainer + "," + _this.options.ganttTaskFullScreen + "," + _this.options.taskViewFilter).toggleClass("hide");
        if (_this.options.isInitialised)
            _this.initLoader(false);
        jQuery("html,body").scrollTop(jQuery(".tasksGanttContainer").position().top);
    },

    checkPaginatedLimit: function(_startData, _endData, startDate, endDate, scrollPosition) {
        var self = this;
        if (self.options.paginationCacheObject.minStart == null) {
            self.options.paginationCacheObject.minStart = startDate;
            self.options.paginationCacheObject.maxEnd = endDate;
            self.options.ganttDataConfig.start_date = moment(startDate, self.options.REST_DATE_FORMAT).toDate();
            self.options.ganttDataConfig.end_date = moment(endDate, self.options.REST_DATE_FORMAT).toDate();
        } else {
            if (moment(self.options.paginationCacheObject.minStart).isAfter(moment(_startData.start_date))) {
                self.options.paginationCacheObject.minStart = startDate;
                self.options.paginationCacheObject.showDate = moment(self.options.ganttDataConfig.start_date);
            }
            if (moment(_endData.end_date).isAfter(moment(self.options.paginationCacheObject.maxEnd))) {
                self.options.paginationCacheObject.maxEnd = endDate;
                self.options.paginationCacheObject.showDate = moment(self.options.ganttDataConfig.end_date);
                self.options.paginationCacheObject.scrollPosition = (scrollPosition !== undefined) ? { x: scrollPosition.x, y: (scrollPosition.y > 15) ? scrollPosition.y - 10 : scrollPosition.y } : undefined;
            }
            if (moment(self.options.ganttDataConfig.start_date).isAfter(moment(_startData.start_date))) {
                gantt.config.start_date = self.options.ganttDataConfig.start_date = moment(startDate, self.options.REST_DATE_FORMAT).toDate();
            }
            if (moment(_endData.end_date).isAfter(moment(self.options.ganttDataConfig.end_date))) {
                gantt.config.end_date = self.options.ganttDataConfig.end_date = moment(endDate, self.options.REST_DATE_FORMAT).toDate();
            }
        }
    },

    getProjectData: function(startDate, endDate, action, scrollPosition) {
        var self = this,
            startDate = startDate || moment().subtract(self.options.TIMELINE_OFFSET_DURATION, 'month').format(self.options.REST_DATE_FORMAT),
            endDate = endDate || moment().add(self.options.TIMELINE_OFFSET_DURATION, 'month').format(self.options.REST_DATE_FORMAT),
            _url = self.options.REST_URLS["projects"].fs_interpolate({
                startDate: startDate,
                endDate: endDate
            }),
            timeToAdd = {
                week: { days: 3 },
                month: { weeks: 3 },
                quarter: { months: 3 },
                year: { months: 3 }
            };
        self.getRestData(_url, "GET", {}, {}).then(function(data) {
                self.options.paginationCacheObject.scrollPosition = false;
                if (data.projects.length) {
                    self.checkPaginatedLimit(data.projects[0], data.projects[data.projects.length - 1], startDate, endDate, scrollPosition);
                    self.processProjectData(data, action);
                    self.initGantt("ganttChart");
                } else {
                    if (scrollPosition !== undefined && moment(self.options.ganttDataConfig.start_date).isBefore(moment(startDate, self.options.REST_DATE_FORMAT)))
                        self.options.paginationCacheObject.scrollPosition = { x: scrollPosition.x - 10, y: scrollPosition.y - 10 };
                    self.options.paginationCacheObject.showDate = moment(self.options.ganttDataConfig.start_date).add(timeToAdd[self.options.currentView]);
                    if (moment(self.options.ganttDataConfig.start_date).isAfter(moment(startDate, self.options.REST_DATE_FORMAT))) {
                        gantt.config.start_date = self.options.ganttDataConfig.start_date = moment(startDate, self.options.REST_DATE_FORMAT).toDate();
                    }
                    if (moment(endDate, self.options.REST_DATE_FORMAT).isAfter(moment(self.options.ganttDataConfig.end_date))) {
                        gantt.config.end_date = self.options.ganttDataConfig.end_date = moment(endDate, self.options.REST_DATE_FORMAT).toDate();
                    }
                    self.initGantt("ganttChart");
                }
                setTimeout(function() {
                    self.initLoader(false);
                }, 200);
            },
            function(error) {
                self.handleError(error.statusText);
            });
    },

    updateParentTask: function(parentId) {
        var parentTask;
        if (!parentId)
            return;
        parentTask = gantt.getTask(parentId);
        if (parentTask.has_children && gantt.getChildren(parentId).length === 1) {
            parentTask.$open = false;
            parentTask.has_children = false;
            gantt.refreshTask(parentId);
        }
    },

    updateGanttTaskFromModal: function(updatedParam, json, updatedTaskId) {
        var ganttContainer = jQuery(this.options.ganttTaskContainer),
            isGanttHidden = ganttContainer.hasClass("hide"),
            self = this,
            task,
            parentId,
            gantTaskModifiers,
            hourToAdd = {
                week: 12,
                month: 6,
                quarter: 14,
                year: 14
            };
        if (!self.options.isInitialised)
            return;
        updatedTaskId && (task = gantt.getTask(updatedTaskId));
        ganttContainer.removeClass("hide");
        gantTaskModifiers = {
            updateStatus: function() {
                task.status_name = (json.status === "progress" ? "in progress" : json.status);
                gantt.updateTask(updatedTaskId);
            },
            updateDuration: function() {
                if (json.startDate)
                    task.start_date = new Date(json.startDate);
                if (json.endDate)
                    task.end_date = new Date(json.endDate);
                task.o_start_date = moment(task.start_date).format("DD-MM-YYYY HH:mm"),
                    task.o_end_date = moment(task.end_date).format("DD-MM-YYYY HH:mm"),
                    task.end_date = (task.end_date - task.start_date) / (1000 * 60) < 720 ? moment(task.start_date).add(hourToAdd[self.options.currentView], "hour").toDate() : task.end_date;
                gantt.updateTask(updatedTaskId);
                gantt.sort("start_date", false);
            },
            updateMember: function() {
                task.owner_name = (json.assignee === "Assign Member" ? "Unassigned" : json.assignee);
                gantt.updateTask(updatedTaskId);
            },
            deleteTasks: function() {
                parentId = gantt.getTask(json.taskId).parent;
                self.updateParentTask(parentId);
                gantt.deleteTask(json.taskId);
                jQuery.each(self.options.ganttDataConfig.data.data, function(_i, inst) {
                    if (inst.id == json.taskId) {
                        self.options.ganttDataConfig.data.data.splice(_i, 1);
                        return false;
                    }
                });
                parentId && gantt.getTask(parentId).has_children && self.renderSubTaskContainer(parentId);
            },
            addTasks: function() {
                json.owner_name = (json.owner_name === "Assign Member" ? "Unassigned" : json.owner_name);
                json.dependencies_count = 0;
                json.end_date = (json.end_date - json.start_date) / (1000 * 60) < 720 ? moment(json.start_date).add(hourToAdd[self.options.currentView], "hour").toDate() : json.end_date;
                gantt.addTask(json);
                self.options.ganttDataConfig.data.data.push(json);
                self.options.ganttDataConfig.dependencyMap[json.id] = {
                    asParent: [],
                    asChild: []
                };
                if (json.parent) {
                    gantt.getTask(json.parent).has_children = true;
                    gantt.refreshTask(json.parent);
                }
                gantt.sort("start_date", false);
            },
            updateDependencies: function() {
                self.options.dependencyLinkData.dependencyUpdated = false;
                self.options.ganttDataConfig.data.data = [];
                self.getTasksData(self.options.project);
                self.options.dependencyLinkData.isGanttHidden = isGanttHidden;
            },
            editTitle: function() {
                task.text = json.title;
                gantt.updateTask(updatedTaskId);
            }
        }
        gantTaskModifiers[updatedParam]();
        (updatedParam !== "updateDependencies") && jQuery(self.options.ganttTaskContainer).toggleClass("hide", isGanttHidden);
    },

    getTasksData: function(_project, _taskId, _isTaskOpen) {
        var self = this,
            _url = self.options.REST_URLS["tasks"].fs_interpolate({
                projectId: _project.display_id
            });
        self.getRestData(_url, "GET", {}, {}).then(function(data) {
                self.processTasksData(data);
                self.options.ganttDataConfig.start_date = moment(_project.start_date).subtract(5, 'month').toDate();
                self.options.ganttDataConfig.end_date = moment(_project.end_date).add(5, 'month').toDate();
                self.options.taskToBeShown = _taskId ? gantt.getTask(_taskId) : "";
                self.initGantt("taskGanttChart");
                self.createDependencyList();
                // self.setMaxDateLimitsForTasks();
                if (_taskId) {
                    if (_isTaskOpen) {
                        gantt.open(_taskId);
                    }
                    var taskPosition = gantt.getTaskPosition(gantt.getTask(_taskId));
                    gantt.scrollTo(null, taskPosition.top);
                }
            },
            function(error) {
                self.handleError(error.statusText);
            });
    },

    getRestData: function(_url, _type, _data, header) {
        var self = this,
            ajaxOpts = {
                url: _url,
                dataType: 'json',
                contentType: 'application/json',
                type: (_type || 'GET'),
                contentType: 'application/json',
                data: _data
            };
        ajaxOpts.headers = header || {};

        return new Promise(function(resolve, reject) {
            ajaxOpts.success = function(data) {
                resolve(data);
            };
            ajaxOpts.error = function(err, err2, err3) {
                console.log(err, err2, err3);
                reject(err);
            };

            setTimeout(function() {
                reject("Timeout");
            }, self.options.PROMISE_TIMEOUT);
            jQuery.ajax(ajaxOpts);
        })
    },

    handleError: function(data, _this) {
        this.attachToastContainer();
        toastr.error(this.options.I18n.somethingWentWrong);
    },

    initGantt: function(container) {
        if (this.options.isInitialised === true) {
            gantt.clearAll();
            gantt.render();
            this.setPostGanttConfig();
            gantt.parse(this.options.ganttDataConfig.data);
            this.updateCursor();
        } else {
            this.options.isInitialised = true;
            if (gantt.$container != null)
                gantt.clearAll();
            this.setPreGanttConfig();
            gantt.init(container);
            this.setPostGanttConfig();
            gantt.parse(this.options.ganttDataConfig.data);
            this.updateCursor();
        }
    },

    dateCheckForLink: function(link) {
        var resp = {},
            source = gantt.getTask(link.source),
            target = gantt.getTask(link.target);
        resp.isValid = false;
        resp.message = I18n.t('js_translations.task_gantt.dependencyTypeError');
        //The number 0 implies end to start connection
        if (this.options.dependencyLinkData.linkType === "0") {
            if (moment(target.start_date).isAfter(moment(source.start_date)))
                resp.message = I18n.t('js_translations.task_gantt.dependencySuccessorError');
            resp.isValid = !moment(target.start_date).isBefore(moment(source.end_date));
        }
        //The number 3 implies start to end connection
        else if (this.options.dependencyLinkData.linkType === "3") {
            if (!moment(target.start_date).isAfter(moment(source.start_date)))
                resp.message = I18n.t('js_translations.task_gantt.dependencyPredecessorError');
            resp.isValid = !moment(source.start_date).isBefore(moment(target.end_date));
        }
        return resp;
    },

    updateCountInParentNode: function(operation, res) {

        var nodeId,
            $parentNode,
            $depSection,
            $sub,
            newCount,
            count;

        if (!operation || !res)
            return;

        ['predecessor_id', 'successor_id'].each(function(_id) {
            nodeId = res[_id];
            $parentNode = App.Projects.util.findTaskInParentTree(nodeId);
            $depSection = $parentNode.find('.dependencies');
            $sub = $depSection.find('.sub-content');
            $sub.removeClass('hide');
            count = parseInt($sub.text());
            newCount = 0;
            switch (operation) {
                case 'add':
                    newCount = count + 1;
                    break;
                case 'remove':
                    newCount = count - 1;
                    newCount = newCount < 0 ? 0 : newCount;
                    break;
            }

            $sub.text(newCount);

            if (newCount == 0) {
                $depSection.removeClass('tooltip');
                $sub.addClass('hide');
            } else {
                $depSection.addClass('tooltip');
            }
        });
    },

    attachToastContainer: function() {
        if (gantt.getState().fullscreen) {
            toastr.clear();
            toastr.getContainer({ containerId: "toast-container", positionClass: "toast-top-right", target: "#taskGanttChart" }, true);
        }
    },

    setPreGanttConfig: function() {
        var self = this,
            scrollData = {},
            deletedTaskDepId,
            linkRender,
            LinkTempSwap,
            dateCheckForLink,
            linkUrl;
        self.options.enableInteraction = self.options.ganttViewType == "taskGantt" && self.options.currentView == "week" && !self.options.project.deleted;
        (self.options.ganttViewType == "timeline") && (self.options.gantViewConfig.year.columnWidth = 110);
        gantt.config.min_column_width = self.options.gantViewConfig[self.options.currentView].columnWidth;
        gantt.config.autosize = false;
        gantt.config.step = 1;
        gantt.config.link_line_width = 1;
        gantt.config.grid_width = 0; //To hide the grid
        gantt.config.row_height = self.options.ROW_HEIGHT;
        gantt.config.task_height = 10;
        gantt.config.start_date = self.options.ganttDataConfig.start_date;
        gantt.config.end_date = self.options.ganttDataConfig.end_date;
        gantt.config.scale_height = self.options.DATE_SCALE_HEIGHT;
        gantt.config.touch = false;
        gantt.config.drag_move = self.options.enableInteraction ? true : false;
        gantt.config.drag_links = self.options.enableInteraction ? true : false;
        gantt.config.drag_progress = false;
        gantt.config.drag_resize = self.options.enableInteraction ? true : false;
        gantt.config.time_step = 1;
        gantt.config.smart_rendering = false;
        gantt.config.details_on_dblclick = false;
        if (jQuery("html").attr("dir") == "rtl")
            gantt.config.rtl = true;
        // gantt.config.show_task_cells = false;
        gantt.config.round_dnd_dates = false;
        // gantt.config.duration_unit = 'minute';
        // gantt.config.min_duration = 5*60*60*1000;

        gantt.attachEvent("onGanttScroll", function(left, top) {
            jQuery(".startLimiter").each(function(_i, _e) {
                jQuery("#" + jQuery(this).data("id")).parent().css("left", jQuery(_e).parent().css("left"));
            });
        });
        if (self.options.ganttViewType == "timeline") {
            gantt.attachEvent("onGanttScroll", _.debounce(function(left, top) {
                scrollData = gantt.getScrollState();
                if (scrollData.inner_width != false && scrollData.width != 0) {
                    (scrollData.inner_width == 1) && (scrollData.inner_width = jQuery(".gantt_task").width()); //innerwidth calculation fix on no vertical scroll.
                    if ((scrollData.x + scrollData.inner_width >= scrollData.width) || ((scrollData.y + scrollData.inner_height >= scrollData.height) && scrollData.inner_height != false)) {
                        self.getPaginatedData("add", { x: scrollData.x, y: scrollData.y });
                    } else if (scrollData.x == 0) {
                        self.getPaginatedData("subtract", { x: 20, y: scrollData.y });
                    }
                } else {
                    //self.getPaginatedData("add");
                }
            }, self.options.PAGINTATION_DEBOUNCE_DURATION));

            gantt.attachEvent("onTaskClick", function(id, e) {
                window.location.href = "/projects/" + gantt.getTask(id).display_id + "?view=ganttView";
            });
        }
        if (self.options.ganttViewType == "taskGantt") {

            gantt.attachEvent("onTaskClick", function(id, e) {
                if ((e.target.classList.contains("gantt_task_content") || e.target.classList.contains("gantt_task_drag")) && (!gantt.getState().fullscreen) && !jQuery(".projectsGanttContainer").length) {
                    openTaskDetailSidePanel(window.location.pathname.split("/")[2], id, false);
                    jQuery("#ganttInteractionBlocker").show();
                }
            });

            gantt.attachEvent("onBeforeLinkAdd", function(id, link) {
                linkRender = false;
                linkUrl = self.options.REST_URLS.taskLinkAdd.fs_interpolate({
                    projectId: window.location.pathname.split("/")[2],
                    taskId: link.source
                });
                dateCheckForLink = self.dateCheckForLink(link);
                if (dateCheckForLink.isValid) {
                    linkRender = true;
                    self.getRestData(
                        linkUrl,
                        "POST",
                        ItilUtil.protoJSONStringify({
                            "task_dependency[dependency_type]": (link.type === "0") ? "successor" : "predecessor",
                            "task_dependency[id]": link.target,
                            "is_gantt_chart": true //hack for app analytics
                        }), {}).then(function(res) {
                            if (res.errors) {
                                gantt.deleteLink(link.id);
                                self.attachToastContainer();
                                toastr.error(I18n.t('js_translations.task_gantt.error') + ' : ' + res.errors[0]);
                            } else {
                                gantt.getTask(link.source).dependencies_count++;
                                gantt.getTask(link.target).dependencies_count++;
                                gantt.refreshTask(link.source);
                                gantt.refreshTask(link.target);
                                self.updateCountInParentNode('add', { "predecessor_id": link.source, "successor_id": link.target });
                                self.options.ganttDataConfig.data.links.push({
                                    "id": link.id,
                                    "source": (self.options.dependencyLinkData.linkType === "3") ? link.target : link.source,
                                    "target": (self.options.dependencyLinkData.linkType === "3") ? link.source : link.target,
                                    "type": 0
                                });
                                self.createDependencyList();
                                // self.setMaxDateLimitsForTasks();
                            }
                        },
                        function(error) {
                            self.handleError(error.statusText);
                        });
                } else {
                    self.attachToastContainer();
                    toastr.error(dateCheckForLink.message);
                }
                //changing the link arrow direction on addition of a predecessor task in gantt
                if (self.options.dependencyLinkData.linkType === "3") {
                    link.type = "0";
                    LinkTempSwap = link.source;
                    link.source = link.target;
                    link.target = LinkTempSwap;
                }
                return linkRender;
            });


            gantt.attachEvent("onBeforeExpand", function() {
                jQuery("#wrap>div.header,.wrapper#footer").addClass("ganttFullScreen");
                jQuery(".ficon-maximise,.ficon-minimise").toggleClass("hide");
                return true;
            });

            gantt.attachEvent("onCollapse", function() {
                jQuery("#wrap>div.header,.wrapper#footer").removeClass("ganttFullScreen");
                jQuery(".ficon-maximise,.ficon-minimise").toggleClass("hide");
                toastr.clear();
            });

            gantt.attachEvent("onTaskOpened", function(taskId) {
                self.options.expandedTasks.push(taskId);
                jQuery(gantt.getTaskNode(taskId)).find(".ficon-ganttTaskExpand").addClass("open");
                self.updateCursor();
            });

            gantt.attachEvent("onBeforeTaskDelete", function(id, item) {
                //dependency count modification on task delete
                jQuery.each(item.$source, function(_i, inst) {
                    deletedTaskDepId = gantt.getLink(inst).target;
                    gantt.getTask(deletedTaskDepId).dependencies_count--;
                    gantt.refreshTask(deletedTaskDepId);
                });
                jQuery.each(item.$target, function(_i, inst) {
                    deletedTaskDepId = gantt.getLink(inst).source;
                    gantt.getTask(deletedTaskDepId).dependencies_count--;
                    gantt.refreshTask(deletedTaskDepId);
                });
            });

            gantt.attachEvent("onTaskClosed", function(taskId) {
                self.options.expandedTasks = self.options.expandedTasks.without(taskId);
                jQuery(gantt.getTaskNode(taskId)).find(".ficon-ganttTaskExpand").removeClass("open");
                self.updateCursor();
            });

            gantt.attachEvent("onGanttRender", function() {
                jQuery(".gantt_link_line_right,.gantt_link_line_left,.gantt_link_line_down,.gantt_link_line_up").each(function() {
                    jQuery(this).parent().addClass(self.options.ganttArrowMap[jQuery(this).attr("class")]);
                });

                jQuery(".expandedTask").each(function() {
                    self.renderSubTaskContainer(jQuery(this).data("taskid"));
                });
            });

            gantt.attachEvent("onLinkDblClick", function(id, e) {
                return false;
            });

            gantt.attachEvent("onTemplatesReady", function() {
                var ganttControls = jQuery(".ganttControls");
                jQuery(gantt.$container).append(ganttControls);
            });

            // to remove subcontainer before dragging
            gantt.attachEvent("onBeforeTaskDrag", function(id, mode, e) {

                self.setMaxDateLimitsForTasks(id);

                self.removeSubTaskContainer(id);
                var children = gantt.getChildren(id);
                if (children.length) {
                    for (var i = 0; i < children.length; i++) {
                        self.removeSubTaskContainer(children[i]);
                    }
                }
                return true;
            });

            // limit left right drag range for tasks
            gantt.attachEvent("onTaskDrag", function(id, mode, task, original) {

                var parent = task.parent ? gantt.getTask(task.parent) : gantt.getTask("PRJ"),
                    children = gantt.getChildren(id),
                    modes = gantt.config.drag_mode,
                    msg = "",
                    minTaskDurationInMSec = 1000 * 60 * 720;

                if (!(mode == modes.move || mode == modes.resize)) return;

                var linksForCurrentTask = self.options.ganttDataConfig.dependencyMap[id];
                var dependentTasks = linksForCurrentTask.asChild;
                var predecessorTasks = linksForCurrentTask.asParent;

                if (mode == modes.move) {

                    self.checkForParentTask(parent, task, mode);
                    if (task.end_date > task.max_end_date) {
                        var dur = task.end_date - task.start_date;
                        task.end_date = new Date(task.max_end_date);
                        task.start_date = new Date(+task.end_date - dur); // '+' added before date object to convert it to milliseconds
                        msg = self.options.I18n.exceedsSuccessorsStartDate;
                        if (!jQuery(".gantt_marker_red").length)
                            self.showMarker(task.end_marker_date, msg);
                    }

                    if (task.start_date < task.max_start_date) {
                        var dur = task.end_date - task.start_date;
                        task.start_date = new Date(task.max_start_date);
                        task.end_date = new Date(+task.start_date + dur);
                        msg = self.options.I18n.exceedsPredecessorsEndDate;
                        if (!jQuery(".gantt_marker_red").length)
                            self.showMarker(task.start_marker_date, msg);
                    }

                    if (task.has_children) {
                        var diff = task.start_date - original.start_date;
                        gantt.eachTask(function(child) {
                            child.start_date = new Date(+child.start_date + diff);
                            child.end_date = new Date(+child.end_date + diff);
                            gantt.refreshTask(child.id, true);

                        }, id);
                    }
                } else if (mode == modes.resize) {
                    //check parent constraints
                    self.checkForParentTask(parent, task, mode);

                    //check children constraints
                    for (var i = 0; i < children.length; i++) {
                        var child = gantt.getTask(children[i]);
                        if (+task.end_date < +child.end_date) {
                            msg = self.options.I18n.exceedsParentsEndDate;
                            self.limitRight(task, child, mode, msg);
                        } else if (+task.start_date > +child.start_date) {
                            msg = self.options.I18n.exceedsParentsStartDate;
                            self.limitLeft(task, child, mode, msg)
                        }
                    }
                    if (+task.start_date + minTaskDurationInMSec > +task.end_date) { // '+' added before date object to convert it to milliseconds
                        if (+task.start_date > +moment(task.o_start_date, "DD-MM-YYYY HH:mm").toDate()) {
                            task.start_date = new Date(+task.end_date - minTaskDurationInMSec);
                        } else {
                            task.end_date = new Date(+task.start_date + minTaskDurationInMSec);
                        }
                    }

                    self.checkForDependantTask(task, mode, dependentTasks, predecessorTasks, false);
                }
            });


            gantt.attachEvent("onAfterTaskDrag", function(taskId, mode, e) {
                var modes = gantt.config.drag_mode,
                    updatedTaskList = [],
                    taskData = {},
                    taskDataMap = {},
                    currentTask = gantt.getTask(taskId),
                    children = gantt.getChildren(taskId),
                    _url,
                    requestType;

                if (currentTask.$open && children.length) {
                    self.renderSubTaskContainer(taskId);
                    for (var i = 0; i < children.length; i++) {
                        var childTask = gantt.getTask(children[i]);
                        if (childTask.$open && gantt.getChildren(children[i]).length) {
                            self.renderSubTaskContainer(children[i]);
                        }
                    }
                }

                if (!(mode == modes.move || mode == modes.resize)) return;

                var accountDateFormat = window.getDateFormat('datetime_placeholder'),
                    formattedCurrentTaskStartDate = moment(currentTask.start_date).format("DD-MM-YYYY HH:mm"),
                    formattedCurrentTaskEndDate = moment(currentTask.end_date).format("DD-MM-YYYY HH:mm"),
                    moveDirection;

                if (mode == modes.move) {
                    moveDirection = formattedCurrentTaskStartDate > currentTask.o_start_date ? "right" : "left";

                    var taskDuration = moment(currentTask.o_end_date, 'DD-MM-YYYY HH:mm').toDate() - moment(currentTask.o_start_date, 'DD-MM-YYYY HH:mm').toDate(),
                        currentTaskEndDate = new Date(+currentTask.start_date + taskDuration),
                        visibleTaskEndDate = taskDuration / (1000 * 60) < 720 ? new Date(+currentTask.start_date + 1000 * 60 * 720) : new Date(+currentTask.start_date + taskDuration),
                        startDiff,
                        endDiff;

                    var parentId = currentTask.parent == 0 ? "PRJ" : currentTask.parent;
                    var parentTask = gantt.getTask(parentId);

                    currentTask.end_date = visibleTaskEndDate;
                    gantt.refreshTask(currentTask.id);
                    if (currentTask.start_date < parentTask.start_date) {
                        startDiff = parentTask.start_date - currentTask.start_date;
                        currentTask.start_date = new Date(+currentTask.start_date + startDiff);
                    }
                    if (currentTaskEndDate > parentTask.end_date) {
                        endDiff = currentTaskEndDate - parentTask.end_date;
                        currentTaskEndDate = new Date(+currentTaskEndDate - endDiff);
                    }

                    currentTask.start_date = gantt.date.add(currentTask.start_date, 1, 'minute');
                    currentTaskEndDate = gantt.date.add(currentTaskEndDate, -1, 'minute');

                    taskDataMap = {
                        id: currentTask.id,
                        start_date: moment(currentTask.start_date).format(accountDateFormat),   
                        start_time: moment(currentTask.start_date).format(current_user_time_format['moment']),
                        due_date: moment(currentTaskEndDate).format(accountDateFormat),
                        due_time: moment(currentTaskEndDate).format(current_user_time_format['moment']),
                        direction: moveDirection
                    };
                    updatedTaskList.push(taskDataMap);

                    var childTaskDuration,
                        childTaskEndDate;
                    gantt.eachTask(function(child) {
                        childTaskDuration = moment(child.o_end_date, 'DD-MM-YYYY HH:mm').toDate() - moment(child.o_start_date, 'DD-MM-YYYY HH:mm').toDate();
                        childTaskEndDate = new Date(+child.start_date + childTaskDuration);

                        if (child.start_date < currentTask.start_date) {
                            startDiff = currentTask.start_date - child.start_date;
                            child.start_date = new Date(+child.start_date + startDiff);
                        }
                        if (childTaskEndDate > currentTaskEndDate) {
                            endDiff = childTaskEndDate - currentTaskEndDate;
                            childTaskEndDate = new Date(+childTaskEndDate - endDiff);
                        }

                        child.start_date = gantt.date.add(child.start_date, 1, 'minute');
                        childTaskEndDate = gantt.date.add(childTaskEndDate, -1, 'minute');

                        taskDataMap = {
                            id: child.id,
                            start_date: moment(child.start_date).format(accountDateFormat),
                            start_time: moment(child.start_date).format(current_user_time_format['moment']),
                            due_date: moment(childTaskEndDate).format(accountDateFormat),
                            due_time: moment(childTaskEndDate).format(current_user_time_format['moment']),
                            direction: moveDirection
                        }
                        updatedTaskList.push(taskDataMap);
                    }, taskId);

                    taskData = {
                        task_list: updatedTaskList
                    };

                    _url = self.options.REST_URLS["bulkUpdateTasks"].fs_interpolate({
                        projectId: self.options.project.display_id
                    });

                    requestType = "POST";
                } else if (mode == modes.resize) {
                    // moveDirection = (formattedCurrentTaskStartDate > currentTask.o_start_date || formattedCurrentTaskEndDate > currentTask.o_end_date) ? "right" : "left";
                    taskData = {
                        "is_gantt_chart": true, //hack for app analytics
                        it_task: {
                            start_date: moment(currentTask.start_date).format(accountDateFormat),
                            start_time: moment(currentTask.start_date).format(current_user_time_format['moment']),
                            due_date: moment(currentTask.end_date).format(accountDateFormat),
                            due_time: moment(currentTask.end_date).format(current_user_time_format['moment']),
                        }
                    };

                    _url = self.options.REST_URLS["updateTask"].fs_interpolate({
                        projectId: self.options.project.display_id,
                        taskId: taskId
                    });

                    requestType = "PUT";
                }

                var taskIdToOpen = currentTask.parent == 0 ? currentTask.id :
                    (gantt.getTask(currentTask.parent).parent == 0 ? currentTask.parent : gantt.getTask(currentTask.parent).parent);

                self.getRestData(_url, requestType, ItilUtil.protoJSONStringify(taskData), {}).then(function(data) {
                        if (data.failure == true) {
                            var errorMsg = data.errors != "" ? data.errors : self.options.I18n.somethingWentWrong;
                            self.attachToastContainer();
                            toastr.error(errorMsg);
                        } else {
                            self.attachToastContainer();
                            toastr.success(self.options.I18n.taskUpdateSuccessText);
                            // self.setMaxDateLimitsForTasks();
                        }
                        self.options.ganttDataConfig.data.data = [];
                        if (gantt.getChildren(taskIdToOpen).length && gantt.getTask(taskIdToOpen).$open) {
                            self.getTasksData(self.options.project, taskIdToOpen, true);
                        } else {
                            self.getTasksData(self.options.project, taskIdToOpen, false);
                        }

                    },
                    function(error) {
                        self.handleError(error.statusText);
                    });
            });
        }
    },

    renderSubTaskContainer: function(taskId) {
        jQuery(gantt.getTaskNode(taskId)).find(".ficon-ganttTaskExpand").addClass("open");
        var _task = gantt.getTask(taskId);
        var parentPosition = gantt.getTaskPosition(_task);
        var _children = gantt.getChildren(_task.id);
        var lastChild = gantt.getTask(_children[_children.length - 1]);
        var childPosition = gantt.getTaskPosition(lastChild);
        var _container = document.createElement('div');
        _container.className = "subTaskContainer task_" + taskId;
        /* we are not taking the offset from dom since it is already an expensive operation*/
        _container.style.left = this.options.isRtlEnabled ? parentPosition.left + 'px' : parentPosition.left - 10 + 'px'; //10 is number to compensate the start
        _container.style.width = parentPosition.width + 8 + 'px'; //8 is number to at the end
        _container.style.height = childPosition.top - parentPosition.top + 34 + 'px'; //34 is to set the height based on parent and children row height
        _container.style.top = parentPosition.top + 25 + 'px'; //25 is compensate the row height and start from middle of task
        jQuery(gantt.$container).find(".gantt_bars_area").append(_container);
    },

    removeSubTaskContainer: function(taskId) {
        jQuery(".subTaskContainer.task_" + taskId).remove();
    },

    getPaginatedData: function(_action, scrollPosition) {
        var self = this,
            lastData = {},
            start_date,
            end_date;
        if (_action == "add") {
            lastData = self.options.paginationCacheObject;
            start_date = moment(lastData.maxEnd).format(self.options.REST_DATE_FORMAT);
            end_date = moment(lastData.maxEnd).add(self.options.TIMELINE_OFFSET_DURATION * 2, 'month').format(self.options.REST_DATE_FORMAT);
        } else {
            lastData = self.options.paginationCacheObject;
            start_date = moment(lastData.minStart).subtract(self.options.TIMELINE_OFFSET_DURATION * 2, 'month').format(self.options.REST_DATE_FORMAT);
            end_date = moment(lastData.minStart).format(self.options.REST_DATE_FORMAT);
        }
        self.initLoader(true);
        self.options.isScrolled = true;
        self.getProjectData(start_date, end_date, _action, scrollPosition);
    },

    setPostGanttConfig: function() {
        var self = this;
        gantt.config.start_on_monday = true;
        self.initLightBox();
        gantt.addMarker({
            start_date: new Date(),
            css: "today",
            text: "Today",
            title: "Today: "
        });
        if (self.options.ganttViewType == "taskGantt") {
            var offsetDate = self.options.taskToBeShown ? self.options.taskToBeShown.o_start_date : self.options.ganttDataConfig.data.data[1] ? self.options.ganttDataConfig.data.data[1]["o_start_date"] : "";
            offsetDate = offsetDate ? moment(offsetDate, "DD-MM-YYYY HH:mm").toDate() : moment().toDate();
        } else {
            jQuery("html, body").addClass("restrictBrowserNavigationGest");
            var offsetDate = new Date();
            //10 is to bring the current date to center
            offsetDate.setDate(offsetDate.getDate() - 10);
            if (self.options.isScrolled) {
                setTimeout(function() {
                    self.options.paginationCacheObject.scrollPosition ? gantt.scrollTo(self.options.paginationCacheObject.scrollPosition.x, self.options.paginationCacheObject.scrollPosition.y) : self.options.paginationCacheObject.showDate && gantt.showDate(self.options.paginationCacheObject.showDate);
                }, 100);
            }
        }
        if (self.options.isScrolled == false)
            setTimeout(function() {
                gantt.showDate(offsetDate);
                self.initLoader(false);
                if (self.options.dependencyLinkData.isGanttHidden) {
                    self.options.dependencyLinkData.isGanttHidden = false;
                    jQuery(self.options.ganttTaskContainer).addClass("hide");
                }
            }, 100);
        gantt.config.scale_unit = self.options.currentView;
        gantt.templates.date_scale = function(date) {
            return self[self.options.gantViewConfig[self.options.currentView]["scaleMethod"]](date)
        };
        gantt.config.subscales = [
            { unit: self.options.gantViewConfig[self.options.currentView]["subScale"], step: 1, template: self[self.options.gantViewConfig[self.options.currentView]["subScaleMethod"]] }
        ];
        gantt.templates.task_cell_class = function(item, date) {
            switch (self.options.currentView) {
                case "year":
                    if (parseInt(moment(date).quarter()) * 3 == 12)
                        return "endLimiter";
                    break;
                case "quarter":
                    if (moment(date).quarter() * 3 === parseInt(moment(date).format("M")))
                        return "endLimiter";
                    break;
                case "month":
                    if (moment(date).format("DD MM YYYY") == moment(date).endOf('month').startOf('isoweek').format("DD MM YYYY"))
                        return "endLimiter";
                    break;
                case "week":
                    if (moment(date).format("DD MM YYYY") == moment(date).endOf('isoweek').format("DD MM YYYY"))
                        return "endLimiter";
                    break;
                default:
                    break;
            }
        };

        gantt.templates.task_text = function(start, end, task) {
            if (self.options.ganttViewType == "taskGantt") {
                return "<div class='timelineTemplate " + (task.$open == true ? 'expandedTask' : '') + "' data-taskid=" + task.id + " data-displayid=" + task.display_id + ">" + (task.has_children == true ? "<i class='ficon-ganttTaskExpand " + (task.$open == true ? 'open' : '') + "'></i>" : "") + "<h3 title='" + task.text + "'><i class='ficon-asset_tree " + (task.dependencies_count > 0 ? '' : 'hide') + "'>" + task.dependencies_count + "</i>" + task.text + "</h3><h4 title='" + (task.owner_name ? task.owner_name : 'Unassigned') + "'>" + (task.owner_name ? task.owner_name : self.options.I18n.unAssigned) + "</h4></div>";
            } else
                return "<div class='timelineTemplate'><span class='status ficon-projectOverdue " + (moment().isAfter(moment(task.end_date)) == true ? 'show' : 'hide') + "'></span><h3 title='" + task.text + "'>" + task.text + "</h3></div>";
        };

        gantt.templates.task_class = function(start, end, task) {
            return (task.status_name.toLowerCase().replace(/ /g, '_') + (task.has_children == true ? ' taskWithChildren' : ''));
        };

        gantt.templates.leftside_text = function(start, end, task) {
            var state = gantt.getState(),
                modes = gantt.config.drag_mode;
            if (state.drag_id == task.id) {
                if (state.drag_mode == modes.move || (state.drag_mode == modes.resize && state.drag_from_start)) {
                    return moment(start).format("Do MMM YYYY");
                }
            }
            return "";
        };

        gantt.templates.rightside_text = function(start, end, task) {
            var state = gantt.getState(),
                modes = gantt.config.drag_mode;
            if (state.drag_id == task.id) {
                if (state.drag_mode == modes.move || (state.drag_mode == modes.resize && !state.drag_from_start)) {
                    return moment(end).format("Do MMM YYYY");
                }
            }
            return "";
        };
        if (self.options.enableInteraction) {
            self.attachWeeklyViewEvent();
        } else {
            jQuery(document).off(".assignTaskEvent");
            jQuery(document).off(".ganttDependencyEvent");
        }
    },

    checkForParentTask: function(parent, task, mode) {
        var self = this,
            startDateLimit = (parent.id == "PRJ") ? moment(parent.start_date).add(1, 'minute').toDate() : parent.start_date;
        if (parent && +parent.end_date < +task.end_date) {
            msg = parent.id == "PRJ" ? self.options.I18n.exceedsProjectsEndDate : self.options.I18n.exceedsParentsEndDate;
            self.limitRight(task, parent, mode, msg);
        }
        if (parent && +startDateLimit > +task.start_date) {
            msg = parent.id == "PRJ" ? self.options.I18n.exceedsProjectsStartDate : self.options.I18n.exceedsParentsStartDate;
            self.limitLeft(task, parent, mode, msg);
        }
    },

    checkForDependantTask: function(task, mode, dependentTasks, predecessorTasks, isForChild) {
        var self = this;
        for (var i = 0; i < dependentTasks.length; i++) {
            var dependantTask = gantt.getTask(dependentTasks[i]);
            if (+task.end_date > +dependantTask.start_date) {
                msg = self.options.I18n.exceedsSuccessorsStartDate;
                self.limitRightForDependentTask(task, dependantTask, mode, msg, isForChild);
            }
        }

        for (var i = 0; i < predecessorTasks.length; i++) {
            var parentTask = gantt.getTask(predecessorTasks[i]);
            if (+task.start_date < +parentTask.end_date) {
                msg = self.options.I18n.exceedsPredecessorsEndDate;
                self.limitLeftForDependentTask(task, parentTask, mode, msg, isForChild);
            }
        }
    },

    limitRight: function(task, limit, mode, msg) {
        var self = this,
            modes = gantt.config.drag_mode;

        if (mode == modes.move) {
            var dur = task.end_date - task.start_date;
            task.end_date = new Date(limit.end_date);
            task.start_date = new Date(+task.end_date - dur);
        } else if (mode == modes.resize) {
            task.end_date = new Date(limit.end_date);
        }
        if (!jQuery(".gantt_marker_red").length)
            self.showMarker(task.end_date, msg);
    },

    limitLeft: function(task, limit, mode, msg) {
        var self = this,
            modes = gantt.config.drag_mode,
            startDateLimit = (limit.id == "PRJ") ? moment(limit.start_date).add(1, 'minute').toDate() : limit.start_date;

        if (mode == modes.move) {
            var dur = task.end_date - task.start_date;
            task.start_date = new Date(startDateLimit);
            task.end_date = new Date(+startDateLimit + dur);
        } else if (mode == modes.resize) {
            task.start_date = new Date(startDateLimit);
        }
        if (!jQuery(".gantt_marker_red").length)
            self.showMarker(task.start_date, msg);
    },

    limitRightForDependentTask: function(task, limit, mode, msg, isForChild) {
        var self = this,
            modes = gantt.config.drag_mode;

        if (mode == modes.resize) {
            task.end_date = new Date(limit.start_date)
        }
        if (!jQuery(".gantt_marker_red").length)
            self.showMarker(task.end_date, msg);
    },

    limitLeftForDependentTask: function(task, limit, mode, msg, isForChild) {
        var self = this,
            modes = gantt.config.drag_mode;

        if (mode == modes.resize) {
            task.start_date = new Date(limit.end_date)
        }
        if (!jQuery(".gantt_marker_red").length)
            self.showMarker(task.start_date, msg);
    },

    showMarker: function(limitDate, msg) {
        var date_to_str = gantt.date.date_to_str(gantt.config.task_date);
        var markerId = gantt.addMarker({
            start_date: limitDate,
            css: "gantt_marker_red",
            text: msg,
            title: date_to_str(limitDate)
        });

        //delete marker after 3 seconds
        setTimeout(function() {
            gantt.deleteMarker(markerId);
        }, 3000);
    },

    initLightBox: function() {
        var self = this,
            _url = "";
        gantt.showLightbox = function(id, taskEle, _event) {
            if (self.options.ganttViewType == "taskGantt") {
                self.renderTaskAssignLightbox(id, taskEle, _event);
            } else {
                if (id in self.options.lightBoxCache) {
                    self.renderLightBox(id, taskEle, _event, self.options.lightBoxCache[id]);
                } else {
                    _url = self.options.REST_URLS.projectHoverCard.fs_interpolate({
                        projectId: gantt.getTask(id).display_id
                    });
                    self.getRestData(_url, "GET", {}, {}).then(function(data) {
                            self.renderLightBox(id, taskEle, _event, data);
                        },
                        function(error) {
                            self.handleError(error.statusText);
                        });
                }
            }
        };

        gantt.hideLightbox = function(id) {
            jQuery(".customLightBox").remove();
        };
    },

    renderLightBox: function(id, taskEle, _event, data) {
        var self = this;
        jQuery(".customLightBox").remove();
        var containerHeight = jQuery(self.options.ganttParentContainer).height(),
            containerTop = jQuery(self.options.ganttParentContainer).offset().top,
            lightBox = HBSUtils.getTemplate('projects/ganttViewPopup')({
                avatarImage: data.project.user_avatar,
                title: data.project.title,
                progressClass: data.project.status_name.toLowerCase().replace(/ /g, '_'),
                projectId: data.project.display_id,
                startDate: moment(data.project.start_date).format("Do MMM YYYY"),
                endDate: moment(data.project.end_date).format("Do MMM YYYY"),
                percentage: data.project.percent_completion,
                openCount: data.project.tasks_count.open,
                inprogressCount: data.project.tasks_count.inprogress,
                completeCount: data.project.tasks_count.completed,
                completedLabel: self.options.I18n.completedLabel,
                openLabel: self.options.I18n.openLabel,
                inProgressLabel: self.options.I18n.inProgressLabel,
                ownerName: data.project.owner_name ? data.project.owner_name : "-"
            });
        gantt.getTask(id).progress = ((data.project.percent_completion || 0) / 100);
        gantt.updateTask(id);
        jQuery(gantt.getTaskNode(id)).append(lightBox);
        if (containerHeight - (_event.pageY - containerTop) < self.options.LIGHTBOX_HEIGHT - 60) //60 to show the lightbox below predominantly
            jQuery(".customLightBox").addClass("upside").css("top", -jQuery(".customLightBox").innerHeight());
        jQuery(".customLightBox").css("left", _event.offsetX).removeClass("hide");
        self.options.lightBoxCache[id] = data;
    },

    renderTaskAssignLightbox: function(id, taskEle, _event) {
        if (_event != undefined) {
            var self = this;
            jQuery(".customLightBox").remove();
            lightBox = HBSUtils.getTemplate('projects/ganttAssignTaskPopup')({
                searchText: self.options.I18n.searchText,
                emptyText: self.options.I18n.emptyText,
                taskMembers: self.options.taskMembers,
                taskId: id
            });
            jQuery(self.options.timelineTaskBar).css("z-index", "unset"); // have to fix this
            jQuery(gantt.getTaskNode(id)).append(lightBox);

            //positioning lightbox on top or bottom of task bar 
            var ganttContainerTopPos = jQuery(self.options.ganttTaskContainer).offset().top;
            var ganttContainerHeight = jQuery(self.options.ganttTaskContainer).height();
            var lightBoxTopPos;
            if (ganttContainerHeight - (taskEle.offset().top - ganttContainerTopPos) > self.options.TASK_LIGHTBOX_HEIGHT) {
                lightBoxTopPos = self.options.MIN_TOP_POSITION;
            } else {
                lightBoxTopPos = self.options.MAX_TOP_POSITION;
            }
            jQuery(".customLightBox").addClass('taskCustomLightBox').css({ "left": taskEle.position().left, "top": lightBoxTopPos }).removeClass("hide");
        }
    },

    quarterSubscaleTemplate: function(_date) {
        var css = "";
        if (parseInt(moment(_date).quarter()) * 3 == 12)
            css += "endLimiter";
        if (parseInt(moment(_date).format("M")) == 1)
            css += "startLimiter";
        return "<div class='" + css + "' data-id='" + moment(_date).format("MM_YYYY") + "'>" + "Q" + moment(_date).quarter() + "</div>";
    },

    monthSubscaleTemplate: function(_date) {
        var css = "";
        if (moment(_date).quarter() * 3 === parseInt(moment(_date).format("M")))
            css += "endLimiter";
        if (moment(_date).weekday() == 1 && moment(_date).get('date') <= 7)
            css += "startLimiter";
        return "<div class='" + css + "' data-id='" + moment(_date).format("MM_YYYY") + "'>" + moment(_date).format("MMM") + "</div>";
    },

    weekSubscaleTemplate: function(_date) {
        var dateToStr = gantt.date.date_to_str("%j");
        var css = "";
        if (moment(_date).isSame(moment(_date).endOf('month').startOf('isoweek')))
            css += "endLimiter";
        if (moment(_date).weekday() == 1 && moment(_date).get('date') <= 7)
            css += "startLimiter";
        return "<div class='" + css + "' data-id='" + moment(_date).format("MM_YYYY") + "'>" + dateToStr(_date) + "</div>";
    },

    daySubscaleTemplate: function(_date) {
        var css = ""
        if (moment(_date).format("DD MM YYYY") == moment(_date).endOf('isoweek').format("DD MM YYYY"))
            css += "endLimiter";
        if (moment(_date).weekday() == 1 && moment(_date).get('date') <= 7)
            css += "startLimiter";
        return "<div class='" + css + "' data-id='" + moment(_date).format("MM_YYYY") + "'>" + moment(_date).format("dd").charAt(0) + "<strong>" + moment(_date).format("D") + "</strong></div>";
    },

    getYearScaleFormat: function(_date) {
        return "<strong class='mainScale' id='" + moment(_date).format("MM_YYYY") + "'>" + moment(_date).format("YYYY") + "</strong>";
    },

    getQuarterScaleFormat: function(_date) {
        return "<strong class='mainScale' id='" + moment(_date).format("MM_YYYY") + "'>" + "Q" + moment(_date).quarter() + " - " + moment(_date).format("YYYY") + "</strong>";
    },

    getMonthScaleFormat: function(_date) {
        return "<strong class='mainScale' id='" + moment(_date).format("MM_YYYY") + "'>" + moment(_date).format("MMM YYYY") + "</strong>";
    },

    getWeekScaleFormat: function(_date) {
        var endDate = moment(_date).endOf('week').add(1, 'days');
        return "<strong class='mainScale' id='" + moment(_date).format("MM_YYYY") + "'>" + moment(_date).format("MMM D") + " - " + moment(endDate).format("D") + "</strong>";
    },

    processProjectData: function(_data, action) {
        var self = this,
            data = (action == 'subtract') ? _data.projects.reverse() : _data.projects;
        jQuery.each(data, function(_i, _e) {
            _e.text = _e.title;
            _e.start_date = new Date(_e.start_date).getDate() + "-" + (new Date(_e.start_date).getMonth() + 1) + "-" + new Date(_e.start_date).getFullYear();
            _e.end_date = new Date(_e.end_date).getDate() + "-" + (new Date(_e.end_date).getMonth() + 1) + "-" + new Date(_e.end_date).getFullYear();
            (action == 'subtract') ? self.options.ganttDataConfig.data.data.unshift(_e): self.options.ganttDataConfig.data.data.push(_e);
        });
    },

    processTasksData: function(_data) {
        var self = this,
            hourToAdd = {
                week: 12,
                month: 6,
                quarter: 14,
                year: 14
            };
        var startDate = moment(self.options.project.start_date).utcOffset(self.options.project.start_date).subtract(1, 'minute').format("DD-MM-YYYY HH:mm");
        var endDate = moment(self.options.project.end_date).utcOffset(self.options.project.end_date).format("DD-MM-YYYY");
        
        self.options.ganttDataConfig.data.data.push({
            id: "PRJ",
            text: self.options.project.status_name,
            status_name: "completed",
            start_date: startDate,
            end_date: endDate
        });
        jQuery.each(_data.data || _data, function(_i, _e) {
            _e.start_date = moment(_e.start_date).utcOffset(_e.start_date);
            _e.end_date = moment(_e.end_date || _e.due_date).utcOffset(_e.end_date || _e.due_date);
            _e.o_start_date = _e.start_date.format("DD-MM-YYYY HH:mm");
            _e.o_end_date = _e.end_date.format("DD-MM-YYYY HH:mm");
            _e.end_date = (_e.end_date.toDate() - _e.start_date.toDate()) / (1000 * 60) < 720 ? moment(_e.start_date.format('YYYY-MM-DD HH:mm')).add(hourToAdd[self.options.currentView], "hour").format("DD-MM-YYYY HH:mm") : _e.end_date.format("DD-MM-YYYY HH:mm");
            _e.start_date = _e.start_date.format("DD-MM-YYYY HH:mm");
            self.options.ganttDataConfig.data.data.push(_e);
        });
        self.options.ganttDataConfig.data.links = _data.links;
    },

    createDependencyList: function() {
        var self = this;
        var taskData = self.options.ganttDataConfig.data.data;
        var allLinks = self.options.ganttDataConfig.data.links;

        for (var i = 0; i < taskData.length; i++) {

            var dependencyList = {
                asParent: [],
                asChild: []
            };
            var currentTaskId = taskData[i].id;

            if (!(currentTaskId in self.options.ganttDataConfig.dependencyMap)) {
                self.options.ganttDataConfig.dependencyMap[currentTaskId] = dependencyList;
            }

            for (var j = 0; j < allLinks.length; j++) {
                if (allLinks[j].source == taskData[i].id) {
                    dependencyList.asChild.push(allLinks[j].target);
                } else if (allLinks[j].target == taskData[i].id) {
                    dependencyList.asParent.push(allLinks[j].source);
                }
            }
            self.options.ganttDataConfig.dependencyMap[currentTaskId] = dependencyList;
        }
    },

    setMaxDateLimitsForTasks: function(taskId) {
        var self = this;

        if (taskId != undefined) {
            var task = gantt.getTask(taskId);
            task.level = task.parent == 0 ? "ParentLevel" : (gantt.getTask(task.parent).parent == 0 ? "ChildLevel1" : "ChildLevel2");
            self.callMaxStartEndDateFn(task, false, task);
            if (task.has_children) {
                gantt.eachTask(function(child) {
                    self.callMaxStartEndDateFn(child, true, task);
                }, task.id);
            }
        }
        // else {
        //     var taskData = self.options.ganttDataConfig.data.data;
        //     for (var i = 0; i < self.options.ganttDataConfig.data.data.length; i++) {
        //         self.callMaxStartEndDateFn(taskData[i]);
        //     }
        // }
    },

    callMaxStartEndDateFn: function(task, isChild, currentTask) {
        var self = this;
        if (task.parent != 0) {
            task.max_end_date = gantt.getTask(task.parent).end_date;
            task.max_start_date = gantt.getTask(task.parent).start_date;
            task.end_marker_date = gantt.getTask(task.parent).end_date;
            task.start_marker_date = gantt.getTask(task.parent).start_date;
        } else {
            task.max_end_date = gantt.getTask("PRJ").end_date;
            task.max_start_date = gantt.getTask("PRJ").start_date;
            task.end_marker_date = gantt.getTask("PRJ").end_date;
            task.start_marker_date = gantt.getTask("PRJ").start_date;
        }

        self.getMaxStartEndDate(task, isChild, currentTask);
    },

    getMaxStartEndDate: function(task, isChild, currentTask) {
        var self = this;
        var allLinks = self.options.ganttDataConfig.data.links;
        var linksForCurrentTask = self.options.ganttDataConfig.dependencyMap[task.id];
        var dependentTasks = linksForCurrentTask.asChild;
        var predecessorTasks = linksForCurrentTask.asParent;


        if (dependentTasks.length) {
            for (var j = 0; j < dependentTasks.length; j++) {
                var depTask = gantt.getTask(dependentTasks[j]);

                if (isChild) {

                    var isCalculate = true;
                    if (depTask.parent != 0) {
                        if (currentTask.level == 'ParentLevel') {
                            var children = gantt.getChildren(currentTask.id);
                            if (depTask.parent == currentTask.id || (children && jQuery.inArray(depTask.parent, children) != -1)) {
                                isCalculate = false;
                            }
                        } else if (currentTask.level == "ChildLevel1") {
                            if (depTask.parent == currentTask.id) {
                                isCalculate = false;
                            }
                        } else {
                            isCalculate = true;
                        }
                    }

                    if (isCalculate) {
                        var diff = (depTask.start_date - task.end_date) / (1000 * 60);
                        var timeDifference = gantt.date.add(gantt.getTask(currentTask.id).end_date, diff, 'minute');
                        if (currentTask.max_end_date > timeDifference) {
                            currentTask.max_end_date = timeDifference;
                            currentTask.end_marker_date = depTask.start_date;
                        }
                    }
                } else {
                    if (currentTask.max_end_date > depTask.start_date) {
                        currentTask.max_end_date = depTask.start_date;
                        currentTask.end_marker_date = depTask.start_date;
                    }
                }
            }
        }
        if (predecessorTasks.length) {
            for (var j = 0; j < predecessorTasks.length; j++) {
                var predecessorTask = gantt.getTask(predecessorTasks[j]);

                if (isChild) {

                    var isCalculate = true;
                    if (predecessorTask.parent != 0) {
                        if (currentTask.level == 'ParentLevel') {
                            var children = gantt.getChildren(currentTask.id);
                            if (predecessorTask.parent == currentTask.id || (children && jQuery.inArray(predecessorTask.parent, children) != -1)) {
                                isCalculate = false;
                            }
                        } else if (currentTask.level == "ChildLevel1") {
                            if (predecessorTask.parent == currentTask.id) {
                                isCalculate = false;
                            }
                        } else {
                            isCalculate = true;
                        }
                    }

                    if (isCalculate) {
                        var diff = (task.start_date - predecessorTask.end_date) / (1000 * 60);
                        var timeDifference = gantt.date.add(gantt.getTask(currentTask.id).start_date, -(diff), 'minute');
                        if (currentTask.max_start_date < timeDifference) {
                            currentTask.max_start_date = timeDifference;
                            currentTask.start_marker_date = predecessorTask.end_date;
                        }
                    }
                } else {
                    if (currentTask.max_start_date < predecessorTask.end_date) {
                        currentTask.max_start_date = predecessorTask.end_date;
                        currentTask.start_marker_date = predecessorTask.end_date;
                    }
                }
            }
        }
    },

    switchView: function(_e) {
        var self = this;
        self.options.currentView = jQuery(_e.currentTarget).data("targetView");
        jQuery(_e.currentTarget).parents(".dropdown").find(".text").text(jQuery(_e.currentTarget).text()).end().find(".active").removeClass("active");
        jQuery(_e.currentTarget).addClass("active");
        gantt.config.min_column_width = self.options.gantViewConfig[self.options.currentView].columnWidth;
        gantt.config.scale_unit = self.options.currentView;
        self.initLoader(true);
        self.options.isScrolled = false;
        self.options.paginationCacheObject.scrollPosition = false;
        if (self.options.ganttViewType == "timeline")
            self.initGantt("ganttChart");
        else {
            self.options.enableInteraction = self.options.currentView == "week" && !self.options.project.deleted ? true : false;
            gantt.config.drag_move = self.options.enableInteraction ? true : false;
            gantt.config.drag_links = self.options.enableInteraction ? true : false;
            gantt.config.drag_resize = self.options.enableInteraction ? true : false;
            self.options.taskToBeShown = "";
            self.initGantt("taskGanttChart");
        }
    },

    detachHandlers: function() {
        jQuery(document).off(".ganttViewEvent");
        jQuery("body").off(".ganttViewEvent");
        jQuery(document).off(".assignTaskEvent");
    },

    initLoader: function(_bool) {
        jQuery(this.options.loader).toggle(_bool);
        jQuery(this.options.controls).toggle(!_bool);
    },

    attachMouseUpHandler: function() {
        var self = this;
        jQuery(document).on("mouseup.ganttLinkMouseUpEvent", function() {
            self.options.dependencyLinkData.startLinkId = "";
            jQuery(".gantt_layout_cell").removeClass("showLeftLink showRightLink");
            jQuery(self.options.dependencyLinkData.startElement).parents(".gantt_task_line").find(".gantt_link_control").removeClass("hideDependencyLink");
            jQuery(document).off(".ganttLinkMouseUpEvent");
        });
    },

    attachHandlers: function() {
        var self = this,
            taskId = 0,
            _this,
            _event;
        self.detachHandlers();
        jQuery("body").on("click.ganttViewEvent", self.options.viewToggle, function() {
            if (!jQuery(this).hasClass("active")) {
                jQuery(this).siblings("button").removeClass("active").end().addClass("active");
                self.options.functionMap[jQuery(this).data("target")](self);
                jQuery(this).data("active", true);
            }
            if (jQuery(this).data("target") == "ganttView") {
                jQuery("#all-views").addClass("hide");
                setCookie('projects-container', 'ganttview');
                jQuery("html, body").addClass("restrictBrowserNavigationGest");
            } else if (jQuery(this).data("target") == "gridView") {
                jQuery("#all-views").removeClass("hide");
                setCookie('projects-container', 'gridview');
                jQuery("html, body").removeClass("restrictBrowserNavigationGest");
            }
        });

        jQuery("body").on("click.ganttViewEvent", self.options.ganttViewToggle, self.switchView.fs_bindAsEventListener(self));

        if (self.options.ganttViewType == "taskGantt") {
            jQuery(document).on("click.ganttViewEvent", self.options.maximiseGantt, function() {
                if (!gantt.getState().fullscreen) gantt.expand();
                else gantt.collapse();
            });

            jQuery(document).on("click.ganttViewEvent", ".timelineTemplate i.ficon-ganttTaskExpand", function() {
                var taskId = jQuery(this).parents(".gantt_task_line").attr("task_id");
                if (jQuery(this).hasClass("open")) {
                    gantt.close(taskId);
                } else {
                    gantt.open(taskId);
                }
            });
        }

        if (self.options.ganttViewType == "timeline") {
            jQuery(document).on("mouseenter.ganttViewEvent", self.options.timelineTaskBar, _.debounce(function(ev) {
                taskId = jQuery(ev.currentTarget).attr("task_id");
                _this = jQuery(ev.currentTarget);
                _event = ev;
                gantt.showLightbox(taskId, _this, _event);
            }, self.options.LIGHBOX_SHOW_DEBOUNCE_DURATION, true));


            jQuery(document).on("mouseleave.ganttViewEvent", self.options.timelineTaskBar, _.debounce(function(ev) {
                taskId = jQuery(ev.currentTarget).attr("task_id");
                gantt.hideLightbox(taskId);
            }, self.options.LIGHBOX_HIDE_DEBOUNCE_DURATION, true));
        }
    },

    attachWeeklyViewEvent: function() {
        var self = this;

        jQuery(document).off(".assignTaskEvent");
        jQuery(document).off(".ganttDependencyEvent");

        jQuery(document).on("click.ganttDependencyEvent", ".gantt_task_drag", function(e) {
            gantt.callEvent("onTaskClick", ["", e]);
        });

        jQuery(document).on("mousedown.ganttDependencyEvent", ".gantt_link_control.task_right", function(e) {
            jQuery(e.target).parents(".gantt_task_line").find(".gantt_link_control").addClass("hideDependencyLink");
            jQuery(".gantt_layout_cell").addClass("showLeftLink");
            self.options.dependencyLinkData.startElement = e.target;
            self.options.dependencyLinkData.startLinkId = jQuery(e.target).parents(".gantt_task_line").attr("task_id");
            if (self.options.isRtlEnabled) {
                self.options.dependencyLinkData.linkType = "3";
            } else {
                self.options.dependencyLinkData.linkType = "0";
            }
            self.attachMouseUpHandler();
        });

        jQuery(document).on("mousedown.ganttDependencyEvent", ".gantt_link_control.task_left", function(e) {
            jQuery(e.target).parents(".gantt_task_line").find(".gantt_link_control").addClass("hideDependencyLink");
            jQuery(".gantt_layout_cell").addClass("showRightLink");
            self.options.dependencyLinkData.startElement = e.target;
            self.options.dependencyLinkData.startLinkId = jQuery(e.target).parents(".gantt_task_line").attr("task_id");
            if (self.options.isRtlEnabled) {
                self.options.dependencyLinkData.linkType = "0";
            } else {
                self.options.dependencyLinkData.linkType = "3";
            }
            self.attachMouseUpHandler();
        });

        jQuery(document).on("mouseover.ganttDependencyEvent", ".gantt_task_line", function(e) {
            if (self.options.dependencyLinkData.startLinkId && self.dateCheckForLink({ source: self.options.dependencyLinkData.startLinkId, target: jQuery(e.target).attr("task_id") || jQuery(e.target).parents(".gantt_task_line").attr("task_id"), type: self.options.dependencyLinkData.linkType }).isValid) {
                jQuery(".tasksGanttContainer").addClass("link_success");
            } else if (self.options.dependencyLinkData.startLinkId) {
                jQuery(".tasksGanttContainer").addClass("link_error");
            }
        });

        jQuery(document).on("mouseover.ganttDependencyEvent", ".gantt_task_cell", function(e) {
            jQuery(".tasksGanttContainer").removeClass("link_success link_error");
        });

        jQuery(document).on("click.assignTaskEvent", self.options.assignTask, function(_event) {
            var taskId = jQuery(this).parents('.timelineTemplate').data('taskid');
            gantt.showLightbox(taskId, jQuery(this), _event);
        });

        jQuery(document).on('input.assignTaskEvent', '#taskMembersContainer input[type="text"]', function(_event) {
            var $memberList = jQuery("#taskMembersContainer .taskAgentList");
            $memberList.find('.noMatch').remove();

            var inputValue = jQuery(this).val();
            var listItems = $memberList.find("li");
            var itemText;
            listItems.each(function(index, item) {
                itemText = jQuery(jQuery(item).find('.memberName').contents()[0]).text();
                jQuery(item).toggle(itemText.toUpperCase().indexOf(inputValue.toUpperCase()) >= 0);
            });

            if (listItems.find(":visible").length === 0 && inputValue !== "") {
                var firstListItem = $memberList.find("li:first");
                var noMatchElement = jQuery('<div>').addClass("noMatch p10").attr("id", "no_row").text(self.options.I18n.noMatchText);
                firstListItem.before(noMatchElement);
            }
        });

        jQuery(document).on('click.assignTaskEvent', self.options.taskMembersList, function(_event) {

            var taskId = jQuery(this).parents('#taskMembersContainer').data('task-id'),
                task = gantt.getTask(taskId),
                ownerId = jQuery(this).data('member-id'),
                ownerName = jQuery(this).data('member-name'),
                ownerData = {
                    it_task: {
                        owner_id: ownerId
                    }
                };

            var _url = self.options.REST_URLS["updateTask"].fs_interpolate({
                projectId: self.options.project.display_id,
                taskId: taskId
            });

            self.getRestData(_url, "PUT", ItilUtil.protoJSONStringify(ownerData), {}).then(function(data) {
                    task.owner_name = ownerName;
                    gantt.updateTask(taskId);
                    self.attachToastContainer();
                    toastr.success(self.options.I18n.taskUpdateSuccessText);
                },
                function(error) {
                    self.handleError(error.statusText);
                });

            self.hideTaskAssignModel(taskId, _event);
        });

        jQuery(document).on('mouseup.assignTaskEvent', self.options.ganttTaskDataArea, function(_event) {
            var $targetElement = jQuery(_event.target);
            if (self.options.ganttViewType == "taskGantt" && jQuery('.customLightBox').length &&
                !$targetElement.hasClass('customLightBox') && !$targetElement.parents('.customLightBox').length) {
                var taskId = jQuery('.customLightBox').children('#taskMembersContainer').data('task-id');
                self.hideTaskAssignModel(taskId, _event);
            }
        });
    },

    hideTaskAssignModel: function(taskId) {
        var self = this;
        jQuery(self.options.timelineTaskBar).css("z-index", "99"); // have to fix this
        gantt.hideLightbox(taskId);
    },

    updateCursor: function() {
        var self = this;
        if (self.options.currentView != "week") {
            gantt.getState().fullscreen && jQuery(".gantt_task_content").css('cursor', 'default');
            jQuery(".gantt_task_content .timelineTemplate h4").css({ 'color': self.options.COLOR_GREY, 'cursor': 'default' });
        } else {
            jQuery(".gantt_task_content .timelineTemplate h4[title != 'Unassigned']").css("cursor", "default");
        }

    }

});