import { attr, hasMany } from '@ember-data/model';
import { A } from '@ember/array';
import { memberAction } from 'ember-api-actions';
import { validator, buildValidations } from 'ember-cp-validations';
import Copyable from 'ember-data-copyable';
import TrackRelationshipBase from './base/track-relationship-base';

const Validations = buildValidations({
	name: {
		validators: [
			validator('presence', true),
			validator('length', { min: 1, max: 255 })
		]
	}
});

export default class ServiceModel extends TrackRelationshipBase.extend(Copyable, Validations) {

	// General fields
	@attr('string') name;
	@attr('number') assetRefId;
	@attr('string') assetTag;
	@attr('number') assetTypeId;
	@attr('string') impact;
	@attr('string') description;
	@attr('string') usageType;
	@attr('date') endOfLife;
	@attr('boolean') fromPotentialServices;

	// Assignment fields.
	@attr('number') locationId;
	@attr('string') locationName;
	@attr('number') departmentId;
	@attr('string') departmentName;
	@attr('number') agentId;
	@attr('number') userId;
	@attr('string') userName;
	@attr('number') groupId;
	@attr('date') assignedOn;

	//Service fields
	@attr('string') healthStatus;
	@attr('string') authorType;

	@attr('number') workspaceId;

	@attr('raw', {
		defaultValue() {
			return {}
		}
	}) typeFields;

	@attr('number') displayId;
	@attr('boolean') deleted;

	@attr('date', { readOnly: true }) createdAt;
	@attr('date', { readOnly: true }) updatedAt;

	@hasMany('attachment', { defaultValue: A([]) }) attachments;
	@hasMany('cloudFile', { defaultValue: A([]) }) cloudFiles;

	fetchAllActivities = memberAction({
		path: 'activities',
		type: 'GET',
		urlType: 'fetchActivities',
		after(response) {
			if(response.meta?.start_token) {
				response.next_page_url = `/activities?start_token=${response.meta.start_token}`;
			}
			return response;
		}
	});

	restore = memberAction({
		path: 'restore',
		type: 'put',
		urlType: 'findRecord',
	});

	deleteForever = memberAction({
		path: 'delete-forever',
		type: 'delete',
		urlType: 'findRecord',
	});

	associatedChanges = memberAction({
		path: 'changes',
		type: 'get',
		urlType: 'findRecord'
	});

	associatedTickets = memberAction({
		path: 'tickets',
		type: 'get',
		urlType: 'findRecord'
	});
}
