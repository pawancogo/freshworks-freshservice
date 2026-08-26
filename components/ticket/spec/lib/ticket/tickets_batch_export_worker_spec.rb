# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe Ticket::TicketsBatchExportWorker do
  include(::Ticket::TicketsTestHelper)
  include(TimeTrackingServiceHelper)
  include(AttachmentHelper)

  class Response
    attr_accessor :code, :body, :status

    def initialize(code = 200, body = {}, status = 200)
      @code = code
      @body = body
      @status = status
    end
  end

  def stub_search_response(atr = {})
    ticket_ids = []
    2.times do
      ticket = create_ticket
      (ticket_ids << ticket.id)
    end
    result_hash = { 'total' => (atr[:count] || ticket_ids.count), 'results' => ticket_ids }.to_json
    req_client = Response.new('')
    req_client.status = 200
    req_client.body = result_hash
    allow_any_instance_of(SearchClient::Client).to(receive(:get_listview).and_return(SearchClient::Response.new(req_client)))
  end

  describe 'Ticket Batch Export' do

    before(:each) do
      stub_search_response
      stub_attachment_virus_check
      stub_request(:post, %r{mailservice-internal\.email-stag\.com/api/v1/antivirus/scan}).to_return(status: 200, body: '{"has_virus": false}', headers: {})
      stub_request(:put, /fs-attachment-test\.s3\.amazonaws\.com/).to_return(status: 200, body: '', headers: {})
      stub_request(:post, /fs-attachment-test\.s3\.amazonaws\.com/).to_return(status: 200, body: '', headers: {})
      stub_request(:get, /fs-attachment-test\.s3\.amazonaws\.com/).to_return(status: 200, body: '', headers: {})
    end

    it 'should export tickets data' do
      @agent.make_current
      export_params = { format: 'csv', date_filter: 1, export_fields: { 'subject' => 'Subject' }, custom_fields: {}, data_hash: [], ticket_state_filter: 'created_at', skip_fields_check: true, portal_url: Account.current.full_domain, current_user_id: User.current.id, start_date: Date.yesterday.to_time.beginning_of_day.to_s, end_date: Date.yesterday.to_time.end_of_day.to_s, wf_order: 'created_at', wf_order_type: 'asc' }
      data_export = Account.current.data_exports.new(source: DataExport::EXPORT_TYPE[:ticket], user_id: User.current.try(:id), status: DataExport::EXPORT_STATUS[:started])
      data_export.save
      export_params.merge!(page: 1, per_page: 100, batch_size: 1, batch_pages: 1, data_export_id: data_export.id, batch: 1)
      described_class.new(export_params).export_tkts_data
    end

    it 'should export tickets data with skill value' do
      @agent.make_current
      allow_any_instance_of(Account).to receive(:itsm_irp_agent_skills?).and_return(true)
      export_params = { format: 'csv', date_filter: 1, export_fields: { 'subject' => 'Subject', 'skill_name' => 'Skill' }, custom_fields: {}, data_hash: [], ticket_state_filter: 'created_at', skip_fields_check: true, portal_url: Account.current.full_domain, current_user_id: User.current.id, start_date: Date.yesterday.to_time.beginning_of_day.to_s, end_date: Date.yesterday.to_time.end_of_day.to_s, wf_order: 'created_at', wf_order_type: 'asc' }
      data_export = Account.current.data_exports.new(source: DataExport::EXPORT_TYPE[:ticket], user_id: User.current.try(:id), status: DataExport::EXPORT_STATUS[:started])
      data_export.save
      export_params.merge!(page: 1, per_page: 100, batch_size: 1, batch_pages: 1, data_export_id: data_export.id, batch: 1)
      described_class.new(export_params).export_tkts_data
    end

    it 'should export tickets data without skill value' do
      @agent.make_current
      ticket = @account.tickets.last
      ticket.skill_id = 99999
      ticket.save!
      allow_any_instance_of(Account).to receive(:agent_skills_configured?).and_return(true)
      export_params = { format: 'csv', date_filter: 1, export_fields: { 'subject' => 'Subject', 'skill_name' => 'Skill' }, custom_fields: {}, data_hash: [], ticket_state_filter: 'created_at', skip_fields_check: true, portal_url: Account.current.full_domain, current_user_id: User.current.id, start_date: Date.yesterday.to_time.beginning_of_day.to_s, end_date: Date.yesterday.to_time.end_of_day.to_s, wf_order: 'created_at', wf_order_type: 'asc' }
      data_export = Account.current.data_exports.new(source: DataExport::EXPORT_TYPE[:ticket], user_id: User.current.try(:id), status: DataExport::EXPORT_STATUS[:started])
      data_export.save
      export_params.merge!(page: 1, per_page: 100, batch_size: 1, batch_pages: 1, data_export_id: data_export.id, batch: 1)
      described_class.new(export_params).export_tkts_data
    end

    it 'should export tickets data with skill value' do
      @agent.make_current
      skill = Account.current.skills.create!(intent: 'issue', entities: 'laptop, macbook', name: 'issue | laptop, macbook')
      ticket = Account.current.tickets.last
      ticket.skill_id = skill.id
      ticket.save!
      allow_any_instance_of(Account).to receive(:agent_skills_configured?).and_return(true)
      export_params = { format: 'csv', date_filter: 1, export_fields: { 'subject' => 'Subject', 'skill_name' => 'Skill' }, custom_fields: {}, data_hash: [], ticket_state_filter: 'created_at', skip_fields_check: true, portal_url: Account.current.full_domain, current_user_id: User.current.id, start_date: Date.yesterday.to_time.beginning_of_day.to_s, end_date: Date.yesterday.to_time.end_of_day.to_s, wf_order: 'created_at', wf_order_type: 'asc' }
      data_export = Account.current.data_exports.new(source: DataExport::EXPORT_TYPE[:ticket], user_id: User.current.try(:id), status: DataExport::EXPORT_STATUS[:started])
      data_export.save
      export_params.merge!(page: 1, per_page: 100, batch_size: 1, batch_pages: 1, data_export_id: data_export.id, batch: 1)
      described_class.new(export_params).export_tkts_data
    end

    it 'should export tickets data with skill value' do
      @agent.make_current
      skill = Account.current.skills.create!(intent: 'issue', entities: 'laptop, macbook', name: 'issue | laptop, macbook')
      ticket = Account.current.tickets.last
      ticket.skill_id = skill.id
      ticket.save!
      allow_any_instance_of(Account).to receive(:agent_skills_configured?).and_return(true)
      export_params = { format: 'csv', date_filter: 1, export_fields: { 'subject' => 'Subject', 'skill_name' => 'Skill', 'resolution_time_bhrs' => 'Resolution time' }, custom_fields: {}, data_hash: [], ticket_state_filter: 'created_at', skip_fields_check: true, portal_url: Account.current.full_domain, current_user_id: User.current.id, start_date: Date.yesterday.to_time.beginning_of_day.to_s, end_date: Date.yesterday.to_time.end_of_day.to_s, wf_order: 'created_at', wf_order_type: 'asc' }
      data_export = Account.current.data_exports.new(source: DataExport::EXPORT_TYPE[:ticket], user_id: User.current.try(:id), status: DataExport::EXPORT_STATUS[:started])
      data_export.save
      export_params.merge!(page: 1, per_page: 100, batch_size: 1, batch_pages: 1, data_export_id: data_export.id, batch: 1)
      described_class.new(export_params).export_tkts_data
    end

    it 'should export tickets data and clear the batch status key' do
      @agent.make_current
      export_params = { format: 'csv', date_filter: 1, export_fields: { 'subject' => 'Subject' }, custom_fields: {}, data_hash: [], ticket_state_filter: 'created_at', skip_fields_check: true, portal_url: Account.current.full_domain, current_user_id: User.current.id, start_date: Date.yesterday.to_time.beginning_of_day.to_s, end_date: Date.yesterday.to_time.end_of_day.to_s, wf_order: 'created_at', wf_order_type: 'asc' }
      data_export = Account.current.data_exports.new(source: DataExport::EXPORT_TYPE[:ticket], user_id: User.current.try(:id), status: DataExport::EXPORT_STATUS[:started])
      data_export.save
      export_params.merge!(page: 1, per_page: 100, batch_size: 1, batch_pages: 1, data_export_id: data_export.id, batch: 1)
      described_class.new(export_params).export_tkts_data
      expect(BaseRedis::SpamWatcher.get_full_hash(data_export.ticket_export_batch_status_hash)).to be_eql({})
    end

    it 'should export multiple batches tickets data' do
      @agent.make_current
      export_params = { format: 'csv', date_filter: 1, export_fields: { 'subject' => 'Subject' }, custom_fields: {}, data_hash: [], ticket_state_filter: 'created_at', skip_fields_check: true, portal_url: Account.current.full_domain, current_user_id: User.current.id, start_date: Date.yesterday.to_time.beginning_of_day.to_s, end_date: Date.yesterday.to_time.end_of_day.to_s, wf_order: 'created_at', wf_order_type: 'asc' }
      data_export = Account.current.data_exports.new(source: DataExport::EXPORT_TYPE[:ticket], user_id: User.current.try(:id), status: DataExport::EXPORT_STATUS[:started])
      data_export.save
      export_params.merge!(page: 2, per_page: 100, batch_size: 2, batch_pages: 1, data_export_id: data_export.id, batch: 2)
      described_class.new(export_params).export_tkts_data
    end

    it 'should finish when not all batches are completed' do
      @agent.make_current
      export_params = { format: 'csv', date_filter: 1, export_fields: { 'subject' => 'Subject' }, custom_fields: {}, data_hash: [], ticket_state_filter: 'created_at', skip_fields_check: true, portal_url: Account.current.full_domain, current_user_id: User.current.id, start_date: Date.yesterday.to_time.beginning_of_day.to_s, end_date: Date.yesterday.to_time.end_of_day.to_s, wf_order: 'created_at', wf_order_type: 'asc' }
      data_export = Account.current.data_exports.new(source: DataExport::EXPORT_TYPE[:ticket], user_id: User.current.try(:id), status: DataExport::EXPORT_STATUS[:started])
      data_export.save
      export_params.merge!(page: 2, per_page: 100, batch_size: 2, batch_pages: 1, data_export_id: data_export.id, batch: 2)
      batch_key = 'TicketsBatchExport_1'
      BaseRedis::SpamWatcher.add_to_hash(data_export.ticket_export_batch_status_hash, batch_key, DataExport::TICKET_BATCH_EXPORT_STATUS[:started])
      described_class.new(export_params).export_tkts_data
    end

    context 'time_tracked_hours' do
      it 'should get the data from the TT microservice if the flag is enabled' do
        allow(WorkspaceStrategies::Helpers::TimeTracking).to receive(:fetch).and_call_original
        allow(WorkspaceStrategies::Helpers::TimeTracking).to receive(:fetch).with('advanced_time_tracking').and_return(true)
        allow_any_instance_of(TimeTracking::Actions::TimeEntryActions).to receive(:perform_tt_service_call).and_return({ total_time: 7200 })
        @agent.make_current
        export_params = { format: 'csv', date_filter: 1, export_fields: { 'subject' => 'Subject', 'time_tracked_hours' => 'Time Tracked' }, custom_fields: {}, data_hash: [], ticket_state_filter: 'created_at', skip_fields_check: true, portal_url: Account.current.full_domain, current_user_id: User.current.id, start_date: Date.yesterday.to_time.beginning_of_day.to_s, end_date: Date.yesterday.to_time.end_of_day.to_s, wf_order: 'created_at', wf_order_type: 'asc' }
        data_export = Account.current.data_exports.new(source: DataExport::EXPORT_TYPE[:ticket], user_id: User.current.try(:id), status: DataExport::EXPORT_STATUS[:started])
        data_export.save
        export_params.merge!(page: 1, per_page: 100, batch_size: 1, batch_pages: 1, data_export_id: data_export.id, batch: 1)
        described_class.new(export_params).export_tkts_data
        assert_the_content(data_export, 'Time Tracked', ['02:00:00', '02:00:00'])
      end

      it 'should get the data from the itildesk if the flag is not enabled' do
        allow(WorkspaceStrategies::Helpers::TimeTracking).to receive(:fetch).with('advanced_time_tracking').and_return(false)
        @agent.make_current
        export_params = { format: 'csv', date_filter: 1, export_fields: { 'subject' => 'Subject', 'time_tracked_hours' => 'Time Tracked' }, custom_fields: {}, data_hash: [], ticket_state_filter: 'created_at', skip_fields_check: true, portal_url: Account.current.full_domain, current_user_id: User.current.id, start_date: Date.yesterday.to_time.beginning_of_day.to_s, end_date: Date.yesterday.to_time.end_of_day.to_s, wf_order: 'created_at', wf_order_type: 'asc' }
        data_export = Account.current.data_exports.new(source: DataExport::EXPORT_TYPE[:ticket], user_id: User.current.try(:id), status: DataExport::EXPORT_STATUS[:started])
        data_export.save
        export_params.merge!(page: 1, per_page: 100, batch_size: 1, batch_pages: 1, data_export_id: data_export.id, batch: 1)
        described_class.new(export_params).export_tkts_data
        assert_the_content(data_export, 'Time Tracked', ['00:00:00', '00:00:00'])
      end

      def assert_the_content(data_export, header, values)
        data_export.reload
        expect(data_export.attachment).not_to be_nil, "Expected data_export to have an attachment but it was nil. Status: #{data_export.status}"
        expect(data_export.attachment.content).not_to be_nil, "Expected attachment to have content but it was nil"
        csv_content = CloudAdapter::Storage.read(data_export.attachment.content.path, data_export.attachment.content.bucket_name, { region: PodConfig['GLOBAL_REGION'] })
        csv_array = CSV.parse(csv_content, headers: true)
        index = 0
        while index < csv_array.size
          expect(csv_array[index][header]).to eq(values[index])
          index += 1
        end
      end
    end

    it 'should handle empty items array in preload_skills_for_headers' do
      @agent.make_current
      export_params = { format: 'csv', date_filter: 1, export_fields: { 'skill_name' => 'Skill' }, custom_fields: {}, data_hash: [], ticket_state_filter: 'created_at', skip_fields_check: true, portal_url: Account.current.full_domain, current_user_id: User.current.id, start_date: Date.yesterday.to_time.beginning_of_day.to_s, end_date: Date.yesterday.to_time.end_of_day.to_s, wf_order: 'created_at', wf_order_type: 'asc' }
      data_export = Account.current.data_exports.new(source: DataExport::EXPORT_TYPE[:ticket], user_id: User.current.try(:id), status: DataExport::EXPORT_STATUS[:started])
      data_export.save
      export_params.merge!(page: 1, per_page: 100, batch_size: 1, batch_pages: 1, data_export_id: data_export.id, batch: 1)
      worker = described_class.new(export_params)
      result = worker.send(:preload_skills_for_headers, [])
      expect(result).to eq({})
    end
  end
end
