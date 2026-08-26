import { COMPONENT_TYPES } from './common';

const SERVICE_STATUSES = [
  {
    label: 'fs.status_page.preview.operational',
    className: 'operational-status',
    svg: 'checkbox-circle-green'
  },
  {
    label: 'fs.status_page.preview.degraded_performance',
    className: 'degraded-performance-status',
    svg: 'minus-red-filled'
  },
  {
    label: 'fs.status_page.preview.partial_outage',
    className: 'partial-outage-status',
    svg: 'alert-orange'
  },
  {
    label: 'fs.status_page.preview.major_outage',
    className: 'major-outage-status',
    svg: 'approval-rejected'
  },
  {
    label: 'fs.status_page.preview.under_maintenance',
    className: 'under-maintenance-status',
    svg: 'status-page-maintenance'
  },
];

const CREATE_SERVICE_COMPONENTS = [
  {
    typeId: COMPONENT_TYPES.SERVICE,
    name: 'fs.status_page.preview.service_to_monitor'
  },
  {
    typeId: COMPONENT_TYPES.SERVICE,
    name: 'fs.status_page.preview.another_service_to_monitor'
  }
]

const INCIDENT_SECTION_CONTENT = {
  incidentHistory: 'Incident History',
  upcomingMaintenance: 'Upcoming Maintenance',
  timeline: 'Last 7days',
  timelineData: 'May 2024',
  title: '##SP001 This is a sample incident',
  status: 'Ongoing',
  createdAt: 'Started on: Jan 31, 12:36 pm',
  description: 'This sample incident occurred on the above date and is still ongoing. Our teams are working on estimating the exact impact on users and are also trying to ascertain the root cause of this incident. The section below displays all the services that have been impacted by this incident. We will keep you posted. Watch this space for further updates.',
  impactedServices: 'Impacted Services',
  services: ['Payment processing', 'API Gateway'],
  moreText: '+3 more',
  graphText: 'Use the first 5 services from the graph above.'
}

const CUSTOM_STATUS_CONTENT = {
	headers: {
		incidentHeader: 'Sample Incident activity',
		maintenanceHeader: 'Sample Maintenance activity',
	},
	caption: {
		customStatus:
			'When custom statuses are set, the most recent one will be highlighted.',
		noCustomStatus:
			'When no custom status is set, the default status will be <strong>Update</strong>.',
	},
	titleIncidentId: '#SP001',
	titleMaintenanceId: '#M001',
	titleDescription: {
		incident: 'This is a sample incident',
		maintenance: 'This is a sample maintenance',
  },
	status: 'Ongoing',
	dateLabel: 'Started',
	description: {
		incident: 'This sample incident occurred on the above date and is still ongoing. The section below displays all the updates made on the incident.',
		maintenance: 'This scheduled maintenance started on the above date and is still in progress. The section below displays all the updates made regarding the maintenance.'
	},
	durationHeader: 'Impact Duration',
	durationDescription: '1 month, 3 days, 10 hours, 17 minutes',
	impactedServicesHeader: 'Impacted services',
	impactedServices: ['Payment Processing', 'API Gateway'],
	timeStamp: 'Updated Time stamp',
	timelineDescription:
		'This section consist of message added during every update posted by the team working on the issue.',
	updates: 'Updates',
};

const FONT_LINK = 'https://fonts.googleapis.com/css?family=Open+Sans+Condensed:700%7CSource+Sans+Pro%7CDroid+S[%E2%80%A6]pen+Sans%7CMerriweather%7CRoboto+Condensed%7CRoboto%7CVarela+Round%7COswald:wght@200..700&display=swap';

const CUSTOMIZATION_TAB_COMPONENTS = [
  {
    name: 'Service A',
    typeId: 1
  },
  {
    name: 'Group 1',
    typeId: 2,
    components: [{
      name: 'Sub Group 1',
      typeId: 2,
      components: [{
        name: 'Service B',
        typeId: 1
      }]
    }]
  }
];

const TIMELINE = '100% on the last 90 days';

export {
  SERVICE_STATUSES,
  CREATE_SERVICE_COMPONENTS,
  INCIDENT_SECTION_CONTENT,
  CUSTOM_STATUS_CONTENT,
  FONT_LINK,
  CUSTOMIZATION_TAB_COMPONENTS,
  TIMELINE
}