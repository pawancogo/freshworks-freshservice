import { TICKET_TYPE_MAPPING } from "../ticket";

const AMS_NAMESPACE = 'ams';
const ITILDESK_AMS_NAMESPACE = 'alert-management';

const ALERT_RESOLVED = 'resolved';

const MODULES = {
	SERVICES: 'services',
};

const ALERT_STATES = {
	'open': 'fs.common.open',
	'resolved': 'fs.common.resolved',
	'reopen': 'fs.common.reopen'
}

// No Translation must be added - as these are exact string expected in AMS' API
// Ordered as per priority
const ALERT_SEVERITIES = ['critical', 'error', 'warning', 'ok'];

const URLS = {

	// Alert list filter - Fetches autocomplete options for the given filter field (context) for the given value (term)
	// INFO: ALERT_FILTER_SEARCHPROPS Param: 1. EndPoint, 2. context, 3. term
	ALERT_FILTER_SEARCHPROPS: `ams/search/suggest/{resource}?context={context}&term={term}`,
	ALERT_FILTER_INTEGRATIONS_AUTOCOMPLETE: `ams/integrations/autocomplete?q={term}`,
	ALERT_RULE_INTEGRATIONS_AUTOCOMPLETE: `/api/_/ams/integrations/autocomplete`,
	ALERT_FILTER_ACKNOWLEDGED_BY_AUTOCOMPLETE: `search/autocomplete/agents?q={term}`,
	ALERT_BULK_ACTION: 'ams/alerts/bulk_update',
	ALERT_BULK_DELETE: 'ams/alerts?ids=[{alertIds}]',
	ALERT_DELETE: 'ams/alerts/{alertId}',

	// Alert rules related
	ALERT_RULES_REORDER: `alert_rules/reorder`,

	// Incident association with alerts in alerts list/details page related
	// FIXME: To make sources as global constant enum
	RECENT_ALERT_INCIDENTS: `search/tickets?query="source:14"&include=requester`,
	SEARCH_ALERT_INCIDENTS: `search/tickets_global_search?query="source:14"&search_term="{search_term}"&include=requester`,
	ALERT_TICKETS:`${ITILDESK_AMS_NAMESPACE}/tickets/search?filter="{filter_query}"`,
	// Integration setup related
	ALERT_ACTIVITIES  : `ams/alerts/{alert_id}/activities?page={page}&per_page={per_page}`,
	ALERT_RULE				: "/a/admin/itom/alert-rules",
	VALIDATE_REGEX			: 'integrations/validate-regex',
	MAINTENANCE_WINDOW	:	'/itil/maintenance_windows',
	ASSET							:	'/cmdb/items',

	//onboarding related
	ACCOUNTS: `${ITILDESK_AMS_NAMESPACE}/accounts`,
	WORKSPACES: `${ITILDESK_AMS_NAMESPACE}/workspaces`,
	ALERT_INTEGRATIONS : `a/admin/itom/alert-integrations`,

	// alert logs
	ALERT_LOG_PAYLOAD: `${AMS_NAMESPACE}/alerts/{alertId}/logs/{logId}/payload`,

	//debug Logs
	ALERT_DEBUG_LOGS:'debug-logs',
	DEBUG_LOGS_TIMELINE :'admin/itom/alert-integrations/activities/debug-logs-timeline',
	AMS_FILTER_INTEGRATIONS_AUTOCOMPLETE: `ams/integrations/autocomplete`,
};

const AMS_ERROR_CODES = {
	'NAME_ALREADY_EXISTS': 'ams_name_already_taken'
}

const SUPPORT_ARTICLE_LINKS = {
	'ALERT_RULE'	: 'https://support.freshservice.com/en/support/solutions/articles/50000002729-automatically-create-alert-based-incidents-using-alert-rules',
	'ALERT_AUTOMATOR': 'https://support.freshservice.com/en/support/solutions/articles/50000009773-using-workflows-for-alerts',
	'ALERT_PROFILE'    : 'https://support.freshservice.com/en/support/solutions/articles/50000002885-alert-management-in-freshservice-an-overview',
	'AUTOMATED_GROUPING'    : 'https://support.freshservice.com/en/support/solutions/articles/50000003799-learn-all-about-automated-grouping-in-freshservice',
	'INTEGRATION'				: 'https://support.freshservice.com/en/support/solutions/articles/50000003698-how-to-set-up-alert-management-in-freshservice',
	'REOPEN_INCIDENT_URL'  : 'https://support.freshservice.com/en/support/solutions/articles/50000003802-how-to-automatically-reopen-incidents-when-a-resolved-alert-reopens',
	'POTENTIAL_SERVICE' : 'https://support.freshservice.com/en/support/solutions/articles/50000004945-define-and-monitor-services-using-service-health-monitoring#Associating-a-monitoring-tool-with-one-or-more-services',
	'CHANGE_PRIORITY_URL'  : 'https://support.freshservice.com/en/support/solutions/articles/50000003801-how-to-automatically-change-incident-priority-based-on-alert-severity',
	'RESOLVE_INCIDENT_URL' : 'https://support.freshservice.com/en/support/solutions/articles/50000003987-how-to-disable-automatic-resolution-of-incidents-if-all-associated-alerts-get-resolved',
	'ALERT_FIELD_MAPPING'  : 'https://support.freshservice.com/en/support/solutions/articles/50000004959-map-email-fields-to-freshservice-alert-fields',
	'INTEGRATION_STEP1': '',
	'INTEGRATION_STEP2': '',
	'INTEGRATION_STEP4': {
		'solarwinds-npm': 'https://support.freshservice.com/en/support/solutions/articles/50000002747-integrate-solarwinds-npm-with-freshservice-alert-management',
		'new-relic-synthetics': 'https://support.freshservice.com/en/support/solutions/articles/50000002838-integrate-new-relic-synthetics-with-freshservice-alert-management',
		'pingdom': 'https://support.freshservice.com/en/support/solutions/articles/50000002839-integrate-pingdom-with-freshservice-alert-management',
		'site24x7': 'https://support.freshservice.com/en/support/solutions/articles/50000002876-integrate-site-24x7-with-freshservice-alert-management',
		'nagiosxi': 'https://support.freshservice.com/en/support/solutions/articles/50000002880-integrate-nagios-xi-with-freshservice-alert-management',
		'prtg-network-monitor': 'https://support.freshservice.com/en/support/solutions/articles/50000002908-integrate-prtg-with-freshservice-alert-management',
		'zabbix': 'https://support.freshservice.com/en/support/solutions/articles/50000002913-integrate-zabbix-with-freshservice-alert-management',
		'opmanager': 'https://support.freshservice.com/support/solutions/articles/50000002920-integrate-opmanager-with-freshservice-alert-management',
		'microsoft-scom': 'https://support.freshservice.com/support/solutions/articles/50000002928-integrate-microsoft-scom-with-freshservice-alert-management',
		'new-relic-apm': 'https://support.freshservice.com/support/solutions/articles/50000002803-integrate-new-relic-apm-with-freshservice-alert-management',
		'applications-manager': 'https://support.freshservice.com/support/solutions/articles/50000002987-integrate-applications-manager-with-freshservice-alert-management',
		'datadog-apm': 'https://support.freshservice.com/en/support/solutions/articles/50000003192-integrate-datadog-apm-with-freshservice-alert-management',
		'datadog-synthetic-monitoring': 'https://support.freshservice.com/en/support/solutions/articles/50000003193-integrate-datadog-synthetic-monitoring-with-freshservice-alert-management',
		'dynatrace': 'https://support.freshservice.com/support/solutions/articles/50000003194--integrate-dynatrace-with-freshservice-alert-management',
		'logicmonitor': 'https://support.freshservice.com/support/solutions/articles/50000003195--integrate-logic-monitor-with-freshservice-alert-management',
		'microsoft-azure---metric-alerts': 'https://support.freshservice.com/support/solutions/articles/50000003459-integrate-microsoft-azure-with-freshservice-alert-management',
		'google-cloud-monitoring': 'https://support.freshservice.com/support/solutions/articles/50000003458-integrate-google-cloud-monitoring-with-freshservice-alert-management',
		'amazon-cloudwatch-(ec2,-rds,-alb)': 'https://support.freshservice.com/en/support/solutions/articles/50000003942-integrate-amazon-cloudwatch-with-freshservice-alert-management',
		'email': 'https://support.freshservice.com/en/support/solutions/articles/50000003970-how-to-use-email-as-a-channel-for-integrating-monitoring-tools-with-freshservice-alert-management',
		'custom-integration': 'https://support.freshservice.com/en/support/solutions/articles/50000003698-how-to-set-up-alert-management-in-freshservice',
		'freshping':'https://support.freshservice.com/en/support/solutions/articles/50000003707-integrate-freshping-with-freshservice-alert-management',
		'appdynamics': 'https://support.freshservice.com/en/support/solutions/articles/50000004937-integrate-appdynamics-with-freshservice-alert-management',
		'logz-io': 'https://support.freshservice.com/en/support/solutions/articles/50000004938-integrate-logz-io-with-freshservice-alert-management',
		'solarwinds-loggly': 'https://support.freshservice.com/en/support/solutions/articles/50000004944-integrate-loggly-with-freshservice-alert-management',
		'sumo-logic': 'https://support.freshservice.com/en/support/solutions/articles/50000004943-integrate-sumo-logic-with-freshservice-alert-management',
		'splunk': 'https://support.freshservice.com/en/support/solutions/articles/50000005648-integrate-splunk-with-freshservice-alert-management',
		'auvik': 'https://support.freshservice.com/en/support/solutions/articles/50000005779-integrate-auvik-with-freshservice-alert-management',
		'crowdstrike' : 'https://support.freshservice.com/en/support/solutions/articles/50000006082-integrate-crowdstrike-with-freshservice-alert-management',
		'prometheus' : 'https://support.freshservice.com/en/support/solutions/articles/50000005993-integrate-prometheus-with-freshservice-alert-management',
		'cisco-meraki' : 'https://support.freshservice.com/en/support/solutions/articles/50000009475-integrate-cisco-meraki-with-freshservice-alert-management',
		'webhook' : 'https://support.freshservice.com/en/support/solutions/articles/50000003698-how-to-set-up-alert-management-in-freshservice'
	}
};

const SIDEBAR_CONTENT = {
	alert_management: [
		{
			title: 'fs.ams.admin.sidebar.alert_management.title',
			desc : 'fs.ams.admin.sidebar.alert_management.desc',
			link : SUPPORT_ARTICLE_LINKS.ALERT_PROFILE
		}
	],
	integration  : [
		{
			title: 'fs.ams.admin.sidebar.integration.title',
			desc : 'fs.ams.admin.sidebar.integration.desc',
			link : SUPPORT_ARTICLE_LINKS.INTEGRATION
		},
		{
			title: 'fs.ams.admin.sidebar.integration.alert_grouping.title',
			desc : 'fs.ams.admin.sidebar.integration.alert_grouping.desc'
		},
	],
	alert_rules  : [
		{
			title: 'fs.ams.admin.sidebar.alert_rules.title',
			desc : 'fs.ams.admin.sidebar.alert_rules.desc',
			link : SUPPORT_ARTICLE_LINKS.ALERT_RULE
		}
	],
	automated_grouping:	[
		{
			title: 'fs.ams.admin.sidebar.automated_grouping.title',
			desc : 'fs.ams.admin.sidebar.automated_grouping.desc',
			link : SUPPORT_ARTICLE_LINKS.AUTOMATED_GROUPING
		}
	],
	potential_services: [
		{
			title: 'fs.services.potential_services.title',
			desc : 'fs.services.potential_services.sidebar.potential_service.desc',
			link : SUPPORT_ARTICLE_LINKS.POTENTIAL_SERVICE
		},
		{
			title: 'fs.services.potential_services.dismissed_title',
			desc : 'fs.services.potential_services.sidebar.dismissed_service.desc'
		}
	],
	email_integration: [
		{
			title: 'fs.ams.admin.sidebar.integration.email.title',
			desc : 'fs.ams.admin.sidebar.integration.email.desc',
		},
		{
			title: 'fs.ams.admin.sidebar.integration.alert_field_mapping.title',
			desc : 'fs.ams.admin.sidebar.integration.alert_field_mapping.desc',
			link : SUPPORT_ARTICLE_LINKS.ALERT_FIELD_MAPPING
		}
	],
	webhook_integration: [
		{
			title: 'fs.ams.admin.sidebar.integration.webhook.title',
			desc : 'fs.ams.admin.sidebar.integration.webhook.desc',
		},
	]
};

const INCIDENT_TYPES = {
	MAJOR_INCIDENT: { value: 8, text: TICKET_TYPE_MAPPING["Major Incident"].type, capitalizedText: 'Major Incident', ticketPrefix: TICKET_TYPE_MAPPING["Major Incident"].prefix },
	INCIDENT: { value: 1, text: TICKET_TYPE_MAPPING["Incident"].type, capitalizedText: 'Incident', ticketPrefix: TICKET_TYPE_MAPPING["Incident"].prefix },
}

const CREATE_TICKET_TYPES = ['new_incident', 'new_major_incident'];

const UPDATE_TICKET_TYPES = ['existing_incident', 'existing_major_incident'];

const BULK_OPERATION_TYPES = {
	'new_major_incident':'associated_cnt_alert',
	'new_incident':'associated_cnt_alert',
	'existing_incident':'associated_cnt_alert',
	'existing_major_incident':'associated_cnt_alert',
	'new_major_incident_details':'associate_alert',
	'new_incident_details':'associate_alert',
	'existing_incident_details':'associate_alert',
	'existing_major_incident_details':'associate_alert',
	'resolve': 'resolve_cnt_alert',
	'acknowledge': 'acknowledge_cnt_alert',
	'resolve_details': 'resolve_alert',
	'acknowledge_details': 'acknowledge_alert',
	'suppress': 'suppress_cnt_alert',
	'suppress_details': 'suppressed_alert',
	'unsuppress': 'unsuppress_cnt_alert',
	'unsuppress_details': 'unsuppressed_alert',
}

const AMS_BADGES = {
  archived: {
    labelKey: 'fs.common.archived',
    type: 'warning',
  },
  suppressed: {
    labelKey: 'fs.common.suppressed',
    type: 'grey-icon-fill',
		size: 'medium',
    icon: {
      name: 'stop-black',
    }
  }
};

const ASSOCIATE_INCIDENT_META_FIELDS = ['source', 'due_by'];

const ALERT_ASSOCIATION_BUTTON_CONFIG = [
	{
		type: 'incident',
		label: 'fs.ams.bulk_actions.associate_incident'
	},
	{
		type: 'major_incident',
		label: 'fs.ams.bulk_actions.associate_major_incident'
	}
]

export {
	ALERT_RESOLVED,
	ALERT_STATES,
	URLS,
	ALERT_SEVERITIES,
	AMS_ERROR_CODES,
	SUPPORT_ARTICLE_LINKS,
	SIDEBAR_CONTENT,
	AMS_NAMESPACE,
	INCIDENT_TYPES,
	CREATE_TICKET_TYPES,
	UPDATE_TICKET_TYPES,
	BULK_OPERATION_TYPES,
	AMS_BADGES,
	ITILDESK_AMS_NAMESPACE,
	MODULES,
	ASSOCIATE_INCIDENT_META_FIELDS,
	ALERT_ASSOCIATION_BUTTON_CONFIG
}
