# frozen_string_literal: true

module Va
  module Evaluators
    class ReleaseFieldEvaluator < FieldEvaluatorBase
      include Workflow::Evaluators::Helpers

      # Release-specific field type constants
      DEFAULT_RELEASE_TYPE = "default_release_type".freeze
      RELEASE_SPECIFIC_FIELDS = {
        DEFAULT_PRIORITY => :priorities_list_name,
        DEFAULT_RELEASE_TYPE => :release_type_list
      }.freeze

      # Usage :
      # evaluator = Va::Evaluators::ReleaseFieldEvaluator.new(Itil::Release.last)
      # evaluator.evaluate(["category"], [{"parent_value": "release_fields","value": "category"}], {})

      protected

      # @return [String] The field collection name for release fields
      def field_collection_name
        "release"
      end

      # @return [String] The default entity type for release fields
      def default_entity_type
        "release"
      end

      private

      # Gets field options for release fields
      # @param release_field [Object] The release field object
      # @param account [Account] The current account
      # @param workspace [Workspace] The current workspace
      # @return [Array] Array of field options
      def get_field_options(release_field, account, workspace)
        Rails.logger.info "[RELEASE_FIELD_EVALUATOR] getting field options for release_field: #{release_field} and account: #{account} and workspace: #{workspace}"
        field_type = release_field.field_type
        common_options = get_common_field_options(field_type, release_field, account, workspace, "release")
        Rails.logger.info "[RELEASE_FIELD_EVALUATOR] common_options: #{common_options}"
        return common_options if common_options.present?
        Rails.logger.info "[RELEASE_FIELD_EVALUATOR] handling release-specific field for field_type: #{field_type}"
        # Handle release-specific field types
        handle_release_specific_field(field_type)
      end

      # Handles release-specific field types
      # @param field_type [String] The field type
      # @return [Array] Array of field options
      def handle_release_specific_field(field_type)
        Rails.logger.info "[RELEASE_FIELD_EVALUATOR] handling release-specific field for field_type: #{field_type}"
        case field_type
        when DEFAULT_PRIORITY
          get_release_constant_options(RELEASE_SPECIFIC_FIELDS[field_type])
        when DEFAULT_RELEASE_TYPE
          get_release_type_options
        else
          []
        end
      end

      # Gets options from release constants
      # @param constant_method [Symbol] The constant method to call
      # @return [Array] Array of field options
      def get_release_constant_options(constant_method)
        Rails.logger.info "[RELEASE_FIELD_EVALUATOR] getting release constant options for constant_method: #{constant_method}"
        return [] unless defined?(Itil::ReleaseConstants)
        return [] unless Itil::ReleaseConstants.respond_to?(constant_method)
        begin
          Itil::ReleaseConstants.send(constant_method)
        rescue => e
          Rails.logger.warn "Failed to get release constant options for #{constant_method}: #{e.message}"
          []
        end
      end

      # Gets release type options
      # @return [Array] Array of release type options
      def get_release_type_options
        Rails.logger.info "[RELEASE_FIELD_EVALUATOR] getting release type options"
        return [] unless defined?(Itil::ReleaseConstants)
        return [] unless Itil::ReleaseConstants.respond_to?(:release_type_list)
        begin
          Itil::ReleaseConstants.release_type_list
        rescue => e
          Rails.logger.warn "Failed to get release type options: #{e.message}"
          []
        end
      end
    end
  end
end
