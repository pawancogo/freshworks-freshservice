# frozen_string_literal: true
require_relative '../../spec_helper'

RSpec.describe Filter::TicketEsFilter do
  include Ticket::TicketFieldsTestHelper
  include WorkspaceHelper
  before do
    allow(User).to receive(:current).and_return(User.first)
  end

  describe '#transform_advanced_fields' do
    context '#status page' do
      let(:filter_params) do
        {
          "all" => [
            {'condition' => 'helpdesk_schema_less_tickets.long_tc05', 'operator' => 'is_provided', 'value' => 'is_provided', 'ff_name' => 'default'},
            {'condition' => 'deleted', 'operator' => 'is', 'value' => false},
            {'condition' => 'spam', 'operator' => 'is', 'value' => false},
            {"condition" => 'group_id', "operator" => 'is_in', "value" => ['0'], "type" => 'default' }
          ]
        }
      end

      let(:expected_result) { "((-status_page_ref_id:null) AND ((deleted:false)) AND ((spam:false))) AND ((workspace_id:#{Workspace.current.display_id}))" }

      it 'query hash to fql queries' do
        allow_any_instance_of(User).to receive(:privileged_groups).and_return([])
        filter_instance = described_class.new({}, nil)
        transformed_query = filter_instance.send(:transform_advanced_fields, filter_params, 'ticket')
        expect(transformed_query).to eq(expected_result)
      end
    end

    context '#custom multi select lookup - same name is present in both workspaces' do
      before_all do
        field_alias = Faker::Lorem.characters(number: 7)
        @ms_lookup_field = create_multi_lookup_field(Workspace.primary_workspace.display_id, { field_alias: field_alias })
        @new_ws = create_workspaces
        @new_ws_lookup_field = create_multi_lookup_field(@new_ws.display_id, { field_alias: field_alias })
        @new_ws.clear_ticket_fields_from_cache
        Workspace.primary_workspace.clear_ticket_fields_from_cache
        Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Helpdesk::TicketField', workspace_id: Workspace.primary_workspace.display_id)
      end

      before(:each) do
        allow_any_instance_of(Account).to receive(:ticket_custom_lookup?).and_return(true)
      end

      it 'should verify fql query is invalid when current workspace context is not sent' do
        filter_params = { 'all' => [ { 'condition' => "helpdesk_ticket_additional_data.#{@ms_lookup_field.prefered_ff_col}", 'operator' => 'is_in', 'value' => '-1', 'ff_name' => "#{@ms_lookup_field.name}" }]}
        filter_instance = described_class.new({}, nil)
        transformed_query = filter_instance.send(:transform_advanced_fields, filter_params, 'ticket')
        expected_result = "((-custom_multi_select_dropdown_fieldids: #{@ms_lookup_field.id})) AND ((workspace_id:2))"
        invalid_fql_result = "((-custom_multi_select_dropdown_fieldids: #{@new_ws_lookup_field.id})) AND ((workspace_id:2))"
        expect(transformed_query).not_to eq(expected_result)
        expect(transformed_query).to eq(invalid_fql_result)
      end

      it 'should verify fql query is valid when current workspace context is sent' do
        filter_params = { 'all' => [ { 'condition' => "helpdesk_ticket_additional_data.#{@ms_lookup_field.prefered_ff_col}", 'operator' => 'is_in', 'value' => '-1', 'ff_name' => "#{@ms_lookup_field.name}" }]}
        filter_instance = described_class.new({ workspace_id: Workspace.primary_workspace.display_id }, nil)
        transformed_query = filter_instance.send(:transform_advanced_fields, filter_params, 'ticket')
        expected_result = "((-custom_multi_select_dropdown_fieldids: #{@ms_lookup_field.id})) AND ((workspace_id:2))"
        expect(transformed_query).to eq(expected_result)
      end

      it 'should verify fql query is valid when current workspace context is not sent for global field' do
        global_ms_lookup_field = create_multi_lookup_field(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
        filter_params = { 'all' => [ { 'condition' => "helpdesk_ticket_additional_data.#{global_ms_lookup_field.prefered_ff_col}", 'operator' => 'is_in', 'value' => '-1', 'ff_name' => "#{global_ms_lookup_field.name}" }]}
        filter_instance = described_class.new({}, nil)
        transformed_query = filter_instance.send(:transform_advanced_fields, filter_params, 'ticket')
        expected_result = "((-custom_multi_select_dropdown_fieldids: #{global_ms_lookup_field.id})) AND ((workspace_id:2))"
        expect(transformed_query).to eq(expected_result)
      end
    end

    context '#workspace state', account_mode: :msp do
      let(:workspace_ids) do
        # In msp mode, we allow access in all workspaces
        # TODO: when signup flow is complete, this will fail since the primary workspace has workspace privilege entry
        # we can remove the primary workspace then.
        [*Account.current.workspaces_from_cache_by_display_ids.keys, Workspace.current.display_id].join(',')
      end

      let(:filter_params) do
        {
          'all' => [
            {'condition' => 'workspace_state', 'operator' => 'is_in', 'type' => 'default', 'value' => [Workspace::WORKSPACE_STATE[:active]], 'evaluate_on' => 'workspace'},
            {'condition' => 'deleted', 'operator' => 'is', 'value' => false},
            {'condition' => 'spam', 'operator' => 'is', 'value' => false}
          ]
        }
      end

      # let(:expected_result) { "(((workspace_state:#{Workspace::WORKSPACE_STATE[:active]})) AND ((deleted:false)) AND ((spam:false))) AND ((workspace_id:#{workspace_ids}))" }
      # it 'query hash to fql queries' do
      #   filter_instance = described_class.new({}, nil)
      #   transformed_query = filter_instance.send(:transform_advanced_fields, filter_params, 'ticket')
      #   expect(transformed_query).to eq(expected_result)
      # end
    end

    context '#post incident report' do
      let(:filter_params) do
        {
          'all' => [
            {'condition' => 'post_incident_reports.ticket_id', 'operator' => 'is_provided', 'value' => 'is_provided', 'ff_name' => 'default'},
            {'condition' => 'deleted', 'operator' => 'is', 'value' => false},
            {'condition' => 'spam', 'operator' => 'is', 'value' => false}
          ]
        }
      end

      let(:expected_result) { "((-post_incident_report_display_id:null) AND ((deleted:false)) AND ((spam:false))) AND ((workspace_id:#{Workspace.current.display_id}))" }

      it 'query hash to fql queries' do
        filter_instance = described_class.new({}, nil)
        transformed_query = filter_instance.send(:transform_advanced_fields, filter_params, 'ticket')
        expect(transformed_query).to eq(expected_result)
      end
    end
  end
end
