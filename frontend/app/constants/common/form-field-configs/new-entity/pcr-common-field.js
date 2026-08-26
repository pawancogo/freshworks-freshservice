import { FROALA_TOOLBAR_OPTIONS_DEFAULT } from 'freshservice/constants/froala-editor/default';
import ENV from 'freshservice/config/environment';

const PCR_COMMON_FIELD_CONFIG = {
	default_description: {
		fieldOptions: {
			...FROALA_TOOLBAR_OPTIONS_DEFAULT.fieldOptions,
			hasCustomEvents: true,
			customEventsArray: [
				{
					event: 'wrapFont', // Wrap editor content with account font settings
					callback: null,
				},
			],
			imageUploadURL:
				ENV.environment === 'development'
					? `${ENV.APP.hostURL}/api/_/tickets/inline-images`
					: '/api/_/tickets/inline-images',
		},
	}
};

export { PCR_COMMON_FIELD_CONFIG };
