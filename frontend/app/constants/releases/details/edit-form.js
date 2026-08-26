import { FROALA_TOOLBAR_OPTIONS_DEFAULT } from "freshservice/constants/froala-editor/default";
import { EDIT_FORM_FROALA_ID } from "freshservice/constants/problems/details/edit-form";

export const EDIT_RELEASE_FORM_FIELDS = [
	{
		inputType: 'text-field',
		name: 'subject',
		label: 'fs.tickets.details.subject',
		editable: true,
		maxlength: 255,
		required: false,
		renderInPlace: true
	},
	{
		inputType: 'textarea-field',
		name: 'description',
		label: 'fs.tickets.details.description',
		autocomplete: 'off',
		editable: true,
		required: false,
		fieldOptions: {
			...FROALA_TOOLBAR_OPTIONS_DEFAULT.fieldOptions,
			id: EDIT_FORM_FROALA_ID,
			renderInPlace: true,
			hasCustomEvents: true,
			canShowBackButton: true,

			// For consistency with tickets (Bug fixes in copy paste actions in Froala)
			useDivOnEnter: true,
			skipEmptyBR: true,
		}
	}
];
