# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Va::FunctionalNode, type: :helper do
  include TicketHelper
  include WorkflowsHelper
  include Workflow::NodeLimitHelper
  include Workflow::FunctionalDataUtil

  before_all do
    ActsAsTenant.current_tenant = @account
  end

  let(:mock_instance) do
    return Object.new.extend(Va::FunctionalNode)
  end

  let(:workflow) do
    workflow = create_workflow({account_id: @account.id, module_id: 1, additional_config: {1 => {c: '1', r: '1'}, 70001 => {c: '2', r: '1'}} })
    workflow.reload
    workflow
  end

  let(:first_event) do
    create_event({wf_node: 1, label: 'Priority is changed from any to any ', flow: {1 => 70001, 70001 => 2 }, data: {events: [{name: 'priority', from: '--', to: '--'}]}}, workflow.id)
  end

  let(:evaluate_on) do
    create_ticket(ticket_type: "Incident", subject: Faker::Lorem.words(number: 2).join(" "))
  end

  let(:execution_limit) do
    1
  end

  describe 'Non ESM Cases' do

    before_all do
      @account.make_current

    end

    describe 'limit reached ouput message in execution logs' do

      it 'Webrequest node' do
        web_args = { label: Faker::Name.name, wf_node: 55002, data: { request_type: 1, url: Faker::Internet.url, osr_config: {'name' => Faker::Name.name }, title: 'web1' }, additional_config: '--' }
        node = create_node(web_args, first_event.id)
        node_type = node_type(node.wf_node).to_s
        job_id = SecureRandom.uuid
        meta_data = mock_instance.node_meta_data(node_type, node, node[:data], evaluate_on).deep_stringify_keys
        output_meta = mock_instance.node_output_meta(node_type, 400, execution_limit).deep_stringify_keys
        workflow_log = Workflow::Log.new
        additional_details = meta_data.merge({workflow_id: workflow.id, node_id: node.id , node_type: node_type.to_s, timestamp: Time.now.utc.iso8601(3)})
        workflow_log.set_central_properties(additional_details.deep_stringify_keys, workflow.module_type, workflow.name, node.label, node.id, output_meta.deep_stringify_keys, job_id, evaluate_on.human_display_id, node_type.to_s, nil)
        status = workflow_log.status_message(output_meta['status_code'].to_i)
        expect(workflow_log.status).to be_eql(status)
        expect(workflow_log.node_details).to be_eql("#{meta_data['request_type']} - #{meta_data['endpoint']}")
        req_body = meta_data['request_body'].is_a?(String) ? meta_data['request_body'] : meta_data['request_body'].to_json
        node_context_data = {
        web_node_details: { endpoint: meta_data['endpoint'], request_body_new: req_body, osr_name: meta_data['osr_name'], request_type: meta_data['request_type'], headers_new: meta_data['headers'].to_json },
        web_system_message: { status_code: output_meta['status_code'], response_body_new: output_meta['response_body'], response_headers_new: output_meta['response_headers'] }
        }
        expect(workflow_log.node_context_data).to be_eql(node_context_data)
        expect(workflow_log.message).to be_eql("#{output_meta['status_code']} - #{status}")
      end

      it 'Timer node' do
        node = create_node({wf_node: 80001, label: "sample test#{rand(11)}", data: timer_data}, first_event.id)
        node_type = node_type(node.wf_node).to_s
        job_id = SecureRandom.uuid
        meta_data = mock_instance.node_meta_data(node_type, node, node[:data], evaluate_on).deep_stringify_keys
        output_meta = mock_instance.node_output_meta(node_type, 400, execution_limit).deep_stringify_keys
        workflow_log = Workflow::Log.new
        additional_details = meta_data.merge({workflow_id: workflow.id, node_id: node.id , node_type: node_type.to_s, timestamp: Time.now.utc.iso8601(3)})
        workflow_log.set_central_properties(additional_details.deep_stringify_keys, workflow.module_type, workflow.name, node.label, node.id, output_meta.deep_stringify_keys, job_id, evaluate_on.human_display_id, node_type.to_s, nil)
        expect(workflow_log.node_context_data).to be_eql({})
        expect(workflow_log.node_details).to be_eql(I18n.t('js_translations.timer_node.execution_logs.timer_node_details', interval: meta_data['time_delay'], interval_format: I18n.t("js_translations.timer_node.execution_logs.#{meta_data['time_delay_format']}"), based_on: meta_data['based_on']))
        expect(workflow_log.message).to be_eql(output_meta['system_message'])
        expect(workflow_log.status).to be_eql(output_meta['status'])
      end

      it 'Timer node with empty data' do
        allow_any_instance_of(Va::TimerNode).to receive(:populate_based_on).and_return(I18n.t('js_translations.timer_node.calendar_hours'))
        node = create_node({wf_node: 80001, label: "sample test#{rand(11)}", data: nil}, first_event.id)
        node_type = node_type(node.wf_node).to_s
        job_id = SecureRandom.uuid
        meta_data = mock_instance.node_meta_data(node_type, node, node[:data], evaluate_on).deep_stringify_keys
        output_meta = mock_instance.node_output_meta(node_type, 400, execution_limit).deep_stringify_keys
        workflow_log = Workflow::Log.new
        additional_details = meta_data.merge({workflow_id: workflow.id, node_id: node.id , node_type: node_type.to_s, timestamp: Time.now.utc.iso8601(3)})
        workflow_log.set_central_properties(additional_details.deep_stringify_keys, workflow.module_type, workflow.name, node.label, node.id, output_meta.deep_stringify_keys, job_id, evaluate_on.human_display_id, node_type.to_s, nil)
        expect(workflow_log.node_context_data).to be_eql({})
        expect(workflow_log.node_details).to be_eql(I18n.t('js_translations.timer_node.execution_logs.timer_node_details', interval: meta_data['time_delay'], interval_format: I18n.t("js_translations.timer_node.execution_logs.#{meta_data['time_delay_format']}"), based_on: meta_data['based_on']))
        expect(workflow_log.message).to be_eql(output_meta['system_message'])
        expect(workflow_log.status).to be_eql(output_meta['status'])
      end

      it 'Timer node with empty time' do
        timer_data[:time] = {}
        node = create_node({wf_node: 80001, label: "sample test#{rand(11)}", data: timer_data}, first_event.id)
        node_type = node_type(node.wf_node).to_s
        job_id = SecureRandom.uuid
        meta_data = mock_instance.node_meta_data(node_type, node, node[:data], evaluate_on).deep_stringify_keys
        output_meta = mock_instance.node_output_meta(node_type, 400, execution_limit).deep_stringify_keys
        workflow_log = Workflow::Log.new
        additional_details = meta_data.merge({workflow_id: workflow.id, node_id: node.id , node_type: node_type.to_s, timestamp: Time.now.utc.iso8601(3)})
        workflow_log.set_central_properties(additional_details.deep_stringify_keys, workflow.module_type, workflow.name, node.label, node.id, output_meta.deep_stringify_keys, job_id, evaluate_on.human_display_id, node_type.to_s, nil)
        expect(workflow_log.node_context_data).to be_eql({})
        expect(workflow_log.node_details).to be_eql(I18n.t('js_translations.timer_node.execution_logs.timer_node_details', interval: meta_data['time_delay'], interval_format: I18n.t("js_translations.timer_node.execution_logs.#{meta_data['time_delay_format']}"), based_on: meta_data['based_on']))
        expect(workflow_log.message).to be_eql(output_meta['system_message'])
        expect(workflow_log.status).to be_eql(output_meta['status'])
      end

      it 'Timer node with calendar hours' do
        new_timer_data = timer_data.dup
        new_timer_data[:based_on][:value] = Va::TimerNode::BASED_ON[:calendar_hours]
        node = create_node({wf_node: 80001, label: "sample test#{rand(11)}", data: new_timer_data}, first_event.id)
        node_type = node_type(node.wf_node).to_s
        job_id = SecureRandom.uuid
        meta_data = mock_instance.node_meta_data(node_type, node, node[:data], evaluate_on).deep_stringify_keys
        output_meta = mock_instance.node_output_meta(node_type, 400, execution_limit).deep_stringify_keys
        workflow_log = Workflow::Log.new
        additional_details = meta_data.merge({workflow_id: workflow.id, node_id: node.id , node_type: node_type.to_s, timestamp: Time.now.utc.iso8601(3)})
        workflow_log.set_central_properties(additional_details.deep_stringify_keys, workflow.module_type, workflow.name, node.label, node.id, output_meta.deep_stringify_keys, job_id, evaluate_on.human_display_id, node_type.to_s, nil)
        expect(workflow_log.node_context_data).to be_eql({})
        expect(workflow_log.node_details).to be_eql(I18n.t('js_translations.timer_node.execution_logs.timer_node_details', interval: meta_data['time_delay'], interval_format: I18n.t("js_translations.timer_node.execution_logs.#{meta_data['time_delay_format']}"), based_on: meta_data['based_on']))
        expect(workflow_log.message).to be_eql(output_meta['system_message'])
        expect(workflow_log.status).to be_eql(output_meta['status'])
      end

      it 'Action node' do
        allow_any_instance_of(Va::FunctionalNode).to receive(:workflow).and_return(workflow)
        node = create_node({wf_node: 40001, label: "sample test#{rand(11)}", data: action_data}, first_event.id)
        node_type = node_type(node.wf_node).to_s
        job_id = SecureRandom.uuid
        meta_data = mock_instance.node_meta_data(node_type, node, node[:data], evaluate_on).deep_stringify_keys
        output_meta = mock_instance.node_output_meta(node_type, 400, execution_limit).deep_stringify_keys
        workflow_log = Workflow::Log.new
        additional_details = meta_data.merge({workflow_id: workflow.id, node_id: node.id , node_type: node_type.to_s, timestamp: Time.now.utc.iso8601(3)})
        workflow_log.set_central_properties(additional_details.deep_stringify_keys, workflow.module_type, workflow.name, node.label, node.id, output_meta.deep_stringify_keys, job_id, evaluate_on.human_display_id, node_type.to_s, nil)
        expect(workflow_log.node_context_data).to be_eql(JSON.parse(meta_data['node_data']))
        expect(workflow_log.status).to be_eql(output_meta['status'])
        expect(workflow_log.node_details).to be_eql(workflow_log.node_label)
        expect(workflow_log.message).to be_eql("#{output_meta['system_message']}")
      end

      it 'should resolve reader placeholders - add watcher' do
        test_object = Object.new.extend(Workflow::FunctionalNodesUtil)
        ticket = create_ticket
        allow(test_object).to receive(:functional_node_value).and_return([
                                                                           { id: 'R1', node_id: 60_001, value: 1, name: 'R1.Agent 1', parent: 'reader',
                                                                             parent_value: 60_001 }, false
                                                                         ])
        # node[:value] passed as an Array
        node = { name: 'add_watcher', value: ['agent_1'], parent_type: 'reader', parent_value: '60001',
                 multilevel_key: 'R1', multilevel_label: 'R1.Agent 1', readers: [{ 'id' => 'R1', 'node_id' => 60_001, 'value' => 'agent_1', 'name' => 'R1.Agent 1', 'parent' => 'reader' }] }
        response = test_object.safe_send(:handle_email_add_note, node, ticket)
        expect(response[:value].first).to eq(1)
        # node[:value] passed as a String
        node = { name: 'add_watcher', value: 'agent_1', parent_type: 'reader', parent_value: '60001',
                 multilevel_key: 'R1', multilevel_label: 'R1.Agent 1', readers: [{ 'id' => 'R1', 'node_id' => 60_001, 'value' => 'agent_1', 'name' => 'R1.Agent 1', 'parent' => 'reader' }] }
        response = test_object.safe_send(:handle_email_add_note, node, ticket)
        expect(response[:value].first).to eq(1)
      end

      context ' handle_add_email_note ' do
        before_all do
          @test_object = Object.new.extend(Workflow::FunctionalNodesUtil)
        end
        it "should call handle_add_watchers once when agent is active" do
          ticket = create_ticket
          allow(@test_object).to receive(:functional_node_value).and_return([
                                                                              { id: 'R1', node_id: 60_001, value: 1, name: 'R1.Agent 1', parent: 'reader',
                                                                                parent_value: 60_001 }, false
                                                                            ])
          node = { name: 'add_watcher', value: ['agent_1'], parent_type: 'reader', parent_value: '60001',
                   multilevel_key: 'R1', multilevel_label: 'R1.Agent 1', readers: [{ 'id' => 'R1', 'node_id' => 60_001, 'value' => 'agent_1', 'name' => 'R1.Agent 1', 'parent' => 'reader' }] }

          expect(@test_object).to receive(:handle_add_watcher).once
          @test_object.safe_send(:handle_email_add_note, node, ticket)
        end
        it "should call handle_add_watchers once agent is not present/deleted" do
          ticket = create_ticket
          allow(@test_object).to receive(:functional_node_value).and_return([
                                                                              { id: 'R1', node_id: 60_001, value: 1, name: 'R1.Agent 1', parent: 'reader',
                                                                                parent_value: 60_001 }, false
                                                                            ])
          node = { name: 'add_watcher', value: "agent", parent_type: 'reader', parent_value: '60001',
                   multilevel_key: 'R1', multilevel_label: 'R1.Agent 1', readers: [{ 'id' => 'R1', 'node_id' => 60_001, 'value' => 'agent_1', 'name' => 'R1.Agent 1', 'parent' => 'reader' }] }

          expect(@test_object).to receive(:handle_add_watcher).once
          expect(@test_object).not_to receive(:handle_send_approval_mail)
          expect(@test_object).not_to receive(:handle_add_note)
          @test_object.safe_send(:handle_email_add_note, node, ticket)
        end
        it "when action is send_email_to" do
          ticket = create_ticket
          allow(@test_object).to receive(:functional_node_value).and_return([
                                                                              { id: 'R1', node_id: 60_001, value: 1, name: 'R1.Agent 1', parent: 'reader',
                                                                                parent_value: 60_001 }, false
                                                                            ])
          node = {name: "send_email_to", email_from: "1", readers: [{"node_id" => 60001, "name" => "R1.agent", "value" => "agent", "id" => "R1", "parentID" => "R1"}], email_to: {"user" => ["R1"], "rg_list" => [], "sr_lookup_fields" => {}, "external_emails" => [], "ag_list" => [], "lookup_data" => []}, email_subject: "ssdrse", email_body: "<p>vvsdfe</p>\r\n"}

          expect(@test_object).not_to receive(:handle_add_watcher)
          expect(@test_object).to receive(:handle_send_email_to)
          expect(@test_object).not_to receive(:handle_add_note)
          @test_object.safe_send(:handle_email_add_note, node, ticket)
        end
        it "when action is send_approval_mail" do
          ticket = create_ticket
          allow(@test_object).to receive(:functional_node_value).and_return([
                                                                              { id: 'R1', node_id: 60_001, value: 1, name: 'R1.Agent 1', parent: 'reader',
                                                                                parent_value: 60_001 }, false
                                                                            ])
          node = {name: "send_approval_mail", email_from: "1", readers: [{"node_id" => 60001, "name" => "R1.agent", "value" => "agent", "id" => "R1", "parentID" => "R1"}], email_to: {"user" => ["R1"], "rg_list" => [], "sr_lookup_fields" => {}, "external_emails" => [], "ag_list" => [], "lookup_data" => []}, email_subject: "ssdrse", email_body: "<p>vvsdfe</p>\r\n"}

          expect(@test_object).not_to receive(:handle_add_watcher)
          expect(@test_object).to receive(:handle_send_approval_mail)
          expect(@test_object).not_to receive(:handle_add_note)
          @test_object.safe_send(:handle_email_add_note, node, ticket)
        end
        it "when action is add_note" do
          ticket = create_ticket
          allow(@test_object).to receive(:functional_node_value).and_return([
                                                                              { id: 'R1', node_id: 60_001, value: 1, name: 'R1.Agent 1', parent: 'reader',
                                                                                parent_value: 60_001 }, false
                                                                            ])
          node = {name: "add_note", email_from: "1", readers: [{"node_id" => 60001, "name" => "R1.agent", "value" => "agent", "id" => "R1", "parentID" => "R1"}], email_to: {"user" => ["R1"], "rg_list" => [], "sr_lookup_fields" => {}, "external_emails" => [], "ag_list" => [], "lookup_data" => []}, email_subject: "ssdrse", email_body: "<p>vvsdfe</p>\r\n"}

          expect(@test_object).not_to receive(:handle_add_watcher)
          expect(@test_object).not_to receive(:handle_send_email_to)
          expect(@test_object).not_to receive(:handle_send_approval_mail)
          expect(@test_object).to receive(:handle_add_note)
          @test_object.safe_send(:handle_email_add_note, node, ticket)
        end
        it "when action is send_email_to_agent" do
          ticket = create_ticket
          allow(@test_object).to receive(:functional_node_value).and_return([
                                                                              { id: 'R1', node_id: 60_001, value: 1, name: 'R1.Agent 1', parent: 'reader',
                                                                                parent_value: 60_001 }, false
                                                                            ])
          node = {name: "send_email_to_agent", email_from: "1", readers: [{"node_id" => 60001, "name" => "R1.agent", "value" => "agent", "id" => "R1", "parentID" => "R1"}], email_to: {"user" => ["R1"], "rg_list" => [], "sr_lookup_fields" => {}, "external_emails" => [], "ag_list" => [], "lookup_data" => []}, email_subject: "ssdrse", email_body: "<p>vvsdfe</p>\r\n"}

          expect(@test_object).not_to receive(:handle_add_watcher)
          expect(@test_object).not_to receive(:handle_send_email_to)
          expect(@test_object).not_to receive(:handle_send_approval_mail)
          expect(@test_object).to receive(:handle_send_email_to_agent)
          @test_object.safe_send(:handle_email_add_note, node, ticket)
        end
        it "when action is send_email_to_group" do
          ticket = create_ticket
          allow(@test_object).to receive(:functional_node_value).and_return([
                                                                              { id: 'R1', node_id: 60_001, value: 1, name: 'R1.Agent 1', parent: 'reader',
                                                                                parent_value: 60_001 }, false
                                                                            ])
          node = {name: "send_email_to_group", email_from: "1", readers: [{"node_id" => 60001, "name" => "R1.agent", "value" => "agent", "id" => "R1", "parentID" => "R1"}], email_to: {"user" => ["R1"], "rg_list" => [], "sr_lookup_fields" => {}, "external_emails" => [], "ag_list" => [], "lookup_data" => []}, email_subject: "ssdrse", email_body: "<p>vvsdfe</p>\r\n"}

          expect(@test_object).not_to receive(:handle_add_watcher)
          expect(@test_object).not_to receive(:handle_send_email_to)
          expect(@test_object).not_to receive(:handle_send_approval_mail)
          expect(@test_object).to receive(:handle_send_email_to_group )
          @test_object.safe_send(:handle_email_add_note, node, ticket)
        end
      end
    end

    def action_data
      {target: 'ticket', actions: [{name: 'department_id', value: '1'}, {name: 'group_id', value: {'5' => 5}}]}
    end

    def timer_data
      {
        based_on: {
          value: '2',
          type: '2',
          type_id: '1'
        },
        title: 'days',
        evaluate_on: 'ticket',
        name: 'time_node',
        time: {
          value: 10,
          format: '4'
        },
        label_id: '9'
      }
    end
  end
end
