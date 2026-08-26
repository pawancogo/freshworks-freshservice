# frozen_string_literal: true

# Request coverage for private Central Sync resync API (approval), converted from
# freshservice_automation ESM approval resync scenarios (testIds 61646724–61646730).
# Auth: JWT via integration_spec_helper + auth_token_for(iss: 'central_sync').
RSpec.describe 'Central Sync API - Approval Resync', type: :request do
  include Integration::Resync::CentralSyncResyncHelper

  let(:account) { make_account_current }
  let(:account_id) { account.id }
  let(:headers) { central_sync_request_headers }
  let(:read_headers) { central_sync_read_headers }

  before { account }

  describe 'POST /api/_/central/sync/approval' do
    after { Sidekiq::Worker.clear_all }

    context 'with valid parameters' do
      # Classification: High Importance
      # Type: Happy Path
      # Scenario: triggers resync by ticket_id and change_id and verifies both job statuses
      # Impact: Ensures Central Sync enqueues job and exposes status correctly
      it 'triggers resync by ticket_id and change_id and verifies both job statuses', testID: '61646724' do
        Sidekiq::Testing.fake! do
          post '/api/_/central/sync/approval',
               params: { account_id: account_id, meta: 'analytics', ticket_id: 1 }.to_json,
               headers: headers

          expect(response).to have_http_status(:accepted)
          ticket_json = JSON.parse(response.body)
          ticket_job_id = ticket_json['job_id']
          expect(ticket_job_id).to match(central_sync_job_id_format)

          post '/api/_/central/sync/approval',
               params: { account_id: account_id, meta: 'analytics', change_id: 1 }.to_json,
               headers: headers

          expect(response).to have_http_status(:accepted)
          change_json = JSON.parse(response.body)
          change_job_id = change_json['job_id']
          expect(change_job_id).to match(central_sync_job_id_format)

          verify_central_sync_status(ticket_job_id, account_id, 'approval')
          verify_central_sync_status(change_job_id, account_id, 'approval')
        end
      end

      # Classification: High Importance
      # Type: Happy Path
      # Scenario: triggers resync with created_at date range and verifies job status
      # Impact: Ensures Central Sync enqueues job and exposes status correctly
      it 'triggers resync with created_at date range and verifies job status', testID: '61646725' do
        Sidekiq::Testing.fake! do
          post '/api/_/central/sync/approval',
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

          verify_central_sync_status(job_id, account_id, 'approval')
        end
      end

      # Classification: High Importance
      # Type: Happy Path
      # Scenario: triggers resync with updated_at date range and verifies job status
      # Impact: Ensures Central Sync enqueues job and exposes status correctly
      it 'triggers resync with updated_at date range and verifies job status', testID: '61646726' do
        Sidekiq::Testing.fake! do
          post '/api/_/central/sync/approval',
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

          verify_central_sync_status(job_id, account_id, 'approval')
        end
      end
    end

    context 'with invalid parameters' do
      # Classification: High Importance
      # Type: Edge Case
      # Scenario: returns 404 for invalid account_id
      # Impact: Validates lookup returns 404 for nonexistent resources
      it 'returns 404 for invalid account_id', testID: '61646727' do
        post '/api/_/central/sync/approval',
             params: { account_id: invalid_central_sync_account_id, meta: 'analytics', id: [1] }.to_json,
             headers: headers

        expect(response).to have_http_status(:not_found)
      end

      # Classification: High Importance
      # Type: Edge Case
      # Scenario: returns 400 when date range exceeds 24 hours
      # Impact: Ensures date range validation rejects spans over 24 hours
      it 'returns 400 when date range exceeds 24 hours', testID: '61646728' do
        post '/api/_/central/sync/approval',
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
      it 'returns 400 when end date is in the future', testID: '61646729' do
        post '/api/_/central/sync/approval',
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
    it 'returns 404 for invalid job_id and account_id', testID: '61646730' do
      get "/api/_/central/sync_status/#{unknown_central_sync_job_id}",
          params: { account_id: invalid_central_sync_account_id },
          headers: read_headers

      expect(response).to have_http_status(:not_found)
    end
  end
end
