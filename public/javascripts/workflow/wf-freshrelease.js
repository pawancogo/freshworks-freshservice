var FrProjectHelperObject = ProtoClass.create({

	initialize: function(options){
		this.options = {
			FS_API_BASE_PATH: "/api/_/freshrelease/settings/",
			FR_API: {
				"fetchProjects": "fetch_projects",
				"fetchIssueTypes": "fetch_issue_types",
				"suggestReporters": "suggest_reporters",
				"suggestAssignees": "suggest_assignees",
				"fetchIssuePriorities": "fetch_issue_priorities",
				"fetchProjectTemplates": "list_project_templates",
				"fetchProject": "fetch_project"
			},
			MODULE_NAME: options.module_name,
			EDIT_DATA: options.edit_data,
			I18N: options.I18N,
			FR_DOMAIN: options.frAccountDomain,
			WF_RULE_ID: options.rule_id,
			IS_ESM_CLOUD_TYPE_ACCOUNT: options.isEsmCloudTypeAccount,
			WF_RULE_FORM: jQuery('.wf-fr-form[data-id="'+options.rule_id+'"]'),
			PROJECT_CATEGORIES: {
				business: 1,
				software: 0
			}
		};

		this.projectList = [];
		this.issueTypeList = [];
		this.prioityList = [];

		this.userList = []; // TODO: cache users API response

		this.userPlaceholders = options.user_field_list;

		this.bindEvents();

		if (options.item_type === 'project')
			this.setUpNewProjectWrapper();
		else
			this.setUpNewIssueWrapper();
	},

	bindEvents: function () {
		var self = this;
		self.options.WF_RULE_FORM.find('.type-option input[type="radio"]')
			.off('change')
			.on('change', function (event) {
				self.options.WF_RULE_FORM.find('.type-option').removeClass('active');
				jQuery(this).closest('.type-option').addClass('active');
				self.projectCategoryChanged();
			});
		var templateElement = this.options.WF_RULE_FORM.find('#project_template_' + this.options.WF_RULE_ID);
		var exploreTemplate = this.options.WF_RULE_FORM.find('.explore-project-template');
		var templateInfo = this.options.WF_RULE_FORM.find('.project-template-info');
		var businessDescription = this.options.WF_RULE_FORM.find('.description-business');
		var projectTypeBusiness = this.options.WF_RULE_FORM.find('[name="project_type"][value="1"]');
		var softwareDescription = this.options.WF_RULE_FORM.find('.description-software');
		var projectTypeSoftware = this.options.WF_RULE_FORM.find('[name="project_type"][value="0"]');
		var inviteMembersText = this.options.WF_RULE_FORM.find('.invite-members');
		var inviteAdditionalMembersText = this.options.WF_RULE_FORM.find('.invite-additional-members');


		templateElement.on("change", function () {
			var selectedTemplate = templateElement.select2('data');
			if (selectedTemplate && selectedTemplate.id) {
				var projectDetails = selectedTemplate.project;
				var isBusinessCategory = projectDetails.project_category === 1;
				var projectTypeElement = isBusinessCategory ? projectTypeBusiness : projectTypeSoftware;
				exploreTemplate.data("templateKey", projectDetails.key);
				templateInfo.removeClass('hide');
				inviteMembersText.addClass('hide');
				inviteAdditionalMembersText.removeClass('hide');
				projectTypeElement.attr('checked', true).trigger('change');

				projectTypeBusiness.attr('disabled', !isBusinessCategory);
				businessDescription[isBusinessCategory ? 'removeClass' : 'addClass']('hide');

				projectTypeSoftware.attr('disabled', isBusinessCategory);
				softwareDescription[!isBusinessCategory ? 'removeClass' : 'addClass']('hide');

			} else {
				templateInfo.addClass('hide');
				businessDescription.addClass('hide');
				softwareDescription.addClass('hide');
				projectTypeBusiness.removeAttr('disabled');
				projectTypeSoftware.removeAttr('disabled');
				inviteMembersText.removeClass('hide');
				inviteAdditionalMembersText.addClass('hide');
			}
			self.projectCategoryChanged();
		});
		exploreTemplate.on("click", function () {
			var templateKey = exploreTemplate.data("templateKey");
			if (templateKey) {
				window.open(self.options.FR_DOMAIN + 'ws/' + templateKey, '_blank');
			}
		})
	},

	setUpNewProjectWrapper: function () {
		var self = this;
		var projectOwner = this.options.WF_RULE_FORM.find('#project_owner_' + this.options.WF_RULE_ID);
		var inviteMembers = this.options.WF_RULE_FORM.find('#invite_members_' + this.options.WF_RULE_ID);
		var templateElement = this.options.WF_RULE_FORM.find('#project_template_' + this.options.WF_RULE_ID);
		var projectTemplateScope = this.options.IS_ESM_CLOUD_TYPE_ACCOUNT ? 'business_templates' : 'templates';

		templateElement.select2(this.getProjectTemplates("fetchProjectTemplates", projectTemplateScope));
		projectOwner.select2(this.getUserSuggestions("suggestReporters", "owner", false));
		inviteMembers.select2(this.getUserSuggestions("suggestReporters", "members", true));

		inviteMembers.on('change', function () { // format uuid
			var data = jQuery(this).select2('data'),
				user_data = '';

			jQuery.each(data, function () {
				user_data += this.id + ',';
			});

			jQuery(this).next('[name="user_uuids"]').val(user_data);
		});

		if (this.options.EDIT_DATA) {
			var ownerDetails = this.options.EDIT_DATA.owner_details,
				ownerUuid = this.options.EDIT_DATA.owner_uuid,
				membersDetails = this.options.EDIT_DATA.user_details,
				templateId = this.options.EDIT_DATA.template_project_id;

			// fill the owner info
			if (ownerUuid) {
				var select2_data,
					user_data = _.find(self.userPlaceholders, function (user) {
						return ownerUuid === user.id
					});

				if (user_data) {
					select2_data = user_data;
				} else if(ownerDetails){
					select2_data = {id: ownerDetails.uuid, text: ownerDetails.user_name};
				}
				projectOwner.select2('data', select2_data);
				projectOwner.trigger('change');
			}

			// fill the members info
			if (membersDetails) {
				var membersList = [];
				jQuery.each(membersDetails, function (key, user) {
					membersList.push({id: user.uuid, text: user.user_name})
				});
				inviteMembers.select2('data', membersList);
				inviteMembers.trigger('change');
			}

			// fill template info
			if (templateId) {
				self.genericAjaxHandler(self.options.FS_API_BASE_PATH + self.options.FR_API.fetchProject, 'GET', {placeholder: {scope: "project_managers", id: self.options.EDIT_DATA.template_project_id}})
					.then(function (response) {
						var template_data = response.body.project;
						var select2_data = {id: template_data.id, text: template_data.name, project: template_data};
						templateElement.select2('data', select2_data);
						templateElement.trigger('change');
					})
			}
		}
	},

	setUpNewIssueWrapper: function(){
		var self = this;
		var projectElement = this.options.WF_RULE_FORM.find("#new_project_name_" + self.options.WF_RULE_ID);
		var issueNameElement = this.options.WF_RULE_FORM.find("#issue_name_" + self.options.WF_RULE_ID);
		var typeElement = this.options.WF_RULE_FORM.find("#issue_type_" + self.options.WF_RULE_ID);
		var priorityElement = this.options.WF_RULE_FORM.find("#issue_priority_" + self.options.WF_RULE_ID);
		var reporterElement = this.options.WF_RULE_FORM.find("#issue_reporter_" + self.options.WF_RULE_ID);
		var assigneeElement = this.options.WF_RULE_FORM.find("#issue_assignee_" + self.options.WF_RULE_ID);
		var descElement = this.options.WF_RULE_FORM.find("#issue_description_html_" + self.options.WF_RULE_ID);

		projectElement.select2({
			formatAjaxError: function(jqXHR, textStatus, errorThrown){
				return self.options.I18N.unableToLoadData;
			},
			ajax: {
		        url: self.options.FS_API_BASE_PATH + self.options.FR_API.fetchProjects,
		        contentType: 'application/json',
		       	quietMillis: 250,
		        data: function (term, page) {
		            return {
						query_params: {
							sort: "name",
							sort_type: "asc",
							per_page: 750,
							q: term
						}
		            };
		        },
		        results: function (data, page) {
	        		var selectData = jQuery.map(data.body.projects, function (project) {
							            return {id: project.key, text: project.name};
							        });
		            return {results: selectData};
		        }
			}
		});

		typeElement.select2({
			formatAjaxError: function(jqXHR, textStatus, errorThrown){
				return self.options.I18N.unableToLoadData;
			},
			query: function(query){
				if(self.issueTypeList.length != 0){
					var selectData = jQuery.map(self.issueTypeList, function(issueType){
						if(issueType.name == 'sub_task')
							return null;
						return {id: issueType.id, text: issueType.label};
					});
		            query.callback({results: selectData});
				}
				else{
					jQuery.ajax({
						url: self.options.FS_API_BASE_PATH + self.options.FR_API.fetchIssueTypes,
						data: {
							placeholder: {
			                	projectId: projectElement.select2("val")
			                }
						},
						contentType: 'application/json',
						type: 'GET',
						success: function(data){
							self.issueTypeList = data.body.issue_types;
							var selectData = jQuery.map(self.issueTypeList, function(issueType){
								if(issueType.name == 'sub_task')
									return null;
								return {id: issueType.id, text: issueType.label};
							});
				            query.callback({results: selectData});
                      	},
                      	error: function(error){
							query.callback({ hasError: true, jqXHR: error, textStatus: "error", errorThrown: error.statusText });
                      	}
                    });
				}
			}
		});

		priorityElement.select2({
			formatAjaxError: function(jqXHR, textStatus, errorThrown){
				return self.options.I18N.unableToLoadData;
			},
			query: function(query){
				if(self.prioityList.length != 0){
					var selectData = jQuery.map(self.prioityList, function (prioity) {
			            return {id: prioity.id, text: prioity.label};
			        });
			        selectData.unshift({id: '', text: '...'});
				    query.callback({results: selectData});
				}
				else{
					jQuery.ajax({
						url: self.options.FS_API_BASE_PATH + self.options.FR_API.fetchIssuePriorities,
						data: {
							placeholder: {
			                	projectId: projectElement.select2("val")
			                }
						},
						contentType: 'application/json',
						type: 'GET',
						success: function(data){
							self.prioityList = data.body.priorities;
							var selectData = jQuery.map(self.prioityList, function(priority){
								return {id: priority.id, text: priority.label};
							});
							selectData.unshift({id: '', text: '...'});
				            query.callback({results: selectData});
                      	},
                      	error: function(error){
							query.callback({ hasError: true, jqXHR: error, textStatus: "error", errorThrown: error.statusText });
                      	}
                    });
				}
			}
		});

		reporterElement.select2(self.getUserSuggestions("suggestReporters", "members", false));
		assigneeElement.select2(self.getUserParams("suggestAssignees", "include_guests", projectElement, false));

		if(this.options.EDIT_DATA){
			self.genericAjaxHandler(self.options.FS_API_BASE_PATH + self.options.FR_API.fetchProject, 'GET', {placeholder: {scope: "project_managers", id: self.options.EDIT_DATA.project_id }})
				.then(function (response) {
					project = response.body.project;
					if (project) {
						projectElement.select2('data', {id: project.key, text: project.name});
						projectElement.trigger('change');
					}
				});

			self.genericAjaxHandler(self.options.FS_API_BASE_PATH + self.options.FR_API.fetchIssueTypes, 'GET', {placeholder: {projectId: self.options.EDIT_DATA.project_id}}, {})
				.then(function (response) {
					var issue_type_data = _.find(response.body.issue_types, function (issue) {
						return self.options.EDIT_DATA.issue_type_id == issue.id
					});
					if (issue_type_data) {
						typeElement.select2('data', {id: issue_type_data.id, text: issue_type_data.label});
						typeElement.trigger('change');
					}
				});

			self.genericAjaxHandler(self.options.FS_API_BASE_PATH + self.options.FR_API.fetchIssuePriorities, 'GET', {placeholder: {projectId: self.options.EDIT_DATA.project_id}}, {})
				.then(function (response) {
					var priority_data = _.find(response.body.priorities, function (priority) {
						return self.options.EDIT_DATA.priority_id == priority.id
					});
					if (priority_data) {
						priorityElement.select2('data', {id: priority_data.id, text: priority_data.label});
						priorityElement.trigger('change');
					}
				});

			var ownerDetails = this.options.EDIT_DATA.owner_details,
				ownerUuid = this.options.EDIT_DATA.owner_uuid,
				reporterDetails = this.options.EDIT_DATA.reporter_details,
				reporterUuid = this.options.EDIT_DATA.reporter_uuid;


			// fill the owner info
			if (ownerUuid) {
				var select2_data,
					user_data = _.find(self.userPlaceholders, function (user) {
						return ownerUuid === user.id
					});

				if (user_data) {
					select2_data = user_data;
				} else if(ownerDetails){
					select2_data = {id: ownerDetails.uuid, text: ownerDetails.user_name};
				}
				assigneeElement.select2('data', select2_data);
				assigneeElement.trigger('change');
			}

			// fill the reporter info
			if (reporterUuid) {
				user_data = _.find(self.userPlaceholders, function (user) {
					return reporterUuid === user.id
				});

				if (user_data) {
					select2_data = user_data;
				} else {
					select2_data = {
						id: reporterDetails.uuid,
						text: reporterDetails.user_name
					};
				}
				reporterElement.select2('data', select2_data);
				reporterElement.trigger('change');
			}
		}

		// the following inputs should be enabled only when a project has been selected.
		typeElement.select2("enable", false);
		priorityElement.select2("enable", false);
		reporterElement.select2("enable", false);
		assigneeElement.select2("enable", false);

		projectElement.off('change').on('change', function(event){
			priorityElement.select2("enable", true);
			reporterElement.select2("enable", true);
			assigneeElement.select2("enable", true);

			if(!self.options.EDIT_DATA){
				priorityElement.select2("val", "");
				assigneeElement.select2("val", "");
				// set 'task' as the default type
				self.genericAjaxHandler(self.options.FS_API_BASE_PATH + self.options.FR_API.fetchIssueTypes, 'GET', { placeholder: {projectId: projectElement.select2("val")} }, {})
					.then(function(data){
						self.issueTypeList = data.body.issue_types;
						var taskOption = _.find(self.issueTypeList, function(issueType){
							return issueType.name == 'task';
						});
						if(taskOption)
							typeElement.select2('data', {id: taskOption.id, text: taskOption.label});
					});
			}
			typeElement.select2("enable", true);

			// reset the cached issue types and priority because they are dependent on the selected project
			self.issueTypeList = [];
			self.prioityList = [];
		});
	},

	getProjectTemplates: function (apiPath, scope) {
		var self = this;
		return {
			formatAjaxError: function () {
				return self.options.I18N.unableToLoadData;
			},
			triggerChange: true,
			allowClear: true,
			ajax: {
				url: self.options.FS_API_BASE_PATH + self.options.FR_API[apiPath],
				contentType: 'application/json',
				quietMillis: 250,
				data: function (term) {
					return {
						scope: scope,
						q: term
					};
				},
				results: function (data, page) {
					var results = [];
					var projects = data.projects;
					// adding blank option to reset
					if (projects && projects.length > 0) {
						results.push({id: '', text: "..."})
					}
					jQuery.each(projects, function (index, project) {
						results.push({id: project.id, text: project.name, project: project})
					});
					return {results: results};
				},
			}
		};
	},

	getUserParams: function (userApi, scope, projectElement, isMultiple) {
		var self = this;
		return {
			multiple: isMultiple || false,
			closeOnSelect: !isMultiple,
			formatAjaxError: function (jqXHR, textStatus, errorThrown) {
				return self.options.I18N.unableToLoadData;
			},
			dropdownCssClass: 'fr-select-dropdown',
			ajax: {
				url: self.options.FS_API_BASE_PATH + self.options.FR_API[userApi],
				contentType: 'application/json',
				quietMillis: 250,
				data: function (term, page) {
					return {
						placeholder: {
							query: term,
							scope: scope,
							projectId: projectElement ? projectElement.select2("val") : null
						}
					};
				},
				results: function (data, page) {
					var selectData = jQuery.map(data.body.users, function (user) {
						return {id: user.uuid, text: user.name}
					});

					if (isMultiple)
						return {results: selectData};

					selectData = [{
						"text": '',
						"sep": true,
						"children": selectData
					}];

					return {results: self.userPlaceholders.concat(selectData)};
				}
			},
			formatResultCssClass: function(state){
				if(state.sep){
	            	return 'empty-optgroup'
	          	}
			},
			formatResult: function(state){
	          	if(state.sep){
	            	return '<div class="separator"></div>'
	          	}
	          	if(!state.id) {
	            	return '<span class="cursor-default">'+ state.text + '</span>'
	          	}
	          	else {
	            	return escapeHtml(state.text) + (state.email ? ' &lt;' + state.email + '&gt;' : '');
	          	}
	        }
		};
	},

	getUserSuggestions: function (userApi, field, isMultiple) {
		var self = this;
		return {
			multiple: isMultiple || false,
			closeOnSelect: !isMultiple,
			formatAjaxError: function (jqXHR, textStatus, errorThrown) {
				return self.options.I18N.unableToLoadData;
			},
			dropdownCssClass: 'fr-select-dropdown',
			ajax: {
				url: self.options.FS_API_BASE_PATH + self.options.FR_API[userApi],
				contentType: 'application/json',
				quietMillis: 250,
				data: function (term, page) {
					var isSoftwareProject = parseInt(jQuery("input[name='project_type']:checked").val()) == self.options.PROJECT_CATEGORIES.software;
					var scope = ""
					if (field === "owner") {
						scope = isSoftwareProject ? 'non_business_project_managers' : 'project_managers';
					}
					if (field === "members") {
						scope = isSoftwareProject ? 'all_active_non_business_users' : 'include_guests';
					}
					return {
						q: term,
						scope: scope
					};
				},
				results: function (data, page) {
					var selectData = jQuery.map(data.users, function (user) {
						return {id: user.uuid, text: user.name, business: user.business}
					});

					if (isMultiple)
						return {results: selectData};

					selectData = [{
						"text": '',
						"sep": true,
						"children": selectData
					}];

					return {results: self.userPlaceholders.concat(selectData)};
				}
			},
			formatResultCssClass: function(state){
				if(state.sep){
					return 'empty-optgroup'
				}
			},
			formatResult: function(state){
				if(state.sep){
					return '<div class="separator"></div>'
				}
				if(!state.id) {
					return '<span class="cursor-default">'+ state.text + '</span>'
				}
				else {
					return escapeHtml(state.text) + (state.email ? ' &lt;' + state.email + '&gt;' : '');
				}
			}
		};
	},

	projectCategoryChanged: function() {
		var self = this;
		var isSoftwareProject = parseInt(jQuery("input[name='project_type']:checked").val()) == self.options.PROJECT_CATEGORIES.software;
		if (isSoftwareProject) {
			var ownerElement = self.options.WF_RULE_FORM.find('#project_owner_' + self.options.WF_RULE_ID);
			var ownerValue = ownerElement.select2('data');
			if (ownerValue && ownerValue.business) {
				ownerElement.select2('data', null);
			}
			var inviteMembers = self.options.WF_RULE_FORM.find('#invite_members_' + self.options.WF_RULE_ID);
			var newSelections = []
			inviteMembers.select2('data').forEach(function(user) {
				if (!user.business) {
					newSelections.push(user);
				}
			});
			inviteMembers.select2('data', newSelections);
		}
	},

	genericAjaxHandler: function(_url, _type, _data, _headers) {
	    var ajaxOpts = {
	        url: _url,
	        contentType: 'application/json',
	        type: _type,
	        data: _data,
	        headers: _headers || {}
	    };

	    return new Promise(function(resolve, reject) {
		    privateApiAjax(jQuery.extend({
	        	success: function (data, status, xhr) {
	        		resolve(data);
	        	},
	            error: function (err) {
	                reject(err);
	            }
	    	}, ajaxOpts));
	    });
	}
});
