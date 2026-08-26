# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Ticket::TicketDataExport::TicketExportOptionsBuilder do

  describe 'should build_columns properly in ticket export options builder' do

    def get_params(params = {})
      {
       format: 'csv',
       date_filter: 1,
       is_agent_portal: true,
       export_fields: { 'subject' => 'Subject',  "lf_co_test_1_#{Account.first.id}" => 'Custom field 1'},
       custom_fields: {"lf_co_test_1_#{Account.first.id}" => 'Custom field 1'},
       data_hash: [],
       ticket_state_filter: 'created_at',
       skip_fields_check: true,
       portal_url: Account.current.full_domain,
       current_user_id: 1,
       start_date: "2024-09-16 00:00:00 0530",
       end_date: "2024-09-16 23:59:59 0530",
       workspace_id: 3,
       client_ip: '127.0.0.1',
       selected_filter_view: {
        id: 1,
        name: 'All Tickets',
        is_additional_filters_applied: false,
       }
      }.merge(params)
    end

    it 'should build export options' do
      account = Account.first

      allow(Account)
       .to receive(:current)
            .and_return(account)

      allow(account)
       .to receive(:features_included?)
            .with(:msp_plugin)
            .and_return(false)
      export_params = get_params
      ticket_export_options_builder = described_class.new(export_params)
      expected_options = {
       client_ip: '127.0.0.1',
       columns: [
        {
         is_default: true,
         name: "subject"
        },
        {
         is_default: false,
         label: "Custom field 1"
        }
       ],
       columns_workspace: {display_id: 2, name: "IT"},
       filter_view:  {id: 1, is_additional_filters_applied: false, name: "All Tickets"},
       filters: [
        {
         absolute_time_filter: {},
         date_filter: 1,
         name: "created_at",
         relative_time_filter: :twenty_four,
         type: "time_filter"
        }
       ],
       format: "csv",
       is_agent_portal: true,
       workspace_id: 1
      }

      actual_options = ticket_export_options_builder.build_export_options
      expect(actual_options).to eq(expected_options)
    end

    it 'should build columns' do
      allow(Account)
       .to receive(:current)
            .and_return(Account.first)
      export_params = get_params
      ticket_export_options_builder = described_class.new(export_params)
      expected_columns = [
       {
        is_default: true,
        name: "subject"
       },
       {
        is_default: false,
        label: "Custom field 1"
       }
      ]

      actual_columns = ticket_export_options_builder.build_columns
      expect(actual_columns).to eq(expected_columns)
    end

    it 'should build columns' do
      allow(Account)
       .to receive(:current)
            .and_return(Account.first)
      export_params = get_params
      ticket_export_options_builder = described_class.new(export_params)
      expected_columns = [
       {
        is_default: true,
        name: "subject"
       },
       {
        is_default: false,
        label: "Custom field 1"
       }
      ]

      actual_columns = ticket_export_options_builder.build_columns
      expect(actual_columns).to eq(expected_columns)
    end

    it 'should build filters with relative filters' do
      allow(Account)
       .to receive(:current)
            .and_return(Account.first)
      export_params = get_params
      ticket_export_options_builder = described_class.new(export_params)
      expected_filters = [
       {
        name: "created_at",
        date_filter: 1,
        relative_time_filter: :twenty_four,
        absolute_time_filter: {},
        type: 'time_filter'
       }
      ]

      actual_filters = ticket_export_options_builder.build_filters
      expect(actual_filters).to eq(expected_filters)
    end

    it 'should build filters with absolute filters' do
      allow(Account)
       .to receive(:current)
            .and_return(Account.first)
      export_params = get_params({date_filter: 4})
      ticket_export_options_builder = described_class.new(export_params)
      expected_filters = [
       {
        name: "created_at",
        date_filter: 4,
        relative_time_filter: nil,
        absolute_time_filter: {
         start_date: "2024-09-16 00:00:00 0530",
         end_date: "2024-09-16 23:59:59 0530"
        },
        type: 'time_filter'
       }
      ]

      actual_filters = ticket_export_options_builder.build_filters
      expect(actual_filters).to eq(expected_filters)
    end

    it 'should get format for csv' do
      allow(Account)
       .to receive(:current)
            .and_return(Account.first)
      export_params = get_params
      ticket_export_options_builder = described_class.new(export_params)
      expect(ticket_export_options_builder.get_format).to eq('csv')
    end

    it 'should get format for xls' do
      allow(Account)
       .to receive(:current)
            .and_return(Account.first)
      export_params = get_params(format: 'xlsx')
      ticket_export_options_builder = described_class.new(export_params)
      expect(ticket_export_options_builder.get_format).to eq('xls')
    end

    it 'should get nil for undefined format' do
      allow(Account)
       .to receive(:current)
            .and_return(Account.first)
      export_params = get_params(format: 'jpeg')
      ticket_export_options_builder = described_class.new(export_params)
      expect(ticket_export_options_builder.get_format).to eq(nil)
    end

    it 'should build additional options' do
      account = Account.first

      allow(Account)
       .to receive(:current)
            .and_return(account)
      allow(account)
       .to receive_message_chain(:workspaces, :find_by)
            .and_return(Workspace.new(id: 3, name: 'Test Workspace'))
      allow(Workspace)
       .to receive(:single_workspace_mode)
            .and_return(false)
      allow(account)
       .to receive(:features_included?)
            .with(:msp_plugin)
            .and_return(false)

      export_params = get_params
      expected_additional_options = {}
      expected_additional_options[:filter_view] = export_params[:selected_filter_view]
      expected_additional_options[:columns_workspace] = {
       display_id: 3,
       name: "Test Workspace",
      }
      expected_additional_options[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
      expected_additional_options[:is_agent_portal] = true

      ticket_export_options_builder = described_class.new(export_params)

      expect(ticket_export_options_builder.build_additional_options).to eq(expected_additional_options)
    end

    it 'should build additional options for msp account with empty workspace details' do
      account = Account.first
      allow(Account)
       .to receive(:current)
            .and_return(account)

      allow(account)
       .to receive(:features_included?)
            .with(:msp_plugin)
            .and_return(true)
      allow(account)
       .to receive_message_chain(:workspaces, :find_by)
            .and_return(Workspace.new(display_id: 1, name: 'Test Workspace'))
      allow(Workspace)
       .to receive(:single_workspace_mode)
            .and_return(false)

      export_params = get_params

      expected_additional_options = {}
      expected_additional_options[:filter_view] = export_params[:selected_filter_view]
      expected_additional_options[:columns_workspace] = {}
      expected_additional_options[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
      expected_additional_options[:is_agent_portal] = true

      ticket_export_options_builder = described_class.new(export_params)

      expect(ticket_export_options_builder.build_additional_options).to eq(expected_additional_options)
    end

    it 'should build additional options for single workspace details' do
      account = Account.first
      allow(Account)
       .to receive(:current)
            .and_return(account)
      allow(account)
       .to receive_message_chain(:workspaces, :find_by)
            .and_return(Workspace.new(id: 2, name: 'Test Workspace'))
      allow(Workspace)
       .to receive(:single_workspace_mode)
            .and_return(true)
      allow(account)
       .to receive(:features_included?)
            .with(:msp_plugin)
            .and_return(false)
      export_params = get_params

      expected_additional_options = {}
      expected_additional_options[:filter_view] = export_params[:selected_filter_view]
      expected_additional_options[:columns_workspace] = {display_id: 2, name: "Test Workspace"}
      expected_additional_options[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
      expected_additional_options[:is_agent_portal] = true

      ticket_export_options_builder = described_class.new(export_params)

      expect(ticket_export_options_builder.build_additional_options).to eq(expected_additional_options)
    end

    it 'should build additional options for single workspace details when ' do
      allow(Account)
       .to receive(:current)
            .and_return(Account.first)
      allow(Account.first)
       .to receive_message_chain(:workspaces, :find_by)
            .and_return(Workspace.new(id: 2, name: 'Test Workspace'))
      allow(Workspace)
       .to receive(:single_workspace_mode)
            .and_return(false)
      allow(account)
       .to receive(:features_included?)
            .with(:msp_plugin)
            .and_return(false)

      export_params = get_params
      export_params.delete(:workspace_id)

      expected_additional_options = {}
      expected_additional_options[:filter_view] = export_params[:selected_filter_view]
      expected_additional_options[:columns_workspace] = {}
      expected_additional_options[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
      expected_additional_options[:is_agent_portal] = true

      ticket_export_options_builder = described_class.new(export_params)

      expect(ticket_export_options_builder.build_additional_options).to eq(expected_additional_options)
    end
  end
end
