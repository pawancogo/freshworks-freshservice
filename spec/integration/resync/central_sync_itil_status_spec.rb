# frozen_string_literal: true

# Request coverage for private Central Sync resync API (status), converted from
# freshservice_automation ESM ITIL status resync scenarios (testIds 61646828–61646834).
RSpec.describe 'Central Sync API - ITIL Status Resync', type: :request do
  include Integration::Resync::CentralSyncResyncHelper

  let(:account) { make_account_current }
  let(:account_id) { account.id }
  let(:headers) { central_sync_request_headers }
  let(:read_headers) { central_sync_read_headers }

  before { account }

  describe 'POST /api/_/central/sync/status' do
    after { Sidekiq::Worker.clear_all }

    context 'with valid parameters' do
      # Classification: High Importance
      # Type: Happy Path
      # Scenario: triggers resync for status with module_type and verifies job status
      # Impact: Ensures Central Sync enqueues job and exposes status correctly
      it 'triggers resync for status with module_type and verifies job status', testID: '61646828' do
        Sidekiq::Testing.fake! do
          %w[change problem release].each do |mod_type|
            post '/api/_/central/sync/status',
                 params: { account_id: account_id, meta: 'analytics', module_type: mod_type }.to_json,
                 headers: headers

            expect(response).to have_http_status(:accepted)
            json = JSON.parse(response.body)
            job_id = json['job_id']
            expect(job_id).to match(central_sync_job_id_format)

            verify_central_sync_status(job_id, account_id, 'status')
          end
        end
      end

      # Classification: High Importance
      # Type: Happy Path
      # Scenario: triggers resync with created_at date range and verifies job status
      # Impact: Ensures Central Sync enqueues job and exposes status correctly
      it 'triggers resync with created_at date range and verifies job status', testID: '61646829' do
        Sidekiq::Testing.fake! do
          post '/api/_/central/sync/status',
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

          verify_central_sync_status(job_id, account_id, 'status')
        end
      end

      # Classification: High Importance
      # Type: Happy Path
      # Scenario: triggers resync with updated_at date range and verifies job status
      # Impact: Ensures Central Sync enqueues job and exposes status correctly
      it 'triggers resync with updated_at date range and verifies job status', testID: '61646830' do
        Sidekiq::Testing.fake! do
          post '/api/_/central/sync/status',
               params: {
                 account_id: account_id,
                 meta: 'analytics',
                 updated_at: central_sync_safe_past_range(end_offset: 1.second)
               }.to_json,
               headers: headers

          expect(response).to have_http_status(:accepted)
          json = JSON.parse(response.body)
          job_id = json['job_id']
          expect(job_id).to match(central_sync_job_id_format)

          verify_central_sync_status(job_id, account_id, 'status')
        end
      end
    end

    context 'with invalid parameters' do
      # Classification: High Importance
      # Type: Edge Case
      # Scenario: returns 404 for invalid account_id
      # Impact: Validates lookup returns 404 for nonexistent resources
      it 'returns 404 for invalid account_id', testID: '61646831' do
        post '/api/_/central/sync/status',
             params: { account_id: invalid_central_sync_account_id, meta: 'analytics', id: [1] }.to_json,
             headers: headers

        expect(response).to have_http_status(:not_found)
      end

      # Classification: High Importance
      # Type: Edge Case
      # Scenario: returns 400 when date range exceeds 24 hours
      # Impact: Ensures date range validation rejects spans over 24 hours
      it 'returns 400 when date range exceeds 24 hours', testID: '61646832' do
        post '/api/_/central/sync/status',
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

      # Classification: High Importance
      # Type: Edge Case
      # Scenario: returns 400 when end date is in the future
      # Impact: Ensures date range validation rejects future end dates
      it 'returns 400 when end date is in the future', testID: '61646833' do
        post '/api/_/central/sync/status',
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

  describe 'GET /api/_/central/sync_status/:job_id' do
    # Classification: High Importance
    # Type: Edge Case
    # Scenario: returns 404 for invalid job_id and account_id
    # Impact: Validates authentication and account lookup guard
    it 'returns 404 for invalid job_id and account_id', testID: '61646834' do
      get "/api/_/central/sync_status/#{unknown_central_sync_job_id}",
          params: { account_id: invalid_central_sync_account_id },
          headers: read_headers

      expect(response).to have_http_status(:not_found)
    end
  end
end
