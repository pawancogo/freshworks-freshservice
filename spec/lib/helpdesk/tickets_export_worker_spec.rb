# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Helpdesk::TicketsExportWorker do
  describe 'Ticket Export perform' do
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
        start_date: "20240916 00:00:00 0530",
        end_date: "20240916 23:59:59 0530",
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
              end_date: "20240916 23:59:59 0530",
              name: "created_at",
              start_date: "20240916 00:00:00 0530"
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
        user_id: @agent.id,
        status: DataExport::EXPORT_STATUS[:started],
      }
    end

    context 'with flag on condition' do
      it 'should call build_options of TicketExportOptionsService and create data_export with client ip and options' do
        data_export = instance_double('DataExport', save: true, destroy: true)
        account = Account.first

        allow(Account)
          .to receive(:current)
                .and_return(account)
        export_params = get_params.dup
        options = get_expected_options.dup

        allow_any_instance_of(described_class)
          .to receive(:csv_export)
                .and_return(true)
        allow(DataExportMailer)
          .to receive_message_chain(:no_tickets̉, :deliver_custom)
                .and_return(nil)
        expect(account.data_exports)
          .to receive(:new)
                .with(get_expected_data_export_params)
                .and_return(data_export)
        expect(data_export)
         .to receive(:options=)
              .with(get_expected_options)
        expect(data_export)
         .to receive(:client_ip=)
              .with('127.0.0.1')

        options.merge!({client_ip: '127.0.0.1'})
        expect(::Ticket::TicketDataExport::TicketExportOptionsService)
          .to receive(:build_options)
                .with(export_params)
                .and_return(options)

        ticket_export_worker = described_class.new(export_params)
        ticket_export_worker.instance_variable_set(:@no_tickets, true)
        ticket_export_worker.perform
      end

      it 'should call build_options of TicketExportOptionsService with export params and create data_export with only options' do
        data_export = instance_double('DataExport', save: true, destroy: true)

        account = Account.first

        allow(Account)
         .to receive(:current)
              .and_return(account)
        export_params = get_params.dup
        options = get_expected_options.dup

        allow_any_instance_of(described_class)
          .to receive(:csv_export)
                .and_return(true)
        allow(DataExportMailer)
          .to receive_message_chain(:no_tickets̉, :deliver_custom)
                .and_return(nil)
        expect(account.data_exports)
          .to receive(:new)
                .with(get_expected_data_export_params)
                .and_return(data_export)
        expect(data_export)
         .to receive(:options=)
              .with(get_expected_options)
        expect(data_export)
         .not_to receive(:client_ip=)
        expect(::Ticket::TicketDataExport::TicketExportOptionsService)
          .to receive(:build_options)
                .with(export_params)
                .and_return(options)

        ticket_export_worker = described_class.new(export_params)
        ticket_export_worker.instance_variable_set(:@no_tickets, true)
        ticket_export_worker.perform
      end

      it 'should call build_options of TicketExportOptionsService and create data_export if options is {}' do
        data_export = instance_double('DataExport', save: true, destroy: true)

        account = Account.first

        allow(Account)
         .to receive(:current)
              .and_return(account)
        export_params = get_params.dup

        allow_any_instance_of(described_class)
          .to receive(:csv_export)
                .and_return(true)
        allow(DataExportMailer)
          .to receive_message_chain(:no_tickets̉, :deliver_custom)
                .and_return(nil)
        expect(account.data_exports)
          .to receive(:new)
                .with(get_expected_data_export_params)
                .and_return(data_export)
        expect(data_export)
         .not_to receive(:options=)
        expect(data_export)
         .not_to receive(:client_ip=)
        expect(::Ticket::TicketDataExport::TicketExportOptionsService)
          .to receive(:build_options)
                .with(export_params)
                .and_return({})

        ticket_export_worker = described_class.new(export_params)
        ticket_export_worker.instance_variable_set(:@no_tickets, true)
        ticket_export_worker.perform
      end

      it 'should call build_options of TicketExportOptionsService and create data_export if options is nil' do
        data_export = instance_double('DataExport', save: true, destroy: true)

        account = Account.first

        allow(Account)
         .to receive(:current)
              .and_return(account)

        export_params = get_params.dup

        allow_any_instance_of(described_class)
          .to receive(:csv_export)
                .and_return(true)
        allow(DataExportMailer)
          .to receive_message_chain(:no_tickets̉, :deliver_custom)
                .and_return(nil)
        expect(account.data_exports)
          .to receive(:new)
                .with(get_expected_data_export_params)
                .and_return(data_export)
        expect(data_export)
         .not_to receive(:options=)
        expect(data_export)
         .not_to receive(:client_ip=)
        expect(::Ticket::TicketDataExport::TicketExportOptionsService)
          .to receive(:build_options)
                .with(export_params)
                .and_return(nil)

        ticket_export_worker = described_class.new(export_params)
        ticket_export_worker.instance_variable_set(:@no_tickets, true)
        ticket_export_worker.perform
      end
    end

  end

  describe 'check_and_create_export' do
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
       start_date: "20240916 00:00:00 0530",
       end_date: "20240916 23:59:59 0530",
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
         end_date: "20240916 23:59:59 0530",
         name: "created_at",
         start_date: "20240916 00:00:00 0530"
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
       user_id: @agent.id,
       status: DataExport::EXPORT_STATUS[:started],
      }
    end

    context 'with flag off condition' do
      it 'should create data_export if only type is passed to check_and_create_export' do
        account = Account.first
        user = User.new
        user.id = 1

        allow(User)
         .to receive(:current)
              .and_return(user)

        allow(Account)
         .to receive(:current)
              .and_return(account)

        data_export = instance_double('DataExport', save: true, destroy: true)

        expect(account.data_exports)
         .to receive(:new)
              .with(get_expected_data_export_params)
              .and_return(data_export)

        expect(data_export)
         .not_to receive(:options=)
        expect(data_export)
         .not_to receive(:client_ip=)

        ticket_export_worker = described_class.new(get_params)
        ticket_export_worker.check_and_create_export 'ticket'
      end
    end

    context 'with flag on condition' do
      it 'should create data_export if only type is passed to check_and_create_export' do
        account = Account.first
        user = User.new
        user.id = 1

        allow(User)
         .to receive(:current)
              .and_return(user)

        allow(Account)
         .to receive(:current)
              .and_return(account)

        data_export = instance_double('DataExport', save: true, destroy: true)

        expect(account.data_exports)
         .to receive(:new)
              .with(get_expected_data_export_params)
              .and_return(data_export)

        expect(data_export)
         .not_to receive(:options=)
        expect(data_export)
         .not_to receive(:client_ip=)

        ticket_export_worker = described_class.new(get_params)
        ticket_export_worker.check_and_create_export 'ticket'
      end
    end
  end
end
