# frozen_string_literal: true

RSpec.describe 'Bulk API - Tickets Import Negative Scenarios', type: :request do
  let(:admin_user) { @account.account_managers.first }
  let(:headers) do
    {
      'Authorization' => generate_authorization_header(admin_user),
      'X-FW-Partner-Migration' => PARTNER_MIGRATION_CONFIG[:hdm_token]
    }
  end

  before do
    @account.make_current
    allow(BulkImport::CacheService).to receive(:get_job_status).and_return(nil)
  end

  # ────────────────────────────────────────────
  # POST /api/v2/tickets/bulk — submission
  # ────────────────────────────────────────────

  describe 'POST /api/v2/tickets/bulk' do
    before do
      allow(InfraAlertProcessor::ProcessRdsAlert).to receive(:having_bottleneck?).and_return(false)
      allow(Current::SidekiqPayloadToS3).to receive(:enable_sidekiq_payload_to_s3!)
      allow(BulkImport::JobEnqueuer).to receive(:enqueue).and_return('test-jid')
    end

    it 'accepts a bulk import payload and returns a job reference', testID: '61777168' do
      payload = {
        records: [
          { subject: 'Valid ticket one', description: 'Test description', email: admin_user.email },
          { subject: '', description: 'Ticket with blank subject will fail async' }
        ]
      }

      post '/api/v2/tickets/bulk', params: payload.to_json, headers: headers

      expect(response).to have_http_status(:accepted)
      expect(response.content_type).to eq('application/json; charset=utf-8')
      json = parsed_response
      aggregate_failures do
        expect(json['job_id']).to be_present
        expect(json['status']).to eq('queued')
        expect(json['entity_type']).to eq('ticket')
        expect(json['total_records']).to eq(2)
        expect(json['created_at']).to be_present
      end
    end

    it 'returns 400 when submitting more than 50 tickets', testID: '61777120' do
      records = Array.new(51) do |i|
        { subject: "Ticket #{i}", description: "Description #{i}", email: admin_user.email }
      end
      payload = { records: records }

      post '/api/v2/tickets/bulk', params: payload.to_json, headers: headers

      expect(response).to have_http_status(:bad_request)
      expect(response.content_type).to eq('application/json; charset=utf-8')
      json = parsed_response
      aggregate_failures do
        expect(json['code']).to eq('too_many_records')
        expect(json['message']).to eq('Number of items in the JSON should be less than or equal to 50')
      end
    end
  end

  # ────────────────────────────────────────────
  # GET /api/v2/tickets/bulk/:job_id — status
  # ────────────────────────────────────────────

  describe 'GET /api/v2/tickets/bulk/:job_id' do
    let(:completed_job) do
      create(:bulk_import_job, :success_with_failure,
             account: @account,
             total_records: 19,
             processed_records: 19,
             successful_records: 2,
             failed_records: 17)
    end

    let!(:success_record_one) do
      create(:bulk_import_job_record, :success,
             account: @account,
             job_id: completed_job.job_id,
             record_index: 13,
             created_entity_id: 1001)
    end

    let!(:success_record_two) do
      create(:bulk_import_job_record, :success,
             account: @account,
             job_id: completed_job.job_id,
             record_index: 14,
             created_entity_id: 1002)
    end

    let!(:failed_record_entries) do
      success_indices = [13, 14]
      (0..18).reject { |i| success_indices.include?(i) }.map do |idx|
        create(:bulk_import_job_record, :failure,
               account: @account,
               job_id: completed_job.job_id,
               record_index: idx,
               error_code: 2001,
               error_message: 'Validation failed')
      end
    end

    it 'returns job_id in the status response', testID: '61777145' do
      get "/api/v2/tickets/bulk/#{completed_job.job_id}", headers: headers.except('Content-Type')

      expect(response).to have_http_status(:ok)
      expect(response.content_type).to eq('application/json; charset=utf-8')
      json = parsed_response
      aggregate_failures do
        expect(json['job_id']).not_to be_nil
        expect(json['job_id']).not_to be_empty
      end
    end

    it 'returns non-nil status value', testID: '61777147' do
      get "/api/v2/tickets/bulk/#{completed_job.job_id}", headers: headers.except('Content-Type')

      expect(response).to have_http_status(:ok)
      expect(response.content_type).to eq('application/json; charset=utf-8')
      json = parsed_response
      expect(json['status']).not_to be_nil
    end

    it 'returns success_with_failure when some records fail', testID: '61777163' do
      get "/api/v2/tickets/bulk/#{completed_job.job_id}", headers: headers.except('Content-Type')

      expect(response).to have_http_status(:ok)
      expect(response.content_type).to eq('application/json; charset=utf-8')
      json = parsed_response
      expect(json['status']).to eq('success_with_failure')
    end

    it 'returns tickets as entity_type', testID: '61777148' do
      get "/api/v2/tickets/bulk/#{completed_job.job_id}", headers: headers.except('Content-Type')

      expect(response).to have_http_status(:ok)
      expect(response.content_type).to eq('application/json; charset=utf-8')
      json = parsed_response
      expect(json['entity_type']).to eq('tickets')
    end

    it 'returns correct total_records in summary', testID: '61777149' do
      get "/api/v2/tickets/bulk/#{completed_job.job_id}", headers: headers.except('Content-Type')

      expect(response).to have_http_status(:ok)
      expect(response.content_type).to eq('application/json; charset=utf-8')
      json = parsed_response
      expect(json.dig('summary', 'total_records')).to eq(19)
    end

    it 'returns failed and success records with error details', testID: '61777169' do
      get "/api/v2/tickets/bulk/#{completed_job.job_id}", headers: headers.except('Content-Type')

      expect(response).to have_http_status(:ok)
      expect(response.content_type).to eq('application/json; charset=utf-8')
      json = parsed_response

      aggregate_failures do
        expect(json.dig('summary', 'processed_records')).to eq(19)
        expect(json.dig('summary', 'successful_records')).to eq(2)
        expect(json.dig('summary', 'failed_records')).to eq(17)

        expect(json['created_at']).to be_present
        expect(json['updated_at']).to be_present
        expect(json['started_at']).to be_present
        expect(json['completed_at']).to be_present

        success = json['success_records']
        expect(success.size).to eq(2)
        expect(success.map { |r| r['record_index'] }).to contain_exactly(13, 14)
        success.each { |r| expect(r['entity_id']).to be_present }

        failed = json['failed_records']
        expect(failed.size).to eq(17)
        success_indices = [13, 14]
        expected_failed_indices = (0..18).reject { |i| success_indices.include?(i) }
        actual_failed_indices = failed.map { |r| r['record_index'] }.sort
        expect(actual_failed_indices).to eq(expected_failed_indices)
        failed.each do |record|
          expect(record['record_index']).to be_a(Integer)
          expect(record.dig('error', 'code')).to eq(2001)
          expect(record.dig('error', 'message')).to eq('Validation failed')
        end
      end
    end

    it 'returns 404 for an unknown job_id', testID: '61777169_neg' do
      get '/api/v2/tickets/bulk/nonexistent-job-id', headers: headers.except('Content-Type')

      expect(response).to have_http_status(:not_found)
    end
  end
end
