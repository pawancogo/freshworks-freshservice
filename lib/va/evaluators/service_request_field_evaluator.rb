# frozen_string_literal: true

module Va
  module Evaluators
    class ServiceRequestFieldEvaluator < FieldEvaluatorBase
      include Workflow::Evaluators::Helpers

      # Usage :
      # evaluate_on = Helpdesk::Ticket.find(640)
      # evaluator = Va::Evaluators::NodeEvaluatorOrchestrator.new(nil, nil, evaluate_on, nil, nil)
      # result = evaluator.evaluate(:service_request_fields, [{"name" => "id", "operator" => "includes", "parent_value" => "service_request_fields", "value" => "test_ms_2", "item_id" => 9}], {},  ["test_ms_2"])

      # Generic implementation for fetching fields
      # @param field_names [Array<String>] Array of field names
      # @return [Array] Array of field options
      def fetch_fields(field_names, condition_list = nil)
        Rails.logger.info "[ServiceRequestFieldEvaluator] fetching fields for field_names: #{field_names}"
        account = Account.current
        workspace = Workspace.current
        return [] if field_names.blank?

        condition = condition_list.first.with_indifferent_access
        entity = evaluate_on.requested_catalog_items.includes(:item).find_by(item_id: condition[:item_id])
        return [] if entity.blank?

        cached_fields = entity.item.flat_fields
        Rails.logger.info "[FIELD_EVALUATOR_BASE] cached_fields: #{cached_fields}"
        return [] unless cached_fields

        field_names.filter_map do |field_name|
          field = cached_fields.find { |field| field.name.to_s == field_name.to_s }
          next unless field
          [field, get_field_options(field, account, workspace)]
        end
      end

      # Gets field options for ticket fields
      # @param si_field [Object] The ticket field object
      # @param account [Account] The current account
      # @param workspace [Workspace] The current workspace
      # @return [Array] Array of field options
      def get_field_options(si_field, account, workspace)
        Rails.logger.info "[ServiceRequestFieldEvaluator] getting field options for si_field: #{si_field} and account: #{account} and workspace: #{workspace}"
        field_type = si_field.field_type
        Rails.logger.info "[ServiceRequestFieldEvaluator] field_type: #{field_type}"
        # Handle picklist field types
        return get_picklist_values_for_service_request(si_field) if PICKLIST_FIELD_TYPES.include?(field_type)
        # Try common field options
        common_options = get_common_field_options(field_type, si_field, account, workspace, "catalog")
        Rails.logger.info "[ServiceRequestFieldEvaluator] common_options: #{common_options}"
        return common_options if common_options.present?
        []
      end

      # Gets picklist values for a field (optimized implementation)
      # Uses pluck for better performance by only fetching required columns from database
      # @param field [Object] The field object
      # @return [Array] Array of picklist values as [id, value] pairs
      def get_picklist_values_for_service_request(field)
        Rails.logger.info "[FIELD_EVALUATOR_BASE] getting picklist values for field: #{field}"
        return [] unless field.respond_to?(:picklist_values)
        picklist_values = field.picklist_values
        return [] if picklist_values.nil?
        Rails.logger.info "[FIELD_EVALUATOR_BASE] picklist_values: #{picklist_values}"
        # Use pluck for optimal performance - only fetches value and id columns from database
        field_options = []
        picklist_values.each do |picklist_value|
          field_options << [picklist_value.value, picklist_value.id]
        end
        Rails.logger.info "[FIELD_EVALUATOR_BASE] field_options: #{field_options}"
        field_options
      end
    end
  end
end
