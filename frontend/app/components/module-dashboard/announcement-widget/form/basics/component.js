import Component from '@glimmer/component';

import { inject as service } from '@ember/service';
import { action, set } from '@ember/object';

import translatePaths from 'freshservice/utils/translate-path-value';

import { BASICS_FORM_SCHEMA, WORKSPACE_FIELD, WORKSPACE_HINT_COMPONENT_PATH } from 'freshservice/constants/dashboard/announcement-widget';
import { deepCloneNestedObject } from 'freshservice/utils/common';
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';

export default class NewAnnouncementBasicsComponent extends Component {
	@service intl;
	@service currentAccount;
	@service currentUser;

	formSchema = deepCloneNestedObject(BASICS_FORM_SCHEMA);
	model = this.args.model;
	isEditingAnnouncement = !this.model.isNew;
	fieldNameToHintComponentMap = {
		"workspaceId": WORKSPACE_HINT_COMPONENT_PATH
	}

	get validations() {
		return this.model.validations;
	}

	get workspaces() {
		return this.currentUser.getPrivilegedWorkspaces('create_announcements', false, false);
	}

	constructor() {
		super(...arguments);

		translatePaths(this.formSchema, this.intl);

		this.includeManagedByField();
	}

	@extendForMSP(EXTENSION_TYPE.PARENT)
	includeManagedByField(){
		let workspaces = this.workspaces;

		let workspaceField = WORKSPACE_FIELD(workspaces, workspaces.length!==1, this.currentAccount.isSingleWsMode, this.intl);

		//*Set workspaceId if only one workspace
		if (workspaces.length === 1){
			set(this.model, 'workspaceId', workspaces[0].id);
		}

		//*Using unshift to place the field at first position
		this.formSchema.fields.unshift(workspaceField);
	}

	@extendForMSP(EXTENSION_TYPE.PARENT)
	@action
	onProceed() {
		let hasError = true;
		if (this.validations.attrs.workspaceId.isValid && this.validations.attrs.title.isValid && this.validations.attrs.bodyHtml.isValid) {
			hasError = false;
			this.args.goToNextTab();
		}
		this.args.updateSingleTabError('basics', hasError);
	}
}
