import { attr } from '@ember-data/model';
import { validator, buildValidations } from 'ember-cp-validations';
import { A } from '@ember/array';
import { APPLICABLE_TO_VALUES_MAP } from 'freshservice/constants/solutions/folder';
import { GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';

import Folder from 'freshservice/models/folder';

const Validations = buildValidations({
	applicableToWorkspaceIds:validator('presence', true)
});

export default class MSPFolder extends Folder.extend(Validations) {
	@attr('raw', {
		defaultValue() {
			return A([])
		}
	}) applicableToWorkspaceIds;


	get applicableToWorkspaces() {
		return this.applicableToWorkspaceIds.map(workspaceId => this.store.peekRecord('workspace', workspaceId));
	}

	set applicableToWorkspaces(workspaces) {
		this.applicableToWorkspaceIds = workspaces.map(workspace => +workspace.id);
	}

	get applicableTo() {
		if(this.applicableToWorkspaceIds.length && this.applicableToWorkspaceIds.some(workspaceId => +workspaceId === GLOBAL_WORKSPACE_DISPLAY_ID)) {
			return APPLICABLE_TO_VALUES_MAP.ALL;
		}
		return APPLICABLE_TO_VALUES_MAP.SPECIFIC;
	}

	set applicableTo(value) {
		if(value === APPLICABLE_TO_VALUES_MAP.ALL) {
			this.applicableToWorkspaceIds = A([GLOBAL_WORKSPACE_DISPLAY_ID]);
		} else {
			// remove global workspace id if it exists from specific clients
			this.applicableToWorkspaceIds = this.applicableToWorkspaceIds.filter(workspaceId => +workspaceId !== GLOBAL_WORKSPACE_DISPLAY_ID);
		}
	}
}
