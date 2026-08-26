# frozen_string_literal: true

module Integration
  module Resync
    # Shared helpers for request specs hitting POST /api/_/central/sync/:model and
    # GET /api/_/central/sync_status/:job_id (JWT iss: central_sync).
    module CentralSyncResyncHelper
      # Matches Sidekiq-enqueued id format returned in JSON (alphanumeric job id).
      JOB_ID_FORMAT = /\A[a-zA-Z0-9]+\z/.freeze

      # Synthetic id not present in ShardMapping — negative paths expect 404.
      INVALID_ACCOUNT_ID = 999_999_999_999_999

      # Deliberately missing Redis row — negative paths on sync_status.
      UNKNOWN_SYNC_JOB_ID = 'nonexistentjobid'

      # Central::SyncCommand date validations (lib/central/sync_command.rb).
      DATE_RANGE_EXCEEDS_24_HOURS = 'date range should not exceed 24 hours'
      END_DATE_NOT_IN_PAST = 'end should be in the past'

      def central_sync_request_headers
        {
          'CONTENT_TYPE' => 'application/json',
          'ACCEPT' => 'application/json',
          'Authorization' => auth_token_for(iss: 'central_sync')
        }
      end

      def central_sync_read_headers
        central_sync_request_headers.except('CONTENT_TYPE')
      end

      # Instance delegates — RSpec example blocks do not resolve bare constants from included modules.
      def central_sync_job_id_format
        JOB_ID_FORMAT
      end

      def invalid_central_sync_account_id
        INVALID_ACCOUNT_ID
      end

      def unknown_central_sync_job_id
        UNKNOWN_SYNC_JOB_ID
      end

      def central_sync_date_range_exceeds_24_hours_message
        DATE_RANGE_EXCEEDS_24_HOURS
      end

      def central_sync_end_date_not_in_past_message
        END_DATE_NOT_IN_PAST
      end

      # Past window with start < end, both strictly before Time.current, span under 24h.
      # Avoids UTC midnight flakes from `beginning_of_day .. now - 1.second` when `now` is just after 00:00.
      #
      # @param end_offset [ActiveSupport::Duration] how far before now the range ends
      # @param span [ActiveSupport::Duration] length of the window (start = end - span)
      def central_sync_safe_past_range(end_offset: 5.seconds, span: 2.hours)
        end_time = Time.current.utc - end_offset
        start_time = end_time - span
        { start: start_time.iso8601, end: end_time.iso8601 }
      end

      # Negative path: end intentionally in the future. Uses a short window so validation
      # hits "end should be in the past" rather than "date range should not exceed 24 hours"
      # when anchored to beginning_of_day near UTC midnight.
      def central_sync_future_end_range(end_ahead: 3.minutes, span: 30.minutes)
        reference = Time.current.utc
        { start: (reference - span).iso8601, end: (reference + end_ahead).iso8601 }
      end

      # Negative path: range span exceeds MAX_TIME_RANGE (used across central_sync_* invalid cases).
      def central_sync_invalid_date_range_exceeds_24h(end_offset: 1.day)
        reference = Time.current.utc
        {
          start: (reference - 3.days).iso8601,
          end: (reference - end_offset).iso8601
        }
      end

      # @param job_id [String]
      # @param account_id [Integer]
      # @param entity [String] Central sync model name (e.g. "agent", "catalog_item")
      def verify_central_sync_status(job_id, account_id, entity)
        get "/api/_/central/sync_status/#{job_id}",
            params: { account_id: account_id },
            headers: central_sync_read_headers

        expect(response).to have_http_status(:ok)
        status = JSON.parse(response.body)
        aggregate_failures 'sync status fields' do
          expect(status['job_id']).to eq(job_id)
          expect(status['account_id']).to eq(account_id)
          expect(status['entity']).to eq(entity)
        end
      end
    end
  end
end
