import deepMerge from 'deepmerge';

import { FROALA_TOOLBAR_OPTIONS_DEFAULT as FROALA_TOOLBAR_OPTIONS_WITH_CANNED_RESPONSE } from 'freshservice/constants/froala-editor/with-canned-response';
import { DEFAULT_ENTITY_FILED_CONFIG } from 'freshservice/constants/common/form-field-configs/new-entity/default';
import { MINI_PARA_MAX_CHAR } from 'freshservice/constants/tickets/common';

import ENV from 'freshservice/config/environment';

// By Default deepMerge will concat arrays but we wanted to overide source array with destination array
const overwriteMerge = (sourceArray, destinationArray) => destinationArray;

// Field config for ticket entity, This should extend DEFAULT_ENTITY_FILED_CONFIG so that we will get default entity field config + config specific to new ticket page
const NEW_TICKET_FILED_CONFIG = deepMerge(DEFAULT_ENTITY_FILED_CONFIG, {
	'default_description': {
		fieldOptions: {
			...FROALA_TOOLBAR_OPTIONS_WITH_CANNED_RESPONSE.fieldOptions,
			hasCustomEvents: true,
			customEventsArray: [
				{
					event: 'wrapFont', // Wrap editor content with account font settings
					callback: null
				},
			],
			imageUploadURL: (ENV.environment === 'development')
			? `${ENV.APP.hostURL}/api/_/tickets/inline-images`
			: '/api/_/tickets/inline-images'
		},
	},
	'custom_paragraph': {
		miniParaMaxChar: MINI_PARA_MAX_CHAR
	}
}, { arrayMerge: overwriteMerge });

export { NEW_TICKET_FILED_CONFIG }
