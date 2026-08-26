# frozen_string_literal: true

module Change
  module RiskManagement
    module FilterComponentSourceDataRiskFields
      include BusinessRules::Constants
      include Change::RiskManagement::Constants

      PROFILE_CALENDAR_CHECKBOX_FIELDS = %w[
        wf_maintenance_window_present maintenance_window_breached wf_blackout_window
      ].freeze

      private

      def change_risk_agent_choices_hash(translate)
        agents = agents_for_change_risk_field_choices
        allowed = Agent.exclude_ba_agents(agents.map(&:user_id).uniq).to_set
        build_change_risk_agent_label_hash(agents, allowed, translate)
      end

      def agents_for_change_risk_field_choices
        if Workspace.current.global_workspace?
          Account.current.workspaces.visible.select(&:non_global_it_like_template?).flat_map(&:agents_from_cache)
        else
          Workspace.current.agents_from_cache
        end
      end

      def build_change_risk_agent_label_hash(agents, allowed, translate)
        agents.select { |a| allowed.include?(a.user_id) }.uniq(&:user_id).each_with_object({}) do |agent, hash|
          hash[agent.user.id] = translate ? agent.user.name : agent.user.name_with_suffix
        end
      end

      def add_profile_modeling_property_fields
        mod = change_module_row
        return unless mod
        return if choice_list_includes_name?(mod[:choices], 'attachment_present')

        mod[:choices] << build_risk_assessment_field(
          name: 'attachment_present', field_type: 'custom_dropdown',
          dom_type: 'dropdown_blank', category: CATEGORY_PROPERTIES, choices: profile_attachment_included_choices
        )
      end

      def choice_entry_name(entry)
        (entry[:name] || entry['name']).to_s
      end

      def choice_list_includes_name?(choices, field_name)
        choices.to_a.any? { |c| choice_entry_name(c) == field_name }
      end

      def add_narrow_policy_risk_assessment_fields
        mod = change_module_row
        return unless mod

        add_narrow_policy_core_property_fields(mod)
        add_narrow_policy_calendar_fields(mod)
      end

      def add_narrow_policy_core_property_fields(mod)
        ensure_narrow_policy_property_row(mod, name: 'created_at', field_type: 'custom_date', raw_dom_type: 'date')
        ensure_narrow_policy_property_row(mod, name: 'requester_id', field_type: 'default_requester', raw_dom_type: 'requester')
      end

      def ensure_narrow_policy_property_row(mod, name:, field_type:, raw_dom_type:)
        return if choice_list_includes_name?(mod[:choices], name)

        mod[:choices] << build_risk_assessment_field(
          name: name, field_type: field_type,
          dom_type: dom_type_for_ui(raw_dom_type), category: CATEGORY_PROPERTIES
        ).merge(type: 'Itil::ChangeField', label: change_risk_field_label(name, default_for_fields: name.to_s.humanize))
      end

      def add_narrow_policy_calendar_fields(mod)
        choices = boolean_true_false_choices
        CHANGE_RISK_NARROW_POLICY_CALENDAR_FIELD_NAMES.each do |name|
          next if choice_list_includes_name?(mod[:choices], name)

          mod[:choices] << build_risk_assessment_field(
            name: name,
            field_type: 'custom_checkbox', dom_type: 'checkbox',
            category: CATEGORY_CALENDAR, choices: choices
          )
        end
      end

      def apply_narrow_policy_filter!(response)
        return response unless context_type == CONTEXT_TYPE_POLICY

        response.each do |module_data|
          next unless module_data[:choices].is_a?(Array)

          module_data[:choices] = dedupe_choices_by_name(
            module_data[:choices].select { |c| narrow_policy_keeps_choice?(c) }
          )
        end
        response
      end

      def dedupe_choices_by_name(choices)
        seen = {}
        choices.each_with_object([]) do |c, acc|
          n = choice_entry_name(c)
          next if n.blank? || seen[n]

          seen[n] = true
          acc << c
        end
      end

      def narrow_policy_keeps_choice?(choice)
        field_data = choice.to_h.with_indifferent_access
        category = field_data[:category].to_s
        name = choice_entry_name(choice)

        case category
        when CATEGORY_CALENDAR
          CHANGE_RISK_NARROW_POLICY_CALENDAR_FIELD_NAMES.include?(name)
        when CATEGORY_PLANNING
          narrow_policy_keeps_planning_choice?(field_data, name)
        when CATEGORY_PROPERTIES, ''
          narrow_policy_keeps_property_bucket_choice?(field_data, name, category)
        else
          false
        end
      end

      def narrow_policy_keeps_planning_choice?(field_data, name)
        return false if CHANGE_RISK_FILTER_EXCLUDED_PLANNING_NAMES.include?(name)
        return true if CHANGE_RISK_FILTER_PLANNING_FIELD_NAMES.include?(name)
        return true if field_data[:type].to_s == 'Itil::ChangeAnalysisField'

        false
      end

      def narrow_policy_keeps_property_bucket_choice?(field_data, name, category)
        return false if CHANGE_RISK_NARROW_POLICY_PROPERTY_EXCLUDED.include?(name)
        return true if CHANGE_RISK_NARROW_POLICY_PROPERTY_ALLOWLIST.include?(name)

        ft = field_data[:field_type].to_s
        return true if category == CATEGORY_PROPERTIES && (ft.start_with?('custom_') || ft == 'nested_field')

        false
      end

      def add_risk_assessment_fields
        mod = change_module_row
        return unless mod

        add_properties_fields(mod)
        add_calendar_risk_fields(mod)
        add_approval_fields(mod)
        add_associations_fields(mod)
        add_devops_fields(mod)
      end

      def add_properties_fields(mod)
        mod[:choices] << build_risk_assessment_field(
          name: 'attachment_present', field_type: 'custom_dropdown',
          dom_type: 'dropdown_blank', category: CATEGORY_PROPERTIES, choices: profile_attachment_included_choices
        )
      end

      def add_calendar_risk_fields(mod)
        mod[:choices] << build_risk_assessment_field(
          name: 'changes_in_maintenance_window_count',
          field_type: 'custom_number', dom_type: 'number', category: CATEGORY_CALENDAR
        )
        PROFILE_CALENDAR_CHECKBOX_FIELDS.each do |field_name|
          mod[:choices] << build_risk_assessment_field(
            name: field_name,
            field_type: 'custom_dropdown', dom_type: 'dropdown_blank', category: CATEGORY_CALENDAR,
            choices: profile_calendar_signal_choices_for(field_name)
          )
        end
      end

      def add_approval_fields(mod)
        mod[:choices] << build_risk_assessment_field(
          name: 'approval_status',
          field_type: 'default_approval_status', dom_type: 'dropdown', category: CATEGORY_APPROVAL,
          choices: approval_status_choices
        )
      end

      def add_associations_fields(mod)
        mod[:choices] << build_risk_assessment_field(
          name: 'associated_to_incidents_or_problems',
          field_type: 'custom_dropdown', dom_type: 'dropdown_blank', category: CATEGORY_ASSOCIATIONS,
          choices: profile_true_not_true_choices
        )
        %w[
          associated_incident_caused_count associated_incident_count
          associated_problem_count
        ].each do |field_name|
          mod[:choices] << build_risk_assessment_field(
            name: field_name, field_type: 'custom_number',
            dom_type: 'number', category: CATEGORY_ASSOCIATIONS
          )
        end
        if release_enabled?
          mod[:choices] << build_risk_assessment_field(
            name: 'associated_release_present', field_type: 'custom_dropdown',
            dom_type: 'dropdown_blank', category: CATEGORY_ASSOCIATIONS, choices: boolean_empty_choices
          )
        end
        mod[:choices] << build_risk_assessment_field(
          name: 'associated_itil_tasks_count',
          field_type: 'custom_number', dom_type: 'number', category: CATEGORY_ASSOCIATIONS
        )
        return unless freshrelease_enabled?

        %w[associated_project_count associated_project_tasks_count].each do |field_name|
          mod[:choices] << build_risk_assessment_field(
            name: field_name, field_type: 'custom_number',
            dom_type: 'number', category: CATEGORY_ASSOCIATIONS
          )
        end
      end

      def add_devops_fields(mod)
        return unless devops_enabled?

        %w[devops_work_items_count devops_pull_requests_count devops_pipeline_runs_count].each do |field_name|
          mod[:choices] << build_risk_assessment_field(
            name: field_name, field_type: 'custom_number',
            dom_type: 'number', category: CATEGORY_DEVOPS
          )
        end
      end

      def build_risk_assessment_field(name:, field_type:, dom_type:, category:, choices: {}, data_source: nil, label_key: nil)
        label_key = name if label_key.nil?
        field = {
          name: name, label: risk_assessment_label(label_key), field_type: field_type, dom_type: dom_type,
          category: category, choices: choices, module_name: CHANGE
        }
        field[:data_source] = data_source if data_source.present?
        field
      end

      def risk_assessment_label(field_name)
        change_risk_field_label(field_name)
      end

      def boolean_selected_not_selected_choices
        { 'true' => I18n.t("#{I18N_PREFIX}.choices.boolean.selected"),
          'false' => I18n.t("#{I18N_PREFIX}.choices.boolean.not_selected") }
      end

      def boolean_yes_no_choices
        { 'true' => I18n.t("#{I18N_PREFIX}.choices.boolean.yes"),
          'false' => I18n.t("#{I18N_PREFIX}.choices.boolean.no") }
      end

      def boolean_true_false_choices
        { 'true' => I18n.t("#{I18N_PREFIX}.choices.boolean.true"),
          'false' => I18n.t("#{I18N_PREFIX}.choices.boolean.false") }
      end

      def profile_attachment_included_choices
        { 'true' => I18n.t("#{I18N_PREFIX}.choices.attachment.included"),
          'false' => I18n.t("#{I18N_PREFIX}.choices.attachment.not_included") }
      end

      def profile_true_not_true_choices
        { 'true' => I18n.t("#{I18N_PREFIX}.choices.boolean_true_not_true.true"),
          'false' => I18n.t("#{I18N_PREFIX}.choices.boolean_true_not_true.false") }
      end

      def profile_calendar_signal_choices_for(field_name)
        case field_name
        when 'wf_maintenance_window_present' then boolean_empty_choices
        when 'maintenance_window_breached', 'wf_blackout_window' then profile_true_not_true_choices
        else boolean_true_false_choices
        end
      end

      def boolean_empty_choices
        { 'true' => I18n.t("#{I18N_PREFIX}.choices.boolean.is_not_empty"),
          'false' => I18n.t("#{I18N_PREFIX}.choices.boolean.is_empty") }
      end

      def approval_status_choices
        Itil::Approval.translate_approval_name_by_token(Itil::Approval::APPROVAL_NAMES_BY_KEY)
          .except(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:peer_responded])
      end

      def devops_enabled?
        Account.current.features_included?(:devops_platform)
      end

      def freshrelease_enabled?
        (Account.current.features_included?(:freshrelease) || Account.current.features_included?(:fr_project)) && Account.current.fr_app.present?
      end

      def release_enabled?
        Account.current.itil_enabled?
      end

      def expand_change_into_three_modules(modules_array)
        modules_array.flat_map do |mod|
          name = mod[:name] || mod['name']
          next [deep_stringify(mod)] unless name.to_s == CHANGE

          choices = mod[:choices] || mod['choices'] || []
          properties, planning, calendar = filter_and_group_choices(choices)
          [
            build_change_module(CHANGE_PROPERTIES, I18n.t("#{I18N_PREFIX}.categories.properties"), properties),
            build_change_module(CHANGE_PLANNING, I18n.t("#{I18N_PREFIX}.categories.planning"), planning),
            build_change_module(CHANGE_CALENDAR, I18n.t("#{I18N_PREFIX}.categories.calendar"), calendar)
          ]
        end.compact
      end

      def build_change_module(name, label, choices)
        {
          'name' => name,
          'label' => label,
          'choices' => deep_stringify_array(choices_with_dom_type(choices))
        }
      end

      def choices_with_dom_type(choices)
        choices.map do |c|
          h = c.dup
          h['dom_type'] = (h['dom_type'] || h[:dom_type]).presence || 'text'
          h
        end
      end

      def filter_and_group_choices(choices)
        properties = []
        planning = []
        calendar = []

        choices.each do |choice|
          name = choice_entry_name(choice)
          category = (choice[:category] || choice['category']).to_s

          if category == CATEGORY_CALENDAR
            calendar << choice if calendar_field_allowed_for_expand?(name)
          elsif category == CATEGORY_PLANNING
            planning << choice unless CHANGE_RISK_FILTER_EXCLUDED_PLANNING_NAMES.include?(name)
          else
            properties << choice if change_property_field_allowed?(name, category)
          end
        end

        [properties, planning, calendar]
      end

      def calendar_field_allowed_for_expand?(name)
        return CHANGE_RISK_NARROW_POLICY_CALENDAR_FIELD_NAMES.include?(name.to_s) if context_type == CONTEXT_TYPE_POLICY

        CHANGE_RISK_FILTER_CALENDAR_FIELDS.include?(name.to_s)
      end

      def change_property_field_allowed?(name, category)
        return profile_expand_property_allowed?(name) if context_type == CONTEXT_TYPE_PROFILE
        return true if context_type == CONTEXT_TYPE_POLICY

        false
      end

      def profile_expand_property_allowed?(name)
        return false if CHANGE_RISK_POLICY_PROPERTY_STANDARD_DENYLIST.include?(name)

        true
      end

      def deep_stringify(obj)
        case obj
        when Hash
          obj.transform_keys(&:to_s).transform_values { |v| deep_stringify(v) }
        when Array
          obj.map { |e| deep_stringify(e) }
        else
          obj
        end
      end

      def deep_stringify_array(ary)
        ary.map { |e| deep_stringify(e) }
      end
    end
  end
end
