# frozen_string_literal: true

module Change
  module RiskManagement
    class FilterComponentSourceData < Base
      include BusinessRules::FilterComponentHelper
      include BusinessRules::Constants
      include Change::RiskManagement::Constants
      include FilterComponentSourceDataRiskFields

      attr_reader :item, :params, :modules, :context_type

      def initialize(item: nil, params:, options: {})
        @item = item
        @params = params
        @modules = filter_supported_modules(params[:modules] || [CHANGE])
        @context_type = resolve_context_type(params[:context_type])
        super(validator: options[:validator], delegator: options[:delegator])
      end

      def call
        return false if invalid_params?

        set_locale
        initialize_mod
        strategy.before_populate
        populate_response
      end

      private

      def strategy
        @strategy ||= FieldStrategies::Registry.strategy_for(context_type).new(service: self)
      end

      def resolve_context_type(type)
        return DEFAULT_CONTEXT_TYPE if type.blank?

        SUPPORTED_CONTEXT_TYPES.include?(type) ? type : DEFAULT_CONTEXT_TYPE
      end

      def filter_supported_modules(mods)
        mods.select { |mod| SUPPORTED_MODULES.include?(mod) }
      end

      def set_locale
        Helpdesk::Utils::LocaleMethods.set_locale
      end

      def initialize_mod
        @label_hash = modules.index_with { |mod| get_label(mod) }
      end

      def get_label(module_name)
        I18n.t("js_translations.change_risk_management.filter_component.#{module_name}")
      end

      def populate_response
        @response = filter_component_source_data
        add_profile_modeling_property_fields if context_type == CONTEXT_TYPE_PROFILE && !strategy.include_risk_assessment_fields?
        add_narrow_policy_risk_assessment_fields if context_type == CONTEXT_TYPE_POLICY
        add_risk_assessment_fields if context_type == CONTEXT_TYPE_PROFILE
        @response = strategy.after_populate(@response)
        strip_change_risk_filter_date_choices_pending_ui!(@response)
        @response = expand_change_into_three_modules(@response)
        @response
      end

      # Remove this method and its call in #populate_response when the filter UI supports date fields.
      def strip_change_risk_filter_date_choices_pending_ui!(response)
        response.each do |m|
          next unless (m[:name] || m['name']).to_s == CHANGE
          ch = m[:choices] || m['choices']
          next if ch.blank?

          m[:choices] = ch.reject { |r| r.to_h.with_indifferent_access[:dom_type].to_s == 'date' }
        end
        response
      end

      def change_module_row
        @response.detect { |m| (m[:name] || m['name']).to_s == CHANGE }
      end

      def filter_comp_fields
        workspace.change_fields_from_cache(true) + workspace.change_planning_fields_from_cache
      end

      def load_field_choices(field, module_name, translate = false)
        if non_user_module?(module_name) && !ignore_loading_field_choices?(field) &&
           module_name.to_s == CHANGE && field.field_type.to_s == 'default_agent'
          return change_risk_agent_choices_hash(translate)
        end

        super
      end

      def get_i18_path(field)
        (field.type == 'Itil::ChangeAnalysisField') ? 'change_planning_fields.fields' : 'change_fields.fields'
      end

      def alter_field_data(field, field_data)
        field_data[:type] = field.type if %w[Itil::ChangeField Itil::ChangeAnalysisField].include?(field&.type)
        field_data[:category] = determine_field_category(field)
        field_data[:dom_type] = dom_type_for_ui(field_data[:dom_type]).presence || 'text'
        normalize_change_risk_nested_parent_field_type_for_filter!(field, field_data)
        original_name = field_data[:name].to_s
        api_field_name = change_risk_filter_component_api_field_name(original_name)
        field_data[:label] = change_risk_field_label(api_field_name, default_for_fields: field_data[:label])
        field_data[:name] = api_field_name
      end

      def normalize_change_risk_nested_parent_field_type_for_filter!(field, field_data)
        return unless field.is_a?(Itil::ChangeField)
        return unless field.nested_field?
        return if field.category_field?

        field_data[:field_type] = 'custom_dropdown'
      end

      def change_risk_filter_component_api_field_name(name)
        case name.to_s
        when 'email' then 'requester_id'
        when 'description_html' then 'description_text'
        when 'change_reason' then 'change_reason_description'
        when 'change_impact' then 'change_impact_description'
        when 'change_impact_description' then 'change_impact_description'
        when 'change_plan' then 'change_plan_description'
        when 'backout_plan' then 'backout_plan_description'
        when 'maintenance_window' then 'wf_maintenance_window_present'
        when 'overlapping_blackout_window' then 'wf_blackout_window'
        else name
        end
      end

      def alter_nested_field_data(nested_fields_data)
        nested_fields_data.each { |entry| entry[:category] = CATEGORY_PROPERTIES if entry.is_a?(Hash) }
      end

      def dom_type_for_ui(dom_type)
        return dom_type if dom_type.blank?
        return dom_type if UI_SUPPORTED_DOM_TYPES.include?(dom_type.to_s)

        DOM_TYPE_UI_MAP[dom_type.to_s] || dom_type
      end

      def change_risk_field_label(name, default_for_fields: :__use_i18n_only__)
        fields_path = "#{I18N_PREFIX}.fields.#{name}"
        from_fields =
          if default_for_fields == :__use_i18n_only__
            I18n.t(fields_path)
          else
            I18n.t(fields_path, default: default_for_fields)
          end
        return from_fields unless context_type == CONTEXT_TYPE_POLICY

        I18n.t("#{I18N_PREFIX}.policy_fields.#{name}", default: from_fields)
      end

      def determine_field_category(field)
        (field.type == 'Itil::ChangeAnalysisField') ? CATEGORY_PLANNING : CATEGORY_PROPERTIES
      end

      def get_fields_by_module(module_name)
        case module_name
        when AGENT
          agent_filter_fields
        else
          super
        end
      end

      def requester_filter_fields
        return [] unless account.respond_to?(:contact_form)

        account.contact_form.contact_fields_from_cache.select { |field| field.name.in?(CONTACT_FIELDS) }
      end

      def agent_filter_fields
        []
      end

      def nscname
        NSCNAME
      end

      def should_render?
        false
      end

      def action
        :filter_component_source_data
      end

      def user_association_fields_hash(_current_module, _group_id_name, include_requester_groups: false)
        {
          'requester_group_ids' => -> { requester_group_field_hash },
          'department_ids' => -> { department_field_hash }
        }
      end

      def add_association_fields
        super
        add_agent_association_fields if modules.include?(AGENT)
      end

      def add_agent_association_fields
        agent_module = @widget_data.detect { |m| m[:name].eql?(AGENT) }
        return if agent_module.blank?

        agent_module[:choices] << build_agent_group_field
      end

      def build_agent_group_field
        { name: 'group_ids', label: I18n.t('admin.groups'), field_type: 'multiselect_choicelist',
          dom_type: 'dropdown_blank', choices: agent_group_choices, module_name: AGENT }
      end

      def agent_group_choices
        hash = ::WorkspaceStrategies::Helpers::User.fetch('agent_group_hash')
        return { '' => I18n.t('admin.none') } if hash.blank?

        { '' => I18n.t('admin.none') }.merge(hash.sort_by { |_id, name| name.to_s.downcase }.to_h)
      end
    end
  end
end
