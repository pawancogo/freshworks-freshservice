# frozen_string_literal: true
# moving the methods from Va::WfAutomationDefinition module to this helper module.
# Because, the below defined methods are used across `WorkspaceStrategies::Workflow::*`
# Scoped to `extend Va::WorkflowStrategyHelperMethods` in `WorkspaceStrategies::Workflow::*`, instead of doing `extend Va::WfAutomationDefinition`.

module Va
  module WorkflowStrategyHelperMethods
    STRATEGY_CONFIG_MODULE_TYPES = %w(ticket task).freeze
    MSP_GLOBAL_WORKSPACE_RESTRICT_LOCAL_LOOKUP = %i(locations departments requesters all_users).freeze
    WORKSPACE_EXCLUDED_CUSTOM_FIELD_TYPES = %i(custom_paragraph custom_text custom_url).freeze

    private

    def fetch_lookup_values(lf_field, module_name, wf_values)
      if Account.current.custom_lookup_supported_for?(module_name) && lf_field.bo_lookup?
        LookupFields::ViewHandler.bo_source_values(lf_field.bo_id, wf_values)
      else
        LookupFields::ViewHandler.get_datasource_value(lf_field.data_source, wf_values)
      end
    end

    def workflow_workspace_data(options = {})
      return {} unless Workspace.multi_workspace_mode? && check_global_workspace?
      {
        event: [:workspace_id, :workspace, :dropdown, [options[:any] || any].concat(options[:workspace_choices] || workspace_choices), 2],
        action: { name: :workspace_id, value: 'Assign to Workspace', domtype: :dropdown, choices: options[:workspace_choices] || workspace_choices, unique_action: true },
        condition: { name: :workspace_id, value: 'workspace', domtype: :multiple_select, operatortype: :listArray, choices: options[:workspace_choices] || workspace_choices }
      }
    end

    def check_global_workspace?
      Workspace.current.try(:global_workspace?)
    end

    def dep_hash(options = {})
      Account.current.department_search_enabled? ? department_search_filter(:autocomplete_multiple_select) : default_department_filter(:multiple_select, options)
    end

    def department_search_filter(dom_type)
      { domtype: dom_type, choices: [], data_url: '/search/autocomplete/departments' }
    end

    def default_department_filter(dom_type, options = {})
      { domtype: dom_type, choices: options[:department_list] || department_list }
    end

    def populate_node_choice(data)
      can_populate_value? ? data : nil
    end

    # Not removing the instance variable here, because it was previously used like `@can_populate_value ||=`
    # In case this variable is used dynamically elsewhere, we assign it again to avoid regression issues.
    #
    # Note: We can either keep this for now or consider removing it completely in the future.
    # However, avoid using `@can_populate_value ||=` in this context.
    #
    # Reason: This method is called from a static module:
    # `WorkspaceStrategies::Helpers::Workflow::Itsm/Msp::BaseConfiguration`.
    # When called from a static method, this instance variable behaves like a class variable
    # and will not be reinitialized for new requests.
    def can_populate_value?
      @can_populate_value = !Workspace.current.global_workspace?
    end

    def send_approval_mail(options = {})
      { name: :send_approval_mail, value: send_approval_mail_text, domtype: :multiple_select,
        choices: (options[:approvers_choices] || approvers_choices.unshift(lookup_choices)), unique_action: true, place_holder: I18n.t('dispatch.approval_mail_placeholder'),
        approval_types: (options[:approval_choices] || approval_choices), from_email_choices: (options[:reply_emails] || reply_emails),
        meta: approval_group_meta('ticket') }
    end

    def send_approval_mail_text
      if Account.current.parallel_approvals?
        I18n.t('admin.workflow.send_approval_email_to')
      else
        I18n.t('dispatch.send_approval_mail')
      end
    end

    def approval_group_meta(module_type)
      return { group: false } unless Account.current.parallel_approvals?

      resumption_types = Workflow::Constants::WORKFLOW_RESUMPTION_TYPES_BY_NAME.dup
      resumption_types[5] = "#{module_type}_approval_status"

      {
        group: true,
        filter: {
          name: 'request_for_approval', value: I18n.t('admin.workflow.request_for_approval'),
          domtype: :approval_mail_group, unique_action: true
        },
        proceed_when_types: resumption_types,
        chain_rules: Itil::Approval::APPROVAL_TYPE_NAMES_BY_KEY
      }
    end

    def action_dep_hash(options = {})
      if Account.current.department_search_enabled?
        { domtype: :autocomplete, data_url: '/search/autocomplete/departments' }
      else
        { domtype: :dropdown, choices: (options[:department_list] || department_list) }
      end
    end

    def construct_applicable_to_workspace_id(workspace_id)
      return Account.current.workspaces.all_workspaces.map(&:display_id) if workspace_id.to_i.eql?(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
      [workspace_id.to_i, Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
    end

    # if any changes done here, add changes for auditlog file as well
    # lib/activities_log/transformers/modules/condition_nodes_transformer.rb::freddy_suggestion
    def freddy_suggestion
      [[0, I18n.t("admin.workflow.freddy_thank_you")]]
    end

    def add_workspace_filters(filter_hash, options)
      filter_hash['workspace'] = [
        { name: :client_display_id, value: I18n.t('js_translations.common.client_name'), domtype: :autocomplete_multiple_select, data_url: '/search/autocomplete/workspaces', operatortype: :multi_dropdown, choices: [] },
        { name: :email_domain, value: I18n.t('js_translations.common.client_email_domain'), domtype: :text, operatortype: :text }
      ]
      add_workspace_custom_filters(filter_hash['workspace'], options)
    end

    def add_workspace_custom_filters(filter_hash, options)
      cf = Account.current.workspace_form_from_cache.active_fields.select { |field| field.custom? && WORKSPACE_EXCLUDED_CUSTOM_FIELD_TYPES.exclude?(field.field_type) }
      return if cf.blank?

      special_case = [options[:none]]
      filter_hash.push({ name: -1, value: options[:line_separator] })
      cf.each do |field|
        filter_hash.push({
          name: field.name,
          value: RailsFullSanitizer.sanitize(field.label),
          field_type: field.field_type,
          domtype: field.dom_type,
          choices: (field.field_type.to_sym == :custom_dropdown) ? (special_case + field.translated_choices) : [],
          action: :set_custom_field,
          operatortype: Va::Constants::CF_WF_OPERATOR_TYPES.fetch(field.field_type.to_s, 'text'.freeze),
          effective_domtype: field.dom_type
        })
      end
    end

    def service_catalog?
      ::Account.current.features_included?(:service_catalog)
    end
  end
end
