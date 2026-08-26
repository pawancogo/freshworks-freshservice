module Itil::RequesterGroupsHelper
	include Cmdb::LocationsHelper
	include UserFieldGroupsHelper

	def title(text)
		msp_content_change("itil.requester_groups.#{text}")
	end

	def get_onboarding_groups 
		current_account.employee_onboarding_groups
	end

	def get_requesters_details(requesters)
    	req = []
    	requesters.each do |re|
			workspaces = WorkspaceBlueprint.render_as_hash(re.member_workspaces, view: :autocomplete).to_json
			arr = ["{id:#{re.id}, name:'#{escape_javascript(re.name)}',email:'#{escape_javascript(re.email)}',avatar_url:'#{re.avatar.try(:expiring_url, :thumb, 300)}', vip_user: #{re.vip_user}, workspaces: #{workspaces}}"]
			req << arr
    	end
    	req.join(',')
  	end

  	def get_filter_config_data
			filter_hash = [
				({ name: 'departments', label: (msp_enabled? ? t('admin.home.index.companies') : t('admin.home.index.departments')), choices: [], field_type: 'custom_operator_list' } if field_visible?('departments')),
				{ name: 'job_title', label: t('itil.requester_import.job_title'), choices: User.unique_job_titles(current_account).map { |title| { id: title, name: title } }, field_type: 'text_with_list' },
				({ name: 'location', label: t('user.location'), choices: get_location_tree, field_type: 'belongs_to' } if field_visible?('location')),
				{ name: 'language', label: t('itil.requester_import.language'), field_type: 'multiselect_choicelist', choices: Va::Constants::AVAILABLE_LOCALES.map { |lan| { id: lan[0], name: lan[1] } } },
				{ name: 'time_zone', label: t('itil.requester_import.time_zone'), field_type: 'multiselect_choicelist', choices: Va::Constants::AVAILABLE_TIMEZONES.map { |tz| { id: tz[0], name: tz[1] } } },
				({ name: 'reporting_manager_id', label: t('user.reporting_manager'), field_type: 'custom_operator_list', choices: [] } if field_visible?('reporting_manager_id')),
				{ name: 'email_domains', label: t('user.email_domain'), field_type: 'custom_text', choices: [] },
				{ name: 'vip_user', label: t('itil.requesters.vip_user'), field_type: 'default_vip_user' },
				({ name: 'belongs_to_workspace_ids', label: t('clients.client'), field_type: 'custom_operator_list', choices: [] } if field_visible?('belongs_to_workspace_ids'))
			].compact!

			special_case = {'' => t("none")}
			custom_fields = accessible_user_dropdown_fields
			custom_fields.each do |custom_field|
				choice_hash = custom_field.choices.each_with_object({}) { |obj, hash| hash[obj[:name]] = obj[:name] }
				filter_hash.push({ name: custom_field.name, label: custom_field.label, field_type: "choicelist", choices: special_case.merge(choice_hash), hasObjectChoices: true})
			end
			# fetching text and phone custom fields
			str_custom_fields = accessible_user_string_fields
			str_custom_fields.each do |custom_field|
				filter_hash.push({ name: custom_field.name, label: custom_field.label, field_type: "multi_tags", choices: []})
			end
			filter_hash
  	end

  	def get_location_tree
			scoper = WorkspaceStrategies::Scoper::Base.new(mod: :cmdb_locations, workspace: Workspace.current).call
			locations = location_tree(scoper.select('id, name, ancestry').arrange(order: :name))
			locations.unshift({data: I18n.t('filter_options.none'), metadata: {id: "", level: 0, name: I18n.t('filter_options.none')}})
  	end

  	def get_value_arr_from_filter(field)
    	@requester_group.filter_data[:filters].map { |hash| hash["value"] if hash["name"] == field }.flatten.compact
    end

	def field_visible?(field)
		WorkspaceStrategies::Helpers::RequesterGroup.fetch(:field_condition_allowed?, field)
	end

	def parse_requester_group_filter
		@requester_group.filter_data[:filters].each do |filter|
			sanitize_rq_filter(filter.symbolize_keys)
		end
	end

	def requester_edit_routes(workspace_id, object)
		edit_workspaces_requester_group_path(workspace_id, object)
	end

	def sanitize_rq_filter(filter)
		return unless %w(job_title time_zone).include?(filter[:name])
		filter[:value].is_a?(Array) ? filter[:value].map { |value| value.gsub!('&amp;', '&') } : filter[:value]&.gsub!('&amp;', '&')
	end
end
