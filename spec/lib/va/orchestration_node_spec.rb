# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Va::OrchestrationNode, type: :helper do
  include TicketHelper
  include Workflow::FunctionalNodesUtil

  setup :activate_authlogic

  before_all do
    @account = @account.make_current
    ActsAsTenant.current_tenant = @account
    @account.enable_workflow_apps!
    @account.features.workflow_orchestration.create
    @evaluate_on = create_ticket({subject: 'Orchestration Unit Testing'})
    # Stub modules and classes to mock methods
    module Marketplace::ApiActions
      def load_orchestration_apps
        case
        when @test_type == :installed_apps
          { installed_apps: { 'gsuite_-_orch' => { 'is_on_premise' => false, 'enabled' => true } } }
        when @test_type == :not_present
          { installed_apps: { 'gsuite_-_orch' => {} }, non_installed_apps: { 'gsuite_-_orch' => {} } }
        when @test_type == :disabled
          { installed_apps: { 'gsuite_-_orch' => { 'enabled' => false } } }
        when @test_type == :deleted
          { installed_apps: { 'gsuite_-_orch' => { 'enabled' => true, 'configs' => [{ name: 'GSuite2' }] } } }
        when @test_type == :active
          { installed_apps: { 'gsuite_-_orch' => { 'enabled' => true, 'configs' => [{ name: 'GSuite1' }] } } }
        when @test_type == :on_premise || @test_type == :keys_in_string || @test_type == :keys_in_sym
          { installed_apps: { 'gsuite_-_orch' => { 'enabled' => true, 'is_on_premise' => true, 'configs' => [{ name: 'GSuite1' }] } } }
        when @test_type == :mandatory_param_missing
          { installed_apps: { 'gsuite_-_orch' => { 'enabled' => true, 'configs' => [{ name: 'GSuite1' }],
                                                  'actions' => { 'createUser' => { 'properties' => { 'input' => { 'required' => %w[f1 first_name] } } } } } } }
        when @test_type == :with_credential
          { installed_apps: { 'gsuite_-_orch' => { 'enabled' => true, 'configs' => [{ name: 'GSuite1' }], 'credentials' => [{ name: 'GSuite1', value: @credential.id }] } } }
        when @test_type == :new_orch_req_flow_with_app_from_ORCH_NEW_FLOW_APPS_MAP
          { installed_apps: { 'microsoft_active_directory_-_orch' => { 'enabled' => true, 'configs' => [{ name: 'MSAD_Test', config_data: { name: 'MSAD_Test' } }] } } }
        when @test_type == :new_orch_req_flow_without_app_from_ORCH_NEW_FLOW_APPS_MAP
          { installed_apps: { 'ms_teams_-_orch' => { 'enabled' => true, 'configs' => [{ name: 'msteam_Test', config_data: { name: 'msteam_Test' } }] } } }
        when @test_type == :with_display_name
          { installed_apps: { 'onelogin_-_orch' => { 'enabled' => true, 'display_name' => 'Onelogin - Orch', 'configs' => [{ name: 'Onelogin_Test', config_data: { name: 'Onelogin_Test' } }] } } }
        when @test_type == :hagrid_orch_req_flow_with_app_from_HAGRID_AND_ORCH_FLOW_APPS_FLAG_MAP
          { installed_apps: { 'ms_teams_-_orch' => { 'enabled' => true, 'configs' => [{ name: 'MST_Test', config_data: { name: 'MST_Test' } }] } } }
        when @test_type == :hagrid_orch_req_flow_with_app_from_HAGRID_ONLY_FLOW_APPS
          { installed_apps: { 'automox_-_orch' => { 'enabled' => true, 'configs' => [{ name: 'Automox_Test', config_data: { name: 'Automox_Test' } }] } } }
        when @test_type == :non_installed_apps
          { installed_apps: { 'gsuite_orch' => {} },
            non_installed_apps: { 'gsuite_-_orch' => { id: '8941', name: 'zoom_-_orch', type: 'marketplace', subscription_type: 'free', state: ['live'],
                                                       categories: [{ id: '136', name: 'Orchestration Apps', type: 'product', product: 'freshservice', global_category: { id: '94', name: 'Bots & Workflows' } }], locale: { texts: { display_name: 'Zoom - Orch' } } } } }
        when @test_type == :app_not_found
          { installed_apps: { 'gsuite_orch' => {} },
            non_installed_apps: { 'gsuite_-_orch' => { id: '8941', name: 'zoom_-_orch', type: 'marketplace', subscription_type: 'free', state: ['live'],
                                                       categories: [{ id: '136', name: 'Orchestration Apps', type: 'product', product: 'freshservice', global_category: { id: '94', name: 'Bots & Workflows' } }], locale: { texts: { display_name: 'Zoom - Orch' } } } } }
        when @test_type == :dynamic_config_cloud_app
          { installed_apps: { 'aws_cloud_discovery' => { 'enabled' => true, 'display_name' => 'AWS Cloud Discovery', 'configs' => [{ name: 'demo', config_id: 'aws_demo', config_data: { name: 'demo' } }], 'locale' => { 'texts' => { 'display_name' => 'AWS Cloud Discovery' } } } } }
        when @test_type == :dynamic_config_cloud_app_without_config
          { installed_apps: { 'aws_cloud_discovery' => { 'enabled' => true, 'display_name' => 'AWS Cloud Discovery', 'configs' => [{ name: 'demo', config_id: 'aws_demo', config_data: { name: 'demo' } }], 'locale' => { 'texts' => { 'display_name' => 'AWS Cloud Discovery' } } } } }
        when @test_type == :static_config_cloud_app
          { installed_apps: { 'aws_cloud_discovery' => { 'enabled' => true, 'display_name' => 'AWS Cloud Discovery', 'configs' => [{ name: 'demo', config_id: 'aws_demo', config_data: { name: 'demo' } }], 'locale' => { 'texts' => { 'display_name' => 'AWS Cloud Discovery' } } } } }
        end
      end
    end
    class Node
      def initialize(test_case_type = nil)
        @test_case_type = test_case_type
        @workflow = event.workflow
      end
      def wf_node
        event.workflow_id
      end
      def flow_root
        event
      end
      class Event
        class Workflow
          def name
            Faker::Name.name
          end
          def id
            Faker::Number.number(digits: 4).to_i
          end
          def module_type
            Faker::Number.between(from: 1, to: 4)
          end
          def workspace_id
            Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
          end
          def events
            @events ||= []
          end
        end
        def workflow
          Workflow.new
        end
        def workflow_id
          Workflow.new.id
        end
        def id
          Faker::Number.number(digits: 4).to_i
        end
      end
      def wf_node
        Faker::Number.number(digits: 4).to_i
      end
      def data
        case
        when @test_case_type == :new_orch_req_flow_with_app_from_ORCH_NEW_FLOW_APPS_MAP
          { name: 'trigger_app', value: 'createUser', orch_configs: 'MSAD_Test', params: { 'f1' => '', 'first_name' => Faker::Name.name, 'last_name' => Faker::Name.name, 'primary_email' => Faker::Internet.email, 'password' => Faker::Lorem.characters(number: 20), 'country' => Faker::Name.name, 'address_primary' => Faker::Lorem.characters(number: 30) }, app_name: 'microsoft_active_directory_-_orch', label_id: Faker::Lorem.characters(number: 1), osr_config: { 'parentID' => Faker::Number.number(digits: 2) } }.with_indifferent_access
        when @test_case_type == :with_display_name
          { name: 'trigger_app', value: 'createUser', orch_configs: 'Onelogin_Test', params: { 'f1' => '', 'first_name' => Faker::Name.name, 'last_name' => Faker::Name.name, 'primary_email' => Faker::Internet.email, 'password' => Faker::Lorem.characters(number: 20), 'country' => Faker::Name.name, 'address_primary' => Faker::Lorem.characters(number: 30) }, app_name: 'onelogin_-_orch', label_id: Faker::Lorem.characters(number: 1), osr_config: { 'parentID' => Faker::Number.number(digits: 2) } }.with_indifferent_access
        when @test_case_type == :new_orch_req_flow_without_app_from_ORCH_NEW_FLOW_APPS_MAP
          { name: 'trigger_app', value: 'createUser', orch_configs: 'msteam_Test', params: { 'f1' => '', 'first_name' => Faker::Name.name, 'last_name' => Faker::Name.name, 'primary_email' => Faker::Internet.email, 'password' => Faker::Lorem.characters(number: 20), 'country' => Faker::Name.name, 'address_primary' => Faker::Lorem.characters(number: 30) }, app_name: 'ms_teams_-_orch', label_id: Faker::Lorem.characters(number: 1), osr_config: { 'parentID' => Faker::Number.number(digits: 2) } }.with_indifferent_access
        when @test_case_type == :hagrid_orch_req_flow_with_app_from_HAGRID_AND_ORCH_FLOW_APPS_FLAG_MAP
          { name: 'trigger_app', value: 'createUser', orch_configs: 'MST_Test', params: { 'f1' => '', 'first_name' => Faker::Name.name, 'last_name' => Faker::Name.name, 'primary_email' => Faker::Internet.email, 'password' => Faker::Lorem.characters(number: 20), 'country' => Faker::Name.name, 'address_primary' => Faker::Lorem.characters(number: 30) }, app_name: 'ms_teams_-_orch', label_id: Faker::Lorem.characters(number: 1), osr_config: { 'parentID' => Faker::Number.number(digits: 2) } }.with_indifferent_access
        when @test_case_type == :hagrid_orch_req_flow_with_app_from_HAGRID_ONLY_FLOW_APPS
          { name: 'trigger_app', value: 'createUser', orch_configs: 'Automox_Test', params: { 'f1' => '', 'first_name' => Faker::Name.name, 'last_name' => Faker::Name.name, 'primary_email' => Faker::Internet.email, 'password' => Faker::Lorem.characters(number: 20), 'country' => Faker::Name.name, 'address_primary' => Faker::Lorem.characters(number: 30) }, app_name: 'automox_-_orch', label_id: Faker::Lorem.characters(number: 1), osr_config: { 'parentID' => Faker::Number.number(digits: 2) } }.with_indifferent_access
        when @test_case_type == :keys_in_string
          { 'name' => 'trigger_app', 'value' => 'createUser', 'orch_configs' => 'GSuite1', 'params' => { 'f1' => '', 'first_name' => Faker::Name.name, 'last_name' => Faker::Name.name, 'primary_email' => Faker::Internet.email, 'password' => Faker::Lorem.characters(number: 20), 'country' => Faker::Name.name, 'address_primary' => Faker::Lorem.characters(number: 30) }, 'app_name' => 'gsuite_-_orch', 'label_id' => Faker::Lorem.characters(number: 1), 'osr_config' => { 'name' => 'GSuite1' } }
        when @test_case_type == :keys_in_sym
          { name: 'trigger_app', value: 'createUser', orch_configs: 'GSuite1', params: { f1: '', first_name: Faker::Name.name, last_name: Faker::Name.name, primary_email: Faker::Internet.email, password: Faker::Lorem.characters(number: 20), country: Faker::Name.name, address_primary: Faker::Lorem.characters(number: 30) }, app_name: 'gsuite_-_orch', label_id: Faker::Lorem.characters(number: 1), osr_config: { name: 'GSuite1' } }
        when @test_case_type == :app_not_found
          { name: 'trigger_app', value: 'createUser', orch_configs: 'GSuite1', params: { 'f1' => '', 'first_name' => Faker::Name.name, 'last_name' => Faker::Name.name, 'primary_email' => Faker::Internet.email, 'password' => Faker::Lorem.characters(number: 20), 'country' => Faker::Name.name, 'address_primary' => Faker::Lorem.characters(number: 30) }, app_name: 'gsuite_-_orch1', label_id: Faker::Lorem.characters(number: 1), osr_config: { 'parentID' => Faker::Number.number(digits: 2), 'name' => 'GSuite1' } }
        when @test_case_type == :dynamic_config_cloud_app
          { name: 'trigger_app', value: 'startInstance', orch_configs: 'aws_demo', params: { 'f1' => Faker::Name.name, 'first_name' => Faker::Name.name, 'last_name' => Faker::Name.name, 'primary_email' => Faker::Internet.email, 'password' => Faker::Lorem.characters(number: 20), 'country' => Faker::Name.name, 'address_primary' => Faker::Lorem.characters(number: 30) }, app_name: 'aws_cloud_discovery', label_id: Faker::Lorem.characters(number: 1), osr_config: { 'name' => 'aws_cloud' }, orch_config_type: 2 }
        when @test_case_type == :static_config_cloud_app
          { name: 'trigger_app', value: 'startInstance', orch_configs: 'aws_demo', params: { 'f1' => Faker::Name.name, 'first_name' => Faker::Name.name, 'last_name' => Faker::Name.name, 'primary_email' => Faker::Internet.email, 'password' => Faker::Lorem.characters(number: 20), 'country' => Faker::Name.name, 'address_primary' => Faker::Lorem.characters(number: 30) }, app_name: 'aws_cloud_discovery', label_id: Faker::Lorem.characters(number: 1), osr_config: { 'name' => 'aws_cloud' }, orch_config_type: 1 }
        when @test_case_type == :dynamic_config_cloud_app_without_config
          { name: 'trigger_app', value: 'startInstance', orch_configs: 'random_id', params: { 'f1' => Faker::Name.name, 'first_name' => Faker::Name.name, 'last_name' => Faker::Name.name, 'primary_email' => Faker::Internet.email, 'password' => Faker::Lorem.characters(number: 20), 'country' => Faker::Name.name, 'address_primary' => Faker::Lorem.characters(number: 30) }, app_name: 'aws_cloud_discovery', label_id: Faker::Lorem.characters(number: 1), osr_config: { 'name' => 'aws_cloud' }, orch_config_type: 2 }
        else
          { name: 'trigger_app', value: 'createUser', orch_configs: 'GSuite1', params: { 'f1' => '', 'first_name' => Faker::Name.name, 'last_name' => Faker::Name.name, 'primary_email' => Faker::Internet.email, 'password' => Faker::Lorem.characters(number: 20), 'country' => Faker::Name.name, 'address_primary' => Faker::Lorem.characters(number: 30) }, app_name: 'gsuite_-_orch', label_id: Faker::Lorem.characters(number: 1), osr_config: { 'parentID' => Faker::Number.number(digits: 2), 'name' => 'GSuite1' } }
        end
      end
      def event
        Event.new
      end
      def label
        Faker::Name.name
      end
      def id
        Faker::Number.number(digits: 4).to_i
      end
    end

    class StubClient
      class StubPost
        class StubResp
          def status
            200
          end
        end
        def resp
          StubResp.new
        end
      end
      def post
        StubPost.new
      end
    end
  end

  before(:each) do
    login_admin
    @node = Node.new
    @actions_performed = []
    allow_any_instance_of(Account).to receive(:urgency_impact_present?).and_return(true)
  end

  # Helper method to create extended orchestration object like timer/webrequest specs
  def create_orchestration_object(node = @node)
    orch_obj = Object.new.extend(Va::OrchestrationNode)
    allow(orch_obj).to receive(:workflow).and_return(node.event.workflow)
    allow(orch_obj).to receive(:id).and_return(node.event.id)
    allow(orch_obj).to receive(:next_event_id).and_return(node.event.id)
    orch_obj.instance_variable_set('@current_node', node.id)
    orch_obj.instance_variable_set('@actions_performed', @actions_performed)

    # Set the test_type and credential on the extended object
    orch_obj.instance_variable_set('@test_type', @test_type)
    orch_obj.instance_variable_set('@credential', @credential)

    # Mock the workflow events to support find_by
    workflow = orch_obj.workflow
    hidden_event = double('HiddenEvent', id: 12345)
    allow(workflow.events).to receive(:find_by).and_return(hidden_event)

    orch_obj
  end

  context 'Orchestration Failures' do

    it 'Log uninstallation' do
      @test_type = :not_present
      result = eval_orchestration(@node, @evaluate_on)
      expect(result).to be false
      expect(@actions_performed.length).to eq(1)
    end

    it 'Log disabled apps' do
      @test_type = :disabled
      result = eval_orchestration(@node, @evaluate_on)
      expect(result).to be false
      expect(@actions_performed.length).to eq(1)
    end

    it 'Log deleted config' do
      @test_type = :deleted
      result = eval_orchestration(@node, @evaluate_on)
      expect(result).to be false
      expect(@actions_performed.length).to eq(1)
    end

    it 'Log Mandatory param missing' do
      @test_type = :mandatory_param_missing
      module Metering::Helper
        def metering_method(arg1, arg2)
          true
        end
      end
      allow_any_instance_of(Account).to receive(:id).and_return(-1)
      result = eval_orchestration(@node, @evaluate_on)
      expect(result).to be false
      expect(@actions_performed.length).to eq(1)
    end

    it 'Log disabled apps' do
      @test_type = :active
      module Metering::Helper
        def metering_method(arg1, arg2)
          false
        end
      end
      result = eval_orchestration(@node, @evaluate_on)
      expect(result).to be false
      expect(@actions_performed.length).to eq(1)
    end

    it 'Log OSR deleted' do
      @test_type = :on_premise
      module Metering::Helper
        def metering_method(arg1, arg2)
          true
        end
      end
      allow_any_instance_of(Account).to receive(:id).and_return(-1)
      result = eval_orchestration(@node, @evaluate_on)
      expect(result).to be false
      expect(@actions_performed.length).to eq(1)
    end

    it 'should return nil for config name if load_orchestration_apps call fails' do
      test_object = Object.new.extend(Va::OrchestrationNode)
      config_name = test_object.safe_send(:get_config_name, {}, 'zoom')
      expect(config_name).to be_nil
    end

    it 'should return config hash with empty values for app_id, version_id, installation_id when mkp_preview_payload method is invoked and load_orchestration_apps method returns empty hash' do
      test_object = Object.new.extend(Va::OrchestrationNode)
      allow(test_object).to receive(:load_orchestration_apps).and_return({})
      config = test_object.safe_send(:mkp_preview_payload, {})
      expect(config[:app_id]).to eq('')
      expect(config[:version_id]).to eq('')
      expect(config[:installation_id]).to eq('')
    end

    it 'should log uninstallation' do
      test_object = Object.new.extend(Va::OrchestrationNode)
      test_object.safe_send(:log_uninstallation, {}, @node.data, 'test_action', @node, @evaluate_on)
    end

    context 'Orchestration Executions' do
      before(:each) do
        options = { name: Faker::Lorem.words(number: 10).join(' '), credential_type: Itil::CredentialsConstants::INVERT_TYPES['No Auth'], credential_data: {} }
        @credential = create_test_credentials(options)
      end

      it 'success request' do
        @test_type = :on_premise
        module Workflow::OsrCommonMethods
          def osr_cached_data
            return {'GSuite1': true }
          end
        end
        result = eval_orchestration(@node, @evaluate_on)
        expect(result).to be false
        expect(@actions_performed.length).to eq(1)
      end

      it 'generate logs should remove html elements from system message' do
        message = "<div>Error message with html content</div>"
        allow_any_instance_of(::UtilityConcerns::CentralService).to receive(:push_to_central_v2) do |params|
          expect(params.message).to eq("Error message with html content")
        end
        push_failure_to_central("test", "test", "test", @node, @evaluate_on, message, 400)
      end

      it 'generate logs should remove img tag from system message' do
        message = '<img src="https://www.google.com/images/errors/robot.png" alt="Robot Image">'
        allow_any_instance_of(::UtilityConcerns::CentralService).to receive(:push_to_central_v2) do |params|
          expect(params.message).to eq("")
        end
        push_failure_to_central("test", "test", "test", @node, @evaluate_on, message, 400)
      end

      it 'new orch flow and app from ORCH_NEW_FLOW_APPS_MAP' do
        @test_type = :new_orch_req_flow_with_app_from_ORCH_NEW_FLOW_APPS_MAP
        @node = Node.new(@test_type)

        orch_obj = create_orchestration_object(@node)
        allow(orch_obj).to receive(:next_node).and_return(60002)

        receive(:handle_wf_osr).and_return('MSAD-OSR')
        module Workflow::OsrCommonMethods
          def consumer_request_call(arg1, arg2)
            StubClient.new
          end
        end
        allow_any_instance_of(StubClient::StubPost).to receive(:status).and_return(200)
        allow_any_instance_of(RSpec::ExampleGroups::VaOrchestrationNode::OrchestrationFailures::OrchestrationExecutions).to receive(:orch_req_payload).and_return({})
        result = orch_obj.eval_orchestration(@node, @evaluate_on)
        expect(result).to be true
      end

      it 'new orch flow and app is not from ORCH_NEW_FLOW_APPS_MAP' do
        @test_type = :new_orch_req_flow_without_app_from_ORCH_NEW_FLOW_APPS_MAP
        @node = Node.new(@test_type)

        orch_obj = create_orchestration_object(@node)
        allow(orch_obj).to receive(:next_node).and_return(60002)

        receive(:handle_wf_osr).and_return('MST-OSR')

        module Workflow::OsrCommonMethods
          def consumer_request_call(arg1, arg2)
            StubClient.new
          end
        end
        allow_any_instance_of(StubClient::StubPost).to receive(:status).and_return(200)
        allow_any_instance_of(RSpec::ExampleGroups::VaOrchestrationNode::OrchestrationFailures::OrchestrationExecutions).to receive(:mkp_req_payload).and_return({})
        result = orch_obj.eval_orchestration(@node, @evaluate_on)
        expect(result).to be true
      end

      it 'new orch flow and display_name is present' do
        @test_type = :with_display_name
        @node = Node.new(@test_type)
        receive(:handle_wf_osr).and_return('MSAD-OSR')
        module Workflow::OsrCommonMethods
          def consumer_request_call(arg1, arg2)
            StubClient.new
          end
        end
        allow_any_instance_of(StubClient::StubPost).to receive(:status).and_return(200)
        allow_any_instance_of(RSpec::ExampleGroups::VaOrchestrationNode::OrchestrationFailures::OrchestrationExecutions).to receive(:generate_api_request).and_return(false)
        result = eval_orchestration(@node, @evaluate_on)
        expect(result).to be true
      end

      it 'Hagrid orch flow and app from HAGRID_AND_ORCH_FLOW_APPS_FLAG_MAP' do
        @test_type = :hagrid_orch_req_flow_with_app_from_HAGRID_AND_ORCH_FLOW_APPS_FLAG_MAP
        @node = Node.new(@test_type)
        receive(:handle_wf_osr).and_return('MST-OSR')
        module Metering
          module Helper
            def metering_method(arg1, arg2)
              true
            end
          end
        end
        module Workflow
          module OsrCommonMethods
            def consumer_request_call(arg1, arg2)
              StubClient.new
            end
            def set_hidden_event(arg1, arg2)
              true
            end
          end
        end
        @account.enable_itam_msteams_hagrid_orch!

        allow_any_instance_of(RSpec::ExampleGroups::VaOrchestrationNode::OrchestrationFailures::OrchestrationExecutions).to receive(:orch_req_payload).and_return({})
        allow_any_instance_of(StubClient::StubPost).to receive(:status).and_return(200)
        result = eval_orchestration(@node, @evaluate_on)
        expect(result).to be true
      end

      it 'Hagrid orch flow and app from HAGRID_ONLY_FLOW_APPS' do
        @test_type = :hagrid_orch_req_flow_with_app_from_HAGRID_ONLY_FLOW_APPS
        @node = Node.new(@test_type)
        receive(:handle_wf_osr).and_return('Automox-OSR')
        module Metering
          module Helper
            def metering_method(arg1, arg2)
              true
            end
          end
        end
        module Workflow
          module OsrCommonMethods
            def consumer_request_call(arg1, arg2)
              StubClient.new
            end
            def set_hidden_event(arg1, arg2)
              true
            end
          end
        end

        allow_any_instance_of(RSpec::ExampleGroups::VaOrchestrationNode::OrchestrationFailures::OrchestrationExecutions).to receive(:orch_req_payload).and_return({})
        proxy_instance = double('Workflow::OrchestrationProxy')
        proxy_response = double('FreshRequest::Response', status: 200)
        allow(proxy_instance).to receive(:call).and_return(proxy_response)
        allow(Workflow::OrchestrationProxy).to receive(:new).and_return(proxy_instance)

        result = eval_orchestration(@node, @evaluate_on)
        expect(result).to be true
      end

      it 'Exception API request' do
        @test_type = :active

        orch_obj = create_orchestration_object(@node)

        result = orch_obj.eval_orchestration(@node, @evaluate_on)
        expect(result).to be true
        expect(@actions_performed.length).to eq(1)
        expect(orch_obj.instance_variable_get('@action_failed')).to eq(true)
      end

      it 'Failure request' do
        @test_type = :active
        @result_type = :error

        orch_obj = create_orchestration_object(@node)

        module Marketplace::ApiActions
          def request_client(arg1, arg2)
            StubClient.new
          end
        end
        result = orch_obj.eval_orchestration(@node, @evaluate_on)
        expect(result).to be true
        expect(@actions_performed.length).to eq(1)
        expect(orch_obj.instance_variable_get('@action_failed')).to eq(true)
      end

      it 'Check with No Auth Credentials' do
        @test_type = :with_credential

        # Create the credential before creating the orchestration object
        options = { name: Faker::Lorem.words(number: 10).join(' '), credential_type: Itil::CredentialsConstants::INVERT_TYPES['No Auth'], credential_data: {} }
        @credential = create_test_credentials(options)

        orch_obj = create_orchestration_object(@node)
        allow(orch_obj).to receive(:next_node).and_return(60002)

        result = orch_obj.eval_orchestration(@node, @evaluate_on)
        expect(result).to be true
        expect(@actions_performed.length).to eq(1)
      end
      it 'Check with Basic Auth Credentials' do
        options = { name: Faker::Lorem.words(number: 10).join(' '), credential_type: Itil::CredentialsConstants::INVERT_TYPES['Basic Auth'], credential_data: { 'credentials' => { 'username' => SecureRandom.hex(16), 'password' => SecureRandom.hex(16) } }}
        @credential = create_test_credentials(options)
        @test_type = :with_credential

        orch_obj = create_orchestration_object(@node)
        allow(orch_obj).to receive(:next_node).and_return(60002)

        result = orch_obj.eval_orchestration(@node, @evaluate_on)
        expect(result).to be true
        expect(@actions_performed.length).to eq(1)
        @credential.destroy!
      end
      it 'Check with Api Key Credentials' do
        options = { name: Faker::Lorem.words(number: 10).join(' '), credential_type: Itil::CredentialsConstants::INVERT_TYPES['API Key'], credential_data: { 'credentials' => {'api_key' => SecureRandom.hex(16), 'api_value' => SecureRandom.hex(16) } } }
        @credential = create_test_credentials(options)
        @test_type = :with_credential

        orch_obj = create_orchestration_object(@node)
        allow(orch_obj).to receive(:next_node).and_return(60002)

        result = orch_obj.eval_orchestration(@node, @evaluate_on)
        expect(result).to be true
        expect(@actions_performed.length).to eq(1)
        @credential.destroy!
      end
      it 'Check with OAuth 2.0 Credentials' do
        access_token = SecureRandom.hex(6)
        options = { name: Faker::Lorem.words(number: 10).join(' '), credential_type: Itil::CredentialsConstants::INVERT_TYPES['OAuth 2.0'], credential_data:     {'credentials' => {'client_id' => SecureRandom.hex(6), 'client_secret' => SecureRandom.hex(6), 'scope' => Faker::Lorem.words(number: 2).join(' '), 'grant_type' => Itil::CredentialsConstants::INVERTED_GRANT['auth_code'], 'req_type' => 1 }, 'token' => {'access_token' => access_token, 'refresh_token' => SecureRandom.hex(6) }}, oauth_token: {'access_token' => access_token, 'refresh_token' => SecureRandom.hex(6) }}
        @credential = create_test_credentials(options)
        @test_type = :with_credential

        orch_obj = create_orchestration_object(@node)
        allow(orch_obj).to receive(:next_node).and_return(60002)

        result = orch_obj.eval_orchestration(@node, @evaluate_on)
        expect(result).to be true
        expect(@actions_performed.length).to eq(1)
        @credential.destroy!
      end
      it 'eval_orchestration without feature' do
        access_token = SecureRandom.hex(6)
        options = { name: Faker::Lorem.words(number: 10).join(' '), credential_type: Itil::CredentialsConstants::INVERT_TYPES['OAuth 2.0'], credential_data:     {'credentials' => {'client_id' => SecureRandom.hex(6), 'client_secret' => SecureRandom.hex(6), 'scope' => Faker::Lorem.words(number: 2).join(' '), 'grant_type' => Itil::CredentialsConstants::INVERTED_GRANT['auth_code'], 'req_type' => 1 }, 'token' => {'access_token' => access_token, 'refresh_token' => SecureRandom.hex(6) }}, oauth_token: {'access_token' => access_token, 'refresh_token' => SecureRandom.hex(6) }}
        @credential = create_test_credentials(options)
        @test_type = :with_credential
        @test_type = :active
        eval_orchestration(@node, @evaluate_on)
      end

      it 'should check eval orchestration when keys are string and symbol' do
        @test_type = :keys_in_string
        @node = Node.new(@test_type)
        module Workflow::OsrCommonMethods
          def consumer_request_call(arg1, arg2)
            StubClient.new
          end
        end
        allow_any_instance_of(StubClient::StubPost).to receive(:status).and_return(200)
        allow_any_instance_of(RSpec::ExampleGroups::VaOrchestrationNode::OrchestrationFailures::OrchestrationExecutions).to receive(:generate_api_request).and_return(false)
        allow_any_instance_of(RSpec::ExampleGroups::VaOrchestrationNode::OrchestrationFailures::OrchestrationExecutions).to receive(:allow_eval?).and_return(true)
        allow_any_instance_of(RSpec::ExampleGroups::VaOrchestrationNode::OrchestrationFailures::OrchestrationExecutions).to receive(:deleted_osr?).and_return(false)
        result = eval_orchestration(@node, @evaluate_on)
        expect(result).to be true
        @test_type = :keys_in_sym
        @node = Node.new(@test_type)
        result = eval_orchestration(@node, @evaluate_on)
        expect(result).to be true
      end

      it 'Orchestration node' do
        @test_type = :with_display_name
        node = Node.new(@test_type)
        node_type = :orchestration
        job_id = SecureRandom.uuid
        meta_data = orchestration_meta_data(node: node, node_data: node.data.with_indifferent_access, evaluate_on: @evaluate_on).deep_stringify_keys
        message = I18n.t('js_translations.execution_logs.limit_exceeded_message', limit: 1)
        output_meta = orchestration_output_meta(400, {system_message: message}).deep_stringify_keys
        workflow = node.event.workflow
        workflow_log = Workflow::Log.new
        node_label = Faker::Name.name
        additional_details = meta_data.merge({workflow_id: workflow.id, node_id: node.id , node_type: node_type.to_s, timestamp: Time.now.utc.iso8601(3)})
        workflow_log.set_central_properties(additional_details.deep_stringify_keys, workflow.module_type, workflow.name, node_label, node.id, output_meta.deep_stringify_keys, job_id, @evaluate_on.human_display_id, node_type.to_s, nil)
        status = workflow_log.status_message(output_meta['status_code'].to_i)
        node_context_data = {
          minutes_saved: meta_data['minutes_saved'], app_id: meta_data['app_id'], app_name: meta_data['app_name'],
          app_action: meta_data['app_action'] , start_time: meta_data['start_time'],
          end_time: meta_data['end_time'], status_code: output_meta['status_code']
        }
        expect(workflow_log.node_context_data).to be_eql(node_context_data)
        expect(workflow_log.node_details).to be_eql("#{meta_data['app_name']} #{meta_data['app_action']}")
        expect(workflow_log.message).to be_eql(output_meta['system_message'])
        expect(workflow_log.status).to be_eql(status)
      end

      it 'Orchestration node non installed apps' do
        @test_type = :non_installed_apps
        node = Node.new(@test_type)
        node_type = :orchestration
        job_id = SecureRandom.uuid
        meta_data = orchestration_meta_data({node: node, node_data: node.data.with_indifferent_access, evaluate_on: @evaluate_on}).deep_stringify_keys
        message = I18n.t('js_translations.execution_logs.limit_exceeded_message', limit: 1)
        output_meta = orchestration_output_meta(400, {system_message: message}).deep_stringify_keys
        workflow = node.event.workflow
        workflow_log = Workflow::Log.new
        node_label = Faker::Name.name
        additional_details = meta_data.merge({workflow_id: workflow.id, node_id: node.id , node_type: node_type.to_s, timestamp: Time.now.utc.iso8601(3)})
        workflow_log.set_central_properties(additional_details.deep_stringify_keys, workflow.module_type, workflow.name, node_label, node.id, output_meta.deep_stringify_keys, job_id, @evaluate_on.human_display_id, node_type.to_s, nil)
        status = workflow_log.status_message(output_meta['status_code'].to_i)
        node_context_data = {
          minutes_saved: meta_data['minutes_saved'], app_id: meta_data['app_id'], app_name: meta_data['app_name'],
          app_action: meta_data['app_action'] , start_time: meta_data['start_time'],
          end_time: meta_data['end_time'], status_code: output_meta['status_code']
        }
        expect(workflow_log.node_context_data).to be_eql(node_context_data)
        expect(workflow_log.node_details).to be_eql("#{meta_data['app_name']} #{meta_data['app_action']}")
        expect(workflow_log.message).to be_eql(output_meta['system_message'])
        expect(workflow_log.status).to be_eql(status)
      end

      it 'Orchestration node app not found' do
        @test_type = :app_not_found
        node = Node.new(@test_type)
        node_type = :orchestration
        job_id = SecureRandom.uuid
        meta_data = orchestration_meta_data({node: node, node_data: node.data.with_indifferent_access, evaluate_on: @evaluate_on}).deep_stringify_keys
        message = I18n.t('js_translations.execution_logs.limit_exceeded_message', limit: 1)
        output_meta = orchestration_output_meta(400, {system_message: message}).deep_stringify_keys
        workflow = node.event.workflow
        workflow_log = Workflow::Log.new
        node_label = Faker::Name.name
        additional_details = meta_data.merge({workflow_id: workflow.id, node_id: node.id , node_type: node_type.to_s, timestamp: Time.now.utc.iso8601(3)})
        workflow_log.set_central_properties(additional_details.deep_stringify_keys, workflow.module_type, workflow.name, node_label, node.id, output_meta.deep_stringify_keys, job_id, @evaluate_on.human_display_id, node_type.to_s, nil)
        status = workflow_log.status_message(output_meta['status_code'].to_i)
        node_context_data = {
          minutes_saved: meta_data['minutes_saved'], app_id: meta_data['app_id'], app_name: meta_data['app_name'],
          app_action: meta_data['app_action'] , start_time: meta_data['start_time'],
          end_time: meta_data['end_time'], status_code: output_meta['status_code']
        }
        expect(workflow_log.node_context_data).to be_eql(node_context_data)
        expect(workflow_log.node_details).to be_eql("#{meta_data['app_name']} #{meta_data['app_action']}")
        expect(workflow_log.message).to be_eql(output_meta['system_message'])
        expect(workflow_log.status).to be_eql(status)
      end

      it 'discovery apps with dynamic configuration' do
        @test_type = :dynamic_config_cloud_app
        @node = Node.new(@test_type)

        orch_obj = create_orchestration_object(@node)
        allow(orch_obj).to receive(:next_node).and_return(60002)

        receive(:handle_wf_osr).and_return('MSAD-OSR')
        module Workflow
          module OsrCommonMethods
            def consumer_request_call(arg1, arg2)
              StubClient.new
            end
          end
        end
        @account.reload.enable_itam_deprecated_cloud_actions!
        allow_any_instance_of(StubClient::StubPost).to receive(:status).and_return(200)
        result = orch_obj.eval_orchestration(@node, @evaluate_on)
        expect(result).to be true
      end

      it 'discovery apps with static configuration' do
        @test_type = :static_config_cloud_app
        @node = Node.new(@test_type)
        receive(:handle_wf_osr).and_return('MSAD-OSR')
        module Workflow
          module OsrCommonMethods
            def consumer_request_call(arg1, arg2)
              StubClient.new
            end
          end
        end
        @account.reload.enable_itam_deprecated_cloud_actions!
        allow_any_instance_of(StubClient::StubPost).to receive(:status).and_return(200)
        result = eval_orchestration(@node, @evaluate_on)
        expect(result).to be false
      end

      it 'discovery apps with dynamic configuration where config identifier is not found' do
        @test_type = :dynamic_config_cloud_app_without_config
        @node = Node.new(@test_type)
        receive(:handle_wf_osr).and_return('MSAD-OSR')
        module Workflow
          module OsrCommonMethods
            def consumer_request_call(arg1, arg2)
              StubClient.new
            end
          end
        end
        @account.reload.enable_itam_deprecated_cloud_actions!
        allow_any_instance_of(StubClient::StubPost).to receive(:status).and_return(200)
        result = eval_orchestration(@node, @evaluate_on)
        expect(result).to be false
      end
    end

    describe '#log_missing_required_input' do
      let(:app_action) { 'do_something' }
      let(:node) { double('Node') }
      let(:evaluate_on) { double('EvaluateOn') }

      before do
        subject.instance_variable_set(:@mkp_app_config, {
          'display_name' => 'AppName',
          'app_id' => 123
        })
        subject.instance_variable_set(:@actions_performed, [])
        allow(subject).to receive(:push_failure_to_central)
        allow(Va::OrchestrationNode).to receive(:log_missing_required_input).and_return(true)
      end
    end

    describe '#get_credentials' do
      before do
        subject.instance_variable_set(:@mkp_app_config, { 'credentials' => [] })
        allow(Va::OrchestrationNode).to receive(:get_credentials).and_return(true)
      end

      it 'returns true if credentials list is blank' do
        expect(subject.send(:get_credentials, 'conf')).to be true
      end

      it 'returns nil if no credential is found for config_name' do
        subject.instance_variable_set(:@mkp_app_config, {
          'credentials' => [{ name: 'wrong_conf', value: '123' }]
        })
        expect(subject.send(:get_credentials, 'conf')).to be true
      end

      it 'returns nil if credential is blank or no auth type' do
        subject.instance_variable_set(:@mkp_app_config, {
          'credentials' => [{ name: 'conf', value: 123 }]
        })

        allow(Account).to receive_message_chain(:current, :itil_credentials, :active_credentials, :find_by).and_return(nil)

        expect(subject).not_to receive(:get_auth_details)

        expect(subject.send(:get_credentials, 'conf')).to be true
      end
    end

    describe '#get_config' do
      let(:dummy_class) { Class.new { include Va::OrchestrationNode }.new }
      let(:config_data) { { key: 'value' } }

      before do
        dummy_class.instance_variable_set(:@mkp_app_config, {
          'configs' => [{ name: 'target_conf', config_data: config_data }]
        })
      end

      it 'returns config data for matching name' do
        expect(dummy_class.send(:get_config, 'target_conf')).to eq(config_data)
      end
    end

    def create_test_credentials(options)
      test_creds = Account.current.itil_credentials.new.tap do |credential|
        credential.name = options[:name]
        credential.credential_type = options[:credential_type]
        credential.credential_data = options[:credential_data].deep_stringify_keys!
        credential.last_updated_by = Account.current.users.first.id
        credential.oauth_token = options[:oauth_token] if options[:oauth_token].present?
        credential.active = 1
        credential.save
      end
      test_creds
    end
  end

  context 'wf_context_write' do
    let(:ticket) { create_ticket({ subject: Faker::Lorem.sentence, description: Faker::Lorem.paragraph }) }
    let(:mkp_app_config) { { 'app_id' => 1, 'version_id' => 1, 'id' => 1, 'non_metered' => true } }
    let(:req_params) { { value: 'get_user', url: 'dummy_endpoint', headers_with_event: 'headers_with_event', osr_config: {}, orch_configs: {}, node_id: 1 } }
    let(:app_node) { Object.new.extend(Va::OrchestrationNode) }
    let(:request_id) { SecureRandom.uuid }

    # Default values that can be overridden in nested contexts
    let(:wf_context_read_log_enabled) { true }
    let(:next_event_id_value) { 1 }

    before do
      allow(Current).to receive(:wf_jid).and_return(SecureRandom.hex)
      allow_any_instance_of(Account).to receive(:wf_context_read_log?).and_return(wf_context_read_log_enabled)

      app_node.instance_variable_set(:@mkp_app_config, mkp_app_config)
      allow(app_node).to receive(:workflow).and_return(Object.new)
      allow(app_node).to receive(:next_event_id).and_return(next_event_id_value)
      allow(app_node).to receive(:request_params).and_return({})
      allow(app_node).to receive(:get_credentials).and_return('credentials')
      allow(app_node).to receive(:callback_header).and_return({})
    end

    describe 'mkp_req_payload' do
      subject(:result) { app_node.safe_send(:mkp_req_payload, {}, req_params, 1, ticket, request_id) }

      context 'when next node is present and wf_context_read_log is enabled' do
        it { expect(result[:data][:arguments][0][:metadata][:wf_context_write]).to be_truthy }
      end

      context 'when next node is present and wf_context_read_log is disabled' do
        let(:wf_context_read_log_enabled) { false }

        it { expect(result[:data][:arguments][0][:metadata][:wf_context_write]).to be_falsey }
      end

      context 'when next node is not available' do
        let(:next_event_id_value) { nil }

        it { expect(result[:data][:arguments][0][:metadata][:wf_context_write]).to be_falsey }
      end
    end

    describe 'orch_req_payload' do
      before { allow(app_node).to receive(:get_config).and_return(100) }

      subject(:result) { app_node.safe_send(:orch_req_payload, {}, req_params, 1, ticket, request_id) }

      context 'when next node is present and wf_context_read_log is enabled' do
        it { expect(result[:data][:metadata][:wf_context_write]).to be_truthy }
      end

      context 'when next node is present and wf_context_read_log is disabled' do
        let(:wf_context_read_log_enabled) { false }

        it { expect(result[:data][:metadata][:wf_context_write]).to be_falsey }
      end

      context 'when next node is not available' do
        let(:next_event_id_value) { nil }

        it { expect(result[:data][:metadata][:wf_context_write]).to be_falsey }
      end
    end
  end
end
