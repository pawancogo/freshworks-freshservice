# frozen_string_literal: true

module DocumentGenerator
  class FieldValueCleanupWorker < BaseWorker
    sidekiq_options queue: :document_generator, retry: 3

    # @param args [Hash] Worker arguments
    # @option args [Symbol] :cleanup_type Type of cleanup: :field_deletion, :choice_deletion, :user_lookup_deletion
    # @option args [Integer] :template_form_id ID of the DocumentTemplateForm (required for :field_deletion and :choice_deletion)
    # @option args [Array<String>] :column_names Column names to clean up (required for :field_deletion)
    # @option args [String] :created_before ISO8601 timestamp - only clean records created before this time
    # @option args [Integer] :choice_id Choice ID to nullify (required for :choice_deletion)
    # @option args [Integer] :user_id User ID to nullify (required for :user_lookup_deletion)
    def perform(args = {})
      args = args.symbolize_keys
      cleanup_type = (args[:cleanup_type] || :field_deletion).to_sym
      created_before = args[:created_before] ? Time.parse(args[:created_before]).utc : nil

      result = DocumentGenerator::Services::FieldValueCleanupService.call(
        cleanup_type: cleanup_type,
        template_form_id: args[:template_form_id],
        column_names: args[:column_names],
        created_before: created_before,
        choice_id: args[:choice_id],
        user_id: args[:user_id]
      )

      if result.success?
        cleaned_count = result.value[:cleaned_count]
        Rails.logger.info("[FieldValueCleanupWorker] Cleaned #{cleaned_count} records for cleanup_type: #{cleanup_type}")
      else
        Rails.logger.error("[FieldValueCleanupWorker] Failed for cleanup_type: #{cleanup_type}, error: #{result.error}")
      end
    end
  end
end
