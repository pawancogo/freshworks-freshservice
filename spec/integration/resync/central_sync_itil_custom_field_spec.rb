# frozen_string_literal: true

# Request coverage for private Central Sync resync API (problem_field, change_field, release_field),
# converted from freshservice_automation ESM ITIL custom field resync scenarios (testIds 61646816–61646821).
RSpec.describe 'Central Sync API - ITIL Custom Field Resync', type: :request do
  include Integration::Resync::CentralSyncResyncHelper

  let(:account) { make_account_current }
  let(:account_id) { account.id }
  let(:headers) { central_sync_request_headers }

  before { account }

  after { Sidekiq::Worker.clear_all }

  describe 'POST /api/_/central/sync for ITIL custom fields' do
    context 'with valid parameters' do
      # Classification: High Importance
      # Type: Happy Path
      # Scenario: triggers resync for problem_field, change_field, release_field by IDs
      # Impact: Ensures Central Sync enqueues job for ID-based resync
      it 'triggers resync for problem_field, change_field, release_field by IDs', testID: '61646816' do
        Sidekiq::Testing.fake! do
          %w[problem_field change_field release_field].each do |entity|
            post "/api/_/central/sync/#{entity}",
                 params: { account_id: account_id, meta: 'analytics', id: [1, 2] }.to_json,
                 headers: headers

            expect(response).to have_http_status(:accepted)
            json = JSON.parse(response.body)
            job_id = json['job_id']
            expect(job_id).to match(central_sync_job_id_format)

            verify_central_sync_status(job_id, account_id, entity)
          end
        end
      end

      # Classification: High Importance
      # Type: Happy Path
      # Scenario: triggers resync with created_at date range for problem_field and change_field
      # Impact: Ensures Central Sync enqueues job for date-range-based resync
      it 'triggers resync with created_at date range for problem_field and change_field', testID: '61646817' do
        Sidekiq::Testing.fake! do
          %w[problem_field change_field].each do |entity|
            post "/api/_/central/sync/#{entity}",
                 params: {
                   account_id: account_id,
                   meta: 'analytics',
                   id: [1, 2],
                   created_at: central_sync_safe_past_range(end_offset: 5.seconds)
                 }.to_json,
                 headers: headers

            expect(response).to have_http_status(:accepted)
            json = JSON.parse(response.body)
            job_id = json['job_id']
            expect(job_id).to match(central_sync_job_id_format)

            verify_central_sync_status(job_id, account_id, entity)
          end
        end
      end

      # Classification: High Importance
      # Type: Happy Path
      # Scenario: triggers resync with updated_at date range for release_field
      # Impact: Ensures Central Sync enqueues job for date-range-based resync
      it 'triggers resync with updated_at date range for release_field', testID: '61646818' do
        Sidekiq::Testing.fake! do
          post '/api/_/central/sync/release_field',
               params: {
                 account_id: account_id,
                 meta: 'analytics',
                 id: [1, 2],
                 updated_at: central_sync_safe_past_range(end_offset: 5.seconds)
               }.to_json,
               headers: headers

          expect(response).to have_http_status(:accepted)
          json = JSON.parse(response.body)
          job_id = json['job_id']
          expect(job_id).to match(central_sync_job_id_format)

          verify_central_sync_status(job_id, account_id, 'release_field')
        end
      end
    end

    context 'with invalid parameters' do
      # Classification: High Importance
      # Type: Edge Case
      # Scenario: returns 404 for invalid account_id on problem_field
      # Impact: Validates lookup returns 404 for nonexistent resources
      it 'returns 404 for invalid account_id on problem_field', testID: '61646819' do
        post '/api/_/central/sync/problem_field',
             params: { account_id: invalid_central_sync_account_id, meta: 'analytics', id: [1] }.to_json,
             headers: headers

        expect(response).to have_http_status(:not_found)
      end

      # Classification: High Importance
      # Type: Edge Case
      # Scenario: returns 400 when date range exceeds 24 hours on release_field
      # Impact: Ensures date range validation rejects spans over 24 hours
      it 'returns 400 when date range exceeds 24 hours on release_field', testID: '61646820' do
        post '/api/_/central/sync/release_field',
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
      # Scenario: returns 400 when end date is in the future on change_field
      # Impact: Ensures date range validation rejects future end dates
      it 'returns 400 when end date is in the future on change_field', testID: '61646821' do
        post '/api/_/central/sync/change_field',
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
