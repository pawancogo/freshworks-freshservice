import  { attr } from '@ember-data/model';
import { A } from '@ember/array';
// eslint-disable-next-line ember/no-computed-properties-in-native-classes
import { computed } from '@ember/object';
import { buildValidations, validator } from "ember-cp-validations";

import Announcement from "freshservice/models/announcement";
import { AUDIENCE_STRINGS } from 'freshservice/constants/dashboard/announcement-widget';

const Validations = buildValidations({
	visibleToWorkspaceIds: validator('presence', {
		presence: true,
		disabled: computed('model.requesters', function() {
				return this.model.requesters !== AUDIENCE_STRINGS.SPECIFIC_CLIENTS;
		})
	}),
	workspaceId:validator('presence', {
		presence: true,
		disabled: true
	})
});

export default class MSPAnnouncement extends Announcement.extend(Validations) {
	@attr('raw', {
		defaultValue() {
				return A([])
		}
	}) visibleToWorkspaceIds;

	@attr('number', {
		readOnly: true
	}) workspaceId;

	@attr('raw', {
		readOnly: true,
	}) departmentIds;

	get visibleToWorkspaces() {
		return this.visibleToWorkspaceIds?.map(id => this.store.peekRecord('workspace', id));
	}

	set visibleToWorkspaces(workspaces) {
		this.visibleToWorkspaceIds = workspaces.mapBy('id');
	}
}
