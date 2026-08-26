# frozen_string_literal: true

module Va
  module Evaluators
    class ChangeFieldEvaluator < FieldEvaluatorBase
      include Workflow::Evaluators::Helpers

      # Change-specific field type constants
      CHANGE_SPECIFIC_FIELDS = {
        DEFAULT_PRIORITY => :priorities_list,
        DEFAULT_IMPACT => :impact_list,
        DEFAULT_RISK => :risk_list,
        DEFAULT_CHANGE_TYPE => :type_list
      }.freeze

      # Usage :
      # evaluator = Va::Evaluators::ChangeFieldEvaluator.new(Itil::Change.last)
      # evaluator.evaluate(["change_type"], [{"parent_value": "change_fields","value": "change_type"}], {})

      protected

      # @return [String] The field collection name for change fields
      def field_collection_name
        "change"
      end

      # @return [String] The default entity type for change fields
      def default_entity_type
        "change"
      end

      private

      # Gets field options for change fields
      # @param change_field [Object] The change field object
      # @param account [Account] The current account
      # @param workspace [Workspace] The current workspace
      # @return [Array] Array of field options
      def get_field_options(change_field, account, workspace)
        Rails.logger.info "[CHANGE_FIELD_EVALUATOR] getting field options for change_field: #{change_field} and account: #{account} and workspace: #{workspace}"
        field_type = change_field.field_type
        # Try common field options first
        common_options = get_common_field_options(field_type, change_field, account, workspace, "change")
        return common_options if common_options.present?
        # Handle change-specific field types
        handle_change_specific_field(field_type)
      end

      # Handles change-specific field types
      # @param field_type [String] The field type
      # @return [Array] Array of field options
      def handle_change_specific_field(field_type)
        Rails.logger.info "[CHANGE_FIELD_EVALUATOR] handling change-specific field for field_type: #{field_type}"
        case field_type
        when DEFAULT_CHANGE_TYPE
          get_change_type_options
        when *CHANGE_SPECIFIC_FIELDS.keys
          get_change_constant_options(CHANGE_SPECIFIC_FIELDS[field_type])
        else
          []
        end
      end

      # Gets options from change constants
      # @param constant_method [Symbol] The constant method to call
      # @return [Array] Array of field options
      def get_change_constant_options(constant_method)
        return [] unless defined?(Itil::ChangeConstants)
        return [] unless Itil::ChangeConstants.respond_to?(constant_method)
        begin
          Itil::ChangeConstants.send(constant_method)
        rescue => e
          Rails.logger.warn "Failed to get change constant options for #{constant_method}: #{e.message}"
          []
        end
      end

      # Gets change type options
      # @return [Array] Array of change type options
      def get_change_type_options
        return [] unless defined?(Itil::ChangeTypeUtils)
        return [] unless Itil::ChangeTypeUtils.respond_to?(:type_list)
        begin
          Itil::ChangeTypeUtils.type_list
        rescue => e
          Rails.logger.warn "Failed to get change type options: #{e.message}"
          []
        end
      end
    end
  end
end
