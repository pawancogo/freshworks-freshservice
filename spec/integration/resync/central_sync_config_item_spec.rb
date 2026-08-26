# frozen_string_literal: true

# Request coverage for private Central Sync resync API (config_item), converted from
# freshservice_automation ESM CMDB items resync scenarios (testIds 61646781–61646788).
RSpec.describe 'Central Sync API - Config Item Resync', type: :request do
  include Integration::Resync::CentralSyncResyncHelper

  let(:account) { make_account_current }
  let(:account_id) { account.id }
  let(:headers) { central_sync_request_headers }
  let(:read_headers) { central_sync_read_headers }

  before { account }

  describe 'POST /api/_/central/sync/config_item' do
    after { Sidekiq::Worker.clear_all }

    context 'with valid parameters' do
      # Classification: High Importance
      # Type: Happy Path
      # Scenario: triggers resync by primary IDs and verifies job status
      # Impact: Ensures Central Sync enqueues job and exposes status correctly
      it 'triggers resync by primary IDs and verifies job status', testID: '61646781' do
        Sidekiq::Testing.fake! do
          post '/api/_/central/sync/config_item',
               params: { account_id: account_id, meta: 'analytics', id: [1, 2, 3] }.to_json,
               headers: headers

          expect(response).to have_http_status(:accepted)
          json = JSON.parse(response.body)
          job_id = json['job_id']
          expect(job_id).to match(central_sync_job_id_format)

          verify_central_sync_status(job_id, account_id, 'config_item')
        end
      end

      # Classification: High Importance
      # Type: Happy Path
      # Scenario: triggers resync by display_id and verifies job status
      # Impact: Ensures Central Sync enqueues job and exposes status correctly
      it 'triggers resync by display_id and verifies job status', testID: '61646782' do
        Sidekiq::Testing.fake! do
          post '/api/_/central/sync/config_item',
               params: { account_id: account_id, meta: 'analytics', display_id: [1, 2, 3, 4, 5] }.to_json,
               headers: headers

          expect(response).to have_http_status(:accepted)
          json = JSON.parse(response.body)
          job_id = json['job_id']
          expect(job_id).to match(central_sync_job_id_format)

          verify_central_sync_status(job_id, account_id, 'config_item')
        end
      end

      # Classification: High Importance
      # Type: Happy Path
      # Scenario: triggers resync with created_at date range and verifies job status
      # Impact: Ensures Central Sync enqueues job and exposes status correctly
      it 'triggers resync with created_at date range and verifies job status', testID: '61646783' do
        Sidekiq::Testing.fake! do
          post '/api/_/central/sync/config_item',
               params: {
                 account_id: account_id,
                 meta: 'analytics',
                 display_id: [1, 2],
                 created_at: central_sync_safe_past_range(end_offset: 1.second)
               }.to_json,
               headers: headers

          expect(response).to have_http_status(:accepted)
          json = JSON.parse(response.body)
          job_id = json['job_id']
          expect(job_id).to match(central_sync_job_id_format)

          verify_central_sync_status(job_id, account_id, 'config_item')
        end
      end

      # Classification: High Importance
      # Type: Happy Path
      # Scenario: triggers resync with updated_at date range and verifies job status
      # Impact: Ensures Central Sync enqueues job and exposes status correctly
      it 'triggers resync with updated_at date range and verifies job status', testID: '61646784' do
        Sidekiq::Testing.fake! do
          post '/api/_/central/sync/config_item',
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

          verify_central_sync_status(job_id, account_id, 'config_item')
        end
      end
    end

    context 'with invalid parameters' do
      # Classification: High Importance
      # Type: Edge Case
      # Scenario: returns 404 for invalid account_id
      # Impact: Validates lookup returns 404 for nonexistent resources
      it 'returns 404 for invalid account_id', testID: '61646785' do
        post '/api/_/central/sync/config_item',
             params: { account_id: invalid_central_sync_account_id, meta: 'analytics', id: [1] }.to_json,
             headers: headers

        expect(response).to have_http_status(:not_found)
      end

      # Classification: High Importance
      # Type: Edge Case
      # Scenario: returns 400 when date range exceeds 24 hours
      # Impact: Ensures date range validation rejects spans over 24 hours
      it 'returns 400 when date range exceeds 24 hours', testID: '61646786' do
        post '/api/_/central/sync/config_item',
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
      it 'returns 400 when end date is in the future', testID: '61646787' do
        post '/api/_/central/sync/config_item',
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
    it 'returns 404 for invalid job_id and account_id', testID: '61646788' do
      get "/api/_/central/sync_status/#{unknown_central_sync_job_id}",
          params: { account_id: invalid_central_sync_account_id },
          headers: read_headers

      expect(response).to have_http_status(:not_found)
    end
  end
end
