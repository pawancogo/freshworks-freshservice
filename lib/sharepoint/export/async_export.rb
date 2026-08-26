# frozen_string_literal: true
module Sharepoint
  module Export
    class AsyncExport
      PER_PAGE = 300
      FETCH_DELAY = 0.1.seconds

      def initialize(params:)
        @params = params
      end

      def call
        send_csv_in_mail
      end

      def send_csv_in_mail
        UserNotifier.send_with_sidekiq(:sharepoint_log_export, {
          status: 'success',
          user_id: @params[:user_id],
          sync_start_time: sync_start_time,
          filename: Sharepoint::Export::CsvGenerator.filename,
          csv_content: Sharepoint::Export::CsvGenerator.generate_csv(records: records),
          language: @params[:language]
        } )
      end

      def send_error_notification_email
        UserNotifier.send_with_sidekiq(:sharepoint_log_export, {
          status: 'failed',
          user_id: @params[:user_id],
          sync_start_time: sync_start_time,
          language: @params[:language]
        } )
      end

      def records
        return @records if defined?(@records) && @records
        @records = []
        page_num = 1
        loop do
          page_data = get_page_data( page_num )
          @records += page_data['records']
          break if page_data['records'].length < PER_PAGE || @records.length == page_data['total']
          page_num += 1
          sleep(FETCH_DELAY)
        end
        Rails.logger.info("Fetched #{@records.length} records for #{@params[:sync_id]} from platform ")
        @records
      end

      def get_page_data(page)
        connector.sync_details({sync_id: @params[:sync_id], status: @params[:status], page: page, per_page: PER_PAGE })
      end
      def sync_start_time
        history = connector.sync_history.find do |history|
          history[:id] == @params[:sync_id]
        end
        start_time = history[:start_time].to_time
        start_time.in_time_zone((User.current || Account.current).time_zone).strftime("%a, %b %-d, %Y, %-l:%M %p")
      end

      def connector
        @_connector ||= Sharepoint::Connector.new(id: @params[:connector_id])
      end
    end
  end
end
