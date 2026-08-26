import TCPREditFormComponent from 'freshservice/Class/components/tcpr/edit-form';
import { set, action, setProperties } from '@ember/object';

import { isPresent } from '@ember/utils';
import { validator } from 'ember-cp-validations';
import { inject as service } from "@ember/service";

import { MODULE_CONFIG } from 'freshservice/constants/tickets/module-config';
import { EDIT_TICKET_FORM_FIELDS, REQUESTED_FOR_ID } from 'freshservice/constants/tickets/edit-form';
import { DEPARTMENT_ID, REQUESTER_ID, DESCRIPTION } from 'freshservice/constants/common/edit-form';
import { handleRequesterField } from 'freshservice/utils/modules/ticket/common';
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';

const TKT_EDIT_FIELDS_VALIDATORS = {
	'requestedForId': validator('custom-email', {
		messageKey: 'fs.validation.invalid_email',
		multiple: false,
		type: 'email',
		allowNonTld: true,
		extractFrom: 'details'
	})
};

export default class ModuleTicketsDetailsEditFormComponent extends TCPREditFormComponent {
  @service currentAccount;
  @service currentUser;

	moduleConfig = MODULE_CONFIG;
	@extendForMSP(EXTENSION_TYPE.PARENT) formFieldsSchema = EDIT_TICKET_FORM_FIELDS;

	moduleBased = {
		validationFields : [ REQUESTED_FOR_ID ],
		schemaFields     : [ REQUESTED_FOR_ID, DESCRIPTION ]
	}

	hintConfig = {
		'requesterId': 'ui-components/common-module/new-form/add-new-requester-link'
	};

	populateEditFieldsForModule(field, editItem) {
		if(!this.model.isServiceRequest && field.name === REQUESTED_FOR_ID) {
			return null;
		}

		// Requester Creatable feature check
		if(field.name === REQUESTED_FOR_ID){
			setProperties(editItem.fieldOptions, {
				'creatable': this.requesterCreateable,
				'allowCreateOnBlur': this.requesterCreateable,
				'allowClear': this.requesterCreateable
			});
		}

		if(field.name === DESCRIPTION) {
			set(editItem, 'fieldOptions', {
				...editItem.fieldOptions,
				ticketId: this.model.displayId,
				workspaceId: this.currentAccount.isMultiWorkspaceMode ? this.model.workspaceId : null
			});
		}

		return editItem;
	}

	populateValidationForModule(validationsJson, item) {
		// requestedFor field can't be a mandatory field as its not available in form-fields configurations
		if(item.name === REQUESTED_FOR_ID && this.model.isServiceRequest) {
			validationsJson[REQUESTED_FOR_ID] = TKT_EDIT_FIELDS_VALIDATORS[REQUESTED_FOR_ID];
		}

		return validationsJson;
	}

	get isCopilotSidebarEnabled() {
		return this.currentUser.isCopilotSidebarEnabled(this.model);
	}

	@extendForMSP(EXTENSION_TYPE.PARENT)
	@action
	modelFieldChange(object, propertyName, value) {
		if (propertyName === REQUESTER_ID && isPresent(value)) {
			value = handleRequesterField(value);
		}

		if((this.model.isServiceRequest && propertyName === REQUESTED_FOR_ID) || (!this.model.isServiceRequest && propertyName === REQUESTER_ID)) {
			// user_id is added for a usecase where email should be always sent to handle secondary email not honored for ticket creation
			let deptId = propertyName === REQUESTER_ID ? (value?.id || value?.user_id) : value;
			if(value) {
				this.updateDepartment.perform(object, deptId);
			} else {
				set(object, DEPARTMENT_ID, null);
			}
			set(object, propertyName, value);
		} else {
			set(object, propertyName, value);
		}
	}


	@action
	transformFieldData(modelObject) {
		// if requested for field is set to null, while submitting we set to requester id (self)
		if(modelObject.isServiceRequest && !modelObject.requestedForId){
			modelObject.requestedForId = modelObject.requesterId?.id;
		}
	}

}
