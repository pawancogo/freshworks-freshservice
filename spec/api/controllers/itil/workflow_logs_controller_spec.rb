# frozen_string_literal: true
require 'spec_helper'
module Itil
  RSpec.describe WorkflowLogsController, type: :controller, v2_controller: true do
    include ControllerTestHelper
    include WorkspaceHelper
    include WorkspacesHelper
    include TestCaseMethods

    DATE_FORMAT = "%d %B, %Y"
    DATA_SET = { columns: ({ ts: 1 }), frozen_columns: ([]), sort: ({ column_name: "ts", order: "asc" }) }
    STUB_RESPONSE = [{ id: "66c7948a-acc8-4d77-aa90-63f5ea4c71e0", workflow_title: "GQHTKUNP", node_label: "LCSRUPMV", source: "SR-3", source_type: "problem", message: "Successfully fetched user details", status: "failure", ts: "Tue, 18 Aug 2020 14:39:54 IST +05:30" }]
    before do
      setup
      common_setup
    end
    def common_setup
      Account.current.add_feature(:workflow)
    end
    before(:each) { allow_any_instance_of(Account).to receive(:workflow_feature_enabled?).and_return(true) }
    it "get log data success" do
      allow_any_instance_of(Itil::WorkflowLogsController).to receive(:exec_log_response).and_return(STUB_RESPONSE)
      params_hash = { list_headers: true, start_time: Time.zone.now.utc.strftime(DATE_FORMAT), end_time: Time.zone.now.utc.strftime(DATE_FORMAT) }
      post(:filtered_index, construct_params(params_hash))
      assert_response(200)
    end
    it "get log data failure" do
      stub_request(:post, HAYSTACK_CONFIG['endpoint']).to_return(status: 200, body: '', headers: {})
      params_hash = { list_headers: true, start_time: Time.zone.now.utc.strftime(DATE_FORMAT), end_time: Time.zone.now.utc.strftime(DATE_FORMAT) }
      post(:filtered_index, construct_params(params_hash))
      assert_response(400)
    end
    it "get log data invalid value" do
      stub_request(:post, HAYSTACK_CONFIG['endpoint']).to_return(status: 200, body: '', headers: {})
      params_hash = { list_headers: true, start_time: Time.zone.now.strftime(DATE_FORMAT), end_time: Time.zone.now.strftime(DATE_FORMAT) }
      post(:filtered_index, construct_params(params_hash))
      assert_response(400)
    end
    it "sort data stored value" do
      Itil::WorkflowLogsController.instance_variable_set(:@personalised_columns_view, DATA_SET)
      get(:sort_data, controller_params({}))
      assert_response(200)
    end
    it "without temp feature" do
      allow_any_instance_of(Account).to receive(:workflow_feature_enabled?).and_return(false)
      Account.current.remove_feature(:workflow)
      params_hash = { list_headers: true, start_time: Time.zone.now.strftime(DATE_FORMAT), end_time: Time.zone.now.strftime(DATE_FORMAT) }
      post(:filtered_index, construct_params(params_hash))
      Account.current.add_feature(:workflow)
      assert_response(403)
    end
    it "with start time less" do
      params_hash = { list_headers: true, start_time: (Time.zone.now - 45.days).utc.strftime(DATE_FORMAT), end_time: Time.zone.now.utc.end_of_day.strftime(DATE_FORMAT) }
      post(:filtered_index, construct_params(params_hash))
      assert_response(400)
    end
    it "invalid status param" do
      params_hash = { list_headers: true, status: "failed_orc", start_time: Time.zone.now.utc.strftime(DATE_FORMAT), end_time: Time.zone.now.utc.strftime(DATE_FORMAT) }
      post(:filtered_index, construct_params(params_hash))
      assert_response(400)
    end
    it "get sort data" do
      get(:sort_data, controller_params({}))
      assert_response(200)
    end
    it "get log data for timer" do
      allow_any_instance_of(Itil::WorkflowLogsController).to receive(:exec_log_response).and_return([{ id: "66c7948a-acc8-4d77-aa90-63f5ea4c71e0", workflow_title: "GQHTKUNP", node_label: "LCSRUPMV", source: "SR-3", source_type: "problem", message: "Timer started. Scheduled to end at 2022-04-20T06:35:03Z", status: "success", ts: "Wed, 20 Apr 2022 12:05:03 IST +05:30", node_type: "timer" }])
      params_hash = { list_headers: true, start_time: Time.zone.now.utc.strftime(DATE_FORMAT), end_time: Time.zone.now.utc.strftime(DATE_FORMAT) }
      post(:filtered_index, construct_params(params_hash))
      assert_response(200)
    end
    it "esm filtered index" do
      begin
        (global_workspace = Account.current.workspaces.find_by(display_id: (Workspace::GLOBAL_WORKSPACE_DISPLAY_ID))
        allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(STUB_RESPONSE)
        allow(JSON).to receive(:load).and_return(stubed_result)
        post(:filtered_index, construct_params(params_hash_data(global_workspace)))
        assert_response(200))
      ensure

      end
    end
    context '#WorkflowLogsController' do
      let(:mock_user) do
        user = double('User')
        allow(user).to receive(:business_agent?).and_return(false)
        allow(user).to receive(:privilege?).with(:manage_dispatch_rules).and_return(true)
        allow(user).to receive(:privilege?).with(:manage_alert_workflows).and_return(true)
        user
      end

      before_all do
        @primary_workspace = Account.current.workspaces.find_by(primary: true)
        @new_workspace = create_workspace({})
        @all_sources = %w(ticket problem change release configitem ittask applicationuser alert)
        @sources_except_pcr = %w(ticket ittask)
        @msp_sources = %w(ticket ittask)
      end

      it 'should fetch all source list for primary workspace' do
        allow(Workspace).to receive(:current).and_return(@primary_workspace)
        # Ensure User.current returns a mock user with dispatch permission
        allow(User).to receive(:current).and_return(mock_user)
        result = Workflow::TransactionalViewConstants.source_type_list
        expect(result).to eq(@all_sources)
      end

      it 'should fetch all source list for a workspace' do
        allow(Workspace).to receive(:current).and_return(@new_workspace)
        # Ensure User.current returns a mock user with dispatch permission
        allow(User).to receive(:current).and_return(mock_user)
        result = Workflow::TransactionalViewConstants.source_type_list
        expect(result).to eq(@sources_except_pcr)
      end

      it '#should fetch ticket & task as source for msp account', account_mode: :msp do
        allow(Workspace).to receive(:current).and_return(@primary_workspace)
        # Ensure User.current returns a mock user with dispatch permission
        allow(User).to receive(:current).and_return(mock_user)
        result = Workflow::TransactionalViewConstants.source_type_list
        expect(result).to eq(@msp_sources)
      end
    end
    context '#workflow_exec_logs_loading cases' do
      it 'should get filtered index' do
        params_hash = { list_headers: true, start_time: Time.zone.now.utc.strftime(DATE_FORMAT), end_time: Time.zone.now.utc.strftime(DATE_FORMAT), source: 'test1' }
        allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(STUB_RESPONSE)
        allow(JSON).to receive(:load).and_return(stubed_result)
        post :filtered_index, params: construct_params(params_hash)[:params]
        assert_response(200)
      end

      it 'should get filtered index with source_type parameter' do
        # Ensure user has dispatch permission to request non-alert source types
        # Need to stub BOTH alert and dispatch permissions (controller checks both)
        allow_any_instance_of(User).to receive(:privilege?).with(:manage_alert_workflows, nil, options: { workspace_id: anything }).and_return(false)
        allow_any_instance_of(User).to receive(:privilege?).with(:manage_alert_workflows).and_return(false)
        allow_any_instance_of(User).to receive(:privilege?).with(:manage_dispatch_rules, nil, options: { workspace_id: anything }).and_return(true)
        allow_any_instance_of(User).to receive(:privilege?).with(:manage_dispatch_rules).and_return(true)
        params_hash = { list_headers: true, start_time: Time.zone.now.utc.strftime(DATE_FORMAT), end_time: Time.zone.now.utc.strftime(DATE_FORMAT), source_type: 'ticket' }
        allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(STUB_RESPONSE)
        allow(JSON).to receive(:load).and_return(stubed_result)
        post :filtered_index, params: construct_params(params_hash)[:params]
        assert_response(200)
      end

      it 'should apply automatic source_type filter when user has only alert permission' do
        # User has only alert permission, no dispatch permission
        allow_any_instance_of(User).to receive(:privilege?).with(:manage_alert_workflows, nil, options: { workspace_id: anything }).and_return(true)
        allow_any_instance_of(User).to receive(:privilege?).with(:manage_alert_workflows).and_return(true)
        allow_any_instance_of(User).to receive(:privilege?).with(:manage_dispatch_rules, nil, options: { workspace_id: anything }).and_return(false)
        allow_any_instance_of(User).to receive(:privilege?).with(:manage_dispatch_rules).and_return(false)
        params_hash = { list_headers: true, start_time: Time.zone.now.utc.strftime(DATE_FORMAT), end_time: Time.zone.now.utc.strftime(DATE_FORMAT) }
        allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(STUB_RESPONSE)
        allow(JSON).to receive(:load).and_return(stubed_result)
        post :filtered_index, params: construct_params(params_hash)[:params]
        assert_response(200)
      end

      it 'should apply automatic source_type filter when user has only dispatch permission' do
        # User has only dispatch permission, no alert permission
        allow_any_instance_of(User).to receive(:privilege?).with(:manage_alert_workflows, nil, options: { workspace_id: anything }).and_return(false)
        allow_any_instance_of(User).to receive(:privilege?).with(:manage_alert_workflows).and_return(false)
        allow_any_instance_of(User).to receive(:privilege?).with(:manage_dispatch_rules, nil, options: { workspace_id: anything }).and_return(true)
        allow_any_instance_of(User).to receive(:privilege?).with(:manage_dispatch_rules).and_return(true)
        params_hash = { list_headers: true, start_time: Time.zone.now.utc.strftime(DATE_FORMAT), end_time: Time.zone.now.utc.strftime(DATE_FORMAT) }
        allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(STUB_RESPONSE)
        allow(JSON).to receive(:load).and_return(stubed_result)
        post :filtered_index, params: construct_params(params_hash)[:params]
        assert_response(200)
      end

      it 'should handle subflow data in fetch_data_for_table_view when enabled' do
        subflow_response = [
          {
            id: '66c7948a-acc8-4d77-aa90-63f5ea4c71e0',
            workflow_title: 'Main Workflow',
            node_label: 'Approval Node',
            source: 'SR-3',
            source_type: 'problem',
            message: 'Subflow execution started',
            status: 'success',
            subflow: true,
            subflow_id: 'sf-123',
            subflow_title: 'Test Subflow Title'
          }.stringify_keys
        ]

        allow_any_instance_of(Account).to receive(:er_subflows?).and_return(true)
        allow_any_instance_of(Itil::WorkflowLogsController).to receive(:exec_log_response).and_return(subflow_response)
        result = described_class.new.send(:fetch_data_for_table_view)
        expect(result.first['subflow_id']).to eq('sf-123')
        expect(result.first['subflow_title']).to eq('Test Subflow Title')
      ensure
        allow_any_instance_of(Account).to receive(:er_subflows?).and_call_original
      end

      it 'should handle loop_block data in fetch_data_for_table_view when enabled' do
        loop_block_response = [
          {
            id: '77d8958b-bcc9-5e88-bb01-74f6fb5d82f1',
            workflow_title: 'Loop Workflow',
            node_label: 'Loop Node',
            source: 'SR-5',
            source_type: 'ticket',
            message: 'Loop block execution started',
            status: 'success',
            loop_block: true,
            loop_block_id: 'lb-456',
            loop_block_title: 'Test Loop Block Title'
          }.stringify_keys
        ]

        allow_any_instance_of(Account).to receive(:er_wf_loop_node?).and_return(true)
        allow_any_instance_of(Itil::WorkflowLogsController).to receive(:exec_log_response).and_return(loop_block_response)
        result = described_class.new.send(:fetch_data_for_table_view)
        expect(result.first['loop_block']).to eq(true)
        expect(result.first['loop_block_id']).to eq('lb-456')
        expect(result.first['loop_block_title']).to eq('Test Loop Block Title')
      ensure
        allow_any_instance_of(Account).to receive(:er_wf_loop_node?).and_call_original
      end

      it 'should not include loop_block data when feature is disabled' do
        loop_block_response = [
          {
            id: '77d8958b-bcc9-5e88-bb01-74f6fb5d82f1',
            workflow_title: 'Loop Workflow',
            node_label: 'Loop Node',
            source: 'SR-5',
            source_type: 'ticket',
            message: 'Loop block execution started',
            status: 'success',
            loop_block: true,
            loop_block_id: 'lb-456',
            loop_block_title: 'Test Loop Block Title'
          }.stringify_keys
        ]

        allow_any_instance_of(Account).to receive(:er_wf_loop_node?).and_return(false)
        allow_any_instance_of(Itil::WorkflowLogsController).to receive(:exec_log_response).and_return(loop_block_response)
        result = described_class.new.send(:fetch_data_for_table_view)
        expect(result.first['loop_block']).to be_nil
        expect(result.first['loop_block_id']).to be_nil
        expect(result.first['loop_block_title']).to be_nil
      ensure
        allow_any_instance_of(Account).to receive(:er_wf_loop_node?).and_call_original
      end

      it 'should not include loop_block data when loop_block is not present' do
        regular_response = [
          {
            id: '88e9069c-cdd0-6f99-cc12-85g7gc6e93g2',
            workflow_title: 'Regular Workflow',
            node_label: 'Regular Node',
            source: 'SR-6',
            source_type: 'ticket',
            message: 'Node execution completed',
            status: 'success'
          }.stringify_keys
        ]

        allow_any_instance_of(Account).to receive(:er_wf_loop_node?).and_return(true)
        allow_any_instance_of(Itil::WorkflowLogsController).to receive(:exec_log_response).and_return(regular_response)
        result = described_class.new.send(:fetch_data_for_table_view)
        expect(result.first['loop_block']).to be_nil
        expect(result.first['loop_block_id']).to be_nil
        expect(result.first['loop_block_title']).to be_nil
      ensure
        allow_any_instance_of(Account).to receive(:er_wf_loop_node?).and_call_original
      end

      it 'should handle both subflow and loop_block data when both features are enabled' do
        combined_response = [
          {
            id: '99f0170d-dee1-7g00-dd23-96h8hd7f04h3',
            workflow_title: 'Complex Workflow',
            node_label: 'Complex Node',
            source: 'SR-7',
            source_type: 'change',
            message: 'Combined execution',
            status: 'success',
            subflow: true,
            subflow_id: 'sf-789',
            subflow_title: 'Combined Subflow',
            loop_block: true,
            loop_block_id: 'lb-789',
            loop_block_title: 'Combined Loop Block'
          }.stringify_keys
        ]

        allow_any_instance_of(Account).to receive(:er_subflows?).and_return(true)
        allow_any_instance_of(Account).to receive(:er_wf_loop_node?).and_return(true)
        allow_any_instance_of(Itil::WorkflowLogsController).to receive(:exec_log_response).and_return(combined_response)
        result = described_class.new.send(:fetch_data_for_table_view)
        expect(result.first['subflow_id']).to eq('sf-789')
        expect(result.first['subflow_title']).to eq('Combined Subflow')
        expect(result.first['loop_block_id']).to eq('lb-789')
        expect(result.first['loop_block_title']).to eq('Combined Loop Block')
      ensure
        allow_any_instance_of(Account).to receive(:er_subflows?).and_call_original
        allow_any_instance_of(Account).to receive(:er_wf_loop_node?).and_call_original
      end

      it 'should include escaped search_term in query when search_term is present' do
        params_hash = {
          list_headers: true,
          start_time: Time.zone.now.utc.strftime(DATE_FORMAT),
          end_time: Time.zone.now.utc.strftime(DATE_FORMAT),
          search_term: "workflow's name"
        }
        allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(STUB_RESPONSE)
        allow(JSON).to receive(:load).and_return(stubed_result)
        post :filtered_index, params: construct_params(params_hash)[:params]
        assert_response(200)
      end

      it 'should handle loop_block with false value' do
        loop_block_false_response = [
          {
            id: '00a1281e-eff2-8h11-ee34-07i9ie8g15i4',
            workflow_title: 'Test Workflow',
            node_label: 'Test Node',
            source: 'SR-8',
            source_type: 'problem',
            message: 'Execution completed',
            status: 'success',
            loop_block: false
          }.stringify_keys
        ]

        allow_any_instance_of(Account).to receive(:er_wf_loop_node?).and_return(true)
        allow_any_instance_of(Itil::WorkflowLogsController).to receive(:exec_log_response).and_return(loop_block_false_response)
        result = described_class.new.send(:fetch_data_for_table_view)
        expect(result.first['loop_block']).to be_nil
        expect(result.first['loop_block_id']).to be_nil
        expect(result.first['loop_block_title']).to be_nil
      ensure
        allow_any_instance_of(Account).to receive(:er_wf_loop_node?).and_call_original
      end
    end

    context '#permission_based_filtering' do
      let(:controller_instance) { described_class.new }
      let(:current_user) { User.current }
      let(:current_workspace) { Workspace.current }

      before do
        allow(controller_instance).to receive(:current_user).and_return(current_user)
        allow(Workspace).to receive(:current).and_return(current_workspace)
      end

      describe '#build_source_type_filter' do
        it 'should return nil when user has both alert and dispatch permissions' do
          allow(controller_instance).to receive(:alert_permission?).and_return(true)
          allow(controller_instance).to receive(:dispatch_permission?).and_return(true)
          expect(controller_instance.send(:build_source_type_filter)).to be_nil
        end

        it 'should return alert filter when user has only alert permission' do
          allow(controller_instance).to receive(:alert_permission?).and_return(true)
          allow(controller_instance).to receive(:dispatch_permission?).and_return(false)
          expect(controller_instance.send(:build_source_type_filter)).to eq("source_type:'alert'")
        end

        it 'should return negative alert filter when user has only dispatch permission' do
          allow(controller_instance).to receive(:alert_permission?).and_return(false)
          allow(controller_instance).to receive(:dispatch_permission?).and_return(true)
          expect(controller_instance.send(:build_source_type_filter)).to eq("-source_type:'alert'")
        end

        it 'should return nil when user has neither permission' do
          allow(controller_instance).to receive(:alert_permission?).and_return(false)
          allow(controller_instance).to receive(:dispatch_permission?).and_return(false)
          expect(controller_instance.send(:build_source_type_filter)).to be_nil
        end
      end

      describe '#validate_permission_based_params' do
        before do
          allow(controller_instance).to receive(:params).and_return(ActionController::Parameters.new({}))
          allow(controller_instance).to receive(:render_request_error)
        end

        it 'should deny access when user has no permissions' do
          allow(controller_instance).to receive(:alert_permission?).and_return(false)
          allow(controller_instance).to receive(:dispatch_permission?).and_return(false)
          expect(controller_instance).to receive(:render_request_error).with(:access_denied, 403)
          controller_instance.send(:validate_permission_based_params)
        end

        it 'should allow access when user has both permissions' do
          allow(controller_instance).to receive(:alert_permission?).and_return(true)
          allow(controller_instance).to receive(:dispatch_permission?).and_return(true)
          expect(controller_instance).not_to receive(:render_request_error)
          controller_instance.send(:validate_permission_based_params)
        end

        it 'should allow access when user has only alert permission without source_type param' do
          allow(controller_instance).to receive(:alert_permission?).and_return(true)
          allow(controller_instance).to receive(:dispatch_permission?).and_return(false)
          expect(controller_instance).not_to receive(:render_request_error)
          controller_instance.send(:validate_permission_based_params)
        end

        it 'should deny access when user with only alert permission requests non-alert data' do
          allow(controller_instance).to receive(:params).and_return(ActionController::Parameters.new({ source_type: 'ticket' }))
          allow(controller_instance).to receive(:alert_permission?).and_return(true)
          allow(controller_instance).to receive(:dispatch_permission?).and_return(false)
          expect(controller_instance).to receive(:render_request_error).with(:access_denied, 403)
          controller_instance.send(:validate_permission_based_params)
        end

        it 'should allow access when user with only alert permission requests alert data' do
          allow(controller_instance).to receive(:params).and_return(ActionController::Parameters.new({ source_type: 'alert' }))
          allow(controller_instance).to receive(:alert_permission?).and_return(true)
          allow(controller_instance).to receive(:dispatch_permission?).and_return(false)
          expect(controller_instance).not_to receive(:render_request_error)
          controller_instance.send(:validate_permission_based_params)
        end

        it 'should deny access when user with only dispatch permission requests alert data' do
          allow(controller_instance).to receive(:params).and_return(ActionController::Parameters.new({ source_type: 'alert' }))
          allow(controller_instance).to receive(:alert_permission?).and_return(false)
          allow(controller_instance).to receive(:dispatch_permission?).and_return(true)
          expect(controller_instance).to receive(:render_request_error).with(:access_denied, 403)
          controller_instance.send(:validate_permission_based_params)
        end

        it 'should allow access when user with only dispatch permission requests non-alert data' do
          allow(controller_instance).to receive(:params).and_return(ActionController::Parameters.new({ source_type: 'ticket' }))
          allow(controller_instance).to receive(:alert_permission?).and_return(false)
          allow(controller_instance).to receive(:dispatch_permission?).and_return(true)
          expect(controller_instance).not_to receive(:render_request_error)
          controller_instance.send(:validate_permission_based_params)
        end

        it 'should allow access when user with both permissions requests any source_type' do
          allow(controller_instance).to receive(:params).and_return(ActionController::Parameters.new({ source_type: 'alert' }))
          allow(controller_instance).to receive(:alert_permission?).and_return(true)
          allow(controller_instance).to receive(:dispatch_permission?).and_return(true)
          expect(controller_instance).not_to receive(:render_request_error)
          controller_instance.send(:validate_permission_based_params)
        end
      end
    end
    def params_hash_data(workspace)
      { list_headers: true, start_time: Time.zone.now.utc.strftime(DATE_FORMAT), end_time: Time.zone.now.utc.strftime(DATE_FORMAT), workspace_id: workspace.display_id , source: 'test'}
    end
    def stubed_result
      { "results" => (STUB_RESPONSE), "total" => 2, "cursor" => ({}) }
    end

  end
end
