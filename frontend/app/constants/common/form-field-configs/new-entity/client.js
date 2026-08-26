import deepMerge from 'deepmerge';

const overwriteMerge = (sourceArray, destinationArray) => destinationArray;

const NEW_CLIENT_FIELD_CONFIG = deepMerge(
	{},
	{
		domain: {
			fieldClasses: '',
			fieldOptions: {
				multiple: true,
				allowClear: true,
				creatable: true,
				noMatchesMessage: 'fs.clients.email_domains.noMatchesMessage',
				searchMessage: 'fs.clients.email_domains.searchMessage',
				minSearchCharLength: 1,
				optionsComponent: 'module-clients/common/email-domain-option',
			},
		},
		state: {
			allowNull: false,
			fieldOptions: {
				allowClear: false,
			},
		},
		portal: {
			fieldOptions: {
				optionsComponent: 'module-clients/common/msp-portal-value-group',
				selectedItemComponent: 'module-clients/common/msp-portal-value-selected',
				searchEnabled: true,
				searchUrlParam: 'query',
				ignoreSearchUrlPath: true,
				allowClear: true,
				multiple: false,
				creatable: false,
				noMatchesMessage: 'fs.clients.map_support_portal.no_portals_found',
				searchPlaceholder: 'fs.clients.map_support_portal.portal_placeholder'
			},
			placeholder: 'fs.common.none',
			optionTargetPath: 'portals',
			optionLabelPath: 'name',
			optionValuePath: 'id',
			fieldClasses: 'portal-search-field',
		},
	},
	{ arrayMerge: overwriteMerge }
);

export { NEW_CLIENT_FIELD_CONFIG };
