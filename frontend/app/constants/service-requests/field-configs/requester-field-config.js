import FieldUtils from 'freshservice/utils/field-utils';
import { FROALA_TOOLBAR_OPTIONS_DEFAULT as FROALA_TOOLBAR_OPTIONS_WITH_CANNED_RESPONSE } from 'freshservice/constants/froala-editor/with-canned-response';
import ENV from 'freshservice/config/environment';

export default ({ intl, canAddNewUser, reqForLookup, itemId, currentAccount }) => {
	var fields = [{
			name         : 'email-component',
			inputType    : 'render-component',
			fieldOptions : {
				componentPath : 'app-components/requester-fields/requester-yield'
			},
			fields       : [{
				name                : 'email',
				label               : intl.t('fs.common.requester'),
				inputType           : 'auto-complete',
				editable            : true,
				required            : true,
				fields              : [],
				optionLabelPath     : 'details',
				optionTargetPath    : 'results',
				renderInPlace       : true,
				fieldClasses        : 'requester-field',
				link                : '/search/autocomplete/requesters',
				searchEnabled       : true,
				minSearchCharLength : 2,
				fieldOptions        : {
					multiple           : false,
					creatable          : canAddNewUser,
					allowCreateOnBlur  : canAddNewUser,
					allowRenderLikeSIC : false,
					modifySearchQuery: FieldUtils.modifyEmailSearchQuery
				}
			}]
		},
		{
			name         : 'addCC',
			inputType    : 'render-component',
			fieldOptions : {
				componentPath : 'app-components/requester-fields/add-cc'
			},
			fields       : [{
				name             : 'ccEmails',
				label            : intl.t('fs.request_items.catalog_detail.cc'),
				placeholder      : intl.t('fs.common.search'),
				inputType        : 'auto-complete',
				editable         : true,
				required         : false,
				fields           : [],
				optionLabelPath  : 'details',
				optionTargetPath : 'results',
				renderInPlace    : true,
				fieldClasses     : 'add-cc-field',
				link             : '/search/autocomplete/requesters',
				fieldOptions     : {
					multiple  : true,
					creatable : true,
					allowCreateOnBlur: canAddNewUser,
					allowCommaSeparatedValues: canAddNewUser,
					modifySearchQuery: FieldUtils.modifyEmailSearchQuery
				}
			}]
		},
		{
			name         : 'reqForSomeone',
			inputType    : 'render-component',
			fieldOptions : {
				componentPath : 'module-service-request/detail/request-for-someone'
			},
			fields       : [{
				name             : 'requestedFor',
				label            : intl.t('fs.request_items.catalog_detail.request_for'),
				placeholder      : intl.t('fs.common.search'),
				inputType        : 'auto-complete',
				editable         : true,
				required         : true,
				fields           : [],
				optionLabelPath  : 'details',
				optionTargetPath : 'results',
				renderInPlace    : true,
				fieldClasses     : 'request-for-someone',
				link             : reqForLookup ? `/requested_for_choices?item_id=${itemId}` : '/search/autocomplete/requesters',
				fieldOptions     : {
					multiple  : false,
					creatable : canAddNewUser,
					allowCreateOnBlur: canAddNewUser,
					modifySearchQuery: FieldUtils.modifyEmailSearchQuery,
					allowRenderLikeSIC : false,
					optionsComponent: 'ui-components/dropdown/options-component/service-request/requester-for'
				}
			}]
		}
	];

	if(currentAccount.hasTempFeature('service_request_description')) {
		fields.push({
			name                : 'description',
			label               : intl.t('fs.common.description'),
			inputType           : 'textarea-field',
			editable            : true,
			required            : false,
			fields              : [],
			fieldClasses        : 'description-field',
			fieldOptions: {
				...FROALA_TOOLBAR_OPTIONS_WITH_CANNED_RESPONSE.fieldOptions,
				toolbarButtons: {
					...FROALA_TOOLBAR_OPTIONS_WITH_CANNED_RESPONSE.fieldOptions.toolbarButtons,
					rightButtons: {
						buttons: []
					}
				},
				placeholderText: intl.t('fs.form.froala.description_textarea_placeholder'),
				hasCustomEvents: true,
				customEventsArray: [
					{
						event: 'wrapFont', // Wrap editor content with account font settings
						callback: null
					},
				],
				imageUploadURL: (ENV.environment === 'development')
				? `${ENV.APP.hostURL}/api/_/tickets/inline-images`
				: '/api/_/tickets/inline-images',
			}
		})
	}

	return fields
}
