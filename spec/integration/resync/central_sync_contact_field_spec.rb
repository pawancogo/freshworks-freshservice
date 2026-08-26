# frozen_string_literal: true

# Request coverage for private Central Sync resync API (contact_field), converted from
# freshservice_automation ESM userfield resync scenarios (testIds 61649229–61649235).
# Auth: JWT via integration_spec_helper + auth_token_for(iss: 'central_sync').
RSpec.describe 'Central Sync API - Contact Field Resync', type: :request do
  include Integration::Resync::CentralSyncResyncHelper

  let(:account) { make_account_current }
  let(:account_id) { account.id }
  let(:headers) { central_sync_request_headers }

  before { account }

  describe 'POST /api/_/central/sync/contact_field' do
    after { Sidekiq::Worker.clear_all }

    context 'with valid parameters' do
      # Classification: High Importance
      # Type: Happy Path
      # Scenario: triggers resync for all contact fields and verifies job status
      # Impact: Ensures Central Sync enqueues job and exposes status correctly
      it 'triggers resync for all contact fields and verifies job status', testID: '61649229' do
        Sidekiq::Testing.fake! do
          post '/api/_/central/sync/contact_field',
               params: { account_id: account_id, meta: 'analytics' }.to_json,
               headers: headers

          expect(response).to have_http_status(:accepted)
          json = JSON.parse(response.body)
          job_id = json['job_id']
          expect(job_id).to match(central_sync_job_id_format)

          verify_central_sync_status(job_id, account_id, 'contact_field')
        end
      end

      # Classification: High Importance
      # Type: Happy Path
      # Scenario: triggers resync for a specific contact field by ID and verifies job status
      # Impact: Ensures Central Sync enqueues job and exposes status correctly
      it 'triggers resync for a specific contact field by ID and verifies job status', testID: '61649230' do
        Sidekiq::Testing.fake! do
          post '/api/_/central/sync/contact_field',
               params: { account_id: account_id, meta: 'analytics', id: [1] }.to_json,
               headers: headers

          expect(response).to have_http_status(:accepted)
          json = JSON.parse(response.body)
          job_id = json['job_id']
          expect(job_id).to match(central_sync_job_id_format)

          verify_central_sync_status(job_id, account_id, 'contact_field')
        end
      end

      # Classification: High Importance
      # Type: Happy Path
      # Scenario: triggers resync with created_at date range and verifies job status
      # Impact: Ensures Central Sync enqueues job and exposes status correctly
      it 'triggers resync with created_at date range and verifies job status', testID: '61649231' do
        Sidekiq::Testing.fake! do
          post '/api/_/central/sync/contact_field',
               params: {
                 account_id: account_id,
                 meta: 'analytics',
                 id: [1, 2],
                 created_at: central_sync_safe_past_range(end_offset: 1.second)
               }.to_json,
               headers: headers

          expect(response).to have_http_status(:accepted)
          json = JSON.parse(response.body)
          job_id = json['job_id']
          expect(job_id).to match(central_sync_job_id_format)

          verify_central_sync_status(job_id, account_id, 'contact_field')
        end
      end

      # Classification: High Importance
      # Type: Happy Path
      # Scenario: triggers resync with updated_at date range and verifies job status
      # Impact: Ensures Central Sync enqueues job and exposes status correctly
      it 'triggers resync with updated_at date range and verifies job status', testID: '61649232' do
        Sidekiq::Testing.fake! do
          post '/api/_/central/sync/contact_field',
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

          verify_central_sync_status(job_id, account_id, 'contact_field')
        end
      end
    end

    context 'with invalid parameters' do
      # Classification: High Importance
      # Type: Edge Case
      # Scenario: returns 404 for invalid account_id
      # Impact: Validates lookup returns 404 for nonexistent resources
      it 'returns 404 for invalid account_id', testID: '61649233' do
        post '/api/_/central/sync/contact_field',
             params: { account_id: invalid_central_sync_account_id, meta: 'analytics' }.to_json,
             headers: headers

        expect(response).to have_http_status(:not_found)
      end

      # Classification: High Importance
      # Type: Edge Case
      # Scenario: returns 400 when date range exceeds 24 hours
      # Impact: Ensures date range validation rejects spans over 24 hours
      it 'returns 400 when date range exceeds 24 hours', testID: '61649234' do
        post '/api/_/central/sync/contact_field',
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
      it 'returns 400 when end date is in the future', testID: '61649235' do
        post '/api/_/central/sync/contact_field',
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
end
