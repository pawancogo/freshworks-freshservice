import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { action, set } from '@ember/object';
import translatePaths from 'freshservice/utils/translate-path-value';
import { deepCloneNestedObject } from 'freshservice/utils/common';
import { AUDIENCE_STRINGS, AUDIENCE_FORM_SCHEMA } from 'freshservice/constants/dashboard/announcement-widget';

const {
	EVERYONE,
	AGENTS_ONLY,
	GROUPED_VISIBILITY,
	REQUESTERS_ONLY,
	NONE,
	ALL,
	GROUPS,
	ALL_AGENTS,
	ALL_REQUESTERS,
} = AUDIENCE_STRINGS;

export default class AnnouncementAudienceComponent extends Component {
	@service intl;
	@service fetch;
	@service currentAccount;

	isEditingAnnouncement = !this.model.isNew;
	attrsToBeValidated = ['agentGroupIds', 'groupIds'];

	isSerializationDone = false;
	ispreviouslyVisible;


	get model() {
		return this.args.model;
	}

	get agents() {
		return this.model.get('agents');
	}

	get requesters() {
		return this.model.get('requesters');
	}

	get visibility() {
		return this.model.visibility;
	}

	set visibility(value) {
		this.model.set('visibility', value);
	}

	get isMSPEnabled() {
		return this.currentAccount.hasFeature('msp_plugin');
	}

	set groupedVisibilityOptions(value) {
		this.model.set('groupedVisibilityOptions', value);
	}

	set agentGroupIds(value) {
		this.model.set('agentGroupIds', value);
	}

	set requesterGroups(value) {
		this.model.set('groupIds', value);
	}

	set departmentIds(value) {
		this.model.set('departmentIds', value);
	}

	set visibleInPortal(value) {
		this.model.visibleInPortal = value;
	}

	constructor() {
		super(...arguments);
		this.setFormSchemaAndModel();
	}

	setFormSchemaAndModel() {
		this.formSchema = deepCloneNestedObject(AUDIENCE_FORM_SCHEMA);
		this.normalizeModel();
		this.setFieldsVisibility();
		this.setDepartmentsFieldPlaceholderAndLabel();
		translatePaths(this.formSchema, this.intl);
	}

	normalizeModel() {
		this.normalizeVisibility();
		this.normalizeGroupAndDeptIds();
	}

	normalizeGroupAndDeptIds() {
		this.model.set('agentGroupData', this.model.agentGroups.toArray().map(({ id, name }) => ({ id, value: name })));
		this.model.set('groupData', this.model.groups.toArray().map(({ id, name }) => ({ id, value: name })));
		this.model.set('departmentData', this.model.departments.toArray().map(({ id, name }) => ({ id, value: name })));
	}

	setDepartmentsFieldPlaceholderAndLabel() {
		const fieldData = AUDIENCE_FORM_SCHEMA.fields.find(field => field.name === 'departmentData');

		if (!fieldData.placeholder) {
			const placeholder = this.isMSPEnabled ? 'fs.dashboard.announcements.departments_search_msp' : 'fs.common.departments_search';
			fieldData.placeholder = placeholder;
		}

		if (!fieldData.label) {
			const label = this.isMSPEnabled ? 'fs.common.departments_msp' : 'fs.common.departments';
			fieldData.label = label;
		}
	}

	normalizeVisibility() {
		const { visibility } = this.model;

		switch (visibility) {
			case EVERYONE:
				set(this.model, 'agents', ALL);
				set(this.model, 'requesters', ALL);
				break;

			case AGENTS_ONLY:
				set(this.model, 'agents', ALL);
				set(this.model, 'requesters', NONE);
				break;

			case GROUPED_VISIBILITY:
				this.normalizeGroupedVisibility();
				break;

			case REQUESTERS_ONLY:
				set(this.model, 'agents', NONE);
				set(this.model, 'requesters', ALL);
				break;

			case NONE:
				set(this.model, 'agents', NONE);
				set(this.model, 'requesters', NONE);
				break;
		}
	}

	normalizeGroupedVisibility() {
		this.setAgentsRadioValue();
		this.setRequestersRadioValue();
	}

	setAgentsRadioValue() {
		const { agentGroupIds, groupedVisibilityOptions } = this.model;

		if (agentGroupIds?.length) {
			this.model.set('agents', GROUPS);
		} else if (groupedVisibilityOptions === ALL_AGENTS) {
			set(this.model, 'agents', ALL);
		} else {
			set(this.model, 'agents', NONE);
		}
	}

	setRequestersRadioValue() {
		const { groupIds, groupedVisibilityOptions } = this.model;

		if (groupIds.length) {
			set(this.model, 'requesters', GROUPS);
		} else if (groupedVisibilityOptions === ALL_REQUESTERS) {
			set(this.model, 'requesters', ALL);
		} else {
			set(this.model, 'requesters', NONE);
		}
	}

	serializeModel() {
		this.serializeVisibility();
		this.serializeGroupedVisibilityOptions();
		this.serializeGroupDepartmentIds();
	}

	serializeVisibility() {
		const isEveryoneVisible = this.agents === ALL && this.requesters === ALL;
		const isDepartmentsFieldFilled = this.model.departmentData?.length;

		if (isEveryoneVisible) {
			this.visibility = EVERYONE;
		}

		if (this.agents === ALL && this.requesters === NONE && !isDepartmentsFieldFilled) {
			this.visibility = AGENTS_ONLY;
		}

		if (this.agents === GROUPS || this.requesters === GROUPS || !isEveryoneVisible && isDepartmentsFieldFilled) {
			this.visibility = GROUPED_VISIBILITY;
		}

		if (this.agents === NONE && this.requesters === ALL && !isDepartmentsFieldFilled) {
			this.visibility = REQUESTERS_ONLY;
		}

		//* 'visbileInPortal' attr is dependent on 'visibility' attr. Hence setting 'visibleInPortal' based on 'visibility' attr.
		if (this.agents === NONE && this.requesters === NONE && !isDepartmentsFieldFilled) {
			this.visibility = NONE;
			this.visibleInPortal = false;
		} else if (this.model.visibleInPortal === undefined || this.model.visibleInPortal === null) {
			// Preserve user's earlier portal toggle when navigating; only default to true when unset.
			this.visibleInPortal = true;
		}
	}

	serializeGroupedVisibilityOptions() {
		this.groupedVisibilityOptions = null;

		if (this.visibility === GROUPED_VISIBILITY) {
			if (this.agents === ALL) {
				this.groupedVisibilityOptions = ALL_AGENTS;
			}

			if (this.requesters === ALL) {
				this.groupedVisibilityOptions = ALL_REQUESTERS;
			}
		}
	}

	serializeGroupDepartmentIds() {
		if (this.agents === GROUPS) {
			this.agentGroupIds = this.model.agentGroupData?.map(group => parseInt(group.id));
		}

		if (this.requesters === GROUPS) {
			this.requesterGroups = this.model.groupData?.map(group => parseInt(group.id));
		}

		if (this.visibility === GROUPED_VISIBILITY) {
				this.departmentIds = this.model.departmentData?.map(department => parseInt(department.id));
		}
	}

	setFieldsVisibility() {
		this.setAgentGroupsFieldVisibility();
		this.setRequesterGroupsFieldVisibility();
		this.setDepartmentsFieldVisibility();
	}

	setAgentGroupsFieldVisibility() {
		const shouldHide = this.agents !== GROUPS;
		this.setFieldVisibility('agentGroupData', shouldHide);
	}

	setRequesterGroupsFieldVisibility() {
		const shouldHide = this.requesters !== GROUPS;
		this.setFieldVisibility('groupData', shouldHide);
	}

	setDepartmentsFieldVisibility() {
		const shouldHide = this.agents === ALL && this.requesters === ALL;
		this.setFieldVisibility('departmentData', shouldHide);
	}

	setFieldVisibility(fieldName, shouldHide) {
		const field = this.formSchema.fields.find(field => field.name === fieldName);
		set(field, 'hidden', shouldHide);
	}

	@action
	onUpdate(object, property) {
		set(...arguments);

		if (property === 'agents') {
			this.setAgentGroupsFieldVisibility();
			this.setDepartmentsFieldVisibility();
		}

		if (property === 'requesters') {
			this.setRequesterGroupsFieldVisibility();
			this.setDepartmentsFieldVisibility();
		}
	}

	@action
	onProceed() {
		this.serializeModel();
		this.isSerializationDone = true;
		let hasError = true;

		const isFormValid = this.attrsToBeValidated.every(attr => this.model.get(`validations.attrs.${attr}.isValid`));

		if (isFormValid) {
			hasError=false;
			this.args.goToNextTab();
		}

		this.args.updateSingleTabError('audience', hasError);
	}

	@action
	onVisibilityChange(element, [isVisible]) {
		if (!this.isSerializationDone && isVisible === false && this.ispreviouslyVisible !== isVisible) {
			this.serializeModel();
		}

		this.ispreviouslyVisible = isVisible;
		this.isSerializationDone = false;
	}
}
