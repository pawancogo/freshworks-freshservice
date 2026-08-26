# frozen_string_literal: true

module Support
  class TicketMandatoryFieldValidator
    TICKET_FORM_FIELD_NAMES = {
      'agent' => 'responder_id',
      'group' => 'group_id',
      'department' => 'department_id',
      'description' => 'description_html',
      'requester' => 'email'
    }

    VALIDATABLE_CONDITIONS = %w( ticket current_entity )

    def initialize(params:)
      @params = params
      @account = Account.current
      @user = User.current
    end

    def valid?
      return true if !mandatory_field_validation_enabled?
      all_mandatory_fields_passed?
    rescue Exception => e
      Rails.logger.error "Error while validating mandatory fields #{e.message}"
      true
    end

    private

    def mandatory_field_validation_enabled?
      BaseRedis.sismember?(Redis::RedisKeys::VALIDATE_INCIDENT_MANDATORY_FIELDS, @account.id)
    end

    def all_mandatory_fields_passed?
      (all_mandatory_fields - user_passed_fields.keys - fields_impacted_by_br).empty?
    end

    def all_mandatory_fields
      mandatory_field_names.map { |name| TICKET_FORM_FIELD_NAMES[name] || name }
    end

    def mandatory_field_names
      fields.flat_map { |field| Support::TicketMandatoryFieldNames.new(params: user_passed_fields, field: field).call }.compact
    end

    def fields
      @user ? customer_editable_fields : customer_editable_fields.where.not(field_type: %w[custom_lookup custom_multi_lookup])
    end

    def customer_editable_fields
      ticket_fields.customer_editable.active_fields
    end

    def ticket_fields
      multi_workspace? ? workspace.ticket_fields : @account.ticket_fields
    end

    def multi_workspace?
      @account.multi_workspace_mode? && @params[:workspace_id].present?
    end

    def workspace
      @_workspace ||= Workspace.find_by(display_id: @params[:workspace_id])
    end

    def user_passed_fields
      passed_fields = flatten_fields(@params.except(:cmdb_requests_attributes, :device42_cmdb_requests_attributes).to_unsafe_h)
      passed_fields.select { |_field, value| value.to_s.present? }
                .transform_keys { |key| key.delete_suffix('_date') }
    end

    def fields_impacted_by_br
      br_rules.by_module(:ticket).where(state: BusinessRules::Constants::STATE[:active]).each_with_object([]) do |ticket_rule, field_names|
        action_data = ticket_rule.rule_data['action_data']
        condition_data = ticket_rule.rule_data['condition_data']
        field_names.concat(action_fields(action_data) + condition_fields(condition_data))
      end.uniq
    end

    def br_rules
      multi_workspace? ? workspace.business_rules : @account.business_rules
    end

    def action_fields(action_data)
      action_data['action'].flat_map do |action|
        Array(action['name']).select { |name| name.present? && !action['property'].eql?('message') }
      end
    end

    def condition_fields(condition_data)
      condition_data.flat_map do |_key, conditions|
        next [] unless conditions
        conditions.flat_map do |condition|
          Array(condition['name']).select do |name|
            name.present? && VALIDATABLE_CONDITIONS.include?(condition['evaluate_on'])
          end
        end
      end
    end

    def flatten_fields(fields, key = '')
      fields.each_with_object({}) do |(name, value), flat_fields|
        sub_key = name.to_s
        if value.is_a?(Hash)
          flat_fields.merge!(flatten_fields(value, sub_key))
        else
          flat_fields[TICKET_FORM_FIELD_NAMES[name] || sub_key] = value
        end
      end
    end
  end
end
