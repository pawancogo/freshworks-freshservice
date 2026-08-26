# frozen_string_literal: true

# Request coverage for private Central Sync resync API (ticket_field, nested_ticket_field),
# converted from freshservice_automation ESM ticket field resync scenarios (testIds 61646964–61646971).
RSpec.describe 'Central Sync API - Ticket Field Resync', type: :request do
  include Integration::Resync::CentralSyncResyncHelper

  let(:account) { make_account_current }
  let(:account_id) { account.id }
  let(:headers) { central_sync_request_headers }

  before { account }

  after { Sidekiq::Worker.clear_all }

  describe 'POST /api/_/central/sync/ticket_field' do
    context 'with valid parameters' do
      # Classification: High Importance
      # Type: Happy Path
      # Scenario: triggers resync by ticket field IDs and verifies job status
      # Impact: Ensures Central Sync enqueues job and exposes status correctly
      it 'triggers resync by ticket field IDs and verifies job status', testID: '61646964' do
        Sidekiq::Testing.fake! do
          post '/api/_/central/sync/ticket_field',
               params: { account_id: account_id, meta: 'analytics', id: [1, 2, 3] }.to_json,
               headers: headers

          expect(response).to have_http_status(:accepted)
          json = JSON.parse(response.body)
          job_id = json['job_id']
          expect(job_id).to match(central_sync_job_id_format)

          verify_central_sync_status(job_id, account_id, 'ticket_field')
        end
      end

      # Classification: High Importance
      # Type: Happy Path
      # Scenario: triggers resync with created_at date range and verifies job status
      # Impact: Ensures Central Sync enqueues job and exposes status correctly
      it 'triggers resync with created_at date range and verifies job status', testID: '61646966' do
        Sidekiq::Testing.fake! do
          post '/api/_/central/sync/ticket_field',
               params: {
                 account_id: account_id,
                 meta: 'analytics',
                 created_at: central_sync_safe_past_range(end_offset: 5.seconds)
               }.to_json,
               headers: headers

          expect(response).to have_http_status(:accepted)
          json = JSON.parse(response.body)
          job_id = json['job_id']
          expect(job_id).to match(central_sync_job_id_format)

          verify_central_sync_status(job_id, account_id, 'ticket_field')
        end
      end

      # Classification: High Importance
      # Type: Happy Path
      # Scenario: triggers resync with updated_at date range and verifies job status
      # Impact: Ensures Central Sync enqueues job and exposes status correctly
      it 'triggers resync with updated_at date range and verifies job status', testID: '61646967' do
        Sidekiq::Testing.fake! do
          post '/api/_/central/sync/ticket_field',
               params: {
                 account_id: account_id,
                 meta: 'analytics',
                 updated_at: central_sync_safe_past_range(end_offset: 5.seconds)
               }.to_json,
               headers: headers

          expect(response).to have_http_status(:accepted)
          json = JSON.parse(response.body)
          job_id = json['job_id']
          expect(job_id).to match(central_sync_job_id_format)

          verify_central_sync_status(job_id, account_id, 'ticket_field')
        end
      end
    end

    context 'with invalid parameters' do
      # Classification: High Importance
      # Type: Edge Case
      # Scenario: returns 400 when end date is in the future
      # Impact: Ensures date range validation rejects future end dates
      it 'returns 400 when end date is in the future', testID: '61646965' do
        post '/api/_/central/sync/ticket_field',
             params: {
               account_id: account_id,
               meta: 'analytics',
               created_at: central_sync_future_end_range
             }.to_json,
             headers: headers

        expect(response).to have_http_status(:bad_request)
        json = JSON.parse(response.body)
        expect(json['errors'].first['message']).to eq(central_sync_end_date_not_in_past_message)
      end
    end
  end

  describe 'POST /api/_/central/sync/nested_ticket_field' do
    context 'with valid parameters' do
      # Classification: High Importance
      # Type: Happy Path
      # Scenario: triggers resync by nested field IDs and verifies job status
      # Impact: Ensures Central Sync enqueues job and exposes status correctly
      it 'triggers resync by nested field IDs and verifies job status', testID: '61646968' do
        Sidekiq::Testing.fake! do
          post '/api/_/central/sync/nested_ticket_field',
               params: { account_id: account_id, meta: 'analytics', id: [1, 2] }.to_json,
               headers: headers

          expect(response).to have_http_status(:accepted)
          json = JSON.parse(response.body)
          job_id = json['job_id']
          expect(job_id).to match(central_sync_job_id_format)

          verify_central_sync_status(job_id, account_id, 'nested_ticket_field')
        end
      end

      # Classification: High Importance
      # Type: Happy Path
      # Scenario: triggers resync with created_at date range for nested fields
      # Impact: Ensures Central Sync enqueues job for date-range-based resync
      it 'triggers resync with created_at date range for nested fields', testID: '61646969' do
        Sidekiq::Testing.fake! do
          post '/api/_/central/sync/nested_ticket_field',
               params: {
                 account_id: account_id,
                 meta: 'analytics',
                 created_at: central_sync_safe_past_range(end_offset: 1.second)
               }.to_json,
               headers: headers

          expect(response).to have_http_status(:accepted)
          json = JSON.parse(response.body)
          job_id = json['job_id']
          expect(job_id).to match(central_sync_job_id_format)

          verify_central_sync_status(job_id, account_id, 'nested_ticket_field')
        end
      end

      # Classification: High Importance
      # Type: Happy Path
      # Scenario: triggers resync with updated_at date range for nested fields
      # Impact: Ensures Central Sync enqueues job for date-range-based resync
      it 'triggers resync with updated_at date range for nested fields', testID: '61646970' do
        Sidekiq::Testing.fake! do
          post '/api/_/central/sync/nested_ticket_field',
               params: {
                 account_id: account_id,
                 meta: 'analytics',
                 updated_at: central_sync_safe_past_range(end_offset: 5.seconds)
               }.to_json,
               headers: headers

          expect(response).to have_http_status(:accepted)
          json = JSON.parse(response.body)
          job_id = json['job_id']
          expect(job_id).to match(central_sync_job_id_format)

          verify_central_sync_status(job_id, account_id, 'nested_ticket_field')
        end
      end
    end

    context 'with invalid parameters' do
      # Classification: High Importance
      # Type: Edge Case
      # Scenario: returns 400 when date range exceeds 24 hours for nested_ticket_field
      # Impact: Ensures date range validation rejects spans over 24 hours
      it 'returns 400 when date range exceeds 24 hours for nested_ticket_field', testID: '61646971' do
        post '/api/_/central/sync/nested_ticket_field',
             params: {
               account_id: account_id,
               meta: 'analytics',
               created_at: central_sync_invalid_date_range_exceeds_24h
             }.to_json,
             headers: headers

        expect(response).to have_http_status(:bad_request)
        json = JSON.parse(response.body)
        expect(json['errors'].first['message']).to eq(central_sync_date_range_exceeds_24_hours_message)
      end
    end
  end
end
