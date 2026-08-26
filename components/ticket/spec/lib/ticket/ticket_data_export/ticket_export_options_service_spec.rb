# frozen_string_literal: true

require_relative '../../../spec_helper'

RSpec.describe Ticket::TicketDataExport::TicketExportOptionsService do

  describe 'build_columns' do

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
       portal_url: Account.first.full_domain,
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

    def get_options(options = {})
      {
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
      }.merge(options)
    end

    it 'should return source as 2' do
      expect(described_class.source_key).to eq(2)
    end

    it 'build_options should return {} when agent portal is false' do
      expect(described_class.build_options(get_params({is_agent_portal: false}))).to eq({})
    end

    it 'build_options should return actual options when agent portal is true' do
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

      expect(described_class.build_options(get_params)).to eq(expected_options)
    end

    it 'should not push_to_central_v2? when options is empty' do
      expect(described_class.new({}).push_to_central_v2?).to eq(false)
    end

    it 'should not push_to_central_v2? when agent portal is not true' do
      expect(described_class.new(get_options(is_agent_portal: false)).push_to_central_v2?).to eq(false)
    end

    it 'should push_to_central_v2? for agent portal with flag on condition' do
      expect(described_class.new(get_options).push_to_central_v2?).to eq(true)
    end

    it 'should not validate_keys when agent portal is false' do
      expect(described_class.new(get_options(is_agent_portal: false)).should_validate_keys?).to eq(false)
    end

    it 'should not validate_keys when options is empty' do
      expect(described_class.new({}).should_validate_keys?).to eq(false)
    end

    it 'should validate_keys for agent portal' do
      expect(described_class.new(get_options).should_validate_keys?).to eq(true)
    end

    it 'should return additional keys' do
      additional_keys = [:filter_view, :columns_workspace, :workspace_id, :is_agent_portal]
      expect(described_class.new(get_options).additional_keys).to eq(additional_keys)
    end

    it 'should return {} when build_export_options throws error' do
      export_params = get_params

      ticket_export_builder = instance_double(Ticket::TicketDataExport::TicketExportOptionsBuilder)
      allow(Ticket::TicketDataExport::TicketExportOptionsBuilder)
       .to receive(:new)
            .with(export_params)
            .and_return(ticket_export_builder)
      allow(ticket_export_builder)
       .to receive(:build_export_options)
            .and_raise(StandardError.new("error_message"))
      expect(described_class.build_options(export_params)).to eq({})
    end

  end
end
