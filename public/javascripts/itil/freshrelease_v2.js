// Object to handle the side modal for freshrelease tasks
var FrTaskHelperObject = ProtoClass.create(
		{		
			initialize: function(options){
				this.projectList = [];
				this.usersList = [];
				this.issueTypeList = [];
				this.prioityList = [];
				this.options = {
					FS_API_BASE_PATH: "/api/_/freshrelease/settings/",
					FR_API: {
						"fetchProjects": "fetch_projects",
						"fetchIssueTypes": "fetch_issue_types",
						"suggestIssues": "suggest_issues",
						"createIssue": "create_issue",
						"suggestReporters": "suggest_reporters",
						"suggestAssignees": "suggest_assignees",
						"fetchLocalProjects": "process_models",
						"fetchIssuePriorities": "fetch_issue_priorities"
					},
					FS_RESOURCE_ID: options.resourceId,
					FS_RESOURCE_TYPE: options.resourceType,
					MODAL_ID: options.modalId,
					ITEM_SUBJECT: jQuery('#side_panel_subject').val(),
					CURRENT_USER: options.currentUser,
					FR_DOMAIN: options.frAccountDomain,
					fr_entity_base_url: options.fr_entity_base_url,
					FR_EXISTED_ITEM_TEMPLATE: HBSUtils.getTemplate('freshrelease/fr_existed_item'),
					NO_RESULTS_ELEMENT: options.noResultsElement,
					DATE_FORMAT: options.dateFormat,
					TIME_ZONE: options.timezone,
					I18N: options.i18n,
					COLORS: {
						"Yet to start": "yetToStart",
						"Work in progress": "inProgress",
						"Completed": "completed",
						"In progress": "inProgress"
					},
					IS_EXISTING_PAGE: options.isExistingPage,
					ASSET_SUBJECT: options.itemSubject
				};

				this.bindEvents();
				if (!this.options.IS_EXISTING_PAGE)
					this.setUpNewIssueWrapper();
				this.setUpExistingIssueWrapper();
			},

			// bindEvents handles the following:
			// 		switching tabs(new and exisitng) in the task side modal
			//		setting up the date picker elements
			// 		setting up the add desc link
			bindEvents: function(){
				var self = this;
				var bsModal = jQuery("#" + self.options.MODAL_ID);
				var displayChoices = bsModal.find("#wrapper_choice_container_" + self.options.MODAL_ID);
				var newIssueWrapper = bsModal.find("#new_issue_wrapper");
				var existingIssueWrapper = bsModal.find("#existing_issue_wrapper");

				displayChoices
					.off('change')
					.on('change', function(event){
				        if(displayChoices.find('input[name="show_wrapper_' + self.options.MODAL_ID + '"]:checked').val() == 'new'){
				        	existingIssueWrapper.toggleClass('hide', true);
				            newIssueWrapper.toggleClass('hide', false);
				        }
				        else {
				        	newIssueWrapper.toggleClass('hide', true);
				            existingIssueWrapper.toggleClass('hide', false);
				        }
			    	});
				
				newIssueWrapper.find("#add_desc_link_" + self.options.MODAL_ID)
				.off('click')
				.on('click', function (event) {
					jQuery(this).addClass('hide');
					newIssueWrapper.find('.desc-row').slideDown('slow', function(){
						newIssueWrapper.find('.desc-row').trigger('focus');
					});
				});

				var fromDateElement = newIssueWrapper.find("#date_range_from_" + self.options.MODAL_ID);
				var toDateElement = newIssueWrapper.find("#date_range_to_" + self.options.MODAL_ID);
				var fromDateContainer = newIssueWrapper.find("#date_options_from_" + self.options.MODAL_ID);
				var toDateContainer = newIssueWrapper.find("#date_options_to_" + self.options.MODAL_ID);

				fromDateElement.add(toDateElement)
				.datepicker({
					dateFormat: window.getDateFormat('form_datepicker'),
					beforeShow: function(el, obj) {
						obj && jQuery('#' + obj['id']).addClass('input-active');
					},
					onSelect: function (dateText, inst) {
						if(inst.id === 'date_range_from_' + self.options.MODAL_ID) {
							setTimeout(function () {
								toDateElement.datepicker('option', 'minDate', fromDateElement.val());
								toDateElement.datepicker('show');
							}, 0);
						}
					},
					onClose: function(date, obj) {
						obj && jQuery('#' + obj['id']).removeClass('input-active');
					}
				});
				var date = moment().utcOffset(self.options.TIME_ZONE); // default start date
				fromDateElement.datepicker('setDate', date.format(self.options.DATE_FORMAT));

				date.add(2, 'days'); // default due date is 2 days from default start date
				toDateElement.datepicker('setDate', date.format(self.options.DATE_FORMAT)); // date is modified inplace

				toDateElement.datepicker('option', 'minDate', fromDateElement.val());
				
				fromDateContainer.add(toDateContainer)
				.off('click', '.ficon-calendar')
				.on('click', '.ficon-calendar', function () {
					jQuery(this).prev('input').datepicker('show');
				});

				jQuery(document).on('shown.bs.modal', '#' + self.options.MODAL_ID , function (e) {
					jQuery('#' + self.options.MODAL_ID + '-submit').removeAttr('data-submit');
				 });

				jQuery(document)
					.off('click.frTask', '#' + self.options.MODAL_ID + '-submit')
					.on('click.frTask', '#' + self.options.MODAL_ID + '-submit', function(event){
						event.preventDefault();
						var selectedForm = displayChoices.find('input[name="show_wrapper_' + self.options.MODAL_ID + '"]:checked').val();
						if(selectedForm == "new"){
							self.handleNewIssueSubmit();
						} else {
							self.handleExistingIssueSubmit();
						}
					});
			},

			setUpNewIssueWrapper: function(){
				var self = this;
				var bsModal = jQuery("#" + self.options.MODAL_ID);
				var newIssueWrapper = bsModal.find("#new_issue_wrapper");
				var projectElement = newIssueWrapper.find("#new_project_name_" + self.options.MODAL_ID);
				var issueNameElement = newIssueWrapper.find("#issue_name_" + self.options.MODAL_ID);
				var typeElement = newIssueWrapper.find("#issue_type_" + self.options.MODAL_ID);
				var priorityElement = newIssueWrapper.find("#issue_priority_" + self.options.MODAL_ID);
				var reporterElement = newIssueWrapper.find("#issue_reporter_" + self.options.MODAL_ID);
				var assigneeElement = newIssueWrapper.find("#issue_assignee_" + self.options.MODAL_ID);
				var descElement = newIssueWrapper.find("#issue_description_html_" + self.options.MODAL_ID);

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
					},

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
					},

				});

				reporterElement.select2(self.getSuggestions("suggestReporters", "include_guests", projectElement));
				assigneeElement.select2(self.getUserParams("suggestAssignees", "include_guests", projectElement));

				// set default values
				issueNameElement.val(DOMPurify.sanitize(self.options.ITEM_SUBJECT));
				descElement.val('');
				self.genericAjaxHandler(self.options.FS_API_BASE_PATH + self.options.FR_API.suggestReporters, 'GET', {q: "", scope: "include_guests"}, {})
					.then(function(response){
						var defaultUser = _.find(response.users, function(user){
							return self.options.CURRENT_USER == user.email
						});
						if(defaultUser)
							reporterElement.select2('data', {id: defaultUser.id, text: defaultUser.name + ' ' + self.options.I18N.you, email: defaultUser.email});
					});

				// the following inputs should be enabled only when a project has been selected.
				typeElement.select2("enable", false);
				priorityElement.select2("enable", false);
				reporterElement.select2("enable", false);
				assigneeElement.select2("enable", false);

				projectElement.off('change').on('change', function(event){
					priorityElement.select2("enable", true);
					priorityElement.select2("val", "");
					reporterElement.select2("enable", true);
					assigneeElement.select2("enable", true);
					assigneeElement.select2("val", "");
					// reset the cached issue types and priority because they are dependent on the selected project
					self.issueTypeList = [];
					self.prioityList = [];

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

					typeElement.select2("enable", true);
				});
			},

			getUserParams: function(userApi, scope, projectElement){
				var self = this;
				return {
					formatAjaxError: function(jqXHR, textStatus, errorThrown){
						return self.options.I18N.unableToLoadData;
					},
					ajax: { 
				        url: self.options.FS_API_BASE_PATH + self.options.FR_API[userApi],
				        contentType: 'application/json',
				        quietMillis: 250,
				        data: function (term, page) {
				            return {
				                placeholder: {
				                	query: term,
				                	scope: scope,
				                	projectId: projectElement.select2("val")
				                }
				            };
				        },
				        results: function (data, page) {
				            var selectData = jQuery.map(data.body.users, function(user){
									if(self.options.CURRENT_USER == user.email){
					            		user.name = user.name + ' ' + self.options.I18N.you;
					            	}
				            		return {id: user.id, text: user.name, email: user.email}
				            	});
				            if(userApi == 'suggestAssignees')
				            	selectData.unshift({id: '', text: '...'});
				            return {results: selectData};
				        },
					}
				};
			},

			getSuggestions: function(userApi, scope, projectElement) {
				var self = this;
				return {
					formatAjaxError: function(jqXHR, textStatus, errorThrown){
						return self.options.I18N.unableToLoadData;
					},
					ajax: {
				        url: self.options.FS_API_BASE_PATH + self.options.FR_API[userApi],
				        contentType: 'application/json',
				        quietMillis: 250,
				        data: function (term, page) {
				            return {
												q: term,
												scope: scope,
												projectId: projectElement.select2("val")
				            };
				        },
				        results: function (data, page) {
				            var selectData = jQuery.map(data.users, function(user){
												if(self.options.CURRENT_USER == user.email){
															user.name = user.name + ' ' + self.options.I18N.you;
												}
												return {id: user.id, text: user.name, email: user.email}
							});
				            return { results: selectData };
				        },
					}
				};
			},

			setUpExistingIssueWrapper: function(){
				var self = this;
				var bsModal = jQuery("#" + self.options.MODAL_ID);
				var existingIssueWrapper = bsModal.find("#existing_issue_wrapper");
				var projectElement = existingIssueWrapper.find("#existing_project_name_" + self.options.MODAL_ID);
				var issueListContainer = existingIssueWrapper.find("#issue_list_" + self.options.MODAL_ID);
				var searchBox = existingIssueWrapper.find("#issue_search_" + self.options.MODAL_ID);
				var clearIcon = existingIssueWrapper.find("#issue_search_clear_" + self.options.MODAL_ID);
				var errorMessageContainer = existingIssueWrapper.find('.validation-error-container');
				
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

				searchBox.attr('disabled', 'disabled');

				issueListContainer
					.off('change', 'input[type="radio"][name="selected_issue_' + self.options.MODAL_ID + '"]')
					.on('change', 'input[type="radio"][name="selected_issue_' + self.options.MODAL_ID + '"]', function(event){
				        if(!errorMessageContainer.hasClass('hide')){
				            errorMessageContainer.toggleClass('hide', true);
				        }
				        jQuery(this).closest('li').addClass('selected').siblings('li').removeClass('selected');
			    });

				// to handle the case when the selected project is lost on modal hide.
				jQuery(document).on('hidden.bs.modal', '#' + self.options.MODAL_ID , function (e) {
					projectElement.select2('val', '');
					issueListContainer.empty();
				});

				projectElement.off('change').on('change', function(event){
					var projectElement = existingIssueWrapper.find("#existing_project_name_" + self.options.MODAL_ID);
					self.populateIssues("", projectElement.select2('val'));
					searchBox.val('').removeAttr('disabled');
					self.toggleClearIcon(searchBox, clearIcon);
				});

				searchBox.off('keyup').on('keyup', _.debounce(function(event){
					event.preventDefault;
					var term = event.target.value;
					var projectKey = projectElement.select2('val');
					if(projectKey && (term == "" || term.length > 2)){  //suggest issues api needs query term with 2 or more characters to give results.
						self.populateIssues(term, projectKey);
					}
					self.toggleClearIcon(searchBox, clearIcon);
				}, 750));

				// Also bind to input event for immediate feedback
				searchBox.off('input').on('input', function(event){
					self.toggleClearIcon(searchBox, clearIcon);
				});

				// Clear icon click handler
				clearIcon
					.off('click')
					.on('click', function() {
						searchBox.val('');
						var projectKey = projectElement.select2('val');
						if(projectKey) {
							self.populateIssues("", projectKey);
						}
						self.toggleClearIcon(searchBox, clearIcon);
					});

				// Initial state
				self.toggleClearIcon(searchBox, clearIcon);

			},

			populateIssues: function(queryTerm, projectKey){
				var self = this;
				var issueListContainer = jQuery("#" + self.options.MODAL_ID + " #existing_issue_wrapper #issue_list_" + self.options.MODAL_ID);
				var searchBox = jQuery("#" + self.options.MODAL_ID + " #existing_issue_wrapper #issue_search_" + self.options.MODAL_ID);

				var url = self.options.FS_API_BASE_PATH + self.options.FR_API.suggestIssues;
				var type = 'GET';
				var data = {
					placeholder: {
						query: queryTerm,
						projectId: projectKey,
						page: "",
						limit: queryTerm == "" ? 30 : ""
					}
				};
				var headers = {};

				issueListContainer.html('<div class="sloading loading-small loading-block"></div>');
				self.genericAjaxHandler(url, type, data, headers)
				.then(
					function(response){
						var issues = response.body.issues,
							items_html = '',
							searchResultsCount = 0;
						
						issueListContainer.empty();
						
						jQuery.each(issues, function(index, issue){
							if (searchResultsCount > 9 && queryTerm == "") // default no. of tasks to be shown
								return false;
							var overdue = self.getOverdueDays(issue.due_by);
							var overdue_text = (overdue > 0 && issue.status_category != "Completed") ? I18n.t("js_translations.freshrelease.overdue_by", {n: overdue}) : false;

							var link = self.options.fr_entity_base_url + issue.key.split('-')[0] + '/tasks/' + issue.key;

							var items_data = {
								item_id: issue.key,
								item_input_name: 'selected_issue_' + self.options.MODAL_ID,
								item_url : link,
								item_title: issue.key.trim() + ' ' + issue.title.trim(),
								item_status: issue.status || false,
								status_class: issue.status_category ? self.options.COLORS[issue.status_category] : "",
								item_due_text: overdue_text,
								activity_name: issue.title.trim(),
								activity_key: issue.key.trim()
							}
							
							if(!(queryTerm == "" && issue.status_category == "Completed")){
								items_html += self.options.FR_EXISTED_ITEM_TEMPLATE(items_data);
								searchResultsCount = searchResultsCount + 1;
							}
						});
						issueListContainer.append(items_html);

						if(issues.length == 0){
							var resultsText = queryTerm == "" ? self.options.I18N.noResultsFound : ( self.options.I18N.noResultsFoundFor + '<b>' + ' ' + _.escape(queryTerm) + '</b>' );

							var items_data = {
								image_tag: self.options.NO_RESULTS_ELEMENT,
								search_term: resultsText
							}

							issueListContainer.append(self.options.FR_EXISTED_ITEM_TEMPLATE(items_data));
						}
					},
					function(error){
						issueListContainer.empty();
						self.handleError(error, false);
					});
			},

			getOverdueDays: function(endDate){
				var self = this;
				if(!endDate) return -1;
				var dateFormat = "YYYY-MM-DD";
				var today = moment().utcOffset(self.options.TIME_ZONE).format(dateFormat);
				endDate = moment(endDate).utcOffset(self.options.TIME_ZONE).format(dateFormat);
				return moment(today).diff(endDate, 'days');
			},

			handleExistingIssueSubmit: function(){
				var self = this;
				var bsModal = jQuery("#" + self.options.MODAL_ID);
				var existingIssueWrapper = bsModal.find("#existing_issue_wrapper");
				var submitButton = jQuery('#' + self.options.MODAL_ID + '-submit');
				var projectElement = existingIssueWrapper.find('#existing_project_name_' + self.options.MODAL_ID);
				var selectedIssue = existingIssueWrapper.find('input[type="radio"][name="selected_issue_' + self.options.MODAL_ID + '"]:checked');
				var errorMessageContainer = existingIssueWrapper.find('.validation-error-container');
				if(self.options.IS_EXISTING_PAGE)
					self.options.ITEM_SUBJECT = self.options.ASSET_SUBJECT
				var activityData = { key: selectedIssue.attr("data-activity-key"), name: selectedIssue.attr("data-activity-name") }

				if(existingIssueWrapper.valid() && selectedIssue.length == 1){
					submitButton.addClass("disabled");
					var url = self.options.FS_API_BASE_PATH + self.options.FR_API.createIssue;
					var type = 'POST';
					var data = {
							remote_resource_id: self.options.FS_RESOURCE_ID,
                			remote_resource_type: self.options.FS_RESOURCE_TYPE,
                			meta: {
								subject: self.options.ITEM_SUBJECT
							},
							issue: {
								id: selectedIssue.val()
							},
							placeholder: {
								projectId: projectElement.select2('val'),
								resourceId: self.options.FS_RESOURCE_ID,
		                		resourceType: self.options.FS_RESOURCE_TYPE,
							},
							activity_data: activityData
					};
					var headers = {};
					self.genericAjaxHandler(url, type, ItilUtil.jsonStringifyWrapper(data), headers)
					.then(
						function(response){
							submitButton.removeClass("disabled");
							toastr.success(self.options.I18N.taskAssociated);
							bsModal.modal('hide');
							location.reload();
						},
						function(error){
							self.handleError(error, true);
							submitButton.removeClass("disabled");
						});
				}
				else if(existingIssueWrapper.valid()) {
					errorMessageContainer.removeClass('hide');
				}
			},

			handleNewIssueSubmit: function(){
				var self = this;
				var bsModal = jQuery('#' + self.options.MODAL_ID);
				var newIssueWrapper = bsModal.find("#new_issue_wrapper");
				var projectElement = newIssueWrapper.find('#new_project_name_' + self.options.MODAL_ID);
				var submitButton = jQuery('#' + self.options.MODAL_ID + '-submit');
				var frDateFormatString = "YYYY-MM-DD HH:mm:ss ZZ";

				var formData = newIssueWrapper.serializeObject();
				var issueData = {};

				issueData.title = DOMPurify.sanitize(formData.title);
				issueData.description = jQuery('<div>').text(formData.description).html();
				issueData.issue_type_id = formData.issue_type_id;
				issueData.reporter_id = formData.reporter_id;
				issueData.owner_id = formData.owner_id;
				issueData.start_date = moment(formData.start_date, self.options.DATE_FORMAT).utcOffset(self.options.TIME_ZONE).format(frDateFormatString);
				issueData.due_by = moment(formData.due_by, self.options.DATE_FORMAT).utcOffset(self.options.TIME_ZONE).format(frDateFormatString);
				issueData.priority_id = formData.priority_id;

				if (newIssueWrapper.valid()) 
				{
					submitButton.addClass("disabled");

					var url = self.options.FS_API_BASE_PATH + self.options.FR_API.createIssue;
					var type = 'POST';
					var headers = {};
					var data = {
						remote_resource_id: self.options.FS_RESOURCE_ID,
            			remote_resource_type: self.options.FS_RESOURCE_TYPE,
            			meta: {
							subject: self.options.ITEM_SUBJECT
						},
						placeholder: {
							projectId: projectElement.select2("val"),
							resourceId: self.options.FS_RESOURCE_ID,
	                		resourceType: self.options.FS_RESOURCE_TYPE,
						},
						issue: issueData
					};
					self.genericAjaxHandler(url, type, ItilUtil.jsonStringifyWrapper(data), headers).then(
						function(response){
							submitButton.removeClass("disabled");
							toastr.success(self.options.I18N.taskAssociated);
							bsModal.modal('hide');
							location.reload();
						},
						function(error){
							self.handleError(error, true);
							submitButton.removeClass("disabled");
						}
					);
				}
			},

			handleError: function(errorResponse, associationError) {
				var self = this;
				var errorMessage = associationError ? self.options.I18N.pleaseTryAgainTask : self.options.I18N.somethingWentWrong;
				if(errorResponse.responseText){
					var responseText = JSON.parse(errorResponse.responseText);
					if(responseText && responseText.error && responseText.error[0]){
						// adding a case statement here so that this can be built upon for other error responses also.
						switch(responseText.error[0].error_code){
							case 'duplicate_link':
								errorMessage = I18n.t("js_translations.freshrelease.task_already_associated");
								break;
							case 405:
								if(responseText.error[0].message == 'ModelExtensions::FdSubscription::SubscriptionExtension::RestrictedAccessError')
									errorMessage = I18n.t("js_translations.freshrelease.plan_expired");
								break;
						}
					}
				}
				toastr.error(errorMessage);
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
		}
	);

// Object to handle the side modal for freshrelease projects
var FrProjectHelperObject = ProtoClass.create(
		{		
			initialize: function(options){
				this.projectList = [];
				this.channelsData = options.channelsData || [];
				this.eventNamespace = ".FS_FR_INTEGRATION";
				this.options = {
					FS_API_BASE_PATH: "/api/_/freshrelease/settings/",
					FR_API: {
						"fetchProjects": "fetch_projects",
						"suggestReporters": "suggest_reporters",
						"createFrProject": "create_fr_project",
						"linkFrProject": "link_fr_project",
						"fetchProjectTemplates": "list_project_templates",
						"fetchProject": "fetch_project"
					},
					FS_RESOURCE_ID: options.resourceId,
					FS_RESOURCE_TYPE: options.resourceType,
					MODAL_ID: options.modalId,
					ITEM_SUBJECT: jQuery('#side_panel_subject').val(),
					CURRENT_USER: options.currentUser,
					NO_RESULTS_ELEMENT: options.noResultsElement,
					DATE_FORMAT: options.dateFormat,
					TIME_ZONE: options.timezone,
					IS_ESM_CLOUD_TYPE_ACCOUNT: options.isEsmCloudTypeAccount,
					FR_DOMAIN: options.frAccountDomain,
					fr_entity_base_url: options.fr_entity_base_url,
					I18N: options.i18n,
					FR_EXISTED_ITEM_TEMPLATE: HBSUtils.getTemplate('freshrelease/fr_existed_item'),
					COLORS: {
						"Yet to start": "yetToStart",
						"Work in progress": "inProgress",
						"Completed": "completed",
						"In progress": "inProgress"
					},
					PROJECT_CATEGORIES: {
						business: 1,
						software: 0
					},
					IS_NEW_PAGE:options.isNewPage,
					PM_IFRAME_URL: options.pmIframeUrl,
					RENDER_NEW_PROJECT: options.renderNewProject,
					IS_EXISTING_PAGE: options.isExistingPage,
					ASSET_SUBJECT: options.itemSubject
				};
				this.projectCategory = this.options.PROJECT_CATEGORIES.business;
				this.detachEvents();
				this.bindEvents();
				if((this.options.RENDER_NEW_PROJECT || this.options.IS_NEW_PAGE) && !this.options.IS_EXISTING_PAGE)
					this.setUpNewProjectWrapper();
				if(!this.options.IS_NEW_PAGE)
					this.setUpExistingProjectWrapper();
			},

			detachEvents: function () {
				jQuery(document).off(this.eventNamespace);
			},
			// bindEvents handles the following:
			// 		switching tabs(new and exisitng) in the project side modal
			//		setting up the date picker elements
			// 		setting up the add desc link
			bindEvents: function () {
				var self = this;
				var bsModal = jQuery("#" + self.options.MODAL_ID);
				var displayChoices = bsModal.find("#wrapper_choice_container_" + self.options.MODAL_ID);
				var newProjectWrapper = bsModal.find("#new_project_wrapper");
				var existingProjectWrapper = bsModal.find("#existing_project_wrapper");
				displayChoices
					.off('change')
					.on('change', function (event) {
						if (displayChoices.find('input[name="show_wrapper_' + self.options.MODAL_ID + '"]:checked').val() == 'new') {
							existingProjectWrapper.toggleClass('hide', true);
				            newProjectWrapper.toggleClass('hide', false);
				        }
				        else {
				        	newProjectWrapper.toggleClass('hide', true);
				            existingProjectWrapper.toggleClass('hide', false);
				        }
			    	});
				
				newProjectWrapper.find('#add_desc_link_' + self.options.MODAL_ID)
				.off('click')
				.on('click', function (event) {
					jQuery(this).addClass('hide');
					newProjectWrapper.find('.desc-row').slideDown('slow', function(){
						newProjectWrapper.find('.desc-row').trigger('focus');
					});
				});

				newProjectWrapper.find('.type-option input[type="radio"]')
				.off('change')
				.on('change', function (event) {
					newProjectWrapper.find('.type-option').removeClass('active');
					jQuery(this).closest('.type-option').addClass('active');
					self.projectCategory = parseInt(jQuery("input[name='project_type_"+ self.options.MODAL_ID + "']:checked").val())
					self.projectCategoryChanged(newProjectWrapper);
				});

				var fromDateElement = newProjectWrapper.find('#date_range_from_' + self.options.MODAL_ID);
				var toDateElement = newProjectWrapper.find('#date_range_to_' + self.options.MODAL_ID);
				var fromDateContainer = newProjectWrapper.find('#date_options_from_' + self.options.MODAL_ID);
				var toDateContainer = newProjectWrapper.find('#date_options_to_ '+ self.options.MODAL_ID);

				fromDateElement.add(toDateElement)
				.datepicker({
					dateFormat: window.getDateFormat('form_datepicker'),
					beforeShow: function(el, obj) {
						obj && jQuery('#' + obj['id']).addClass('input-active');
					},
					onSelect: function (dateText, inst) {
						if(inst.id === 'date_range_from_' + self.options.MODAL_ID) {
							setTimeout(function () {
								toDateElement.datepicker('option', 'minDate', fromDateElement.val());
								toDateElement.datepicker('show');
							}, 0);
						}
					},
					onClose: function(date, obj) {
						obj && jQuery('#' + obj['id']).removeClass('input-active');
					}
				});

				var date = moment().utcOffset(self.options.TIME_ZONE); // default start date
				fromDateElement.datepicker('setDate', date.format(self.options.DATE_FORMAT));

				date.add(10, 'days'); // default end date is 10 days from default start date
				toDateElement.datepicker('setDate', date.format(self.options.DATE_FORMAT)); // date is modified inplace

				toDateElement.datepicker('option', 'minDate', fromDateElement.val());
				
				fromDateContainer.add(toDateContainer)
				.off('click', '.ficon-calendar')
				.on('click', '.ficon-calendar', function () {
					jQuery(this).prev('input').datepicker('show');
				});

				jQuery(document).on('shown.bs.modal', '#' + self.options.MODAL_ID , function (e) {
					jQuery('#' + self.options.MODAL_ID + '-submit').removeAttr('data-submit');
				 });

				jQuery(document)
					.off('click.frProject', '#' + self.options.MODAL_ID + '-submit')
					.on('click.frProject', '#' + self.options.MODAL_ID + '-submit', function(event){
						event.preventDefault();
						var selectedForm = displayChoices.find('input[name="show_wrapper_' + self.options.MODAL_ID + '"]:checked').val();
						if((selectedForm == "new" || selectedForm==undefined) && !self.options.IS_EXISTING_PAGE){      // undefined for full project submit
							self.handleNewProjectSubmit();
						}
						else {
							self.handleExistingProjectSubmit();
						}
					});
				jQuery("#toggle-note-visibility_for_project #toggle_note_dropdown_list li")
					.off('click')
					.on('click', function (e) {
						var ele = jQuery(e.target).hasClass("toggle_note_option") ? jQuery(e.target) : jQuery(e.target).closest("li");
						var noteStatusVal = ele.data("filter") === "private";
						jQuery("#toggle_note_value_for_project").prop("checked", noteStatusVal).trigger("change");
					});
				jQuery('#toggle-note-visibility_for_project input[type=checkbox]').on('change', function (ev) {
					var currentElement = jQuery(this);
					var note_dropdown = jQuery(".note_dropdown_for_project");
					var projectDropdown = jQuery("#note_vis_dropdown_for_project");
					var noteIconContainer = projectDropdown.find(".note-icon-container");
					var ele;
					var iconName = 'ficon-unlock-2';
					if (currentElement.is(':checked')) {
						ele = jQuery("#toggle_note_private_for_project");
						currentElement.val(0);
						iconName = 'ficon-private';
						noteIconContainer.addClass('limited')
					} else {
						ele = jQuery("#toggle_note_public_for_project");
						currentElement.val(1);
						noteIconContainer.removeClass('limited')
					}
					note_dropdown.find("li,li a").removeClass("active");
					ele.addClass("active").find("a").addClass("active");
					projectDropdown.find(".project-visibility-label").text(ele.find(".note_type").text());//Updates the selected text
					projectDropdown.find(".note-icon-container i").removeClass("ficon-private ficon-unlock-2").addClass(iconName);//Updates the selected icon
					jQuery("#toggle_note_value_hidden_for_project").val(currentElement.val());
					var noteDescription = ele.find('.note_desc').text();
					jQuery(".project-visibility-info").attr('title', noteDescription);
				});

				// template change event
				var templateElement = newProjectWrapper.find('#project_template_' + self.options.MODAL_ID);
				var templateInfo = newProjectWrapper.find('.project-template-info');
				var exploreTemplate = newProjectWrapper.find('.explore-project-template');
				var businessDescription = newProjectWrapper.find('.description-business');
				var projectTypeBusiness = newProjectWrapper.find('.project-type-business');
				var softwareDescription = newProjectWrapper.find('.description-software');
				var projectTypeSoftware = newProjectWrapper.find('.project-type-software');
				var inviteMembersText = newProjectWrapper.find('.invite-members');
				var inviteAdditionalMembersText = newProjectWrapper.find('.invite-additional-members');
				var projectTypeBoth = newProjectWrapper.find('.project-type-both');

				templateElement.on("change" + self.eventNamespace, function () {
					var selectedTemplate = templateElement.select2('data');
					var templateId = selectedTemplate.id;
					if (templateId) {
						var projectDetails = selectedTemplate.project;
						var isBusinessCategory = projectDetails.project_category === 1;
						exploreTemplate.data("templateKey", projectDetails.key);
						templateInfo.removeClass('hide');
						projectTypeBoth.addClass('hide');
						inviteMembersText.addClass('hide');
						inviteAdditionalMembersText.removeClass('hide');
						projectTypeBusiness[isBusinessCategory ? 'removeClass' : 'addClass']('hide');
						businessDescription[isBusinessCategory ? 'removeClass' : 'addClass']('hide');

						projectTypeSoftware[!isBusinessCategory ? 'removeClass' : 'addClass']('hide');
						softwareDescription[!isBusinessCategory ? 'removeClass' : 'addClass']('hide');
						self.projectCategory = projectDetails.project_category;
					} else {
						templateInfo.addClass('hide');
						projectTypeBusiness.addClass('hide');
						projectTypeSoftware.addClass('hide');
						businessDescription.addClass('hide');
						softwareDescription.addClass('hide');
						projectTypeBoth.removeClass('hide');
						inviteMembersText.removeClass('hide');
						inviteAdditionalMembersText.addClass('hide');
						self.projectCategory = parseInt(jQuery("input[name='project_type_"+ self.options.MODAL_ID + "']:checked").val());
					}
					self.projectCategoryChanged(newProjectWrapper);
				});
				exploreTemplate.on("click" + self.eventNamespace, function () {
					var templateKey = exploreTemplate.data("templateKey");
					if (templateKey) {
						window.open(self.options.FR_DOMAIN + 'ws/' + templateKey, '_blank');
					}
				});

				// channels events
				var collabOnSlackElement = newProjectWrapper.find('input[name="collab_on_slack"]');
				var channelsSectionElement = newProjectWrapper.find('.channels-section');
				var projectNameElement = newProjectWrapper.find('#project_name_' + self.options.MODAL_ID);
				var channelTypeElement = newProjectWrapper.find('input[name="channel_type"]');
				var newChannelElement = newProjectWrapper.find('input[name="new_channel"]');
				var newChannelContainer = newProjectWrapper.find('#new-channel');
				var existingChannelContainer = newProjectWrapper.find('#existing-channel');
				var existingChannelElement = newProjectWrapper.find('input[name="existing_channel"]');

				projectNameElement.off('change').on('change', function() {
					var projectName = jQuery(this).val();
					// NOTE: slack channel name should only contain lowercase letters, numbers, hyphens, underscores and max length is 70 characters
					// using \W or [^a-z0-9_-] regex won't work here for non english languages like chinese etc.,
					var channelName = projectName.trim()
						.toLowerCase()
						.replace(/\s+/g, '-')
						.replace(/[~`!’@#$%^&*()+={}|\[\];:'"<>.,\/\\?]/g, '')
						.substring(0, 70);
					newChannelElement.val(channelName);
				});

				channelTypeElement.off('change').on('change', function() {
					var isNewChannel = jQuery(this).val() === 'new';
					newChannelContainer[isNewChannel ? "show" : "hide"]();
					existingChannelContainer[isNewChannel ? "hide" : "show"]();
				});

				collabOnSlackElement.off('change').on("change", function(){
					channelsSectionElement[this.checked ? "removeClass" : "addClass"]("hide");
				});

				existingChannelElement.select2({
					dropdownCssClass: "slack-channels-list",
					placeholder: self.options.I18N.searchSlackChannel,
					data: self.channelsData,
					formatResult: function (state) {
						var channelName = "<b>" + state.text + "</b><br><span class='channel-type ml20'>";
						if (state.channel_type === "PUBLIC") {
							return "<span class='public-channel mr8 ml2'>#</span>" + channelName + self.options.I18N.publicSlackChannel + "</span>";
						} else {
							return "<span class='ficon-private mr8'></span>" + channelName + self.options.I18N.privateSlackChannel + "</span>";
						}
					}
				});
			},

			setUpNewProjectWrapper: function(){
				var self = this;
				var bsModal = jQuery('#' + self.options.MODAL_ID);
				var newProjectWrapper = bsModal.find("#new_project_wrapper");
				var projectTemplateScope = (self.options.CURRENT_USER.business || self.options.IS_ESM_CLOUD_TYPE_ACCOUNT) ? 'business_templates' : 'templates';

				var templateElement = newProjectWrapper.find('#project_template_' + self.options.MODAL_ID);
				var ownerElement = newProjectWrapper.find('#project_owner_' + self.options.MODAL_ID);
				var inviteMembers = newProjectWrapper.find('#invite_members_' + self.options.MODAL_ID);
				var projectElement = newProjectWrapper.find('#project_name_' + self.options.MODAL_ID);
				var descElement = newProjectWrapper.find('#project_description_html_' + self.options.MODAL_ID);
				templateElement.select2(self.getProjectTemplates("fetchProjectTemplates", projectTemplateScope));
				ownerElement.select2(self.getSuggestions("suggestReporters", "owner", false));
				inviteMembers.select2(self.getSuggestions("suggestReporters", "members", true));
				
				// set defalult values
				if (self.options.IS_NEW_PAGE == false)
					projectElement.val(DOMPurify.sanitize(self.options.ITEM_SUBJECT)).change();
				descElement.val('');
				var currentUser = self.options.CURRENT_USER;
				ownerElement.select2('data',{
					id: currentUser.email,
					text: currentUser.name + ' ' + self.options.I18N.you,
					business: currentUser.business
				});
			},

			getProjectTemplates: function(apiPath, scope) {
				var self = this;
				return {
					formatAjaxError: function () {
						return self.options.I18N.unableToLoadData;
					},
					triggerChange: true,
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

			projectCategoryChanged: function(newProjectWrapper) {
				var self = this;
				var isSoftwareProject = (self.projectCategory === self.options.PROJECT_CATEGORIES.software)
				if (isSoftwareProject) {
					var ownerElement = newProjectWrapper.find('#project_owner_' + self.options.MODAL_ID);
					var ownerValue = ownerElement.select2('data');
					if (ownerValue && ownerValue.business) {
						ownerElement.select2('data', null);
					}
					var inviteMembers = newProjectWrapper.find('#invite_members_' + self.options.MODAL_ID);
					var newSelections = []
					inviteMembers.select2('data').forEach(function(user) {
						if (!user.business) {
							newSelections.push(user);
						}
					});
					inviteMembers.select2('data', newSelections);
				}
			},

			getUserParams: function(userApi, scope, isMultiple){
				var self = this;
				return {
					multiple: isMultiple || false,
					closeOnSelect: !isMultiple,
					formatAjaxError: function(jqXHR, textStatus, errorThrown){
						return self.options.I18N.unableToLoadData;
					},
					ajax: {
				        url: self.options.FS_API_BASE_PATH + self.options.FR_API[userApi],
				        contentType: 'application/json',
				        quietMillis: 250,
				        data: function (term, page) {
				            return {
				                placeholder: {
				                	query: term,
				                	scope: scope
				                }
				            };
				        },
				        results: function (data, page) {
				            var selectData = jQuery.map(data.body.users, function(user){
									if(self.options.CURRENT_USER.email === user.email){
					            		user.name = user.name + ' ' + self.options.I18N.you;
					            	}
				            		return {id: user.email, text: user.name, email: user.email}
				            	});
				            return {results: selectData};
				        },
					}
				};
			},

			getSuggestions: function(userApi, field, isMultiple){
				var self = this;
				return {
					multiple: isMultiple || false,
					closeOnSelect: !isMultiple,
					formatAjaxError: function(jqXHR, textStatus, errorThrown){
						return self.options.I18N.unableToLoadData;
					},
					ajax: {
				        url: self.options.FS_API_BASE_PATH + self.options.FR_API[userApi],
				        contentType: 'application/json',
				        quietMillis: 250,
				        data: function (term, page) {
										var isSoftwareProject = (self.projectCategory === self.options.PROJECT_CATEGORIES.software);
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
									var selectData = jQuery.map(data.users, function(user) {
										if(self.options.CURRENT_USER.email === user.email){
												user.name = user.name + ' ' + self.options.I18N.you;
										}
										return { id: user.email, text: user.name, email: user.email, business: user.business }
									});
				          return {results: selectData};
				        },
					}
				};
			},


			handleNewProjectSubmit: function(){
				var self = this;
				var bsModal = jQuery('#' + self.options.MODAL_ID);
				var newProjectWrapper = bsModal.find("#new_project_wrapper");
				var submitButton = jQuery('#' + self.options.MODAL_ID + '-submit');
				var frDateFormatString = "YYYY-MM-DD HH:mm:ss";

				var projectData = {};
				var formData = newProjectWrapper.serializeObject();
				var invite_users = jQuery('#invite_members_' + self.options.MODAL_ID).select2('data');

				projectData.name = DOMPurify.sanitize(formData.name);
				projectData.owner_email = formData.owner_email;
				projectData.public_workspace = jQuery('#toggle_note_value_for_project').val();
				projectData.project_category = formData['project_type_' + self.options.MODAL_ID];
				projectData.start_date = moment(formData.start_date, self.options.DATE_FORMAT).utcOffset(self.options.TIME_ZONE).format(frDateFormatString);
				projectData.end_date = moment(formData.end_date, self.options.DATE_FORMAT).utcOffset(self.options.TIME_ZONE).format(frDateFormatString);
				projectData.description = jQuery('<div>').text(formData.description).html();
				projectData.user_emails = [];

				var templateId = formData.template_project_id;
				if (templateId) {
					projectData.template_project_id = templateId;
				}

				jQuery.each(invite_users, function () {
					projectData.user_emails.push({"email": this.email});
				});

				// collaboration details
				if (formData.collab_on_slack === 'on') {
					var collaboration_group = { realm: "slack" };
					if (formData.channel_type === 'new') {
						collaboration_group["realm_channel_name"] = formData.new_channel;
						collaboration_group["type"] = "PRIVATE";
						projectData.collaboration_group = collaboration_group;
					} else if(formData.channel_type === 'link' && formData.existing_channel) {
						collaboration_group["realm_channel_id"] = formData.existing_channel;
						projectData.collaboration_group = collaboration_group;
					}
				}

				if (newProjectWrapper.valid()) {
					submitButton.addClass("disabled");
					var url = self.options.FS_API_BASE_PATH + self.options.FR_API.createFrProject;
					var type = 'POST';
					var headers = {};
					var data = self.prepareData(projectData);
					self.genericAjaxHandler(url, type, ItilUtil.jsonStringifyWrapper(data), headers).then(
						function (response) {
							submitButton.removeClass("disabled");	
							var project = response.body.project
							if (self.options.IS_NEW_PAGE == false) {
								bsModal.modal('hide');
							}
						    self.showLoaderForProjectCreation();
							self.scheduleProjectReadyPoll(project, self, 0);
						},
						function (error) {
							self.handleError(error, true);
							submitButton.removeClass("disabled");
						}
					);
				}
			},

			showLoaderForProjectCreation: function(){
    			jQuery('#body-container').prepend('<div class="fs-animation project-creation" id="project-creation-loader"></div>');
				jQuery('#Pagearea').css('display', 'none');
			},

			scheduleProjectReadyPoll: function(project, self, fetchCount){
				setTimeout(function(){ self.isProjectReady(project, self, fetchCount) }, 5000);
			},

			isProjectReady: function(project, self, fetchCount){
				var url = self.options.FS_API_BASE_PATH + self.options.FR_API.fetchProject;
				var isActive = 'Active';
					self.genericAjaxHandler(url, 'GET', { placeholder: { id: project.id } }, {})
						.then(function(data){
							if(data.body.project.state === isActive && self.options.IS_NEW_PAGE === true) {
								toastr.success(self.options.I18N.projectCreated);
								location.href = self.options.fr_entity_base_url + project.key;
							} else if(data.body.project.state === isActive && self.options.IS_NEW_PAGE === false) {
								toastr.success(self.options.I18N.projectAssociated);
								location.reload();
							} else if (fetchCount === 50) {
								var loader = document.getElementById("project-creation-loader");
								loader.parentNode.removeChild(loader);
								jQuery('#Pagearea').css('display', 'block');
								toastr.error(I18n.t("js_translations.freshrelease.please_try_again_project_create"));
							} else {
								self.scheduleProjectReadyPoll(project, self, ++fetchCount);
							}
						});
			},

			prepareData: function(projectData){
				if(this.options.IS_NEW_PAGE == false)
					 return {
						remote_resource_id: this.options.FS_RESOURCE_ID,
						remote_resource_type: this.options.FS_RESOURCE_TYPE,
						meta: {
							subject: this.options.ITEM_SUBJECT
						},
						project: projectData
					};
				else
					return {
						no_association: true,
						project: projectData
					};
			},

			setUpExistingProjectWrapper: function(){
				var self = this;
				var bsModal = jQuery('#' + self.options.MODAL_ID);
				var existingProjectWrapper = bsModal.find("#existing_project_wrapper");
				var searchBox = existingProjectWrapper.find("#existing_project_name_" + self.options.MODAL_ID);
				var clearIcon = existingProjectWrapper.find("#search_clear_" + self.options.MODAL_ID);
				var errorMessageContainer = existingProjectWrapper.find('.validation-error-container');

				self.populateProjects("", false);

				existingProjectWrapper
					.off('change', 'input[type="radio"][name="selected_project_' + self.options.MODAL_ID + '"]')
					.on('change', 'input[type="radio"][name="selected_project_' + self.options.MODAL_ID + '"]', function (event) {
						if (!errorMessageContainer.hasClass('hide')) {
							errorMessageContainer.toggleClass('hide', true);
						}
						existingProjectWrapper.find('input[type="radio"][name="selected_project_' + self.options.MODAL_ID + '"]:checked').parents('li').addClass('selected');
						existingProjectWrapper.find('input[type="radio"][name="selected_project_' + self.options.MODAL_ID + '"]:not(:checked)').parents('li').removeClass('selected');
					});

				searchBox
					.off('keyup')
					.on('keyup', _.debounce(function (event) {
						event.preventDefault();
						var term = event.target.value;
						self.populateProjects(term, false);
						self.toggleClearIcon(searchBox, clearIcon);
					}, 750));

				// Also bind to input event for immediate feedback
				searchBox.off('input').on('input', function(event){
					self.toggleClearIcon(searchBox, clearIcon);
				});

				// Clear icon click handler
				clearIcon
					.off('click')
					.on('click', function() {
						searchBox.val('');
						self.populateProjects("", false);
						self.toggleClearIcon(searchBox, clearIcon);
					});

				// Initial state
				self.toggleClearIcon(searchBox, clearIcon);
			},

			toggleClearIcon: function(searchBox, clearIcon) {
				var hasValue = searchBox.val().trim().length > 0;
				if (hasValue) {
					clearIcon.removeClass('hide');
				} else {
					clearIcon.addClass('hide');
				}
			},

			showProjectsList: function (projectList, queryTerm, projectListContainer) {
				var self = this;
				var items_html = '';
				projectListContainer.empty();
				var itemInputName = 'selected_project_' + self.options.MODAL_ID;

				jQuery.each(projectList, function (index, project) {
					var overdue = self.getOverdueDays(project.end_date);
					var overdue_text = (overdue > 0 && project.status && project.status !== "Completed") ? I18n.t("js_translations.freshrelease.overdue_by", {n: overdue}) : false;
					var items_data = {
						item_id: project.id,
						item_input_name: itemInputName,
						item_url: self.options.fr_entity_base_url + project.key,
						item_title: project.name.trim(),
						item_status: project.status || false,
						status_class: project.status ? self.options.COLORS[project.status] : "",
						item_due_text: overdue_text,
						activity_key: project.key.trim(),
						activity_name: project.name.trim()
					};
					items_html += self.options.FR_EXISTED_ITEM_TEMPLATE(items_data);
				});
				projectListContainer.append(items_html);
				if (projectList.length === 0) {
					var resultsText = queryTerm === "" ? self.options.I18N.noResultsFound : (self.options.I18N.noResultsFoundFor + '<b>' + ' ' + _.escape(queryTerm) + '</b>');
					var items_data = {
						image_tag: self.options.NO_RESULTS_ELEMENT,
						search_term: resultsText
					};
					projectListContainer.append(self.options.FR_EXISTED_ITEM_TEMPLATE(items_data));
				}
			},

			populateProjects: function (queryTerm) {
				var self = this;
				var bsModal = jQuery('#' + self.options.MODAL_ID);
				var existingProjectWrapper = bsModal.find("#existing_project_wrapper");
				var projectListContainer = existingProjectWrapper.find("#project_list_" + self.options.MODAL_ID);
				var url = self.options.FS_API_BASE_PATH + self.options.FR_API.fetchProjects;
				var type = 'GET';

				var params = {
					sort: "created_at",
					sort_type: "desc",
					per_page: queryTerm ? 30 : 10,
					q: queryTerm
				};
				var data = {query_params: params};

				// to filter only Non Completed Projects...Open: 1, In progress: 2 Completed: 3
				if (!queryTerm) {
					data["setting"] = {
						"query_hash": [
							{
								"condition": "project_configuration.status_id",
								"operator": "is_not",
								"value": "3"
							}
						]
					}
				}
				var headers = {};
				projectListContainer.html('<div class="sloading loading-small loading-block"></div>');
				self.genericAjaxHandler(url, type, data, headers)
					.then(
						function (response) {
							self.projectList = response.body.projects;
							self.showProjectsList(self.projectList, queryTerm, projectListContainer);
						},
						function (error) {
							projectListContainer.empty();
						}
					);
			},

			getOverdueDays: function (endDate) {
				var self = this;
				if (!endDate) return -1;
				var dateFormat = "YYYY-MM-DD";
				var today = moment().utcOffset(self.options.TIME_ZONE).format(dateFormat);
				endDate = moment(endDate).utcOffset(self.options.TIME_ZONE).format(dateFormat);
				return moment(today).diff(endDate, 'days');
			},

			handleExistingProjectSubmit: function () {
				var self = this;
				var bsModal = jQuery('#' + self.options.MODAL_ID);
				var existingProjectWrapper = bsModal.find("#existing_project_wrapper");
				var submitButton = jQuery('#' + self.options.MODAL_ID + '-submit');
				if(self.options.IS_EXISTING_PAGE){
					self.options.ITEM_SUBJECT = self.options.ASSET_SUBJECT
				}
				var errorMessageContainer = existingProjectWrapper.find('.validation-error-container');
				var selectedProject = existingProjectWrapper.find('input[type="radio"][name="selected_project_' + self.options.MODAL_ID + '"]:checked');
				var activityData = {
					key: selectedProject.attr("data-activity-key"),
					name: selectedProject.attr("data-activity-name")
				}

				if (existingProjectWrapper.valid() && selectedProject.length == 1) {
					submitButton.addClass("disabled");
					var url = self.options.FS_API_BASE_PATH + self.options.FR_API.linkFrProject;
					var type = 'POST';
					var data = {
						remote_resource_id: self.options.FS_RESOURCE_ID,
						remote_resource_type: self.options.FS_RESOURCE_TYPE,
						meta: {
							subject: self.options.ITEM_SUBJECT
						},
						project: {
							id: selectedProject.val()
						},
						project_key: selectedProject.attr('data-project-key'),
						project_name: selectedProject.attr('data-project-name'),
						activity_data: activityData
					};
					var headers = {};
					self.genericAjaxHandler(url, type, ItilUtil.jsonStringifyWrapper(data), headers)
					.then(
						function(response){
							submitButton.removeClass("disabled");
							toastr.success(self.options.I18N.projectAssociated);
							bsModal.modal('hide');
							location.reload();
						},
						function(error){
							submitButton.removeClass("disabled");
							self.handleError(error, true);
						});
				} else {
					errorMessageContainer.toggleClass('hide', false);
				}
			},

			handleError: function(errorResponse, associationError) {
				var self = this;
				var errorMessage = associationError ? (self.options.IS_NEW_PAGE ? I18n.t("js_translations.freshrelease.please_try_again_project_create"): I18n.t("js_translations.freshrelease.please_try_again_project")) : I18n.t("js_translations.common.something_went_wrong");
				if(errorResponse.responseText){
					var responseText = JSON.parse(errorResponse.responseText);
					if(responseText && responseText.error && responseText.error[0]){
						var errorDetails = responseText.error[0];
						// adding a case statement here so that this can be built upon for other error responses also.
						switch(errorDetails.error_code){
							case 'duplicate_link':
								errorMessage = I18n.t("js_translations.freshrelease.project_already_associated");
								break;
							case 400:
								errorMessage = errorDetails.message;
								break;
							case 405:
								if(errorDetails.message === 'ModelExtensions::FdSubscription::SubscriptionExtension::RestrictedAccessError')
									errorMessage = I18n.t("js_translations.freshrelease.plan_expired");
								break;
							case null:
							case 422:
								// doing this check because error_code is null for duplicate project name and only message is available.
								if(errorDetails.message === 'Project name is already taken.')
									errorMessage = I18n.t("js_translations.freshrelease.project_name_taken");
								break;
						}
					}
				}
				toastr.error(errorMessage);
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

// Object to handle the following: 
// 		listing the lined projects and tasks in the association tab
//		displaying the side modal for project and task details
//		displaying the modal for dissociating projects and tasks
var FrAssociationTabHelperObject = ProtoClass.create(
		{		
			initialize: function(options){
				this.projectList = [];
				this.options = {
					FS_API_BASE_PATH: "/api/_/freshrelease/settings/",
					FR_API: {
						"fetchIssue": "fetch_issue",
						"fetchProjects": "fetch_projects",
						"fetchLinkedProjects": "fetch_linked_fr_projects",
						"fetchLinkedIssues": "linked_issues",
						"unlinkIssue": "unlink_issue",
						"unlinkProject": "unlink_fr_project"
					},
					FS_RESOURCE_ID: options.resourceId,
					FS_RESOURCE_TYPE: options.resourceType,
					MODAL_ID: options.modalId,
					CURRENT_USER: options.currentUser,
					FR_DOMAIN: options.frAccountDomain,
					fr_entity_base_url: options.fr_entity_base_url,
					FR_ENTITY_RO_MODAL_HBS_TEMPLATE: HBSUtils.getTemplate(options.frEntityROModalContentTemplatePath),
					FR_TASK_RO_MODAL_HBS_TEMPLATE: HBSUtils.getTemplate(options.frTaskROModalContentTemplatePath),
					ASSOCIATED_FR_ENTITY_HBS_TEMPLATE: HBSUtils.getTemplate(options.frAssociatedEntityTemplatePath),
					HAS_EDIT_PRIVILEGE: options.hasEditPrivilege,
					TIME_ZONE: options.timezone,
					IS_NEW_GEN_PM: options.isNewGenPm,
					I18N: options.i18n,
					COLORS: {
						"Yet to start": "yetToStart",
						"Work in progress": "inProgress",
						"Completed": "completed",
						"In progress": "inProgress"
					}
				};

				this.bindEvents();
				this.populateLinkedIssues();
				this.populateLinkedProjects();
			},

			bindEvents: function(){
				var self = this;

				jQuery(document).off('show.bs.modal', "#frentity-details").on('show.bs.modal', "#frentity-details", function (e) {
					if(self.options.IS_NEW_GEN_PM.toString() == "true") {
						e.preventDefault();
						var key = jQuery(event.target).data("frentity-key");
						var type = jQuery(event.target).data("frentity-type");
						var url = self.options.fr_entity_base_url + key.split('-')[0];
						if(type == "issue")
							url = url + '/tasks/' + key;
						location.href = url;
					} else {
						jQuery("#frentity-details .modal-body").html('<div class="sloading loading-small loading-block"></div>');
					}
		        });

				// binds the onclick event handler to the linked items listed in the association tab.
				// fr-entity could be a project or a task. the required api is called for the entity to fetch the detials.
				jQuery(document).off('click', '.association-title-container .frentity-summary').on('click', '.association-title-container .frentity-summary', function (event) {
					var frentityKey = jQuery(this).data("frentity-key");
					var frentityType = jQuery(this).data("frentity-type");
					var projectKey = frentityKey.split('-')[0];
					var dateDisplayFormat = window.getDateFormat('filter_format');

		           	var projectsUrl = self.options.FS_API_BASE_PATH + self.options.FR_API["fetchProjects"];
		           	var promiseIterable = [];

		           	promiseIterable.push(self.genericAjaxHandler(projectsUrl, "GET", {exclude_user_scope: true}, {}));

		           	if(frentityType == "issue"){
		           		var issueParams = {
			            	placeholder: {
								issueId: frentityKey,
								projectId: projectKey
							},
							exclude_user_scope: true
			           	};
		           		var issueUrl = self.options.FS_API_BASE_PATH + self.options.FR_API["fetchIssue"];
		           		promiseIterable.push(self.genericAjaxHandler(issueUrl, "GET", issueParams, {}));
		           	}

					Promise.all(promiseIterable).then(function(results){

							var projectUsers = results[0].body.users;
							var project = _.find(results[0].body.projects, function(project){
									return project.key == projectKey;
								});

							var entity = {};

							if(frentityType == "project" && project) {

								_.find(projectUsers, function(user) {
									if(user.id == project.owner_id) {
										entity.assigneeValue = ( user.name.charAt(0).toUpperCase() + user.name.slice(1) );
										return true;
									}
								});

								if(!project.start_date) {
									entity.startDate = "-";
								} else {
									entity.startDate = moment(project.start_date).utcOffset(self.options.TIME_ZONE).format(dateDisplayFormat);
								}

								if(!project.end_date) {
									entity.endDate = "-";
								} else {
									entity.endDate = moment(project.end_date).utcOffset(self.options.TIME_ZONE).format(dateDisplayFormat);
								}

								entity.description = project.description ? jQuery('<div>').html(project.description.replace(/<[^>]+>/g, '')).text() : "";
								entity.createdAt = project.created_at ? moment(project.created_at).utcOffset(self.options.TIME_ZONE).format(dateDisplayFormat) : "-";
								entity.priority = project.priority ? ( project.priority.charAt(0).toUpperCase() + project.priority.slice(1) ) : "-";
								entity.overdue = self.getOverdueDays(project.end_date);
								entity.status = project.status;
								entity.statusCategory = project.status
								entity.idText = project.name;
								entity.link = self.options.fr_entity_base_url + projectKey;
							}

							if(frentityType == "issue" && results[1]) {
								var issue = results[1].body.issue;
								var issueUsers = results[1].body.users;
								
								_.find(issueUsers, function(user) {
									if(user.id == issue.reporter_id) {
										entity.reporterValue = user.name;
										return true;
									}
								});

								if(issue.owner_id != null) {
									_.find(issueUsers, function(user) {
										if(user.id == issue.owner_id) {
											entity.assigneeValue = user.name;
											return true;
										}
									});
								}
								else {
									entity.assigneeValue = "-";
								}

								if(!issue.start_date) {
									entity.startDate = "-";
								} else {
									entity.startDate = moment(issue.start_date).utcOffset(self.options.TIME_ZONE).format(dateDisplayFormat);
								}
								
								if(!issue.due_by) {
									entity.endDate = "-";
								} else {
									entity.endDate = moment(issue.due_by).utcOffset(self.options.TIME_ZONE).format(dateDisplayFormat);
								}

								entity.createdAt = moment(issue.created_at).format(dateDisplayFormat);
								entity.description = issue.description ? jQuery('<div>').html(issue.description.replace(/<[^>]+>/g, '')).text() : "";
								entity.projectName = project.name;
								entity.issueType = issue.issue_type;
								entity.idText = issue.title;
								entity.priority = issue.priority ? ( issue.priority.charAt(0).toUpperCase() + issue.priority.slice(1) ) : "-";
								entity.overdue = self.getOverdueDays(issue.due_by);
								entity.statusCategory = issue.status_category;
								entity.status = issue.status;
								entity.link = self.options.fr_entity_base_url + projectKey + '/tasks/' + frentityKey;
							}

							var roModalOptions = {
								entity: entity,
								showDesc: entity.description ? true : false,
								statusClass: entity.statusCategory ? self.options.COLORS[entity.statusCategory] : "",
								showStatus: entity.status ? true : false,
								showOverdue: (entity.overdue >= 1 && entity.statusCategory != "Completed"),
								showOwner: !(entity.assigneeValue == "-"),
								entityIsIssue: (frentityType == "issue")
							}

							if(frentityType == "issue") {
								jQuery("#frentity-details .modal-body").html(self.options.FR_TASK_RO_MODAL_HBS_TEMPLATE(roModalOptions));
							}
							else {
								jQuery("#frentity-details .modal-body").html(self.options.FR_ENTITY_RO_MODAL_HBS_TEMPLATE(roModalOptions));
							}

						}).catch(function(error){
							jQuery("#frentity-details .modal-body").empty();
							jQuery("#frentity-details").modal('hide');
							self.handleError(error);
						});
	        	});

			 	jQuery(document)
			 	.off('click', '.association-title-container .frentity-unlink')
			 	.on('click', '.association-title-container .frentity-unlink', function (event) {
			 		event.preventDefault();
			 		var unlinkItem = jQuery(event.target);

			 		var entityKey = unlinkItem.attr("data-frentity-key");
			 		var entityId = unlinkItem.attr("data-frentity-id");
			 		var entityType = unlinkItem.attr("data-frentity-type");
			 		var entityName = unlinkItem.attr("data-frentity-summary");
			 		entityName = entityName.replace(/</g,' ').replace(/>/g,' '); // for security reasons

			 		var activityData = { key: entityKey, name: entityName }

					// TODO [CLEANUP_CLASSIC_UI]: Remove width from the modal config below
			 		ItilUtil.createConfirmModal({
                        width: '400px',
                        classes: 'fr-confirm-modal modal-small',
						title: entityType === "issue" ? I18n.t("js_translations.freshrelease.dissociate_task") : I18n.t("js_translations.freshrelease.dissociate_project"),
						close_label: I18n.t("js_translations.freshrelease.dissociate_cancel"),
                        submit_label: I18n.t('js_translations.freshrelease.dissociate'),
                        content: '<div class="pb5">' + I18n.t('js_translations.freshrelease.about_to_dissociate') + '</div>' +
							'<div class="pb20"><b>' + entityName + '</b></div>' +
							'<div class="pb5">' + I18n.t('js_translations.freshrelease.dissociate_confirm_msg') + '</div>',
                        confirmCallback: function() {
							var frProjectKey = entityKey.split('-')[0];
						
					       	var unlinkUrl;
					       	var unlinkParams;

					       	if(entityType == "issue"){
					       		unlinkUrl = self.options.FS_API_BASE_PATH + self.options.FR_API["unlinkIssue"];
					       		unlinkParams = ItilUtil.jsonStringifyWrapper({
						        	placeholder: {
										resourceId: self.options.FS_RESOURCE_ID,
										resourceType: self.options.FS_RESOURCE_TYPE,
										projectId: frProjectKey
									},
									issue_id: entityKey,
									activity_data: activityData
						       	});
					       	}
					       	else if (entityType == "project"){
					       		unlinkUrl = self.options.FS_API_BASE_PATH + self.options.FR_API["unlinkProject"];
					       		unlinkParams = ItilUtil.jsonStringifyWrapper({
									"remote_resource_id": self.options.FS_RESOURCE_ID,
									"remote_resource_type": self.options.FS_RESOURCE_TYPE,
									"project_id": entityId,
									"project_key": entityKey,
									"activity_data": activityData
					       		});
					       	}

							self.genericAjaxHandler(unlinkUrl, "POST", unlinkParams, {}).then(
								function(responseData) {
									if(entityType == "issue")
										toastr.success(self.options.I18N.taskDissociated);
									else
										toastr.success(self.options.I18N.projectDissociated);
									location.reload();
								},
								function(errorResponse) {
					            	self.handleError(errorResponse);
					            }
							);
						}
                    });
			 	});

			 	//this is the handler to show the linked freshrelease items in other associated TCPR items.
				jQuery("#associations-container").off(".linked-fr-issue");
				jQuery("#associations-container").on('click.linked-fr-issue', '.fr-issue-expand', function() {
					var currentElement = jQuery(this);
					if(currentElement.attr('isLoaded') != "true") {
						currentElement.find('.arrow-icon').toggleClass('collapsed');
						var itemId = currentElement.data('itemId');
						var itemType = currentElement.data('itemType');
						var params = {
			            	placeholder: {
								resourceId: itemId,
								resourceType: itemType
							}
			           	};
			           	var linkedIssuesUrl = self.options.FS_API_BASE_PATH + self.options.FR_API["fetchLinkedIssues"];

			           	var promiseIterable = [];
			           	promiseIterable.push(self.genericAjaxHandler(linkedIssuesUrl, "GET", params, {}));

						Promise.all(promiseIterable).then(
							function(results) {
								currentElement.attr('isLoaded', true);
						    	var frIssues = results[0].body.issues;
						    	var	frEntity;
						    	var	frEntityElement;
						    	var itemUsers = {};
						    	var itemProjects = {};
						    	var frItemContainer = currentElement.parents("#linked-fr-issue-details-section").find("#linked-fr-issue-details");
						    	
						    	if(frIssues.length != 0) {	
						    		
						    		_.each(results[0].body.users, function(obj){
					        			itemUsers[obj.id] = obj.name;
					        		});

					        		_.each(results[0].body.projects, function(obj){
					        			itemProjects[obj.id] = obj.name;
					        		});

							    	for (var i = 0; i < frIssues.length; i++) {
							    		frEntity = frIssues[i];
							    		frEntity.ownerName = itemUsers[frEntity.owner_id];
							    		frEntity.projectName = itemProjects[frEntity.project_id];
							    		frEntityElement = self.getFRElement(frEntity, "issue", true, false);
							    		frItemContainer.append(frEntityElement);
							    	}
							    }
							}
							).catch(function(errorResponse) {
				            	self.handleError(errorResponse);
				            	currentElement.attr('isLoaded', false);
					        });
					}
					else {
						currentElement.find('.arrow-icon').toggleClass('collapsed');
						currentElement.parents(".association-title-container").find("#linked-fr-issue-details").toggleClass('hide');
					}
				});

				jQuery("#associations-container").off(".linked-fr-project");
				jQuery("#associations-container").on('click.linked-fr-project', '.fr-project-expand', function() {
					var currentElement = jQuery(this);
					var loadingStatus = currentElement.data('is-loaded');
					if(loadingStatus === "init" || loadingStatus === "false") {
						currentElement.data('is-loaded', 'loading');
						currentElement.find('.arrow-icon').toggleClass('collapsed');
						var itemId = currentElement.data('itemId');
						var itemType = currentElement.data('itemType');
						var params = {
			            	placeholder: {
								resourceId: itemId,
								resourceType: itemType
							}
			           	};

			           	var linkedProjectsUrl = self.options.FS_API_BASE_PATH + self.options.FR_API["fetchLinkedProjects"];

			           	var promiseIterable = [];
			           	promiseIterable.push(self.genericAjaxHandler(linkedProjectsUrl, "GET", params, {}));

						Promise.all(promiseIterable).then(
							function(results) {
								currentElement.data('is-loaded', 'true');
						    	var frProjects = results[0].body.projects;
						    	var	frEntity;
						    	var	frEntityElement;
						    	var itemUsers = {};
						    	var frItemContainer = currentElement.parents("#linked-fr-project-details-section").find("#linked-fr-project-details");

							    if(frProjects.length != 0) {

					        		_.each(results[0].body.users, function(obj){
					        			itemUsers[obj.id] = obj.name;
					        		});

							    	for (var i = 0; i < frProjects.length; i++) {
							    		frEntity = frProjects[i];
							    		frEntity.ownerName = itemUsers[frEntity.owner_id];

							    		frEntityElement = self.getFRElement(frEntity, "project", true, false);
							    		frItemContainer.append(frEntityElement);
							    	}
							    }
							}
							).catch(function(errorResponse) {
				            	self.handleError(errorResponse);
				            	currentElement.data('is-loaded', 'false');
					        });
					}
					else {
						currentElement.find('.arrow-icon').toggleClass('collapsed');
						currentElement.parents(".association-title-container").find("#linked-fr-project-details").toggleClass('hide');
					}
				});

			},

			populateLinkedIssues: function() {
		    	var self = this;
		    	var params = {
		        	placeholder: {
						resourceId: self.options.FS_RESOURCE_ID,
						resourceType: self.options.FS_RESOURCE_TYPE
					}
		       	};
		       	var url = self.options.FS_API_BASE_PATH + self.options.FR_API["fetchLinkedIssues"];
		       	self.genericAjaxHandler(url, "GET", params, {})
		       	.then(
		 			function(responseData) {
		        		var linkedIssues = responseData.body.issues;

						linkedIssues = _.sortBy(linkedIssues, function(issue){
							return new Date(issue.created_at);
						}).reverse();

				    	var linkedIssuesContainer = jQuery("#fritem-details-section");

				    	var itemUsers = {}, itemProjects = {};

		        		_.each(responseData.body.users, function(obj){
		        			itemUsers[obj.id] = obj.name;
		        		});

		        		_.each(responseData.body.projects, function(obj){
		        			itemProjects[obj.id] = obj.name;
		        		});

				    	if(linkedIssues.length) {
				    		var sectionTitle = '<div class="association-type">'+ self.options.I18N.freshreleaseTasks +'</div>';	
				    	}
				    	for (var i = 0; i < linkedIssues.length; i++) {
				    		var isHide = false;
				    		var issue = linkedIssues[i];
				    		issue.ownerName = itemUsers[issue.owner_id];
				    		issue.projectName = itemProjects[issue.project_id];
				    		if(self.options.FS_RESOURCE_TYPE == "Asset" && i > 4)
								isHide = true;
				    		var issueElement = self.getFRElement(issue, "issue", false,isHide);
				    		
							if(i == 0) {
				    			linkedIssuesContainer.append(sectionTitle);
				    		}
							linkedIssuesContainer.append(issueElement);
				    	}
		 			}
		 		);
		    },

			populateLinkedProjects: function() {
		    	var self = this;
		    	var params = {
		        	placeholder: {
						resourceId: self.options.FS_RESOURCE_ID,
						resourceType: self.options.FS_RESOURCE_TYPE
					}
		       	};
		       	var url = self.options.FS_API_BASE_PATH + self.options.FR_API["fetchLinkedProjects"];
		       	self.genericAjaxHandler(url, "GET", params, {})
		       	.then(
		 			function(responseData) {
		        		var linkedProjects = responseData.body.projects;

						linkedProjects = _.sortBy(linkedProjects, function(project){
							return new Date(project.created_at);
						}).reverse();

		        		var projectUsers = {};

		        		_.each(responseData.body.users, function(obj){
		        			projectUsers[obj.id] = obj.name;
		        		});

				    	var linkedProjectsContainer = jQuery("#fr-v2-linked-projects-section");

				    	if(linkedProjects.length) {
				    		var sectionTitle = '<div class="association-type">'+ self.options.I18N.freshreleaseProjects +'</div>';	
				    	}
				    	for (var i = 0; i < linkedProjects.length; i++) {
				    		var isHide = false;
				    		var linkedProject = linkedProjects[i];
				    		
				    		linkedProject.ownerName = projectUsers[linkedProject.owner_id];
				    		if(self.options.FS_RESOURCE_TYPE == "Asset" && i > 4)
				    			isHide = true;
				    		var linkedProjectElement = self.getFRElement(linkedProject, "project", false, isHide);
				    	
							if(i == 0) {
				    			linkedProjectsContainer.append(sectionTitle);
				    		}

				    		// possible project states - "Initializing", "Active", "Archived", "Deleted"
				    		if(!(linkedProject.state && linkedProject.state == "Deleted"))
								linkedProjectsContainer.append(linkedProjectElement);
				    	}
		 			}
		 		);
		    },

		    // getFRElement returns the projects and tasks as DOM elements to be displayed in association tab.
		    // these elements have rel="freshdialog" property which creates the modals for displaying their details.
		   	getFRElement: function(frEntity, type, dontShowDissociateButton, isHide) {
				var self = this;
				switch(type){
					case "project":
						frEntity.idTextField = "name";
						frEntity.overdue = self.getOverdueDays(frEntity.end_date);
						frEntity.statusClass = frEntity.status;
						break;
					case "issue":
						frEntity.idTextField = "title";
						frEntity.overdue = self.getOverdueDays(frEntity.due_by);
						frEntity.statusClass = frEntity.status_category;
						break;
				}
				var unlinkClass = dontShowDissociateButton ? " hide" : ( self.options.HAS_EDIT_PRIVILEGE ? " " : " hide" );
				var frEntitySummary = frEntity.key + " - " + frEntity[frEntity.idTextField];
				var frAssociatedEntityTemplateOptions = {
					unlinkClass: unlinkClass,
					key: frEntity.key,
					statusClass: self.options.COLORS[frEntity.statusClass],
					status: frEntity.status,
					idTextFieldValue: frEntity[frEntity.idTextField],
					issue_type: frEntity.issue_type,
					frEntitySummary: frEntitySummary,
					frEntityId: frEntity.id,
					issueEntity: (type == "issue"),
					ownerName: frEntity.ownerName ? ( frEntity.ownerName.charAt(0).toUpperCase() + frEntity.ownerName.slice(1) ) : "",
					projectName: frEntity.projectName,
					projectKey: frEntity.key.split('-')[0],
					showOverdue: (frEntity.overdue >= 1 && frEntity.statusClass != "Completed"),
					showStatus: frEntity.status ? true : false,
					deactivated: (type == "project" && frEntity.state && frEntity.state == "Archived") ? I18n.t("js_translations.deactivation.deactivated") : false, // in freshrelase deactivated projects are in the state 'Archived'
					overdue: I18n.t("js_translations.freshrelease.overdue_by", {n: frEntity.overdue}),
					isHide: isHide
				}
				return self.options.ASSOCIATED_FR_ENTITY_HBS_TEMPLATE(frAssociatedEntityTemplateOptions);
			},

			getOverdueDays: function(endDate){
				var self = this;
				if(!endDate) return -1;
				var dateFormat = "YYYY-MM-DD";
				var today = moment().utcOffset(self.options.TIME_ZONE).format(dateFormat);
				endDate = moment(endDate).utcOffset(self.options.TIME_ZONE).format(dateFormat);
				return moment(today).diff(endDate, 'days');
			},

			handleError: function(errorResponse) {
				var self = this;
				var errorMessage = self.options.I18N.somethingWentWrong;
				if(errorResponse.responseText){
					var responseText = JSON.parse(errorResponse.responseText);
					if(responseText && responseText.error && responseText.error[0]){
						switch(responseText.error[0].error_code){
							case 405:
								if(responseText.error[0].message == 'ModelExtensions::FdSubscription::SubscriptionExtension::RestrictedAccessError')
									errorMessage = I18n.t("js_translations.freshrelease.plan_expired");
								break;
							default:
								errorMessage = responseText.error[0].message;
						}
					}
				}
				toastr.error(errorMessage);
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
