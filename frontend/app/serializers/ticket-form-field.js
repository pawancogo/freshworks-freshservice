import ApplicationSerializer from './application';
import { inject as service } from '@ember/service';

import FieldUtils from 'freshservice/utils/field-utils';
import { MODULE_CONFIG } from 'freshservice/constants/tickets/module-config';

export default class TicketFormFieldSerializer extends ApplicationSerializer {
	@service('module-fields') moduleFieldsService;

	normalizeFindAllResponse (store, modelClass, payload, id, requestType) {
		payload.ticket_form_fields = payload.ticket_fields;
		delete payload.ticket_fields;

		this.moduleFieldsService.setModuleFormFieldsMeta(MODULE_CONFIG.module, payload.meta);

		// add cf_ as a prefix for fields to prevent field duplication
		FieldUtils.handlePrefixPreProcessing(payload.ticket_form_fields);
		return super.normalizeFindAllResponse(store, modelClass, payload, id, requestType);
	}
}
