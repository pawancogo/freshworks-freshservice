# frozen_string_literal: true

RSpec.describe 'Bulk API - Notes with invalid records', type: :request do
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

  describe 'GET /api/v2/notes/bulk/:job_id' do
    let(:completed_job) do
      create(:bulk_import_job, :success_with_failure, :note_entity,
             account: @account,
             total_records: 30,
             processed_records: 30,
             successful_records: 28,
             failed_records: 2)
    end

    let!(:success_records) do
      Array.new(28) do |idx|
        create(:bulk_import_job_record, :success, :with_note_entity,
               account: @account,
               job_id: completed_job.job_id,
               record_index: idx,
               created_entity_id: 1000 + idx)
      end
    end

    let!(:failed_record_invalid_ticket) do
      create(:bulk_import_job_record, :failure,
             account: @account,
             job_id: completed_job.job_id,
             record_index: 28,
             error_code: 1001,
             error_message: 'Invalid ticket id')
    end

    let!(:failed_record_attachment_limit) do
      create(:bulk_import_job_record, :failure,
             account: @account,
             job_id: completed_job.job_id,
             record_index: 29,
             error_code: 2002,
             error_details: {
               'errors' => [
                 {
                   'code' => 'attachment_limit',
                   'errors' => [
                     {
                       'message' => 'Attachment limit exceeded for this note',
                       'identifier' => 'attachment_0'
                     }
                   ]
                 }
               ]
             })
    end

    it 'returns notes job status with correct counts and metadata', testID: '61777144' do
      get "/api/v2/notes/bulk/#{completed_job.job_id}", headers: headers.except('Content-Type')

      expect(response).to have_http_status(:ok)
      expect(response.content_type).to eq('application/json; charset=utf-8')
      json = parsed_response

      aggregate_failures do
        expect(json['job_id']).to be_present
        expect(json['status']).to eq('success_with_failure')
        expect(json['entity_type']).to eq('notes')

        expect(json['created_at']).to be_present
        expect(json['updated_at']).to be_present
        expect(json['started_at']).to be_present
        expect(json['completed_at']).to be_present

        summary = json['summary']
        expect(summary['total_records']).to eq(30)
        expect(summary['processed_records']).to eq(30)
        expect(summary['successful_records']).to eq(28)
        expect(summary['failed_records']).to eq(2)

        expect(json['success_records'].size).to eq(28)
        expect(json['failed_records'].size).to eq(2)
      end
    end

    it 'returns properly structured error details for failed note records', testID: '61777119' do
      get "/api/v2/notes/bulk/#{completed_job.job_id}", headers: headers.except('Content-Type')

      expect(response).to have_http_status(:ok)
      expect(response.content_type).to eq('application/json; charset=utf-8')
      json = parsed_response
      failed = json['failed_records']

      aggregate_failures do
        failed.each do |record|
          expect(record).to have_key('record_index')
          expect(record).to have_key('error')
          expect(record['error']).to have_key('code')
        end

        invalid_ticket = failed.find { |r| r.dig('error', 'code') == 1001 }
        expect(invalid_ticket).to be_present
        expect(invalid_ticket.dig('error', 'message')).to eq('Invalid ticket id')

        attachment_err = failed.find { |r| r.dig('error', 'code') == 2002 }
        expect(attachment_err).to be_present
        details = attachment_err.dig('error', 'details')
        expect(details).to have_key('errors')
        details['errors'].each do |detail|
          expect(detail).to have_key('code')
          expect(detail).to have_key('errors')
          detail['errors'].each do |att_error|
            expect(att_error).to have_key('message')
            expect(att_error).to have_key('identifier')
            expect(att_error['message']).to include('Attachment limit exceeded')
          end
        end
      end
    end

    it 'returns 404 for an unknown job_id', testID: '61777144_neg' do
      get '/api/v2/notes/bulk/nonexistent-job-id', headers: headers.except('Content-Type')

      expect(response).to have_http_status(:not_found)
    end
  end
end
