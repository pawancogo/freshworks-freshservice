var FreshbooksWidget = ProtoClass.create();
var project_resp_template = "";
var merge_node = "";
var date = "";
var notes = "";
var hours = "";
var task_retreived = "";
var billable = 1;

FreshbooksWidget.prototype = {
	FRESHBOOKS_FORM: new Template('<form id="freshbooks-timeentry-form"><div class="field first"><label>' + I18n.t('js_translations.integrations.time_entry_apps.available_staff') + '</label><select name="staff-id" id="freshbooks-timeentry-staff" onchange="freshbooksWidget.staffChanged(this.options[this.selectedIndex].value)" disabled class="full hide"></select> <div class="loading-fb" id="freshbooks-staff-spinner"></div></div><div class="field"><label>' + I18n.t('js_translations.integrations.time_entry_apps.available_client') + '</label><select name="client-id" id="freshbooks-timeentry-clients" class="full hide" disabled onchange="freshbooksWidget.clientChanged(this.options[this.selectedIndex].value)"></select> <div class="loading-fb" id="freshbooks-clients-spinner"></div></div><div class="field"><label>' + I18n.t('js_translations.integrations.time_entry_apps.available_project') + '</label><select class="full hide" name="project-id" id="freshbooks-timeentry-projects" onchange="freshbooksWidget.projectChanged(this.options[this.selectedIndex].value)" disabled></select> <div class="loading-fb" id="freshbooks-projects-spinner"></div></div><div class="field integration-task"><label>' + I18n.t('js_translations.integrations.time_entry_apps.available_task') + '</label><select class="full hide" disabled name="task-id" id="freshbooks-timeentry-tasks" onchange="freshbooksWidget.taskChanged(this.options[this.selectedIndex].value)"></select><div class="loading-fb" id="freshbooks-tasks-spinner" ></div></div><div class="field"><label id="freshbooks-timeentry-notes-label">Notes</label><textarea disabled name="notes" id="freshbooks-timeentry-notes" wrap="virtual">' + jQuery('#freshbooks-note').html().fs_escapeHTML() + '</textarea></div><div class="field"><label id="freshbooks-timeentry-hours-label">Hours</label><input type="text" disabled name="hours" id="freshbooks-timeentry-hours"></div><input type="button" disabled id="freshbooks-timeentry-submit" value="Submit" onclick="freshbooksWidget.createTaskId($(\'freshbooks-timeentry-form\'));return false;"></form>'),
	STAFF_LIST_REQ: '/api_integrations/freshbooks_api/fetch_staff',
	CLIENT_LIST_REQ: '/api_integrations/freshbooks_api/fetch_clients',
	PROJECT_LIST_REQ: '/api_integrations/freshbooks_api/fetch_projects',
	TASK_LIST_REQ: '/api_integrations/freshbooks_api/fetch_tasks',
	RETRIEVE_TIMEENTRY_REQ: '/api_integrations/freshbooks_api/fetch_time_entry',
	CREATE_TIMEENTRY_REQ: '/api_integrations/freshbooks_api/create_time_entry',
	UPDATE_TIMEENTRY_REQ: '/api_integrations/freshbooks_api/update_time_entry',
	DELETE_TIMEENTRY_REQ: '/api_integrations/freshbooks_api/delete_time_entry',

	initialize: function (freshbooksBundle, loadInline) {
		widgetInst = this;
		this.projectData = "";
		init_reqs = [];
		this.executed_date = new Date();
		this.projectResults = "";
		this.processedProjectPages = 0;
		freshbooksBundle.freshbooksNote = jQuery('#freshbooks-note').html();
		init_reqs = [null, {
			source_url: widgetInst.STAFF_LIST_REQ,
			content_type: "application/json",
			on_success: widgetInst.loadStaffList.bind(this),
			on_failure: function (evt) { },
			method: "get"
		}, {
				source_url: widgetInst.CLIENT_LIST_REQ,
				content_type: "application/json",
				on_success: widgetInst.loadClientList.bind(this),
				method: "get"
			}, {
				source_url: widgetInst.PROJECT_LIST_REQ,
				content_type: "application/json",
				on_success: widgetInst.loadProjectList.bind(this),
				on_failure: function (evt) { },
				method: "get"
			}]
		if (freshbooksBundle.remote_integratable_id) {
			init_reqs[0] = {
				source_url: widgetInst.RETRIEVE_TIMEENTRY_REQ,
				time_entry_id: freshbooksBundle.remote_integratable_id,
				content_type: "application/json",
				on_success: widgetInst.loadTimeEntry.bind(this),
				on_failure: function (evt) { }
			}
		}
		freshbooksOptions = {
			app_name: "Freshbooks",
			private_api: "true",
			application_id: freshbooksBundle.application_id,
			integratable_type: "timesheet",
			content_type: "application/json",
			auth_type: 'NoAuth',
			application_html: function () {
				return widgetInst.FRESHBOOKS_FORM.evaluate({});
			},
			init_requests: init_reqs
		};

		this.freshdeskWidget = new Freshdesk.Widget(freshbooksOptions);
		if (loadInline) {
			this.convertToInlineWidget();
		}
	},

	loadStaffList: function (resData) {
		if (this.timeEntryXml)
			searchTerm = this.get_time_entry_prop_value(this.timeEntryXml, "id")
		else
			searchTerm = freshbooksBundle.agentEmail
		this.loadFreshbooksEntries(resData, "freshbooks-timeentry-staff", "staff", "identity_id", ["first_name", " ", "last_name"], null, searchTerm);
		UIUtil.addDropdownEntry("freshbooks-timeentry-staff", "", "None", true);
		UIUtil.hideLoading('freshbooks', 'staff', '-timeentry');
		$("freshbooks-timeentry-staff").enable();
	},

	loadClientList: function (resData) {
		tot_pages = this.fetchMultiPages(resData, "clients", this.CLIENT_LIST_REQ, this.loadClientList)
		selectedClientNode = this.loadFreshbooksEntries(resData, "freshbooks-timeentry-clients", "clients", "id", ["organization", " ", "(", "fname", " ", "lname", ")"], null, freshbooksBundle.reqEmail, tot_pages > 1);
		client_email = JsonUtil.getNodeValueStr(selectedClientNode, "email");
		selected_value = (freshbooksBundle.reqEmail == client_email) ? jQuery("#freshbooks-timeentry-clients option:selected").val() : (typeof selected_value == "undefined") ? undefined : selected_value;
		if (!selectedClientNode) {
			UIUtil.addDropdownEntry("freshbooks-timeentry-clients", "", "None", true);
		} else {
			selected_value = (selected_value == undefined) ? jQuery("#freshbooks-timeentry-clients option:selected").val() : selected_value;
			UIUtil.sortDropdown("freshbooks-timeentry-clients");
			jQuery("#freshbooks-timeentry-clients").val(selected_value);
		}
		client_id = JsonUtil.getNodeValueStr(selectedClientNode, "id");
		UIUtil.hideLoading('freshbooks', 'clients', '-timeentry');
		$("freshbooks-timeentry-clients").enable();
		this.clientChanged(client_id);
	},

	loadProjectList: function (resData) {
		project_resp_template = resData.responseJSON
		tot_pages = this.fetchMultiPages(resData, "projects", this.PROJECT_LIST_REQ, this.loadProjectList)
		this.processedProjectPages++;
		if (tot_pages > 1) {
			this.mergePagedProjects(resData)
		} else {
			this.projectData = resData;
			this.loadProjects();
		}
	},

	fetchMultiPages: function (resData, dataNodeName, reqTemplate, success_fun) {
		tot_pages = 1
		try {
			dataNode = JsonUtil.extractEntities(resData.responseJSON.json_data.result, dataNodeName)[0];
			curr_page = dataNode.getAttribute("page");
			tot_pages = dataNode.getAttribute("pages");
			this.tot_items = dataNode.getAttribute("total");
			this.curr_page = curr_page;
			this.tot_pages = tot_pages;
			if (tot_pages > 1 && curr_page == 1) {
				for (var p = 2; p <= tot_pages; p++) {
					this.freshdeskWidget.request({
						source_url: reqTemplate,
						content_type: "application/json",
						on_success: success_fun.bind(this),
						on_failure: function (evt) { }
					});
				}
			}
		} catch (e) { }
		return tot_pages;
	},

	mergePagedProjects: function (resData) {
		try {
			if (this.curr_page == 1)
				this.projectResults = "<projects>";
			resText = resData.responseText;
			projectPattern = '<projects page="' + this.curr_page + '" per_page="100" pages="' + this.tot_pages + '" total="' + this.tot_items + '">';
			resText = resText.replace(projectPattern, "<projects>");
			projResults = resText.split("<projects>")[1];
			projResults = projResults.split("</projects>")[0];
			this.projectResults += projResults;
			if (this.processedProjectPages == this.tot_pages) {
				this.projectResults += "</projects>";
				this.projectData = XmlUtil.loadXMLString(this.projectResults);
				this.loadProjects();
			}

		} catch (e) { }
	},

	loadProjects: function () {
		UIUtil.hideLoading('freshbooks', 'projects', '-timeentry');
		$("freshbooks-timeentry-projects").enable();
		this.handleLoadProject();
	},

	// Utility methods
	loadFreshbooksEntries: function (resData, dropDownBoxId, entityName, entityId, dispNames, filterBy, searchTerm, keepOldEntries) {
		if (resData.responseJSON == undefined)
			responseData = resData;
		else
			responseData = resData.responseJSON;
		if (this.isRespSuccessful(responseData)) {
			if (entityName == 'projects')
				responseData = responseData.json_data;
			else if (entityName == 'tasks')
				responseData = responseData.json_data.services;
			else if (entityName == 'staff')
				responseData = responseData.json_data.response.business_group.members
			else
				responseData = responseData.json_data.response.result;
			UIUtil.constructDropDown(responseData, '', dropDownBoxId, entityName, entityId, dispNames, filterBy, searchTerm, keepOldEntries);
		}
		return foundEntity;
	},

	isRespSuccessful: function (resStr) {
		var errorStatus = JsonUtil.getNodeValueStr(resStr, "exception");
		if (errorStatus) {
			var errorStr = JsonUtil.getNodeValueStr(resStr, "error");
			alert("Freshbooks reports the below error: \n\n" + errorStr + "\n\nTry again after correcting the error or fixing the error manually.  If you can not do so, contact support.");
			return false;
		}
		return true;
	},

	loadProjects: function () {
		UIUtil.hideLoading('freshbooks', 'projects', '-timeentry');
		$("freshbooks-timeentry-projects").enable();
		this.handleLoadProject();
	},

	loadTaskList: function (resData) {
		this.taskData = resData;
		if (this.timeEntryXml) {
			searchTerm = this.get_time_entry_prop_value(this.timeEntryXml, "task_id")
			this.timeEntryXml = "" // Required drop downs already populated using this xml. reset this to empty, otherwise all other methods things still it needs to use this xml to load them.
		} else
			searchTerm = Cookie.retrieve("fb_task_id")
		selectedTaskNode = this.loadFreshbooksEntries(this.taskData, "freshbooks-timeentry-tasks", "tasks", "id", ["name"], null, searchTerm || "");
		if (!selectedTaskNode) {
			UIUtil.addDropdownEntry("freshbooks-timeentry-tasks", "", "None");
		}
		UIUtil.hideLoading('freshbooks', 'tasks', '-timeentry');
		$("freshbooks-timeentry-tasks").enable();
		$("freshbooks-timeentry-hours").enable();
		$("freshbooks-timeentry-notes").enable();
		$("freshbooks-timeentry-submit").enable();
		jQuery(".freshbooks_timetracking_widget").removeClass('still_loading');
	},

	staffChanged: function (staff_id) {
		if (this.projectData != '') {
			this.handleLoadProject();
		}
	},

	clientChanged: function (client_id) {
		if (this.projectData != '') {
			this.handleLoadProject();
		}
	},

	handleLoadProject: function () {
		if (this.timeEntryXml) {
			// If timeEntryXml is populated then this time entry is already added in freshbooks.  So choose the correct client and project id in the drop down.
			project_id = searchTerm = this.get_time_entry_prop_value(this.timeEntryXml, "project_id")
			client_id = this.get_client_id(this.projectData, project_id);
			UIUtil.chooseDropdownEntry("freshbooks-timeentry-clients", client_id);
		} else {
			searchTerm = Cookie.retrieve("fb_project_id")
			client_id = $("freshbooks-timeentry-clients").value
		}
		staff_id = $("freshbooks-timeentry-staff").value;
		// filterBy = {'client_id':client_id, 'staff,staff,staff_id': staff_id};
		filterBy = {
			'client_id': client_id
		};
		selectedProjectNode = this.loadFreshbooksEntries(this.projectData, "freshbooks-timeentry-projects", "projects", "id", ["title"], filterBy, searchTerm || "");
		if (!selectedProjectNode) {
			UIUtil.addDropdownEntry("freshbooks-timeentry-projects", "", "None");
		}
		project_id = JsonUtil.getNodeValueStr(selectedProjectNode, "id");
		this.projectChanged(project_id);
	},

	projectChanged: function (project_id) {
		this.requestTaskList(project_id)
		Cookie.update("fb_project_id", project_id);
	},

	requestTaskList: function (project_id_val) {
		jQuery(".freshbooks_timetracking_widget").addClass('still_loading');

		jQuery("#freshbooks-tasks-spinner").removeClass('hide');
		jQuery("#freshbooks-timeentry-tasks").addClass('hide');

		this.freshdeskWidget.privaterequest({
			source_url: this.TASK_LIST_REQ,
			content_type: "application/json",
			on_success: this.loadTaskList.bind(this),
			method: "get"
		});
	},

	taskChanged: function (task_id) {
		task_id = $("freshbooks-timeentry-tasks").value;
		Cookie.update("fb_task_id", task_id);
	},

	validateInput: function () {

		var hoursSpent = parseFloat($("freshbooks-timeentry-hours").value);
		if (isNaN(hoursSpent)) {
			alert("Enter valid value for hours.");
			return false;
		}
		if (!$("freshbooks-timeentry-projects").value) {
			alert("Please select a project.");
			return false;
		}
		if (!$("freshbooks-timeentry-tasks").value && !task_retreived) {
			alert("Please select a task.");
			return false;
		}
		return true;
	},

	// Methods for external widgets use.



	convertToInlineWidget: function () {
		$("freshbooks-timeentry-hours-label").hide();
		$("freshbooks-timeentry-notes-label").hide();
		$("freshbooks-timeentry-hours").hide();
		$("freshbooks-timeentry-notes").hide();
		$("freshbooks-timeentry-submit").hide();
	},

	updateNotesAndTimeSpent: function (notes, timeSpent, billable, executed_date) {
		console.log(freshbooksBundle)
		$("freshbooks-timeentry-hours").value = timeSpent;
		$("freshbooks-timeentry-notes").value = (notes + " " + freshbooksBundle.freshbooksNote).fs_escapeHTML();
		this.executed_date = new Date.parse(executed_date);
	},

	// This is method needs to be called by the external time entry code to map the remote and local integrated resorce ids.
	set_timesheet_entry_id: function (integratable_id) {
		if (!freshbooksBundle.remote_integratable_id) {
			this.freshdeskWidget.local_integratable_id = integratable_id;
			this.add_freshbooks_resource_in_db();
		}
	},

	add_freshbooks_resource_in_db: function () {
		freshbooksBundle.integrated_resource_id = resJ['integrations_integrated_resource']['id'];
		freshbooksBundle.remote_integratable_id = resJ['integrations_integrated_resource']['remote_integratable_id'];
	},

	get_freshbooks_task: function (task_id, resultCallback) {
		if (task_id) {
			this.freshdeskWidget.get_integrated_resource(task_id, "freshbooks", function (evt) {
				resJ = evt.responseJSON;
				if (resJ['status'] != 'error') {
					if (resultCallback) {
						resultCallback(resJ['integrated_resource']['remote_integratable_id']);
					}
				} else {
					if (resultCallback) {
						resultCallback(0);
					}
				}

			});
		}
	},

	// private methods
	get_client_id: function (projectData, projectId) {
		projectEntries = JsonUtil.extractEntities(projectData.responseXML, "project");
		var len = projectEntries.length;
		for (var i = 0; i < len; i++) {
			projectIdValue = JsonUtil.getNodeValueStr(projectEntries[i], "project_id");
			if (projectIdValue == projectId) {
				return JsonUtil.getNodeValueStr(projectEntries[i], "client_id");
			}
		}
	},

	get_time_entry_prop_value: function (timeEntryXml, fetchEntity) {
		time_entry_node = JsonUtil.extractEntities(timeEntryXml, "time_entry")
		if (time_entry_node.length > 0)
			return JsonUtil.getNodeValueStr(time_entry_node[0], fetchEntity);
	},

	// This is method needs to be called by the external time entry code to map the remote and local integrated resorce ids.
	set_timesheet_entry_id: function (integratable_id) {
		if (!freshbooksBundle.remote_integratable_id) {
			this.freshdeskWidget.local_integratable_id = integratable_id;
		}
	},

	customTaskId: function (params) {
		billable = jQuery('#time_entry_billable').is(':checked') ? 1 : 0;
		task_form_id = task_retreived = jQuery('#time_entry_it_task_id').val();
		ticket_id = jQuery('#timesheet_ticket_id').val();
		date = jQuery('#executed_at_new').val();
		notes = $("freshbooks-timeentry-notes").value;
		hours = $("freshbooks-timeentry-hours").value;
		freshbooks_task_id = $('freshbooks-timeentry-tasks').value;
		freshbooksBundle.remote_integratable_id = "";
		this.logTimeEntry(params, freshbooks_task_id);
	},

	logTimeEntry: function (integratable_id, response_task_id) {
		if (integratable_id) this.freshdeskWidget.local_integratable_id = integratable_id;
		if (freshbooksBundle.remote_integratable_id) {
			this.updateTimeEntry();
		} else {
			this.createTimeEntry();
		}
		jQuery('#time_entry_it_task_id').select2('val', "")
	},

	createTimeEntry: function (resultCallback) {
		if (freshbooksWidget.validateInput()) {
			this.freshdeskWidget.privaterequest({
				source_url: this.CREATE_TIMEENTRY_REQ,
				data: ItilUtil.protoJSONStringify({
					freshbooks: {
						time_entry: {
							identity_id: $("freshbooks-timeentry-staff").value,
							client_id: $("freshbooks-timeentry-clients").value,
							project_id: $("freshbooks-timeentry-projects").value,
							service_id: $("freshbooks-timeentry-tasks").value,
							note: notes,
							duration: $("freshbooks-timeentry-hours").value,
							is_logged: true,
							started_at: UIUtil.getFormattedDate(date).toISOString(),
							billable: jQuery('#time_entry_billable').is(':checked'),
							timesheetId: this.freshdeskWidget.local_integratable_id
						}
					}
				}),
				content_type: "application/json",
				on_success: function (evt) {
					console.log(evt)
					this.handleTimeEntrySuccess(evt);
					this.save_integrated_resource_id(evt);
					if (resultCallback) {
						this.result_callback = resultCallback;
						resultCallback(evt);
					}
				}.bind(this)
			});
		}
		return false;
	},

	updateTimeEntry: function (resultCallback) {
		if (freshbooksBundle.remote_integratable_id) {
			if (freshbooksWidget.validateInput()) {
				var body = ItilUtil.protoJSONStringify({
					freshbooks: {
						time_entry: {
							time_entry_id: freshbooksBundle.remote_integratable_id,
							note: $("freshbooks-timeentry-notes").value,
							duration: $("freshbooks-timeentry-hours").value,
							date: moment(this.executed_date).toISOString(),
						}
					}
				});
				this.freshdeskWidget.privaterequest({
					source_url: this.UPDATE_TIMEENTRY_REQ,
					data: body,
					content_type: "application/json",
					method: "post",
					on_success: function (evt) {
						this.handleTimeEntrySuccess(evt);
						if (resultCallback) resultCallback(evt);
					}.bind(this)
				});
			}
		} else {
			alert('Freshbooks widget is not loaded properly. Please try again.');
		}
	},

	save_integrated_resource_id: function (data) {
		freshbooksBundle.integrated_resource_id = data.json_data.time_entry.id;
		freshbooksBundle.remote_integratable_id = this.freshdeskWidget.local_integratable_id;
	},


	handleTimeEntrySuccess: function (resData) {
		jsonData = resData.json_data;
		if (!jsonData) return;
		if (this.isRespSuccessful(jsonData)) {
			var responses = JsonUtil.extractEntities(jsonData, "time_entry");
			if (responses) {
				this.freshdeskWidget.remote_integratable_id = JsonUtil.getNodeValueStr(responses, "id")
			}
		}
	},

	loadTimeEntry: function (resData) {
		if (resData && this.isRespSuccessful(resData.json_data.time_entry)) {
			this.timeEntryJson = resData.json_data;
			this.resetTimeEntryForm();
		}
	},

	resetIntegratedResourceIds: function (integrated_resource_id, remote_integratable_id, local_integratable_id, is_delete_request) {
		freshbooksBundle.integrated_resource_id = integrated_resource_id
		freshbooksBundle.remote_integratable_id = remote_integratable_id
		this.freshdeskWidget.local_integratable_id = local_integratable_id
		this.freshdeskWidget.remote_integratable_id = remote_integratable_id
		if (!is_delete_request)
			if (freshbooksBundle.remote_integratable_id)
				this.retrieveTimeEntry();
			else
				this.resetTimeEntryForm();
	},

	resetTimeEntryForm: function () {
		if (this.timeEntryJson) {
			// Editing the JsonUtil entry. Select already associated entry in the drop-downs that are already loaded.
			time_entry_node = JsonUtil.extractEntities(this.timeEntryJson, "time_entry")
			if (time_entry_node.length > 0) {
				staff_id = JsonUtil.getNodeValueStr(time_entry_node[0], "staff_id");
				project_id = JsonUtil.getNodeValueStr(time_entry_node[0], "project_id");
				client_id = this.get_client_id(this.projectData, project_id);
				JsonUtil.chooseDropdownEntry("freshbooks-timeentry-staff", staff_id);
				JsonUtil.chooseDropdownEntry("freshbooks-timeentry-clients", client_id);
				this.clientChanged(client_id);
			}
			this.timeEntryJson = "" // Required drop downs already populated using this xml. reset this to empty, otherwise all other methods things still it needs to use this xml to load them.
		} else {
			// Do nothing. As this the form is going to be used for creating new entry, let the staff, client, project and task drop down be selected with the last selected entry itself. 
		}
		$("freshbooks-timeentry-hours").value = "";
		$("freshbooks-timeentry-notes").value = freshbooksBundle.freshbooksNote.fs_escapeHTML();
		$("freshbooks-timeentry-notes").focus();
	},

	retrieveTimeEntry: function (resultCallback) {
		if (freshbooksBundle.remote_integratable_id) {
			this.freshdeskWidget.privaterequest({
				source_url: this.RETRIEVE_TIMEENTRY_REQ,
				data: ItilUtil.protoJSONStringify({
					"time_entry_id": freshbooksBundle.remote_integratable_id
				}),
				content_type: "application/json",
				method: "post",
				on_success: this.loadTimeEntry.bind(this)
			});
		}
	},

	deleteTimeEntryUsingIds: function (integrated_resource_id, remote_integratable_id, resultCallback) {
		if (remote_integratable_id) {
			var body = ItilUtil.protoJSONStringify({
				time_entry_id: remote_integratable_id
			});
			this.freshdeskWidget.privaterequest({
				source_url: this.DELETE_TIMEENTRY_REQ,
				data: body,
				content_type: "application/json",
				method: "post",
				on_success: function (evt) {
					this.handleTimeEntrySuccess(evt);
					if (resultCallback) resultCallback(evt);
				}.bind(this)
			});
		}
	},

	deleteTimeEntry: function (resultCallback) {
		if (freshbooksBundle.remote_integratable_id) {
			deleteTimeEntryUsingIds(freshbooksBundle.integrated_resource_id, freshbooksBundle.remote_integratable_id, resultCallback)
		} else {
			alert('Freshbooks widget is not loaded properly. Please delete the entry manually.');
		}
	},


};

freshbooksWidget = new FreshbooksWidget(freshbooksBundle, freshbooksinline);