# frozen_string_literal: true

module DocumentGenerator
  module Services
    class RequestedDocumentResync
      attr_reader :account_id, :where_conditions, :field_name, :old_value, :new_value, :error_context

      def initialize(account_id:, where_conditions:, field_name:, old_value:, new_value:, error_context:)
        @account_id = account_id
        @where_conditions = where_conditions
        @field_name = field_name
        @old_value = old_value
        @new_value = new_value
        @error_context = error_context
      end

      def call
        return unless Account.current.esm_doc_list_view? && old_value != new_value
        sync_params = build_sync_params
        SidekiqWorker.enqueue(Central::SyncWorker, sync_params)
      rescue => ex
        handle_error(ex)
      end

      private

      def build_sync_params
        sync_params = {
          account_id: account_id,
          model: 'requested_document',
          pipeline: 'central',
          meta: Central::Sync::Constants::RESYNC_META,
          field_name: field_name.to_s,
          old_value: old_value,
          new_value: new_value
        }

        sync_params[:template_id] = where_conditions[:template_id] if where_conditions[:template_id]
        sync_params[:user_id] = where_conditions[:user_id] if where_conditions[:user_id]
        sync_params[:owner_id] = where_conditions[:owner_id] if where_conditions[:owner_id]

        sync_params
      end

      def handle_error(exception)
        Rails.logger.tagged("Error in #{error_context} resync_associated_documents") do
          Rails.logger.error "Error enqueuing resync for Catalog::RequestedDocument account-> #{Account.current.id} #{exception.message} with #{exception.backtrace.join('\n')}"
        end
        NewRelic::Agent.notice_error(exception)
      end
    end
  end
end
