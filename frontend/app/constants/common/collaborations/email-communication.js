import { FROALA_TOOLBAR_OPTIONS_PLACEHOLDERS } from 'freshservice/constants/froala-editor/default';

const COMMUNICATION_FROALA_ID = 'communication-froala-editor';

const DESCRIPTION = 'description';

import svgJar from 'freshservice/helpers/svg-jar';

const NEW_COMMUNICATION_FORM_FIELDS = [
    {
        name: 'notify',
        label: 'fs.common.notify_field',
				placeholder: 'fs.common.notify_field_search_text',
        inputType: 'render-component',
        required: true,
        editable: true,
        autocomplete: 'off',
        fieldOptions: {
            componentPath: 'app-components/group-users-select'
        }
    },
    {
        inputType: 'text-field',
        name: 'subject',
        label: 'fs.tickets.details.subject',
        autocomplete: 'off',
        editable: true,
        maxlength: 255,
        placeholder: "fs.common.placeholders.subject",
        required: true,
        renderInPlace: true

    },
    {
        name: 'bannerImageUrl',
        inputType: 'file-field',
        label: 'fs.tickets.details.banner_image',
        editable: true,
        autocomplete: 'off',
        fieldOptions: {
            svgImage: svgJar.compute(['upload'], {
                width: 24,
                height: 24
            }).string,
            isImageField: true,
            uploadButtonText: 'fs.components.import.upload-image',
            onFileUpload: function (obj) {
                return obj;
            },
            onRemove: function() {},
            description: 'fs.tickets.details.upload_image_hint_text',
            canRemove: true,
            canChange: true,
            loadingPropertyName: 'isLoading',
            imageUrlPropertyName: 'attachmentUrl',
            loaderComponentPath: 'app-components/loading-spinner'
        },
        accept: ".jpg,.jpeg,.png",
    },
    {
        inputType: 'textarea-field',
        name: 'description',
        label: 'fs.tickets.details.description',
        autocomplete: 'off',
        editable: true,
        required: true,
        renderInPlace: true,
        fieldOptions: {
            ...FROALA_TOOLBAR_OPTIONS_PLACEHOLDERS.fieldOptions,
            id: COMMUNICATION_FROALA_ID,
            renderInPlace: true,
            addPlaceholderBtn: true,
            hasCustomEvents: true,
            richText: true,
            canShowBackButton: true,
            backButtonText: 'collab_widget.email.new_email_communication',
            toolbarButtons: { 		// alternate syntax to `'toolbarButtons': []` but with left/right alignment
				leftButtons: {
					buttons: [
						'bold', 'italic', 'underline', 'formatOL', 'formatUL',
						'outdent', 'indent', 'textColor', 'backgroundColor',
						'insertLink', 'insertImage', 'clearFormatting'
					],
					align: 'left',
					buttonsVisible: 12 // above buttons count
				},
				rightButtons: {
					buttons: ['insertCannedResponse'],
					align: 'right'
				}
			},
            parseCannedResponsePlaceholders: true,
            placeholderModules: ['ticket', 'ticket_fields', 'helpdesk', 'alert', 'requester']
        }
    }
];

export {
    DESCRIPTION,
    NEW_COMMUNICATION_FORM_FIELDS,
};
