# frozen_string_literal: true
require 'spec_helper'
RSpec.describe Va::ParserNode do
  include TicketHelper
  include GroupHelper
  include WorkflowsHelper

  setup :activate_authlogic

  before_all do
    @account = @account.make_current
    ActsAsTenant.current_tenant = @account
    @account.features.workflow.create
  end

  context '#ParserNode' do
    let(:parser_obj) { Object.new.extend(Va::ParserNode) }
    let(:ticket) { create_ticket({subject: Faker::Lorem.sentence(word_count: 1)}) }
    let(:output_data) do [{n: 'Root', t: 1, p: '$', id: 0, c: [{n: 'helpdesk_ticket', t: 1, p: '$.helpdesk_ticket',
                                                              id: 1, c: [{n: 'subject', t: 0, p: '$.helpdesk_ticket.subject', id: 2, c: []}, {n: 'description', t: 0, p: '$.helpdesk_ticket.description', id: 3, c: []},
                                                                           {n: 'email', t: 0, p: '$.helpdesk_ticket.email', id: 4, c: []}, {n: 'phone', t: 0, p: '$.helpdesk_ticket.phone', id: 5, c: []},
                                                                           {n: 'name', t: 0, p: '$.helpdesk_ticket.name', id: 6, c: []}]}]}] end

    context 'when handling JSON parsing' do
      let(:workflow_hash) do
        {
          name: "created by #{Faker::Name.name}",
          description: Faker::Lorem.sentence(word_count: 2),
          status: Workflow::STATES[:active],
          position: nil,
          module_id: 1,
          additional_config: {
            1 => {c:'1', r:'1'},
            50001 => {c: '2', r: '1'},
            40001 => {c: '3', r: '1'}
          },
          events: [{
            wf_node: 1,
            data: { events: [{ name: 'ticket_action', value: 'update' }] },
            flow: { 1 => 50001, 50001 => 40001 },
            label: Faker::Lorem.sentence(word_count: 1),
            nodes: [
              parser_hash(50001, {}, Faker::Lorem.sentence(word_count: 1), 1, output_data),
              action_hash(40001, 'ticket', Faker::Lorem.sentence(word_count: 1), 'field_alias', 'helpdesk_ticket.description', 'custom_text', nil, 'parser', '50001')
            ]
          }]
        }
      end

      let(:p_workflow) { create_consolidated_workflow(workflow_hash) }
      let(:node) { p_workflow.events.first.nodes.first }

      before do
        @account.all_workflows.where(module_id: Workflow::WF_MODULES_LIST['ticket']).destroy_all
        stub_const('CustomTestError', Class.new(StandardError))
        allow(parser_obj).to receive(:workflow).and_return(p_workflow)
        allow(parser_obj).to receive(:id).and_return(p_workflow.events.first.id)
      end

      it 'successfully parses valid JSON' do
        valid_json = { key: 'value' }.to_json
        allow(parser_obj).to receive(:resolved_node_data).and_return(valid_json)

        result = parser_obj.send(:eval_parser, node, ticket)
        expect(result).not_to be_nil
      end

      it 'handles JSON parse error and returns false' do
        invalid_json = "{ invalid json }"
        allow(parser_obj).to receive(:resolved_node_data).and_return(invalid_json)
        result = parser_obj.send(:eval_parser, node, ticket)
        expect(result).to eq(false)
      end

      it 'creates and sends LexicalError to NewRelic when JSON parse error occurs' do
        invalid_json = "{ invalid json }"
        allow(parser_obj).to receive(:resolved_node_data).and_return(invalid_json)
        # Capture the error sent to NewRelic
        captured_error = nil
        allow(NewRelic::Agent).to receive(:notice_error) do |error|
          captured_error = error
        end
        result = parser_obj.send(:eval_parser, node, ticket)
        expect(result).to eq(false)
        expect(captured_error).to be_a(Workflow::Exceptions::Parser::LexicalError)
        expect(captured_error.message).to match(/Error at evaluate on parser node \| act_em: -.*invalid char.*\| act_ec: - JSON::ParserError/m)
      end

      it 'handles general exceptions during JSON parsing' do
        valid_json = "{}"
        allow(parser_obj).to receive(:resolved_node_data).and_return(valid_json)
        allow(JSON).to receive(:parse).and_call_original
        allow(JSON).to receive(:parse).with(valid_json).and_raise(CustomTestError.new("Some unexpected error"))

        result = parser_obj.send(:eval_parser, node, ticket)

        expect(result).to eq(false)
      end

      it 'handles empty JSON string' do
        empty_json = ""
        allow(parser_obj).to receive(:resolved_node_data).and_return(empty_json)
        result = parser_obj.send(:eval_parser, node, ticket)
        expect(result).not_to be_nil
      end

      it 'handles nil JSON data' do
        allow(parser_obj).to receive(:resolved_node_data).and_return(nil)
        result = parser_obj.send(:eval_parser, node, ticket)
        expect(result).to eq(false)
      end

      it 'handles malformed JSON data' do
        malformed_json = '{"key": "value",}' # Extra comma makes it invalid
        allow(parser_obj).to receive(:resolved_node_data).and_return(malformed_json)
        result = parser_obj.send(:eval_parser, node, ticket)
        expect(result).to eq(false)
      end

      it 'handles JSON with special characters' do
        special_chars_json = '{"key": "value with \n and \t"}'
        allow(parser_obj).to receive(:resolved_node_data).and_return(special_chars_json)

        result = parser_obj.send(:eval_parser, node, ticket)
        expect(result).not_to be_nil
      end

      it 'handles the common error' do
        allow(parser_obj).to receive(:resolved_node_data).and_raise(CustomTestError.new("Some unexpected error"))
        result = parser_obj.send(:eval_parser, node, ticket)
        expect(result).not_to be_nil
      end
    end

    it 'when no output_data is configured' do
      @account.all_workflows.where(module_id: Workflow::WF_MODULES_LIST['ticket']).destroy_all
      sample_data = { helpdesk_ticket:{ subject: subject, description: Faker::Lorem.sentence(word_count: 2), email: Faker::Internet.email, phone: Faker::PhoneNumber.phone_number}}.to_json
      output_data = []
      workflow_hash = {
        name: "created by #{Faker::Name.name}", description: Faker::Lorem.sentence(word_count: 2),
        status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: {1 => {c:'1', r:'1'}, 50001 => {c: '2', r: '1'}, 20001 => {c: '3', r: '1'}, 40001 => {c: '4', r: '1' } },
        events: [{
                   wf_node: 1, data: { events: [{ name: 'ticket_action', value: 'update' }] }, flow: { 1 => 50001, 50001 => 20001, 20001 => {1 => 40001}}, label: Faker::Lorem.sentence(word_count: 1),
                   nodes: [
                     parser_hash(50001, sample_data, Faker::Lorem.sentence(word_count: 1), 1, output_data),
                     filter_hash(20001, :any, '50001', 'helpdesk_ticket.subject', 'is', subject, Faker::Lorem.sentence(word_count: 1), nil, nil, 'parser'),
                     action_hash(40001, 'ticket', Faker::Lorem.sentence(word_count: 1), 'field_alias', 'helpdesk_ticket.description', 'custom_text', nil, 'parser', '50001')
                   ]
        }]
      }
      p_workflow = create_consolidated_workflow(workflow_hash)
      ticket = create_ticket({subject: subject})
      parser_obj = Object.new.extend(Va::ParserNode)
      node = p_workflow.events.first.nodes.first
      allow(parser_obj).to receive(:resolved_node_data).and_return(node.data[:source])
      allow(parser_obj).to receive(:id).and_return(p_workflow.events.first.id)
      result = parser_obj.send(:eval_parser, node, ticket)
      expect(result).to eq(false)
    end

    it 'when output_data is configured' do
      @account.all_workflows.where(module_id: Workflow::WF_MODULES_LIST['ticket']).destroy_all
      sample_data = { helpdesk_ticket:{ subject: subject, description: Faker::Lorem.sentence(word_count: 1), email: Faker::Internet.email, phone: Faker::PhoneNumber.phone_number}}.to_json
      output_data = [{n: 'Root', t: 1, p: '$', id: 0, c: [{n: 'helpdesk_ticket', t: 1, p: '$.helpdesk_ticket',
                                                              id: 1, c: [{n: 'subject', t: 0, p: '$.helpdesk_ticket.subject', id: 2, c: []}, {n: 'description', t: 0, p: '$.helpdesk_ticket.description', id: 3, c: []},
                                                                           {n: 'email', t: 0, p: '$.helpdesk_ticket.email', id: 4, c: []}, {n: 'phone', t: 0, p: '$.helpdesk_ticket.phone', id: 5, c: []},
                                                                           {n: 'name', t: 0, p: '$.helpdesk_ticket.name', id: 6, c: []}]}]}]
      workflow_hash = {
        name: "created by #{Faker::Name.name}", description: Faker::Lorem.sentence(word_count: 2),
        status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: {1 => {c:'1', r:'1'}, 50001 => {c: '2', r: '1'}, 20001 => {c: '3', r: '1'}, 40001 => {c: '4', r: '1' } },
        events: [{
                   wf_node: 1, data: { events: [{ name: 'ticket_action', value: 'update' }] }, flow: { 1 => 50001, 50001 => 20001, 20001 => {1 => 40001}}, label: Faker::Lorem.sentence(word_count: 1),
                   nodes: [
                     parser_hash(50001, sample_data, Faker::Lorem.sentence(word_count: 1), 1, output_data),
                     filter_hash(20001, :any, '50001', 'helpdesk_ticket.subject', 'is', subject, Faker::Lorem.sentence(word_count: 1), nil, nil, 'parser'),
                     action_hash(40001, 'ticket', Faker::Lorem.sentence(word_count: 1), 'field_alias', 'helpdesk_ticket.description', 'custom_text', nil, 'parser', '50001')
                   ]
        }]
      }
      p_workflow = create_consolidated_workflow(workflow_hash)
      ticket = create_ticket({subject: subject})
      parser_obj = Object.new.extend(Va::ParserNode)
      allow(parser_obj).to receive(:workflow).and_return(p_workflow)
      allow(parser_obj).to receive(:id).and_return(p_workflow.events.first.id)
      node = p_workflow.events.first.nodes.first
      allow(parser_obj).to receive(:resolved_node_data).and_return(node.data[:source])
      result = parser_obj.send(:eval_parser, node, ticket)
      expect(result).not_to be_nil
    end
  end
end
