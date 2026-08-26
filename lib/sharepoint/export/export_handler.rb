# frozen_string_literal: true
module Sharepoint
  module Export
    class ExportHandler
      SYNC_THRESHOLD = 300
      STATUS = {
        failed: 'failed'
      }.freeze
      def initialize(params)
        @connector = params[:connector]
        @sync_id = params[:sync_id]
        @user = User.current
        @account = Account.current
        @status = STATUS[:failed]
      end

      def call
        result = @connector.sync_details({ status: @status, sync_id: @sync_id, page: 1, per_page: SYNC_THRESHOLD })
        total_records = result['total'].to_i
        (total_records <= SYNC_THRESHOLD) ? perform_sync_export(result) : perform_async_export
      end

      private

      def response_headers_for_instant_download
        {
          'Content-Type' => 'text/csv',
          'Content-Disposition' => 'attachment',
          'File-Name' => Sharepoint::Export::CsvGenerator.filename
        }
      end

      private

      def perform_sync_export(response)
        {
          headers: response_headers_for_instant_download,
          body:  Sharepoint::Export::CsvGenerator.generate_csv(records: response[:records])
        }
      end

      def async_export_response
        {
          type: :async,
          response: {
            export_type: 'email_attachment'
          }
        }
      end

      def perform_async_export
        # Enqueue Sidekiq job
        SidekiqWorker.enqueue( SharepointAsyncExportWorker, worker_params )
        {
          headers: nil,
          body: async_export_response
        }
      end

      def worker_params
        {
          connector_id: @connector.id,
          sync_id: @sync_id,
          status: @status,
          user_id: @user.id,
          account_id: @account.id,
          language: @user.language
        }
      end
    end
  end
end
