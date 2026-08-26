# frozen_string_literal: true
module Sandbox
  module Callback
    class SurveyHandler
      include Sandbox::Constants
      include Sandbox::Utils

      def perform_pre_sync_callbacks(data, import_mapper_info)
        @import_mapper_info = import_mapper_info
        @id, @operation, @survey_data = get_callback_hash(data, SURVEY)
      end

      def perform_post_sync_callbacks
        send("execute_post_#{@operation}") if @operation
      end

      def perform_post_transaction_callbacks
        survey = Account.current.surveys.find_by(id: @import_mapper_info&.dig(SURVEY.to_sym, @id) || @id)
        return unless survey
        survey_model_change = @operation.eql?(OPERATION_ADDED) ? @added_survey : @modified_survey
        survey.instance_variable_set(:@model_changes, survey_model_change&.changes)
        survey.trigger_sb_central_changes
      end

      private

      def get_survey
        if @operation.eql?(OPERATION_ADDED)
          survey = Account.current.surveys.new
          @survey_data.each { |column, value| survey.send(:write_attribute, column, value) }
        else
          survey = Account.current.surveys.find_by(id: @id)
          @survey_data.each { |column, value| survey.send(:write_attribute, column, value) }
        end
        survey.instance_variable_set(:@model_changes, survey.changes)
        survey
      end

      def execute_post_added
        @added_survey = get_survey
      end

      def execute_post_modified
        @modified_survey = get_survey
      end

      def execute_post_deleted
        @deleted_survey = get_survey
        @deleted_survey.trigger_sb_post_delete
      end
    end
  end
end
