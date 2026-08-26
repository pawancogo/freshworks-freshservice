import { action, set } from '@ember/object';

import AnnouncementAudienceComponent from 'freshservice/components/module-dashboard/announcement-widget/form/audience/component';
import translatePaths from 'freshservice/utils/translate-path-value';
import { deepCloneNestedObject } from 'freshservice/utils/common';
import { AUDIENCE_STRINGS } from 'freshservice/constants/dashboard/announcement-widget';
import { VISIBILITY, MSP_AUDIENCE_FORM_SCHEMA } from 'freshservice/msp/constants/dashboard/announcement-widget';

	const {
		NONE,
		SPECIFIC_CLIENTS
	} = AUDIENCE_STRINGS;

export default class MSPAnnouncementAudienceComponent extends AnnouncementAudienceComponent {
	attrsToBeValidated = ['agentGroupIds', 'groupIds', 'visibleToWorkspaceIds'];

	setFormSchemaAndModel() {
		this.formSchema = deepCloneNestedObject(MSP_AUDIENCE_FORM_SCHEMA);
		this.normalizeModel();
		this.setFieldsVisibility();
		translatePaths(this.formSchema, this.intl);
	}

	normalizeModel() {
		this.normalizeVisibility();
		this.normalizeGroupIds();
	}

	normalizeGroupIds() {
		this.model.set('agentGroupData', this.model.agentGroups.toArray().map(({ id, name }) => ({ id, value: name })));
		this.model.set('groupData', this.model.groups.toArray().map(({ id, name, workspace }) => ({ id, value: name, workspace })));
	}

	setFieldsVisibility() {
		this.setAgentGroupsFieldVisibility();
	}

	serializeVisibility() {
		this.visibility = VISIBILITY[this.agents]?.[this.requesters] || this.visibility;
		if (this.visibility === NONE) {
			this.visibleInPortal = false;
		} else if (this.model.visibleInPortal === undefined || this.model.visibleInPortal === null) {
			// Preserve user's earlier portal toggle when navigating; only default to true when unset.
			this.visibleInPortal = true;
		}
	}

	setRequestersRadioValue() {
		if(this.model.visibleToWorkspaceIds?.length) {
			set(this.model, 'requesters', SPECIFIC_CLIENTS);
		} else {
			super.setRequestersRadioValue();
		}
	}

	@action
	onUpdate(_, property) {
		set(...arguments);

		if (property === 'agents') {
			this.setAgentGroupsFieldVisibility();
		}
	}
}

