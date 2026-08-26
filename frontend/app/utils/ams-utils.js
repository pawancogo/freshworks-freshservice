import { set } from '@ember/object';
import { A } from '@ember/array';
import { AMS_BADGES, URLS as AMS_URLS } from 'freshservice/constants/ams/common'
import { INCIDENT_ID_PREFIX } from "freshservice/constants/app-constants";
import { ALERT_ACTIVITY_ACTOR_TYPES } from 'freshservice/constants/ams/details';
import htmlEscape from 'freshservice/utils/html-escape';
import { EMBER_ROUTES } from 'freshservice/constants/ember-route';
import TimeUtil from 'freshservice/utils/time-util';
import { HTTP_DEBUG_LOGS_SUCCESS_STATUS_CODES } from 'freshservice/constants/ams/integration';


// Having a map for all child actions and their corresponding message in workflow automator for alerts.
const WORKFLOW_ACTION_MAP = {
  alert_status_change: 'fs.ams.activities.events.alert.alert_status_change.only',
  alert_acknowledge_change: 'fs.ams.activities.events.alert.alert_acknowledge_change',
  alert_note_create: 'fs.ams.activities.events.note.alert_note_create',
  web_request_triggered: 'fs.ams.activities.events.workflow.web_request',
  timer_triggered: 'fs.ams.activities.events.workflow.timer',
	alert_suppressed_change: 'fs.ams.activities.events.workflow.alert_suppressed',
	orchestration_triggered: 'fs.ams.activities.events.workflow.orchestration_triggered',
  alert_custom_fields_change: 'fs.ams.activities.events.alert.alert_custom_fields_change',
  alert_custom_text_change: 'fs.ams.activities.events.alert.alert_custom_text_change',
};

/**
 * Activity text or info are genrated using the below function
 * Use `htmlEscape` for user input text used in Activity log, so we avoid XSS.
 * */
const ALERT_ACTIVITIES_UTILS = {
  "alert_create": function(activity){
    let statusName = activity.changes.status[1].name;
    statusName = this.intl.t(`fs.common.${statusName}`)
		const alertCreation = this.intl.t(`fs.ams.activities.events.alert.alert_create`, {
			actor: AMS_UTILS.getUserTitle(activity.actor),
			status: `<b>${statusName}</b>`
		});

		if (activity.child_actions.length) {
			for (let childAct of activity.child_actions) {
				if (childAct.type === "alert_suppressed_change") {
					const alertSuppressed = ALERT_ACTIVITIES_UTILS.alert_suppressed_change.call(this, childAct).data;
					return {
						uiComponent: 'module-ams/details/alert-activities/timeline/list',
						data: {
							list: [alertCreation, alertSuppressed]
						}
					}
				}
			}
		}
    return {
      data: alertCreation
    };
  },
  "alert_rule_execution": function(activity, options){
    const isAlertRulesDisabled = this.currentAccount.hasTempFeature('alert_automator') && !this.currentAccount.hasTempFeature('alert_rules_migration')
    const alertRuleLink = isAlertRulesDisabled ? htmlEscape(activity.meta_info.alert_rule.name) : AMS_UTILS.getLink(AMS_UTILS.getAlertRuleUrl(activity.meta_info.alert_rule.id), htmlEscape(activity.meta_info.alert_rule.name));
    let alertRuleExecuted = this.intl.t(`fs.ams.activities.events.alert_rule.system_execution`, {
      actor: AMS_UTILS.getUserTitle(activity.actor),
      alert_rule: alertRuleLink
    });
    let alertRuleInitiated = this.intl.t(`fs.ams.activities.events.alert_rule.initiated`, {
      actor: AMS_UTILS.getUserTitle(activity.actor),
      alert_rule: alertRuleLink
    });
    if (!activity.child_actions.length) {
      return {
        data: alertRuleInitiated
      }
    } else {
      let childAct = null;
      for (childAct of activity.child_actions) {
        if (childAct.type === "alert_incident_association") {
          const href = AMS_UTILS.getTicketUrl(childAct.changes.incident_id[1], options.moduleUrls?.tickets);
          const humanDisplayId = childAct.changes.incident_human_display_id[1];
          let alertIncidentAssociation = this.intl.t('fs.ams.activities.events.incidents.alert_incident_association_new', {
            incident: AMS_UTILS.getLink(href, humanDisplayId)
          });
          return {
            uiComponent: 'module-ams/details/alert-activities/timeline/list',
            data: {
              list: [alertRuleExecuted, alertIncidentAssociation]
            }
          }
        } else if (childAct.type === "alert_status_change") {
          let alertStatusChange = this.intl.t(`fs.ams.activities.events.alert.alert_status_change.only`, {
            status: this.intl.t(`fs.common.${childAct.changes.status[1].name}`)
          });
          return {
            uiComponent: 'module-ams/details/alert-activities/timeline/list',
            data: {
              list: [alertRuleExecuted, alertStatusChange]
            }
          }
        }
      }
    }
  },
  "alert_rule_failed": function (activity) {
    let alertRuleFailed = this.intl.t(`fs.ams.activities.events.alert_rule.${AMS_UTILS.getAlertRuleFailureReason(activity.meta_info)}`, {
      actor: AMS_UTILS.getUserTitle(activity.actor),
      alert_rule: !activity.meta_info.alert_rule_deleted ? AMS_UTILS.getLink(
                                          AMS_UTILS.getAlertRuleUrl(activity.meta_info.alert_rule.id),
                                          htmlEscape(activity.meta_info.alert_rule.name))
                                        : "",
    });
    return { data: alertRuleFailed };
  },
  "debug_logs": function(){
    return {
            uiComponent: AMS_URLS.DEBUG_LOGS_TIMELINE
          }
  },
  "alert_incident_association": function(activity, options){
    return AMS_UTILS.getAlertActivities.call(this, 'alert_incident_association', {
      actor: activity.actor,
      incidentId: activity.changes.incident_id[1],
      moduleUrls: options.moduleUrls
    });
  },
  "alert_incident_dissociation": function(activity, options){
    return AMS_UTILS.getAlertActivities.call(this, 'alert_incident_dissociation', {
      actor: activity.actor,
      incidentId: activity.changes.incident_id[0],
      moduleUrls: options.moduleUrls
    });
  },
  "alert_status_change": function(activity){
    if (!activity.child_actions.length) {
      return {
        data: this.intl.t(`fs.ams.activities.events.alert.alert_status_change.only`, {
          actor: AMS_UTILS.getUserTitle(activity.actor),
          status: this.intl.t(`fs.common.${activity.changes.status[1].name}`)
        })
      };
    } else {
      let childAct = null;
      for (childAct of activity.child_actions) {
        if (childAct.type === "alert_acknowledge_change") {
          return {
            data: this.intl.t(`fs.ams.activities.events.alert.alert_status_change.alert_acknowledge_change`, {
              actor: AMS_UTILS.getUserTitle(childAct.actor)
            })
          };
        }
      }
    }
  },
  "alert_acknowledge_change": function(activity){
    return {
      data: this.intl.t(`fs.ams.activities.events.alert.alert_acknowledge_change`, {
        actor: AMS_UTILS.getUserTitle(activity.actor)
      })
    };
  },
  "alert_archived": function () {
    return {
      data: this.intl.t(`fs.ams.activities.events.alert.alert_archived`)
    }
  },
  "alert_unarchived": function () {
    return {
      data: this.intl.t(`fs.ams.activities.events.alert.alert_unarchived`)
    }
  },
	"alert_suppressed_change": function (activity) {
		let msgKey = 'fs.ams.activities.events.alert.alert_suppressed';
		const suppressionLatestChange = activity.changes.suppressed[1];
		if(suppressionLatestChange?.type === 3) {
			msgKey = 'fs.ams.activities.events.alert.alert_suppressed_with_mw';
			//TODO:ITOM::AMS Since the API is not yet available, we are currently hard coding the MW name.
			const mwLink = AMS_UTILS.getLink(AMS_UTILS.getMWUrl(activity.meta_info.maintenance_window?.id ?? suppressionLatestChange.by), activity.meta_info.maintenance_window?.name ?? 'Maintenance window');
			if (activity.meta_info.asset?.id) {
				const assetId = activity.meta_info.asset.id;
				msgKey = 'fs.ams.activities.events.alert.alert_suppressed_with_asset_mw';
				const assetLink = AMS_UTILS.getLink(`${AMS_URLS.ASSET}/${assetId}`, `#ASSET-${assetId}`);
				return {
					data: this.intl.t(msgKey, { mwLink, assetLink })
				}
			}
			return {
				data: this.intl.t(msgKey, { mwLink })
			}
		}
		return {
			data: this.intl.t(msgKey)
		}
	},
	"alert_unsuppressed_change": function () {
		return {
			data: this.intl.t(`fs.ams.activities.events.alert.alert_unsuppressed`)
		}
	},
  "alert_note_create": function(activity){
    return {
      data: this.intl.t(`fs.ams.activities.events.note.alert_note_create`, {
        actor: AMS_UTILS.getUserTitle(activity.actor)
      })
    };
  },
  "alert_note_update": function(activity){
    return {
      data: this.intl.t(`fs.ams.activities.events.note.alert_note_update`, {
        actor: AMS_UTILS.getUserTitle(activity.actor)
      })
    };
  },
  "alert_note_destroy": function(activity){
    return {
      data: this.intl.t(`fs.ams.activities.events.note.alert_note_destroy`, {
        actor: AMS_UTILS.getUserTitle(activity.actor)
      })
    };
  },
  alert_automator_execution: function (activity, options) {
    const workflowData = activity.meta_info?.workflow;
    const workflowActivities = [];

    // Initialize the workflow activity header.
    const title = this.intl.t(`fs.ams.activities.events.workflow.title`, {
      wf_name: AMS_UTILS.getLink(`/ws/${workflowData.workspace_id}/admin/alert_automators/${workflowData.id}`, workflowData.name),
      event_name: `<b>${workflowData.properties?.current_event_name}</b>`
    });

    // Processing the child actions of workflow and handling it based on the type.
    if (activity.child_actions?.length) {
      activity.child_actions?.forEach(childActivity => {
        if (['alert_incident_association', 'alert_incident_updation'].includes(childActivity.type)) {
          const incidentData = AMS_UTILS.getAlertActivities.call(
            this,
            childActivity.type,
            {
              actor: childActivity.actor,
              moduleUrls: options.moduleUrls,
              incidentId: childActivity.changes?.incident_display_id?.[1],
              humanDisplayId: childActivity.changes?.incident_human_display_id?.[1]
            }
          );
          workflowActivities.push(incidentData.data);
        }
        else if(childActivity.type === 'send_email_triggered') {
          workflowActivities.push(...getSendEmailActivities.call(this, childActivity));
        } else if(childActivity.type === 'alert_custom_fields_change') {
          workflowActivities.push(...getWorkflowCustomFieldsActivities.call(this, childActivity));
        }
        else {
          workflowActivities.push(getWorkflowActivities.call(this, childActivity, options));
        }
      });
    }

    // Adding the waiting event information for the workflow at the end if any.
    if (workflowData.properties?.waiting_event_names?.length) {
      workflowActivities.push(
        this.intl.t(`fs.ams.activities.events.workflow.waiting_event`, {
          event_name: `<b>${workflowData.properties?.waiting_event_names[0]}</b>`
        })
      );
    }
    else {
      workflowActivities.push(this.intl.t('fs.ams.activities.events.workflow.end_activity'));
    }
    return {
      uiComponent: 'module-ams/details/alert-activities/timeline/list',
      class: 'workflow-list',
      data: { title, list: workflowActivities }
    };
  }
}

const AMS_UTILS = {
  getUrl(actor) {
    if(actor.type === ALERT_ACTIVITY_ACTOR_TYPES.AGENT){
      return `/users/${actor.id}`;
    }
  },

  getAlertRuleUrl(alertRuleId) {
    return `${AMS_URLS.ALERT_RULE}/${alertRuleId}`;
  },

  getTicketUrl(display_id, ticketsUrl) {
    return `/${ticketsUrl}/${display_id}`;
  },

	getMWUrl(mwId) {
		return `${AMS_URLS.MAINTENANCE_WINDOW}/${mwId}`;
	},

  getLink(href, text, classes='') {
    return `<a href="${href}" target="_blank" class="${classes}" rel="noopener noreferrer">${text}</a>`;
  },

  getUserTitle(actor) {
    return actor.id ? AMS_UTILS.getLink(AMS_UTILS.getUrl(actor), actor.name) : `<b>${actor.name}</b>`;
  },

  getAlertRuleFailureReason(data) {
    if (data.alert_resolved) {
      return "resolved_failure";
    } else if (data.alert_rule_disabled) {
      return "disabled_failure";
    } else if (data.incident_associated) {
      return "incident_attached_failure";
    } else if (data.alert_rule_deleted) {
      return "deleted_failure";
    } else if (data.alert_rule_action_changed) {
      return "action_change_failure"
    }
  },

  getAlertActivities(type, options) {
    const userTitle = AMS_UTILS.getUserTitle(options.actor);
    const ticketUrl = AMS_UTILS.getTicketUrl(options.incidentId, options.moduleUrls?.tickets);
    const incident = AMS_UTILS.getLink(ticketUrl, options.humanDisplayId || `${INCIDENT_ID_PREFIX}${options.incidentId}`);
    return {
      data: this.intl.t(`fs.ams.activities.events.incidents.${type}`, {
        actor: userTitle,
        incident: incident
      })
    };
  },

  updateSource(integration) {
    let source = this.sources.findBy('id', integration.sourceId?.toString());
    source && set(integration, 'icon', source.icon);
    set(integration, 'showViewActivities', integration.runningState?.length > 0 && HTTP_DEBUG_LOGS_SUCCESS_STATUS_CODES.includes(integration.runningState));
    return integration;
  },

  onIntegrationsLoadError() {
    this.flashMessages.danger(this.intl.t('fs.ams.admin.integration.status_texts.list_fetch_failed'));
    this.error = true;
    this.integrations = A([]);
  },

  onIntegrationsLoadSuccess([integrations, sources], serviceModel, isInfinityLoader = false) {
    this.error = false;
    this.meta = integrations.meta;
    this.sources = sources;

    if(isInfinityLoader) {
      this.integrations = A([...this.integrations, ...integrations.map(AMS_UTILS.updateSource.bind(this))]);
    }
    else {
      this.integrations = integrations.map(AMS_UTILS.updateSource.bind(this));
    }

    if(serviceModel) {
      this.integrations?.forEach(integration => {
        if(integration.assetMappingSettings?.asset_id) {
          integration.service = serviceModel;
        }
      })
    }

    const recentIntegration = this.integrations.findBy('id', this.integrationService.createdIntegration);
    if (recentIntegration) {
      recentIntegration.isRecent = true;
      delete this.integrationService.createdIntegration;
    }
  },
  createActivity(eventsDateArr,listArr) {
        let eventsArr = [];
        let dateTSKeys = Object.keys(eventsDateArr).sort((a, b) => b - a);
        let todayMM = this.moment.moment();
        let yesterdayMM = todayMM.clone().subtract(1, 'days').startOf('day');
        let isPrevActivitySameDay = false;
        let activitiesLength = listArr.length;
        // This check is when is the activities loaded at first page is middle of day and on next page day lable should not rederened.
        if (activitiesLength) {
            let lastActivity = listArr[activitiesLength - 1];
            isPrevActivitySameDay = this.moment.moment(lastActivity.timestamp).isSame(eventsDateArr[dateTSKeys[0]][0].timestamp, 'd');
        }
        for (let i = 0; i < dateTSKeys.length; i++) {
            let dayEventsArr = eventsDateArr[dateTSKeys[i]];
            // If previous page last activity and current page first activities are in same skip adding Day label
            if (!(isPrevActivitySameDay && i == 0)) {
                let label = "";
                let dayOfTs = this.moment.moment(dayEventsArr[0].timestamp);
                // Get text for Today or Yesterday
                if (todayMM.isSame(dayOfTs, 'd') || yesterdayMM.isSame(dayOfTs, 'd')) {
                    label = TimeUtil.getRelativeCalenderDate(dayEventsArr[0].timestamp, this.moment);
                    label = label.split(" ")[0];
                } else {
                    // Get formated date like Tue, 13 Apr 2021
                    label = TimeUtil.formatDate(dayEventsArr[0].timestamp, this.dateTimeFormats.getFormat['dateWithoutTime'], this.moment)
                }
                // Day lable added. Today, Yesterday or Tue, 13 Apr 2021
                eventsArr.push({
                    label: label,
                    isMarker: true
                });
            }
            // Shorting by time of a day activities
            dayEventsArr = dayEventsArr.sort((a, b) => {
                return b.timestamp - a.timestamp;
            });
            // Time lable added with Activities description.
            eventsArr.push(...dayEventsArr);
        }
        return eventsArr;
    },

  /**
   * handles the links provided for translations which could not be handled through router transition
   * directly. Listening to on click event and making router transitions if its needed without having
   * full page reload.
   * @param {Object} event
   * @param {Number} id
  */
  handleRoutesForAnchorTags(event, id, queryParams) {
    const queryParamsForService = { queryParams };
    if (event.target.classList.contains('adv-settings-link')) {
      this.router.transitionTo(EMBER_ROUTES.alert_integration.advanced_settings.name, id, queryParamsForService);
      event.preventDefault();
    }
    else if (event.target.classList.contains('payload-link')) {
      this.router.transitionTo(EMBER_ROUTES.alert_integration.alert_payload.name, id, queryParamsForService);
      event.preventDefault();
    }
    else if (event.target.classList.contains('alerts-link')) {
      this.router.transitionTo(EMBER_ROUTES.alerts.index.name);
      event.preventDefault();
    }
    else if (event.target.classList.contains('services-link')) {
      this.router.transitionTo(EMBER_ROUTES.services.view.index.name);
      event.preventDefault();
    }
    else if (event.target.classList.contains('potential-link')) {
      this.router.transitionTo(EMBER_ROUTES.services.potential.index.name);
      event.preventDefault();
    }
  }
}

const getIncidentsDisabledMsg = (intl,currentAccount,eventType) => {
  const event = intl.t(eventType);
		return intl.t(!currentAccount.isCurrentWsIncidentEnabled()
			? 'fs.ams.workspace.alert_rules_banner_msgs.mi_inc_disabled'
			: 'fs.ams.workspace.alert_rules_banner_msgs.mi_disabled',
			{ events: event });
}

const createFilterQueryParams = (queryParams, delimiter = 'AND') => {
  return Object.keys(queryParams).reduce((acc, key, index, arr) => {
    if (key) {
      acc += `${key}:${queryParams[key]}`;
    }
    if(index !== arr.length - 1) {
      acc += delimiter;
    }
    return acc;
  }, '');
}

const getWorkflowActivities = function (childActivity) {
  const activityOptions = {
    user: AMS_UTILS.getUserTitle(childActivity.actor)
  };
  if (childActivity.changes?.status?.[1]?.name) {
    activityOptions.status = childActivity.changes.status[1].name;
  }
  if (childActivity.meta_info?.web_request?.node_name) {
    activityOptions.webrequest = childActivity.meta_info.web_request.node_name;
  }
	if(childActivity.meta_info?.orchestration) {
		activityOptions.app_action = childActivity.meta_info.orchestration.node_action;
		activityOptions.app_name = childActivity.meta_info.orchestration.node_name;
	}
  if (childActivity.meta_info?.timer?.resume_time) {
    activityOptions.timer_date = TimeUtil.formatDate(childActivity.meta_info.timer.resume_time, this.dateTimeFormats.getFormat['dateTimeWithoutYearAndSecsAt'], this.moment);
  }
  return this.intl.t(WORKFLOW_ACTION_MAP[childActivity.type], activityOptions);
}

const getWorkflowCustomFieldsActivities = function (childActivity) {
  const customFields = childActivity.changes.custom_fields[1];
  const customFieldsActivities = [];
  customFields.forEach((customField) => {
    if (customField) {
      if(['text', 'paragraph'].includes(customField.type)) {
        customFieldsActivities.push(this.intl.t(WORKFLOW_ACTION_MAP["alert_custom_text_change"], {
          label: customField.label
        }));
      } else {
        let value = customField.value;
        if (customField.type === 'date_time') {
          value = TimeUtil.formatDate(value, this.dateTimeFormats.getFormat['fullDateTimeAt'], this.moment);
        }
        customFieldsActivities.push(this.intl.t(WORKFLOW_ACTION_MAP[childActivity.type],
          {
            label: customField.label,
            value: value || this.intl.t('fs.common.none')
          }));
      }
    }
  });
  return customFieldsActivities;
}

const getSendEmailActivities = function (childActivity) {
  const emailTo = childActivity.meta_info?.send_email?.email_to;
  const userIds = emailTo?.user_ids;
  const sendEmailActivities = [];
  if(userIds.length) {
    let userList = '';
    userList = userIds.reduce((acc, id) =>
       AMS_UTILS.getLink(`/users/${id}`, this.store.peekRecord('user', id)?.name || '') + ',' + acc, userList
    );
    sendEmailActivities.push(this.intl.t('fs.ams.activities.events.workflow.send_email', {
      users: userList.slice(0, -1)
    }));
  }
  if(emailTo?.external_emails) {
    sendEmailActivities.push(this.intl.t('fs.ams.activities.events.workflow.send_email', {users: `<b>${emailTo?.external_emails}</b>`}));
  }
  return sendEmailActivities;
}

const getAMSBadges = function (badgeConfigs) {
	var badges = [];
	for (let badgeConfig of badgeConfigs) {
		const { variant: badgeVariant, visibility: badgeVisibility } = badgeConfig;

		if (AMS_BADGES[badgeVariant] && badgeVisibility) {
			badges.push({ ...AMS_BADGES[badgeVariant], visibility: badgeVisibility });
		}
	}
  return badges;
}

/**
 * Fetches the related services for the given asset ids.
 * If asset id is empty, fetches all services for the given model
 *
 * @param {Object} model - model for which services to be fetched
 * @param {Array} assets - list of asset ids (for retrieving from store)
 * @param {Object} params - query params to pass to API
 *
 * @returns {Array} - list of related services
 */
const getRelatedServices = async function (model, assets = [], params = {}) {
	const assetIds = assets.reduce((acc, asset) => {
		// Skip `null`, `undefined`, or objects with `id: null`
		if (asset === null || (typeof asset === 'object' && asset.id === null)) return acc;

		// Convert the asset to a number or, if it's an object, convert its `id`
		const assetId = Number(asset);
		const validId = !isNaN(assetId) ? assetId : Number(asset?.id);

		// Only push valid asset IDs to the accumulator
		if (!isNaN(validId)) {
			acc.push(validId);
		}

		return acc;
	}, []);

	// return services from store if available already
	let relatedServices = this.store.peekAll('service').filter((service) => assetIds.includes(+service.id) && service.name);

	// make api call only if services are not available in store
	if (assetIds.length && (relatedServices.length !== assetIds.length)) {
		const response = await model.fetchServices(params);
		this.store.pushPayload({ services: response.services });
		relatedServices = this.store.peekAll('service').filter((service) => assetIds.includes(+service.id));
	}

	set(model, 'assets', relatedServices);
	return relatedServices;
}

/**
 * Transforms the payload mappings object from new version to old version.
 * Old version does not support `fields` array and `main_template`.
 * Preserves the `id` because it needs to be serialized later.
 * Converts: { fields: [{ id, source, template, regex }], main_template } to { id, source, template, regex }
 * For additional_info, it also adds `field_name` if available.
 *
 * @param {object} payloadMappings Payload mappings object to be transformed
 * @returns {object} Transformed payload mappings object to old version
 */
function transformPayloadMappingVersionToOld(payloadMappings = {}) {
  const result = {};
	const transform = (field, key, fieldName = '') => ({
		_id: field.id,
		source: field.source || null,
		...(key === 'additional_info') ? { field_name: fieldName } : {},
		...field.template ? { template: field.template } : {},
		...field.regex ? { regex: field.regex } : {},
	});

  for (const key in payloadMappings) {
    const value = payloadMappings[key];

    if (Array.isArray(value)) {
      result[key] = value
        .map((item, index) => {
					const field = item.fields?.[0] || { id: `field${index + 1}`, source: null };
					return transform(field, key, item?.field_name || '');
        })
    } else if (typeof value === 'object' && value !== null) {
      const field = value.fields?.[0] || { source: null };
			result[key] = transform(field, key);
    }
  }

  return result;
}

/**
 * Transforms the payload mappings object from old version to new version.
 * New version supports `fields` array and `main_template`.
 * Converts: { id, source, template, regex } to { fields: [{ id, source, template, regex }], main_template }
 * For additional_info, it also adds `field_name` if available.
 * Format for additional_info: { fields: [], field_name, main_template }
 *
 * @param {object} payloadMappings Old version payload mappings object to be transformed
 * @returns {object} New version payload mappings object
 */
function transformPayloadMappingVersionToNew(payloadMappings = {}) {
  const result = {};

	const transform = (field, key) => {
		let field_name = field.source;
		if (key === 'additional_info' && field_name) {
			field_name = field_name.replace(/"/g, '').split('.').pop();
		}
		return ({
			fields: [{
				id: field._id,
				source: field.source || null,
				...field.template ? { template: field.template } : {},
				...field.regex ? { regex: field.regex } : {},
			}],
			...(key === 'additional_info' ? { field_name } : {}),
			main_template: field?.source ? `{{${field._id}}}` : ''
		});
	}

  for (const key in payloadMappings) {
    const value = payloadMappings[key];

    if (Array.isArray(value)) {
      result[key] = value.map(item => transform(item, key));
    } else if (typeof value === 'object' && value !== null) {
			result[key] = transform(value, key);
    }
  }

  return result;
}

/**
 * Converts the keys of the payload labels object to match expected format.
 * Converts 'body_html' to 'text' and 'body_text' to 'text_plain'.
 *
 * @param {object} payloadLabels
 * @returns {object} Updated payload labels object
 */
function convertPayloadLabelKeys(payloadLabels) {
	let updatedPayloadLabels = {};
	Object.entries(payloadLabels).forEach(([key, value]) => {
		if (key === 'body_html') {
			updatedPayloadLabels['text'] = value;
		} else if (key === 'body_text') {
			updatedPayloadLabels['text_plain'] = value;
		} else {
			updatedPayloadLabels[key] = value;
		}
	});
	return updatedPayloadLabels;
}

/**
 * Converts a nested payload to a flattened dotted hash structure
 * @param {Object|Array} payload - The nested object/array to flatten
 * @param {string} recursiveKey - Current key prefix for recursion
 * @returns {Object} - Flattened object with dotted keys
 */
function generatePayloadLabels(payload, recursiveKey = '') {
	const result = {};

	// eslint-disable-next-line no-useless-escape
	const JMES_EXCLUSIONS = /[?<>',¯¸\[\]=\-()*&@!\^%$#`~{} .+:|;Ö\d"\s\\/]/;

	const processArray = (array, keyPrefix) => {
		const arrayResult = {};
		array.forEach((item, index) => {
			const arrayKey = `${keyPrefix}[${index}]`;
			if (typeof item === 'object' && item !== null) {
				Object.assign(arrayResult, generatePayloadLabels(item, `${arrayKey}.`));
			} else {
				arrayResult[arrayKey] = item;
			}
		});
		return arrayResult;
	};

	if (Array.isArray(payload)) {
		return processArray(payload, recursiveKey);
	}

	if (typeof payload === 'object' && payload !== null) {
		Object.entries(payload).forEach(([key, value]) => {
			let processedKey = key;
			if (JMES_EXCLUSIONS.test(key)) {
				processedKey = `"${key}"`;
			}

			const fullKey = `${recursiveKey}${processedKey}`;

			if (typeof value === 'object' && value !== null && !Array.isArray(value)) {
				Object.assign(result, generatePayloadLabels(value, `${fullKey}.`));
			} else if (Array.isArray(value)) {
				Object.assign(result, processArray(value, fullKey));
			} else {
				result[fullKey] = value;
			}
		});
	}

	return result;
}

export {
  ALERT_ACTIVITIES_UTILS,
  AMS_UTILS,
  getIncidentsDisabledMsg,
  createFilterQueryParams,
	getAMSBadges,
	getRelatedServices,
	transformPayloadMappingVersionToOld,
	transformPayloadMappingVersionToNew,
	convertPayloadLabelKeys,
	generatePayloadLabels
}
