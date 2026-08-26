# frozen_string_literal: true
module Ticket
  class BulkTicketUpdateDelegator < BaseDelegator
    attr_accessor :ticket_fields, :current_context, :validation_context, :custom_fields

    validates :custom_fields, custom_field: {
      custom_fields: {
        validation_context: proc(&:validation_context),
        validatable_custom_fields: proc(&:validatable_custom_fields),
        request_params: proc(&:request_params_hash)
      }
    }

    validate_for_account :department_presence, mode: :msp, if: -> { department_id && attr_changed?('department_id_value') }

    def initialize(record, options)
      @ticket = record
      @ticket_fields = options[:ticket_fields]
      options[:custom_fields] ||= custom_lookup_field_values if Account.current.ticket_custom_lookup?
      check_params_set(options[:custom_fields]) if ParamsHelper.hash_like?(options[:custom_fields])
      check_params_set(options[:category_fields]) if options[:category_fields].present?
      @current_context = options[:current_context]
      @request_params = @custom_fields = options[:custom_fields]
      @validation_context = options[:validation_context]
      super record
    end

    def validatable_custom_fields
      @ticket.workspace.ticket_fields_and_picklist_values.visible_fields.active_ticket_fields.select(&:all_lookup_field?)
    end

    def custom_lookup_field_values
      lookup_data = @ticket.all_lookup_field_data
      return if lookup_data.blank?
      Account.current.all_ticket_lookup_fields.values.each_with_object({}) { |field, custom_field_hsh| custom_field_hsh[field.name] = lookup_data[field.prefered_ff_col] if field.bo_lookup? && lookup_data[field.prefered_ff_col].present? }
    end

    def request_params_hash
      @request_params
    end

    private

    def department_presence
      department = WorkspaceStrategies::Scoper::Base.new(mod: :departments, workspace: @ticket.workspace).call.where(id: department_id).first
      @errors.add(:department_id, message: CustomTranslate.by_strategy('helpdesk.tickets.invalid', value: 'Department')) if department.nil?
    end
  end
end
