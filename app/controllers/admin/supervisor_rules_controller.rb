class Admin::SupervisorRulesController < Admin::VaRulesController
  include RestrictPlaceholdersMethods
  include Admin::SupervisorRulesHelper

  verify_workspace_access! mod: :supervisor_rules
  before_action :validate_restricted_placeholders, only: [:create, :update], unless: -> { Account.current.old_sandbox? }
  before_action :validate_edit_placeholders, only: [:edit], unless: -> { Account.current.old_sandbox? }
  
  protected
  
    def scoper
      ws_rules_scoper ? Workspace.current.ws_supervisor_rules.active : Workspace.current.supervisor_rules
    end
    
    def all_scoper
      ws_rules_scoper ? Workspace.current.ws_supervisor_rules : Workspace.current.all_supervisor_rules
    end
    
    def human_name
      "Supervisor rule"
    end

    def get_event_performer
      []
    end

    def sanitize_params
      @based_on_value = params[nscname].delete('based_on')
    end

    def set_filter_data
      data = params[:filter_data].blank? ? [] : ActiveSupport::JSON.decode(params[:filter_data])
      filter_data = data << { based_on: @based_on_value }  if params[:filter_data].present?
      @va_rule.filter_data = filter_data
      set_nested_fields_data @va_rule.filter_data
    end

    def ws_rules_scoper
      action != :index
    end

    def build_object
      super
      @va_rule.position = all_scoper.maximum(:position).to_i + 1 if params[:va_rule].present?
    end

  private

    def accessible_permit_keys
      [:name, :description, :match_type, :active, :rule_type, :position, :filter_data, :based_on, :action_data]
    end

    def validate_restricted_placeholders
      return if params[:action_data].blank?
      action_data = params[:action_data]
      restricted_placeholder_supportable_module = true
      placeholder_validation = validate_placeholders(action_data, 'ticket', restricted_placeholder_supportable_module)
      return unless placeholder_validation
      flash[:error] = t('admin.workflow.restricted_fields_present', restricted_fields: placeholder_validation)
      redirect_back(fallback_location: root_path)
    end

    def validate_edit_placeholders
      va_rule_action_data = all_scoper.find(params[:id]).action_data
      email_subject = va_rule_action_data.map { |data| data[:email_subject] }.compact
      email_body = va_rule_action_data.map { |data| data[:email_body] }.compact
      # Validate the subject first
      subject_valid = email_subject.none? do |subject_placeholder|
        validate_placeholders(subject_placeholder, 'ticket')
      end

      # Only validate body if subject is valid
      if subject_valid
        body_valid = email_body.none? do |body_placeholder|
          validate_placeholders(body_placeholder, 'ticket')
        end
      end

      # If subject or body has invalid placeholders, set restricted_fields accordingly
      @has_restricted_placeholder = !(subject_valid && body_valid)
    end

    def build_supervisor_filters
      @is_supervisor = true
      filters_with_grouping
    end

    def resolve_dropdown_field_choices(field_data)
      case field_data[:name]
      when 'priority'
        field_data[:choices] = @ticket_priorities
      when 'ticket_type'
        field_data[:choices] = @ticket_types
      when 'status'
        field_data[:choices] = @ticket_statuses
      when 'source'
        field_data[:choices] = Helpdesk::TicketSource.active_source_choices_by_id(current_account)
      when 'responder_id'
        field_data[:choices] = @agents[1..-1]
      when 'group_id'
        field_data[:choices] = @groups[1..-1]
      when 'time_zone'
        field_data[:choices] = AVAILABLE_TIMEZONES
      when 'language'
        field_data[:choices] = AVAILABLE_LOCALES
      end
    end

    def add_lookup_actions(action_hsh)
      return if WorkspaceStrategies::Helpers::SupervisorRules.fetch('skip_lookup_actions?')
      super(action_hsh)
    end
end
