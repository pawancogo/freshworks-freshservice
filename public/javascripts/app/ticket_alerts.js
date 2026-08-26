/**
 * Alerts List view in Ticket Details Tab
 * @param options - url, display_id, no_alert_msg, alert_error_msg
 */
window.ticketAlertsList = function (options) {
		var _self = this;
		this.options = options;
		this.alerts = [];
		this.recentIncidents = [];
		this.setConstants();

		this.initializeRender();
};

ticketAlertsList.prototype = {

		setConstants: function () {
        var timeByZone = this.options.current_time_in_zone;
				this.AMS_URL_PATH = {
						alerts: '/ams/alerts'
				}
		},

		initializeRender: function() {
			var filter = [{
				condition: 'incident_id',
				operator : 'is',
				value    : this.options.display_id
			}];
			var data = { 'filter': encodeURIComponent(ItilUtil.jsonStringifyWrapper(filter)) };
			var successCallBack = this.options.isServiceAwarenessEnabled ? this.getSARenderAlerts : this.renderAlerts;
			this.callAMS(this.AMS_URL_PATH.alerts, data, successCallBack, function (err) {
				this.showError(err);
			}.bind(this));
		},
		getSARenderAlerts: function(data) {
			var serviceIdsArr = data.alerts.filter(function(alert) {
				return alert.asset_id;
			}).map(function(alert) {
				return alert.asset_id;
			});
			var serviceIds = serviceIdsArr.join(',')
			if(serviceIds) {
				var params = 'ids='+serviceIdsArr.join(',');
				privateApiAjax({
					'url'      : this.options.url + '/services',
					'data'     : params,
					'success'  : this.renderAlerts.bind(this, data),
					'error'    : function (err) {
						this.showError(err);
					}.bind(this)
				})
			} else {
				this.renderAlerts(data);
			}
		},

		renderAlerts: function (data, servicesResponse) {
				var _self = this, alerts = data.alerts, alertsTab;

				if (data.alerts.length) {
						var timeByZone = this.options.current_time_in_zone;
						var $alertListCon = jQuery("#alerts-list-container");
						$alertListCon.html('');
						var capitalize = function(s){
																return s ? s[0].toUpperCase() + s.slice(1) : '';
														}
						var ALERT_STATES = {
							'open': 'js_translations.msp_dashboard.open',
							'resolved': 'js_translations.ticket_table_ui.friendly_status.resolved',
							'reopen': 'js_translations.ticket_table_ui.friendly_status.reopen'
						}
						var date_format = jQuery('html').data('dateFormat');
						date_format = DATE_FORMATS[date_format]['moment_date_with_week'];
						var dateFormatted = I18n.t('js_translations.common.moment_format', {
							date: date_format,
							time: (window.current_user_time_format.fs_time_format == '12h' ? 'h:mm A' : 'H:mm')
						});

						var alertsCount = alerts.length;
						if(alertsCount) {
							jQuery("#alertsCount").text(" ("+alertsCount+")").removeClass("hide");
						}
						this.alerts = alerts;
						this.services = (servicesResponse && servicesResponse.services) ? servicesResponse.services.reduce(function(resultObj, service) {
							resultObj[service.display_id] = service;
							return resultObj;
						}, {}) : {};
						alerts.forEach(function (alert) {
								var updated_date;
								if(window.hasUpdatedPlugins){
									updated_date = moment(alert.updated_at).utcOffset(timeByZone).format(dateFormatted);
								} else {
									updated_date = moment(alert.updated_at).zone(timeByZone).format(dateFormatted);
								}
								
								var isFreddyAlert = (_self.options.alertIntelligenceFeature && alert.incident_attached_by == 'freddy');
								var severity = alert.severity || '';
								severity = severity.toUpperCase() == 'OK' ? severity.toUpperCase() : capitalize(severity);
								var card_htm = '<div id="alert-'+alert.id+'" class="card">'
																+'<div class="card-content">'
																	+(isFreddyAlert ? ('<button class="alert-icon-remove" data-id="' + alert.id + '">'
																		+'<img src="/assets/csat/remove.svg"></i>'
																	+'</button>') : '')
																	+'<div class="alert-icon-td' + (isFreddyAlert ? '' : ' system-alert') + '">'
																		+'<div class="alert-icon-container">'
																			+'<i class="ficon-alert"></i>'
																		+'</div>'
																	+'</div>'
																	+'<div class="alert-info-td">'
																		+'<div class="alert-link">'
																				+'<a href="/a/alerts/' + alert.id + '" target="_blank" rel="noopener">'
																					+'<span>#Alert-'+ alert.id +' '+capitalize( ItilUtil.escapeSpecialChars(alert.subject || ''))+'</span>'
																				+'</a>'
																			+'</div>'
																		+'<div class="alert-status">'
																			+(_self.options.alertIntelligenceFeature ? (alert.incident_attached_by == 'freddy' ? '<div class="freddy-icon"></div>' : '<div class="author-name">' + I18n.t('js_translations.change_lifecycle.system') + '</div>') : '')
																			+'<div class="alert-time">'
																				+ I18n.t('js_translations.sandbox.modified')+' '+moment(alert.updated_at).fromNow()+' ('+updated_date+')'
																			+'</div>'
																			+ (_self.options.isServiceAwarenessEnabled ? _self.getServiceName(alert, _self.services) :'') 
																		+'</div>'
																	+'</div>'
																	+'<div class="alert-state-td">'
																		+'<div>'
																			+'<span class="alert-state-label">'+I18n.t('js_translations.default_field_labels.Severity') +'</span>'
																			+'<span class="alert-state-value"><span class="status-box '+ alert.severity +'"></span>'+ItilUtil.escapeSpecialChars(severity)+'</span>'
																		+'</div>'
																		+'<div>'
																			+'<span class="alert-state-label">'+I18n.t('js_translations.default_field_labels.Status') +'</span>'
																			+'<span class="alert-state-value">'+capitalize(I18n.t(ALERT_STATES[alert.state]))+'</span>'
																		+'</div>'
																	+'</div>'
																+'</div>'
															+'</div>';
										$alertListCon.append(card_htm);
						});
						if(this.options.alertIntelligenceFeature) {
							this.bindEvents();
						}
				} else {
						let err = { customMessage: this.options.no_alert_msg };
						this.showError(err);
				}
				alertsTab = jQuery('#alertsTab:visible');
				if(alertsTab.length) {
					alertsTab.html(I18n.t('js_translations.ticket_alerts.alerts') + (alerts.length ? (' (' + alerts.length + ')') : ''));
				}
		},

		getServiceName: function(alert, services) {
			var serviceObj = services[alert.asset_id];
			var serviceName = serviceObj && serviceObj.name;
			var linkHTML  = '<a class="service-name" href="/a/services/' + alert.asset_id + '" target="_blank" rel="noopener">'
												+'<span>'+ serviceName +'</span>'
											+'</a>'
			return '<div class="service-info ellipsis">'
								+ '<span class="separator">|</span>'
								+ (serviceName ? linkHTML : '--')
							+'</div>';
		},

		showError: function (err) {
				var msg = (err.customMessage) ? err.customMessage : this.options.alert_error_msg;
				jQuery("#alerts").html("<div class='no_data'>" + msg + "</div>");
		},

		callAMS: function (path, data, successCb, errorCb) {
				var _self = this;

				privateApiAjax({
						'url'      : this.options.url + path,
						'data'     : data,
						contentType: "application/json; charset=utf-8",
						'success'  : successCb.bind(_self),
						'error'    : errorCb.bind(_self)
				})
		},

		listExisitngIncidents: function(incidents, isRecent) {
			var templateObj = {};
			if(incidents.length) {
				var filteredIncidents = [];
				incidents.forEach(function(inc) {
					if(isRecent && !inc.display_id) {
						inc.display_id = inc.id;
					}
					inc.createdTime = moment(inc.created_at ,"YYYY-MM-DDTHH:mm:ssZ").fromNow();
					inc.dueByTime = moment(inc.due_by ,"YYYY-MM-DDTHH:mm:ssZ").fromNow();
					if(inc.display_id != this.options.display_id) {
						filteredIncidents.push(inc);
					}
				}.bind(this));
				templateObj = {
					incidentsList: filteredIncidents
				};
			}
			else {
				if(isRecent) {
					templateObj = {
						noIncidents: true
					};
				}
				else {
					templateObj = {
						noResults: true
					};
				}
			}
			jQuery('.existing-incident-container .incident-list').html(
				HBSUtils.getTemplate('tickets/alerts/alerts_list')(templateObj)
			);
		},

		openSideModal: function(selectedAlert, sidepanel) {
			var alertSideModal = jQuery('.associate-alerts')
			if(alertSideModal.length < 1) {
				jQuery('body').append(
					HBSUtils.getTemplate('tickets/alerts/associate_alerts')({
						subject: selectedAlert.subject
					})
				);
			}
			sidepanel.initialize('associate-alerts');
		},

		initializeGroupField: function() {
			jQuery('.group-field #group-id').select2({
				placeholder: I18n.t('js_translations.ticket_alerts.group_placeholder'),
				ajax: {
					url: '/api/_/groups/autocomplete',
					dataType: 'json',
					data: function (term) {
						return {
							q: term,
							qf: 'value'
						};
					},
					results: function (data) {
						var results = [];
						jQuery.each(data.groups, function(i, item){
							results.push({id: item.id, text: item.value});
						});
						return {
							results: results
						}		
					}
				}
			});
		},

		intializeTagsField: function() {
			var newTerm;
			jQuery('.tags-field #tags').select2({
				placeholder: I18n.t('js_translations.ticket_alerts.tags_placeholder'),
				minimumInputLength: 2,
				multiple: true,
				tags: true,
				allowClear: true,
				ajax: {
					url: '/search/autocomplete/tags',
					dataType: 'json',
					data: function (term) {
						newTerm = term;
						return {
							q: term,
							qf: 'value'
						};
					},
					results: function (data) {
						var tagData = [];
                        var newObj = {};
                        newObj.text = newTerm;
                        newObj.id = newTerm;
                        tagData.push(newObj);
                        jQuery.each(data.results, function(i, entry) {
                            entry.text = entry.value;
                            entry.id = entry.value;
                            tagData.push(entry);
                        });
						return {
							results: tagData
						}
					}
				},
				createSearchChoice: function(term, data) {
                    return term;
                }
			});
		},

		updateAlert: function(alertId, incidentId, incidentRefId, sidepanel, type) {
			var self = this;
			var payload = {
				alerts: {
					incident_id: incidentId,
					incident_ref_id: incidentRefId
				}
			};
			privateApiAjax({
				url: API_V2_PATH + '/ams/alerts/' + alertId + (type == 'attach' ? '/attach' : '/detach'),
				type: 'PUT',
				data: ItilUtil.jsonStringifyWrapper(payload),
				success: function(data) {
					ItilUtil.showToastr(I18n.t('js_translations.ticket_alerts.' + type +'_success'), 'success');
					sidepanel.destroy('associate-alerts');
					self.initializeRender();
				}
			});
		},

		getTicketFieldData: function(data, fieldName){
			return data.ticket_fields.find(field => {
				return field.name === fieldName;
			});
		},

		getTicketFieldChoice: function(data, fieldName) {
			var values = {results: []};
			ticket_field = this.getTicketFieldData(data, fieldName);
			values = ticket_field.choices.map(choice => ({
				id: choice['id'].toString(), 
				text: choice['value'] 
			}));
			return values;
		},

		createNewTicketPayload: function(alertId) {
			var formData = jQuery('#new-incident-form').serializeArray(), requestPayload = {};
			requestPayload.alert_ids = [ alertId];
			requestPayload.requester_id = current_user_id;
			formData.forEach(function(field) {
				var fieldName = field.name, fieldValue = field.value;
				if(fieldName !== 'redactor_image_field' && fieldName !== 'authenticity_token') {
					if(fieldName === 'priority' || fieldName === 'status' || fieldName === 'group_id') {
						fieldValue.length && (requestPayload[fieldName] = Number(fieldValue));
					}
					else if(fieldName === 'tags') {
						requestPayload[fieldName] = [];
						fieldValue.split(',').forEach(function(tagValue) {
							tagValue.length && requestPayload[fieldName].push(tagValue);
						})
					}
					else {
						requestPayload[fieldName] = fieldValue;
					}
				}
			});
			return requestPayload;
		},

		reattachIncident: function(self, sidepanel, selectedAlert) {
			self.openSideModal(selectedAlert, sidepanel);
			invokeRedactor('ticket-description', 'ticket');
			jQuery('.priority-field #priority').select2();
			privateApiAjax({
				url: '/api/_/ticket_form_fields',
				success: function(data) {
					var keys = Object.keys(data);
					if(keys.length) {
						var statusValues = self.getTicketFieldChoice(data, 'status');
						var statusFieldChoices = jQuery('.status-field #associateNewIncStatusChoices');
						statusFieldChoices.removeClass('hide').select2({
							data: statusValues
						});
						statusFieldChoices.val(keys[0]).trigger('change');
						var priorityValues = self.getTicketFieldChoice(data, 'priority');
						var priorityFieldChoices = jQuery('.priority-field #associateNewIncPriorityChoices');
						priorityFieldChoices.removeClass('hide').select2({
							data: priorityValues
						});
						priorityFieldChoices.val(keys[0]).trigger('change');
						jQuery('.status-field #associateNewIncStatusLabel').append(self.getTicketFieldData(data, 'status').label);
						jQuery('.priority-field #associateNewIncPriorityLabel').append(self.getTicketFieldData(data, 'priority').label)
					}
				}
			})
			self.initializeGroupField();
			self.intializeTagsField();
			jQuery('#new-incident-form').validate({
				errorPlacement: function(error, element) {
					var ele = jQuery(element);
					error.insertAfter(ele.hasClass('description') ? ele.parent() : ele);
				}
			});
			privateApiAjax({
				url: API_V2_PATH + '/search/tickets?query="source:14"&include=requester',
				type: 'GET',
				success: function(data) {
					self.recentIncidents = data.results;
					self.listExisitngIncidents(self.recentIncidents, true);
				}
			});
		},

		bindEvents: function() {
			var self = this;
			var selectedAlert, container = jQuery(document);
			var sidepanel = new sideModal();
			container.off('.alerts-association').on('click.alerts-association', '.alert-icon-remove', function() {
				var alertId = JSON.parse(jQuery(this).data('id'));
				for(var i=0; i<self.alerts.length; i++) {
					if(alertId == self.alerts[i].id) {
						selectedAlert = self.alerts[i];
						break;
					}
				}
				ItilUtil.createConfirmModal({
					title: I18n.t('js_translations.ticket_alerts.detach_alert_title'),
					content: I18n.t('js_translations.ticket_alerts.detach_alert_content'),
					submit_label: I18n.t('js_translations.ticket_alerts.associate_incident'),
					close_label: I18n.t('js_translations.ticket_alerts.detach_alert'),
					confirmCallback: function() {
						self.reattachIncident(self, sidepanel, selectedAlert);
					},
					cancelCallback: function() {
						self.updateAlert(selectedAlert.id, Number(self.options.display_id), Number(self.options.id), sidepanel, 'detach');
					},
					classes: 'detach-alert-modal modal-medium',
				});
				
			});
			container.on('click.alerts-association', '.associate-alerts .close-sideModal, #associate-alerts-cancel', function() {
				jQuery('.associate-alerts').addClass('hide');
			});
			container.on('keyup.alerts-association', '.search-container input', _.debounce(function() {
				var searchValue = jQuery(this).val();
				if(searchValue.length) {
					privateApiAjax({
						url: '/api/_/search/tickets_global_search?query="source:14"&search_term="' + searchValue + '"&include=requester',
						type: 'GET',
						success: function(data) {
							self.listExisitngIncidents(data);
						}
					});
				}
				else {
					self.listExisitngIncidents(self.recentIncidents, true);
				}
			}, 300));
			container.on('change.alerts-association', 'input[type="radio"][name="incident-type"]', function() {
				var exisitngContainer = jQuery('.existing-incident-container');
				var newContainer = jQuery('.new-incident-container');
				if(jQuery(this).val() == 'existing-incident') {
					exisitngContainer.removeClass('hide');
					newContainer.addClass('hide');
				}
				else {
					exisitngContainer.addClass('hide');
					newContainer.removeClass('hide');
				}
			});
			container.on('click.alerts-association', '#associate-alerts-submit', function() {
				if(jQuery('input[type="radio"][name="incident-type"]:checked').val() == 'existing-incident') {
					var selectedIncident = jQuery('input[name="incident-id"]:checked').val();
					var selectedIncidentRefId = jQuery('input[name="incident-id"]:checked').data('id');
					if(selectedIncident) {
						self.updateAlert(selectedAlert.id, Number(selectedIncident), Number(selectedIncidentRefId), sidepanel, 'attach');
					}
				}
				else {
					if(jQuery('#new-incident-form').valid()) {
						privateApiAjax({
							url: '/api/_/alert-management/alerts/ticket',
							type: 'POST',
							data: ItilUtil.jsonStringifyWrapper(self.createNewTicketPayload(selectedAlert.id)),
							success: function(data) {
								self.updateAlert(selectedAlert.id, (data.alert_ticket && data.alert_ticket.display_id), (data.alert_ticket && data.alert_ticket.id), sidepanel, 'attach');
							}
						});
					}
				}
			});
			container.on("pjax:start", function() {
				sidepanel.destroy('associate-alerts');
			});
		}
};