# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe Ticket::AdvancedTicketsExportWorker do
  include(::Ticket::TicketsTestHelper)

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

  describe 'Ticket Advanced Export' do

    it 'should perform' do
      @agent.make_current
      export_params = { format: 'csv', date_filter: 1, export_fields: { subject: 'Subject' }, custom_fields: {}, data_hash: [], ticket_state_filter: 'created_at', skip_fields_check: true, portal_url: Account.current.full_domain, current_user_id: User.current.id, start_date: Date.yesterday.to_time.beginning_of_day.to_s, end_date: Date.yesterday.to_time.end_of_day.to_s }
      stub_search_response
      described_class.new(export_params).perform
    end

    it 'should perform with tickets count 1000' do
      @agent.make_current
      export_params = { format: 'csv', date_filter: 1, export_fields: { subject: 'Subject' }, custom_fields: {}, data_hash: [], ticket_state_filter: 'created_at', skip_fields_check: true, portal_url: Account.current.full_domain, current_user_id: User.current.id, start_date: Date.yesterday.to_time.beginning_of_day.to_s, end_date: Date.yesterday.to_time.end_of_day.to_s }
      stub_search_response(count: 1000)
      described_class.new(export_params).perform
    end

    it 'should perform ticket export by deliver email with nil support in mail when default_portal is nil' do
      @agent.make_current
      allow(WorkspaceStrategies::Helpers::Portal).to receive(:fetch).with('default_portal').and_return(nil)
      export_params = { format: 'csv', date_filter: 1, export_fields: { subject: 'Subject' }, custom_fields: {}, data_hash: [], ticket_state_filter: 'created_at', skip_fields_check: true, portal_url: Account.current.full_domain, current_user_id: User.current.id, start_date: Date.yesterday.to_time.beginning_of_day.to_s, end_date: Date.yesterday.to_time.end_of_day.to_s }
      mail = DataExportMailer.ticket_export({
                                              user: User.current,
                                              domain: export_params[:portal_url],
                                              url: "#{Faker::Internet.domain_name}.com",
                                              export_params: export_params,
                                              portal_name: export_params[:portal_name]
                                            }).deliver_now
      expect(mail.body.encoded).to include(" #{I18n.t('support_title')}")
    end

    it 'should perform with more than 10000 tickets' do
      @agent.make_current
      export_params = { format: 'csv', date_filter: 1, export_fields: { subject: 'Subject' }, custom_fields: {}, data_hash: [], ticket_state_filter: 'created_at', skip_fields_check: true, portal_url: Account.current.full_domain, current_user_id: User.current.id, start_date: Date.yesterday.to_time.beginning_of_day.to_s, end_date: Date.yesterday.to_time.end_of_day.to_s }
      stub_search_response(count: 10100)
      described_class.new(export_params).perform
    end

    it 'should perform with more than 20000 tickets' do
      @agent.make_current
      export_params = { format: 'csv', date_filter: 1, export_fields: { subject: 'Subject' }, custom_fields: {}, data_hash: [], ticket_state_filter: 'created_at', skip_fields_check: true, portal_url: Account.current.full_domain, current_user_id: User.current.id, start_date: Date.yesterday.to_time.beginning_of_day.to_s, end_date: Date.yesterday.to_time.end_of_day.to_s }
      stub_search_response(count: 20110)
      described_class.new(export_params).perform
    end

    it 'should enqueue 2 batches when count is exactly 20000 tickets' do
      @agent.make_current
      export_params = { format: 'csv', date_filter: 1, export_fields: { subject: 'Subject' }, custom_fields: {}, data_hash: [], ticket_state_filter: 'created_at', skip_fields_check: true, portal_url: Account.current.full_domain, current_user_id: User.current.id, start_date: Date.yesterday.to_time.beginning_of_day.to_s, end_date: Date.yesterday.to_time.end_of_day.to_s }
      stub_search_response(count: 20000)
      described_class.new(export_params).perform
    end

    it 'should send no ticket email when count is zero' do
      @agent.make_current
      export_params = { format: 'csv', date_filter: 1, export_fields: { subject: 'Subject' }, custom_fields: {}, data_hash: [], ticket_state_filter: 'created_at', skip_fields_check: true, portal_url: Account.current.full_domain, current_user_id: User.current.id, start_date: Date.yesterday.to_time.beginning_of_day.to_s, end_date: Date.yesterday.to_time.end_of_day.to_s }
      stub_search_response(count: 0)
      described_class.new(export_params).perform
    end

    it 'should send no ticket email when count is zero and current portal is present' do
      Portal.first.make_current
      @agent.make_current
      export_params = { format: 'csv', date_filter: 1, export_fields: { subject: 'Subject' }, custom_fields: {}, data_hash: [], ticket_state_filter: 'created_at', skip_fields_check: true, portal_url: Account.current.full_domain, current_user_id: User.current.id, start_date: Date.yesterday.to_time.beginning_of_day.to_s, end_date: Date.yesterday.to_time.end_of_day.to_s }
      stub_search_response(count: 0)
      described_class.new(export_params).perform
    end

    it 'should send no ticket email with nil support in mail when count is zero and default_portal is nil' do
      allow(WorkspaceStrategies::Helpers::Portal).to receive(:fetch).with('default_portal').and_return(nil)
      @agent.make_current
      export_params = { format: 'csv', date_filter: 1, export_fields: { subject: 'Subject' }, custom_fields: {}, data_hash: [], ticket_state_filter: 'created_at', skip_fields_check: true, portal_url: Account.current.full_domain, current_user_id: User.current.id, start_date: Date.yesterday.to_time.beginning_of_day.to_s, end_date: Date.yesterday.to_time.end_of_day.to_s }
      stub_search_response(count: 0)
      described_class.new(export_params).perform
    end

    context 'when account mode is MSP', account_mode: :msp do
      it 'should send no ticket email with nil support in mail when count is zero and default_portal is nil' do
        allow_any_instance_of(User).to receive(:member_workspaces).and_return([])
        @agent.make_current
        export_params = { format: 'csv', date_filter: 1, export_fields: { subject: 'Subject' }, custom_fields: {}, data_hash: [], ticket_state_filter: 'created_at', skip_fields_check: true, portal_url: Account.current.full_domain, current_user_id: User.current.id, start_date: Date.yesterday.to_time.beginning_of_day.to_s, end_date: Date.yesterday.to_time.end_of_day.to_s }
        stub_search_response(count: 0)
        described_class.new(export_params).perform
      end
    end

    it 'should perform and enqueue successfully when search data has more than 10000 tickets for ticket_state_filter: resolved_at' do
      @agent.make_current
      export_params = { export_type: 'ticket', format: 'csv', date_filter: 1, export_fields: { subject: 'Subject' }, custom_fields: {}, data_hash: [], ticket_state_filter: 'resolved_at', skip_fields_check: true, portal_url: Account.current.full_domain, current_user_id: User.current.id, start_date: Date.yesterday.to_time.beginning_of_day.to_s, end_date: Date.yesterday.to_time.end_of_day.to_s }
      stub_search_response(count: 10100)
      export_class = described_class.new(export_params)
      Sidekiq::Testing.fake! do
        assert_equal 0, Export::TicketsBatchExport.jobs.size
        export_class.perform
        assert_equal 2, Export::TicketsBatchExport.jobs.size
      end
    end

    it 'should perform and enqueue successfully when search data has more than 10000 tickets for ticket_state_filter: closed_at' do
      @agent.make_current
      export_params = { export_type: 'ticket', format: 'csv', date_filter: 1, export_fields: { subject: 'Subject' }, custom_fields: {}, data_hash: [], ticket_state_filter: 'closed_at', skip_fields_check: true, portal_url: Account.current.full_domain, current_user_id: User.current.id, start_date: Date.yesterday.to_time.beginning_of_day.to_s, end_date: Date.yesterday.to_time.end_of_day.to_s }
      stub_search_response(count: 10100)
      export_class = described_class.new(export_params)
      Sidekiq::Testing.fake! do
        prev_job_count = Sidekiq::Queues.jobs_by_queue['module_export'].count
        export_class.perform
        expect(Sidekiq::Queues.jobs_by_queue['module_export'].count).to be(prev_job_count + 2)
      end
    end

    it 'should sort by display_id when itsm_ticket_export_id_sort is enabled' do
      Account.current.enable_itsm_ticket_export_id_sort!
      @agent.make_current
      export_params = { format: 'csv', date_filter: 1, export_fields: { subject: 'Subject' }, custom_fields: {}, data_hash: [], ticket_state_filter: 'created_at', skip_fields_check: true, portal_url: Account.current.full_domain, current_user_id: User.current.id, start_date: Date.yesterday.to_time.beginning_of_day.to_s, end_date: Date.yesterday.to_time.end_of_day.to_s }
      stub_search_response
      class_obj = described_class.new(export_params)
      assert_equal class_obj.send(:export_sort_by), 'display_id'
      class_obj.send(:add_state_filter_conditions, 'created_at')
      assert_equal class_obj.export_params[:wf_order], 'display_id'
    end

    it 'should sort by created_at when itsm_ticket_export_id_sort is disabled' do
      @agent.make_current
      export_params = { format: 'csv', date_filter: 1, export_fields: { subject: 'Subject' }, custom_fields: {}, data_hash: [], ticket_state_filter: 'created_at', skip_fields_check: true, portal_url: Account.current.full_domain, current_user_id: User.current.id, start_date: Date.yesterday.to_time.beginning_of_day.to_s, end_date: Date.yesterday.to_time.end_of_day.to_s }
      stub_search_response
      class_obj = described_class.new(export_params)
      assert_equal class_obj.send(:export_sort_by), 'created_at'
      class_obj.send(:add_state_filter_conditions, 'created_at')
      assert_equal class_obj.export_params[:wf_order], 'created_at'
    end

    it 'should add batch condition of display_id when itsm_ticket_export_id_sort is enabled' do
      Account.current.enable_itsm_ticket_export_id_sort!
      @agent.make_current
      export_params = { format: 'csv', date_filter: 1, export_fields: { subject: 'Subject' }, custom_fields: {}, data_hash: [], ticket_state_filter: 'created_at', skip_fields_check: true, portal_url: Account.current.full_domain, current_user_id: User.current.id, start_date: Date.yesterday.to_time.beginning_of_day.to_s, end_date: Date.yesterday.to_time.end_of_day.to_s }
      stub_search_response(count: 10100)
      class_obj = described_class.new(export_params)
      class_obj.send(:add_batch_conditions, 2)
      assert_equal class_obj.export_params[:data_hash].first['condition'], 'display_id'
    end

    it 'should add batch condition of created_at when itsm_ticket_export_id_sort is disabled' do
      @agent.make_current
      export_params = { format: 'csv', date_filter: 1, export_fields: { subject: 'Subject' }, custom_fields: {}, data_hash: [], ticket_state_filter: 'created_at', skip_fields_check: true, portal_url: Account.current.full_domain, current_user_id: User.current.id, start_date: Date.yesterday.to_time.beginning_of_day.to_s, end_date: Date.yesterday.to_time.end_of_day.to_s }
      stub_search_response(count: 10100)
      class_obj = described_class.new(export_params)
      class_obj.send(:add_batch_conditions, 2)
      assert_equal class_obj.export_params[:data_hash].first['condition'], 'created_at'
    end

    describe 'Ticket Advanced Export with options' do
      def get_params(params = {})
        {
         format: 'csv',
         date_filter: 1,
         is_agent_portal: false,
         export_fields: { 'subject' => 'Subject',  "lf_co_test_1_#{Account.first.id}" => 'Custom field 1'},
         custom_fields: {"lf_co_test_1_#{Account.first.id}" => 'Custom field 1'},
         data_hash: [],
         ticket_state_filter: 'created_at',
         skip_fields_check: true,
         portal_url: Account.current.full_domain,
         current_user_id: 1,
         start_date: "2024-09-16 00:00:00 0530",
         end_date: "2024-09-16 23:59:59 0530",
         workspace_id: 1
        }.merge(params)
      end

      def get_expected_options
        {
         columns:           [
           {is_default: true, name: "subject"},
           {is_default: false, label: "Custom field 1"}
          ],
         columns_workspace_id: 1,
         filter_view: nil,
         filters:           [
           {
            date_filter: 1,
            end_date: "2024-09-16 23:59:59 0530",
            name: "created_at",
            start_date: "2024-09-16 00:00:00 0530"
           }
          ],
         format: "csv",
         is_agent_portal: true,
         workspace_id: 1
        }
      end

      def get_expected_data_export_params
        {
         source: DataExport::EXPORT_TYPE[:ticket],
         user_id: 1,
         status: DataExport::EXPORT_STATUS[:started],
        }
      end

      context 'should call build_options of TicketExportOptionsService with export params' do
        it 'build_options' do
          data_export = instance_double('DataExport', save: true, destroy: true)
          es_filter_obj = instance_double('EsFilter')
          export_params = get_params
          ticket_export_worker = described_class.new(export_params)
          account = Account.first

          allow(Account)
           .to receive(:current)
                .and_return(account)
          allow(ticket_export_worker)
           .to receive(:csv_export)
                .and_return(true)
          allow(DataExportMailer)
           .to receive_message_chain(:no_tickets̉, :deliver_custom)
                .and_return(nil)
          allow(account.data_exports)
           .to receive(:new)
                .with(get_expected_data_export_params)
                .and_return(data_export)
          expect(data_export)
           .to receive(:options=)
                .with(get_expected_options)
          allow(::Ticket::TicketDataExport::TicketExportOptionsService)
           .to receive(:build_options)
                .with(export_params)
                .and_return(get_expected_options)
          allow(es_filter_obj).to receive(:count).and_return(0)
          allow(ticket_export_worker).to receive(:item_data).and_return({ })

          ticket_export_worker.instance_variable_set(:@es_filter_obj, es_filter_obj)
          ticket_export_worker.perform
        end
      end
    end
  end
end
