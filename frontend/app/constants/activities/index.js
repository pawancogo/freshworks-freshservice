import ticketActionIdentifier from 'freshservice/constants/activities/action-identifiers/ticket';
import userActionIdentifier from 'freshservice/constants/activities/action-identifiers/user';
import taskActionIdentifier from 'freshservice/constants/activities/action-identifiers/task';
import propUpdateActionIdentifier from 'freshservice/constants/activities/action-identifiers/property-update';
import ticketTimesheetActionIdentifier from 'freshservice/constants/activities/action-identifiers/ticket-timesheet';
import ticketConvoActionIdentifier from 'freshservice/constants/activities/action-identifiers/ticket-conversation';
import announcementActionIdentifier from 'freshservice/constants/activities/action-identifiers/announcement';
import pcrActionIdentifier from 'freshservice/constants/activities/action-identifiers/pcr';
import ciActionIdentifier from 'freshservice/constants/activities/action-identifiers/config-item';
import contractActionIdentifier from 'freshservice/constants/activities/action-identifiers/contract';
import projectActionIdentifier from 'freshservice/constants/activities/action-identifiers/project';
import itTaskActionIdentifier from 'freshservice/constants/activities/action-identifiers/it-task';
import activityTypeIdentifier from 'freshservice/constants/activities/activity-type';

const ACTIVITY_MODEL = {
    'ticket': {
        'modelName': 'ember-infinity-custom-model/activities',
        'nextPageParamName': 'start_token',
        'exportURL': 'tickets/:id/export_activities'
    },
    'problem': {
        'modelName': 'ember-infinity-custom-model/activities',
        'nextPageParamName': 'start_token',
        'exportURL': 'problems/:id/export-activities'
    },
    'change': {
        'modelName': 'ember-infinity-custom-model/activities',
        'nextPageParamName': 'start_token',
        'exportURL': 'changes/:id/export-activities'
    },
    'release': {
        'modelName': 'ember-infinity-custom-model/activities',
        'nextPageParamName': 'start_token',
    },
    'asset': {
        'modelName': 'ember-infinity-custom-model/activities',
        'nextPageParamName': 'start_token'
    },
    'dashboard': {
        'modelName': 'recent-activities-custom-model',
        'nextPageParamName': 'before_id',
        'refreshInterval': (3 * 60 * 1000),
        'requestURL': 'helpdesk/activities'
    },
    'journey-request': {
        'modelName': 'ember-infinity-custom-model/activities',
        'nextPageParamName': 'start_token'
    }
}

//? NOTE: this is not used for any show purpose, used for logic only
const DATE_FORMAT_FOR_LOGIC = "YYYY-MM-DD";

const ACTIVITY_IDENTIFIERS = {
    activityType: activityTypeIdentifier,
    ticketAction: ticketActionIdentifier,
    userAction: userActionIdentifier,
    taskAction: taskActionIdentifier,
    propUpdateAction: propUpdateActionIdentifier,
    ticketTimesheetAction: ticketTimesheetActionIdentifier,
    ticketConvoAction: ticketConvoActionIdentifier,
    announcementAction: announcementActionIdentifier,
    pcrAction: pcrActionIdentifier,
    ciAction: ciActionIdentifier,
    contractAction: contractActionIdentifier,
    projectAction: projectActionIdentifier,
    itTaskAction: itTaskActionIdentifier
}

export { ACTIVITY_MODEL, DATE_FORMAT_FOR_LOGIC, ACTIVITY_IDENTIFIERS };
