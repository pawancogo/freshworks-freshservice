import BaseEditFormComponent from 'freshservice/components/module-tickets/details/edit-form/component';
import { set, action } from '@ember/object';
import { isPresent } from '@ember/utils';
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';
import { EDIT_TICKET_FORM_FIELDS, REQUESTED_FOR_ID } from 'freshservice/constants/tickets/edit-form';
import { REQUESTER_ID } from 'freshservice/constants/common/edit-form';
import { handleRequesterField } from 'freshservice/utils/modules/ticket/common';
import { appendAutoCompleteQueryParams } from 'freshservice/utils/workspace';

export default class MSPModuleTicketsDetailsEditFormComponent extends BaseEditFormComponent {

    @extendForMSP(EXTENSION_TYPE.CHILD) formFieldsSchema = EDIT_TICKET_FORM_FIELDS.map((field) => {
		if (field.name === REQUESTER_ID || field.name === REQUESTED_FOR_ID) {

			return {
				...field,
				link: appendAutoCompleteQueryParams({
					basePath: field.link,
					workspaceId: this.model.workspaceId,
					currentAccount: this.currentAccount
				  })
			};
		}

		return field;
	});
	// Stop auto-updating department on requester/requestedFor changes in MSP
	@extendForMSP(EXTENSION_TYPE.CHILD)
	@action
	modelFieldChange(object, propertyName, value) {
		if ((propertyName === REQUESTER_ID || propertyName === REQUESTED_FOR_ID) && isPresent(value)) {
			value = handleRequesterField(value);
		}

		set(object, propertyName, value);
	}
}


