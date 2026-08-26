import ENV from 'freshservice/config/environment';

import { validator, buildValidations } from 'ember-cp-validations';

import { FROALA_TOOLBAR_OPTIONS_DEFAULT } from 'freshservice/constants/froala-editor/default';

import { getFroalaEditorContent } from 'freshservice/utils/common';

const NOTE_FORM_FROALA_ID = 'notes-form-froala-editor';

const NOTE_FORM_SCHEMA = (intl, moduleName) => {
	if(!moduleName) throw new Error('module argument name is required');

	let BASE_FORM_SCHEMA = [
		{
			name: 'notifyEmails',
			label: intl.t('fs.common.recipient_to'), // To :
			fieldType: 'auto-complete',
			link: '/search/autocomplete/agents',
			optionLabelPath: 'value',
			required: false,
			fieldOptions: {
				multiple: true,
				creatable: false, // Allows only agents to be selected (from autocomplete) in the 'To' field, and not create new ones as this may be a security risk
				allowRenderLikeSIC: false,
				allowCreateOnBlur: true,
				allowCommaSeparatedValues: true
			}
		},
		{
			name: 'body',
			label: intl.t('fs.common.description'), // Description :
			fieldType: 'textarea-field',
			required: true,
			fieldOptions: {
				richText: true,
				linkAlwaysBlank: true,
				// For consistency with tickets (Bug fixes in copy paste actions in Froala)
				useDivOnEnter: true,
				skipEmptyBR: true,

				id: NOTE_FORM_FROALA_ID,
				hasCustomEvents: true,
				customEventsArray: [
					{
						event: 'wrapFont', // Wrap editor content with account font settings
						callback: null
					},
				],
				...FROALA_TOOLBAR_OPTIONS_DEFAULT.fieldOptions,
				placeholderText: intl.t('fs.form.froala.description_textarea_placeholder'),
				imageUploadURL: (ENV.environment === 'development') ? `${ENV.APP.hostURL}/api/_/inline_images` : '/api/_/inline_images',
			}
		}
	]

	const baseConfig = {
		problem: BASE_FORM_SCHEMA,
		release: BASE_FORM_SCHEMA,
		change: BASE_FORM_SCHEMA
	};

	return baseConfig[moduleName];
}

const NOTE_TYPES = (intl) => {
	return [
		{
			id: 'private',
			value: intl.t('fs.tickets.conversations.private_note'),
			label: intl.t('fs.tickets.conversations.private_note'),
			icon: 'lock-white',
			dropdown_icon: 'lock',
			icon_class: 'private-note',
			description: intl.t('fs.common.private_note_subtext')
		},
		{
			id: 'public',
			value: intl.t('fs.tickets.conversations.public_note'),
			label: intl.t('fs.tickets.conversations.public_note'),
			icon: 'globe-white',
			dropdown_icon: 'globe',
			icon_class: 'public-note',
			description: intl.t('fs.common.public_note_subtext')
		}
	]
};

// This is to support two things
// 1. Custom email count
// 2. Add more validations based on module level requirements

/*
	model: Note model
	config: moduleName & maxEmailCount should be passed
*/
const UPDATE_VALIDATIONS = (model, config = {}) => {
	let BASE_VALIDATIONS = {
		body: [
			validator('presence', {
				messageKey: 'fs.validation.required',
				ignoreBlank: true,
				presence: true,
				value(model, attribute) {
					let value = model.get(attribute);
					if (value) return getFroalaEditorContent(value.toString());
					return value;
				}
			})
		],
		notifyEmails: validator('custom-email', {
			multiple: true,
			type: 'email',
			allowNonTld: true,
			extractFrom: 'value'
		})
	}

	let VALIDATIONS_FOR_MODULE = {
		problem: { ...BASE_VALIDATIONS },
		change: { ...BASE_VALIDATIONS },
		release: { ...BASE_VALIDATIONS }
	}

	return model.reopen(buildValidations(VALIDATIONS_FOR_MODULE[config.moduleName]));
};

export {
	NOTE_FORM_SCHEMA,
	UPDATE_VALIDATIONS,
	NOTE_FORM_FROALA_ID,
	NOTE_TYPES
}
