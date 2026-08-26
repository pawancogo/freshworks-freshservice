import { attr, belongsTo } from '@ember-data/model';
import Requester from 'freshservice/models/requester';
import { memberAction } from "ember-api-actions";
// eslint-disable-next-line ember/no-computed-properties-in-native-classes
import { alias } from '@ember/object/computed';

export default class MSPRequester extends Requester {

    @attr() belongsToWorkspaceNames;
    @attr() belongsToWorkspaceIds;
    @attr() reportingManager;
    @attr('array') tags;
    @attr('string') contactGroupNames;
    @attr('boolean') isAgent;
		@attr('boolean') blocked;
		@attr('string') avatarData;
    @attr('boolean') spam;

    @attr('boolean') canSeeAllChangesFromAssociatedDepartments;
    @alias('canSeeAllChangesFromAssociatedDepartments') changeDepartmentHead;

    @attr('boolean') canSeeAllTicketsFromAssociatedWorkspaces;
    @alias('canSeeAllTicketsFromAssociatedWorkspaces') ticketWorkspaceHead;

    @attr('boolean') canSeeAllTicketsFromAssociatedDepartments;
    @alias('canSeeAllTicketsFromAssociatedDepartments') departmentHead;

    @attr() locationId;

    @attr('number') totalAssignedTickets;

    @belongsTo('workspace', { async: false }) client;

    @attr('boolean') analyticsOptIn;

    toggleOptOutAnalytics = memberAction({
        'path': 'toggle-opt-out-of-analytics',
        'type': 'POST',
        'urlType': 'updateRecord'
    });

    forgetUser = memberAction({
        'path': 'forget',
        'type': 'DELETE',
        'urlType': 'updateRecord'
    });
    
    changeClient = memberAction({
        'path': 'move_workspace',
        'type': 'PUT',
        'urlType': 'updateRecord'
    });
}
