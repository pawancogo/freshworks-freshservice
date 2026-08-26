import { validator, buildValidations } from 'ember-cp-validations';

export const LOCATION_FORM = {
	name: 'add-or-edit-location',
	formOptions: { class: 'ember-form' },
	fields: [
		{
			name: 'name',
			label: 'fs.clients.column_headers.location_name',
			inputType: 'text-field',
			editable: true,
			required: true,
			autocomplete: 'off',
		},
		{
			name: 'email',
			label: 'fs.common.email',
			inputType: 'text-field',
			editable: true,
			required: false,
			autocomplete: 'off',
		},
		{
			name: 'contactName',
			label: 'fs.clients.column_headers.contact_name',
			inputType: 'text-field',
			editable: true,
			autocomplete: 'off',
		},
		{
			name: 'phone',
			label: 'fs.clients.column_headers.contact_number',
			inputType: 'text-field',
			editable: true,
			autocomplete: 'off',
		},
		{
			name: 'addressline',
			label: 'fs.clients.details.cards.fields.location_address',
			inputType: 'textarea-field',
			editable: true,
			maxlength: 255,
		},
		{
			name: 'country',
			label: 'fs.clients.details.cards.fields.country',
			inputType: 'text-field',
			editable: true,
			autocomplete: 'off',
		},
		{
			name: 'state',
			label: 'fs.clients.details.cards.fields.state',
			inputType: 'text-field',
			editable: true,
			autocomplete: 'off',
		},
		{
			name: 'city',
			label: 'fs.clients.details.cards.fields.city',
			inputType: 'text-field',
			editable: true,
			autocomplete: 'off',
		},
		{
			name: 'zipcode',
			label: 'fs.clients.details.cards.fields.postal_code',
			inputType: 'text-field',
			editable: true,
			autocomplete: 'off',
		},
	],
};

export const LOCATION_FORM_VALIDATION = buildValidations({
	name: {
		validators: [
			validator('presence', {
				presence: true,
				allowBlank: false,
			}),
			validator('length', {
				min: 1,
				max: 255,
			}),
		],
	},
	email: {
		validators: [
			validator('length', {
				max: 255,
			}),
			validator('format', {
				messageKey: 'fs.validation.invalid_email',
				allowBlank: true,
				regex: /^[^\s@]+@[^\s@]+\.[^\s@]+$/g
			})
		],
	},
	contactName: {
		validators: [
			validator('length', {
				max: 511, // retaining same maxlength set in the legacy code
			}),
		],
	},
	phone: {
		validators: [
			validator('length', {
				max: 255,
			}),
			validator('format', {
				messageKey: 'fs.validation.invalid_phone_number_format',
				allowBlank: true,
				regex: /^[+]*[(]{0,1}[0-9]{1,3}[)]{0,1}[-\s/0-9]*$/g
			})
		],
	},
	country: {
		validators: [
			validator('length', {
				max: 255,
			}),
		],
	},
	city: {
		validators: [
			validator('length', {
				max: 255,
			}),
		],
	},
	state: {
		validators: [
			validator('length', {
				max: 255,
			}),
		],
	},
	zipcode: {
		validators: [
			validator('length', {
				max: 255,
			}),
		],
	},
});

export const SERVER_ERROR_FIELDS_MAP = {
	'metadata.email_domains': 'domain'
}; 

// Below is copied based on the response sent from when BE, location fields are dropped from client form
// Todo: Unify LOCATION_FORM_IN_CLIENT_FORM and LOCATION_FORM
export const LOCATION_FORM_IN_CLIENT_FORM = {
    "fields": [
        {
            "name": "name",
            "label": "fs.clients.column_headers.location_name",
            "allowNull": true,
            "position": null,
            "inputType": "text-field",
            "defaultField": true,
            "placeholder": "",
            "editable": true,
            "disableCamelize": false,
            "required": true,
            "fieldClasses": "",
            "isNumberField": false,
            "isDecimalField": false,
            "parent_of": "location"
        },
        {
            "name": "contact_name",
            "label": "fs.clients.column_headers.contact_name",
            "allowNull": true,
            "position": null,
            "inputType": "text-field",
            "defaultField": true,
            "placeholder": "",
            "editable": true,
            "disableCamelize": false,
            "fieldClasses": "",
            "isNumberField": false,
            "isDecimalField": false,
            "parent_of": "location"
        },
        {
            "name": "phone",
            "label": "fs.clients.details.cards.fields.phone_number",
            "allowNull": true,
            "position": null,
            "inputType": "text-field",
            "defaultField": true,
            "placeholder": "",
            "editable": true,
            "disableCamelize": false,
            "fieldClasses": "",
            "isNumberField": false,
            "isDecimalField": false,
            "parent_of": "location"
        },
        {
            "name": "address",
            "label": "fs.clients.details.cards.fields.location_address",
            "allowNull": true,
            "position": null,
            "inputType": "textarea-field",
            "defaultField": true,
            "placeholder": "fs.clients.details.cards.fields.location_address_placeholder",
            "editable": true,
            "disableCamelize": false,
            "maxChar": null,
            "fieldClasses": "",
            "fieldOptions": {},
            "parent_of": "location"
        },
        {
            "name": "country",
            "label": "fs.clients.details.cards.fields.country",
            "allowNull": true,
            "position": null,
            "inputType": "text-field",
            "defaultField": true,
            "placeholder": "",
            "editable": true,
            "disableCamelize": false,
            "fieldClasses": "",
            "isNumberField": false,
            "isDecimalField": false,
            "parent_of": "location"
        },
        {
            "name": "state",
            "label": "fs.clients.details.cards.fields.state",
            "allowNull": false,
            "position": null,
            "inputType": "text-field",
            "defaultField": true,
            "placeholder": "",
            "editable": true,
            "disableCamelize": false,
            "fieldClasses": "",
            "isNumberField": false,
            "isDecimalField": false,
            "parent_of": "location"
        },
        {
            "name": "city",
            "label": "fs.clients.details.cards.fields.city",
            "allowNull": true,
            "position": null,
            "inputType": "text-field",
            "defaultField": true,
            "placeholder": "",
            "editable": true,
            "disableCamelize": false,
            "fieldClasses": "",
            "isNumberField": false,
            "isDecimalField": false,
            "parent_of": "location"
        },
        {
            "name": "zipcode",
            "label": "fs.clients.details.cards.fields.postal_code",
            "allowNull": true,
            "position": null,
            "inputType": "text-field",
            "defaultField": true,
            "placeholder": "",
            "editable": true,
            "disableCamelize": false,
            "fieldClasses": "",
            "isNumberField": false,
            "isDecimalField": false,
            "parent_of": "location"
        }
    ]
}

export default {
	LOCATION_FORM,
	LOCATION_FORM_VALIDATION,
	LOCATION_FORM_IN_CLIENT_FORM,
	SERVER_ERROR_FIELDS_MAP
};
