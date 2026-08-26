# encoding: utf-8
module AutocompleteHelper

	MAX_SELECTION_SIZE = 100
	AUTOCOMPLETE_DEFAULTS = {
		analytics_users: {
											url: "/search/autocomplete/agents",
											container: "analytics_users",
											max_limit: 1,
											dropdownCss: 'analytics_users_dropdown',
											noMatchesString: 'js_translations.requesters_groups.no_matching_users_found',
											objectName: {
												singular: 'users.activations.user',
												plural: 'users.activations.users',
											}
		},
		requesters: {
											url: "/search/autocomplete/requesters",
											container: "requester",
											max_limit: 3,
											noMatchesString: 'itil.departments.requester_not_found',
											objectName: {
												singular: 'common_js_translations.requester.singular',
												plural: 'common_js_translations.requester.plural',
											}
		},
		departments: {
											url: "/search/autocomplete/departments",
											container: "department",
											max_limit: MAX_SELECTION_SIZE,
											noMatchesString: Account.current&.msp_enabled? ? 'user.no_department_msp' : 'user.no_department',
											objectName: {
												singular: 'module_names.department',
												plural: 'module_names.departments',
											}
		},
        applications:{
                                            url: '/api/_/applications',
                                            container: 'software',
                                            max_limit: MAX_SELECTION_SIZE,
																						noMatchesString: 'user.no_software_found',
																						objectName: {
																							singular: 'user.software',
																							plural: 'user.software',
																						}
				},
		d42_applications:{
			url: '/api/_/itam/software/autocomplete',
			min_input_length: 0,
			container: 'd42_software',
			max_limit: MAX_SELECTION_SIZE,
			noMatchesString: 'user.no_software_found',
			autoCompletePlaceHolder: 'cmdb.choose',
			objectName: {
				singular: 'user.software',
				plural: 'user.software',
			},
			module_name: 'd42_software'
		},
		d42_vendors:{
			url: '/api/_/itam/vendor/autocomplete',
			min_input_length: 0,
			container: 'd42_vendor',
			max_limit: MAX_SELECTION_SIZE,
			noMatchesString: 'user.no_vendor_found',
			autoCompletePlaceHolder: 'cmdb.choose',
			objectName: {
				singular: 'user.vendor',
				plural: 'user.vendors',
			},
			module_name: 'd42_vendor'
		},
		vendors_component:{
			url: '/api/_/vendors/list',
			min_input_length: 0,
			container: 'vendors_component',
			max_limit: MAX_SELECTION_SIZE,
			noMatchesString: 'user.no_vendor_found',
			autoCompletePlaceHolder: 'cmdb.choose',
			objectName: {
				singular: 'user.vendor',
				plural: 'user.vendors',
			},
			module_name: 'vendors_filter_asset'
		}
	}

	def render_autocomplete args={}
		render(partial: "helpdesk/shared/autocomplete_select", locals: (AUTOCOMPLETE_DEFAULTS[args[:type]] || {}).merge(args))
	end

end