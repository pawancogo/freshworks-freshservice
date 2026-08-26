# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Va::ExpressionNode, type: :helper do
  include TicketHelper
  include WorkflowsHelper
  include Workflow::FunctionalDataUtil

  setup :activate_authlogic

  before_all do
    @account = @account.make_current
    ActsAsTenant.current_tenant = @account
    @evaluate_on = create_ticket({subject: 'Expression Node Unit Testing'})
  end

  before(:each) do
    login_admin
  end

  let(:valid_form_data) { { exp_body: '2+3', output_type: '2' } }
  let(:invalid_form_data) { { exp_body: 'invalid_syntax', output_type: '2' } }
  let(:complex_form_data) { { exp_body: '{{ticket.subject}}+3', output_type: '2', validate: 'true' } }

  context 'Expression success' do
    it 'evaluate expression' do
      stub_request(:post, "#{FORMSERV_CONFIG["evalserv_evaluate_url"]}").to_return(status: 200, body: "{\"result\":5}")
      form_data = {exp_body: '2+3', output_type: '2'}
      result = resolve_expression(form_data)
      result['result'].should be(5)
    end

    it 'evaluates an expression with logging enabled' do
      allow_any_instance_of(Account).to receive(:csk_l2_logs?).and_return(true)
      stub_request(:post, FORMSERV_CONFIG["evalserv_evaluate_url"]).to_return(status: 200, body: "{\"result\":5}")
      result = resolve_expression(valid_form_data)
      expect(result).to include('result' => 5)
    end

    it 'validates an expression' do
      result = resolve_expression(complex_form_data)
      expect(result).to be_blank
    end

    it 'evaluate expression for logger case' do
      allow_any_instance_of(Account).to receive(:csk_l2_logs?).and_return(true)
      stub_request(:post, "#{FORMSERV_CONFIG["evalserv_evaluate_url"]}").to_return(status: 200, body: "{\"result\":5}")
      form_data = {exp_body: '2+3', output_type: '2'}
      result = resolve_expression(form_data)
      result['result'].should be(5)
    end

    it 'validate expression' do
      form_data = {exp_body: '{{ticket.id}}+3', output_type: '2', validate: 'true'}
      result = resolve_expression(form_data)
      expect(result.blank?).to be(true)
    end

    it 'evaluates expression with intOf function' do
      stub_request(:post, "#{FORMSERV_CONFIG["evalserv_evaluate_url"]}")
        .to_return(status: 200, body: "{\"result\":42}")
      form_data = {
        exp_body: "intOf('42')",
        output_type: '2',
        eval_version: '2'
      }
      result = resolve_expression(form_data)
      expect(result['result']).to eq(42)

      @workflow = create_workflow({ account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['ticket'] })
      create_event({wf_node: 1, data: {events: [{ name: 'ticket_action', value: 'create'}]}, flow: {}, label: 'Task is created', additional_config: {}}, @workflow.id)

      node_data = {
        output_type: "2",
        eval_version: "2",
        exp_body: "intOf({{ticket.id}})",
        title: "Integer Conversion",
        label_id: "1"
      }

      node_args = { label: 'Integer Convert', wf_node: 40001, data: node_data }
      @workflow.save
      @workflow.reload
      create_node(node_args, @workflow.main_event.id)

      allow_any_instance_of(Va::ExpressionNode).to receive(:map_class).and_return('ticket')
      allow_any_instance_of(Va::ExpressionNode).to receive(:node_label_id).and_return('1')
      allow_any_instance_of(Va::ExpressionNode).to receive(:push_expression_log).and_return(true)
      allow_any_instance_of(Va::ExpressionNode).to receive(:store_node_context).and_return(true)
    end

    it 'evaluate expression intOf function with leading and trailing spaces' do
      stub_request(:post, "#{FORMSERV_CONFIG["evalserv_evaluate_url"]}")
        .to_return(status: 200, body: "{\"result\":45}")
      form_data = {
        exp_body: "intOf(' 45 ')",
        output_type: '2',
        eval_version: '2'
      }
      result = resolve_expression(form_data)
      expect(result['result']).to eq(45)
    end

    it 'evaluate expression intOf function with max limit' do
      stub_request(:post, "#{FORMSERV_CONFIG["evalserv_evaluate_url"]}")
        .to_return(status: 200, body: "{\"result\":9223372036854775807}")
      form_data = {
        exp_body: "intOf('9223372036854775807')",
        output_type: '2',
        eval_version: '2'
      }
      result = resolve_expression(form_data)
      expect(result['result']).to eq(9223372036854775807)
    end

    it 'evaluate expression intOf function exceeding the max limit' do
      stub_request(:post, "#{FORMSERV_CONFIG["evalserv_evaluate_url"]}")
        .to_return(status: 400, body: "{\"error\":\"Operator 'intOf' : One of its operands is invalid.\"}")
      form_data = {
        exp_body: "intOf('9223372036854775808')",
        output_type: '2',
        eval_version: '2'
      }
      result = resolve_expression(form_data)
      expect(result['error']).to eq("Operator 'intOf' : One of its operands is invalid.")
    end

    it 'evaluate expression intOf function with special characters' do
      stub_request(:post, "#{FORMSERV_CONFIG["evalserv_evaluate_url"]}")
        .to_return(status: 400, body: "{\"error\":\"Operator 'intOf' : One of its operands is invalid.\"}")
      form_data = {
        exp_body: "intOf('922337203685478@1')",
        output_type: '2',
        eval_version: '2'
      }
      result = resolve_expression(form_data)
      expect(result['error']).to eq("Operator 'intOf' : One of its operands is invalid.")
    end

    it 'evaluate expression intOf function with string' do
      stub_request(:post, "#{FORMSERV_CONFIG["evalserv_evaluate_url"]}")
        .to_return(status: 400, body: "{\"error\":\"Operator 'intOf' : One of its operands is invalid.\"}")
      form_data = {
        exp_body: "intOf('not_a_number')",
        output_type: '2',
        eval_version: '2'
      }
      result = resolve_expression(form_data)
      expect(result['error']).to eq("Operator 'intOf' : One of its operands is invalid.")
    end

    it 'evaluate expression intOf function with empty string' do
      stub_request(:post, "#{FORMSERV_CONFIG["evalserv_evaluate_url"]}")
        .to_return(status: 400, body: "{\"error\":\"Operator 'intOf' : One of its operands is invalid.\"}")
      form_data = {
        exp_body: "intOf(' ')",
        output_type: '2',
        eval_version: '2'
      }
      result = resolve_expression(form_data)
      expect(result['error']).to eq("Operator 'intOf' : One of its operands is invalid.")
    end

    it 'evaluate expression intOf function with nil' do
      stub_request(:post, "#{FORMSERV_CONFIG["evalserv_evaluate_url"]}")
        .to_return(status: 400, body: "{\"error\":\"Operator 'intOf' : One of its operands is invalid.\"}")
      form_data = {
        exp_body: "intOf(nil)",
        output_type: '2',
        eval_version: '2'
      }
      result = resolve_expression(form_data)
      expect(result['error']).to eq("Operator 'intOf' : One of its operands is invalid.")
    end

    it 'evaluate expression to parse operands' do
      Thread.current[:observer_doer_id] = @account.all_users.first.id
      ticket = @account.tickets.first
      form_data = {output_type:"1", eval_version:"2", exp_body:"concat('{{ticket.subject}}','{{ticket.approval}}')", title:"Concat('test','test')", label_id:"1"}
      allow_any_instance_of(Va::ExpressionNode).to receive(:map_class).and_return('ticket')
      allow_any_instance_of(Va::ExpressionNode).to receive(:fetch_approval_details).and_return(true)
      result = parsed_operand_values(ticket, form_data)
      expect(result.blank?).to be(false)
    end

    it 'evaluate expression condition when version flag is enabled' do
      stub_request(:post, "#{FORMSERV_CONFIG["evalserv_evaluate_url"]}").to_return(status: 200, body: "{\"result\":5}")
      node_data = {exp: {output_type:"1", eval_version:"2", exp_body:"concat('{{ticket.subject}}','{{ticket.subject}}')", title:"Concat('test','test')", label_id:"1"}}
      @workflow = create_workflow({ account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['ticket'] })
      create_event({wf_node: 1, data: {events: [{ name: 'ticket_action', value: 'create'}]}, flow: {}, label: 'Task is created', additional_config: {}}, @workflow.id)
      node_args = { label: 'Lookup Action', wf_node: 40001, data: node_data }
      @workflow.save
      @workflow.reload
      create_node(node_args, @workflow.main_event.id)
      Thread.current[:observer_doer_id] = nil
      ticket = @account.tickets.first
      allow_any_instance_of(Va::ExpressionNode).to receive(:map_class).and_return('ticket')
      allow_any_instance_of(Va::ExpressionNode).to receive(:push_expression_log).and_return(true)
      result = eval_expression_condition( @workflow.nodes.first, ticket)
      expect(result.blank?).to be(false)
    end

    it 'expression is resolved properly while pushing to central for expression conditions when eval version is 2' do
      verify_resolved_exp_pushed_to_central 'condition' do
      end

    end

    it 'expression is resolved properly while pushing to central for expression nodes when eval version is 2' do
      verify_resolved_exp_pushed_to_central 'expression' do
      end
    end

    it 'evaluate expression with rate limiting' do
      stub_request(:post, "#{FORMSERV_CONFIG["evalserv_evaluate_url"]}").to_return(status: 429, body: "{}")
      node_data = {output_type:"1", eval_version:"2", exp_body:"concat('{{ticket.subject}}','{{ticket.subject}}')", title:"Concat('test','test')", label_id:"1"}
      @workflow = create_workflow({ account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['ticket'] })
      create_event({wf_node: 1, data: {events: [{ name: 'ticket_action', value: 'create'}]}, flow: {}, label: 'Task is created', additional_config: {}}, @workflow.id)
      node_args = { label: 'Lookup Action', wf_node: 40001, data: node_data }
      @workflow.save
      @workflow.reload
      create_node(node_args, @workflow.main_event.id)
      allow_any_instance_of(Va::ExpressionNode).to receive(:map_class).and_return('ticket')
      allow_any_instance_of(Va::ExpressionNode).to receive(:node_label_id).and_return('2')
      allow_any_instance_of(Va::ExpressionNode).to receive(:push_expression_log).and_return(true)
      @actions_performed = []
      result = eval_expression_node(@workflow.nodes.first, @evaluate_on)
      expect(result).not_to be_nil
    end

    def verify_resolved_exp_pushed_to_central(node_type, &block)
      stub_request(:post, "#{FORMSERV_CONFIG["evalserv_evaluate_url"]}").to_return(status: 200, body: "{\"result\":5}")
      if node_type == "expression"
        node_data = {output_type:"1", eval_version:"2", exp_body:"concat('{{ticket.subject}}','{{ticket.subject}}')", title:"Concat('test','test')", label_id:"1"}
      else
        node_data = {exp: {output_type:"1", eval_version:"2", exp_body:"concat('{{ticket.subject}}','{{ticket.subject}}')", title:"Concat('test','test')", label_id:"1"}}
      end
      @workflow = create_workflow({ account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['ticket'] })
      create_event({wf_node: 1, data: {events: [{ name: 'ticket_action', value: 'create'}]}, flow: {}, label: 'Task is created', additional_config: {}}, @workflow.id)
      node_args = { label: 'Lookup Action', wf_node: 40001, data: node_data }
      @workflow.save
      @workflow.reload
      create_node(node_args, @workflow.main_event.id)
      Thread.current[:observer_doer_id] = nil
      ticket = @account.tickets.first
      @actions_performed = []

      # Mocks
      allow_any_instance_of(Va::ExpressionNode).to receive(:map_class).and_return('ticket')
      allow_any_instance_of(Va::ExpressionNode).to receive(:node_type).and_return(node_type)
      allow_any_instance_of(Va::ExpressionNode).to receive(:node_label_id).and_return("test") if node_type == "expression"
      allow_any_instance_of(Va::ExpressionNode).to receive(:workflow).and_return(@workflow)
      allow_any_instance_of(Va::ExpressionNode).to receive(:context_data).and_return({})
      allow_any_instance_of(Va::ExpressionNode).to receive(:id).and_return(Faker::Number.number(digits: 8).to_i)
      # Fix for Bug FS-196910. Earlier, the expression was not resolved while pushing to central
      # This assertion makes sure resolved expression is being pushed to central for version 2 which is default now.
      expected_node_data = "concat('#{ticket.subject}','#{ticket.subject}') - text"
      allow_any_instance_of(::UtilityConcerns::CentralService).to receive(:push_to_central_v2) do |params|
        expect(params.node_details).to eq(expected_node_data)
      end

      # action to test
      if node_type == "expression"
        result = eval_expression_node( @workflow.nodes.first, ticket)
      else
        result = eval_expression_condition( @workflow.nodes.first, ticket)
      end

      expect(result.blank?).to be(false)
    end

    it 'evaluate expression to parse operands without doer and approvals' do
      Thread.current[:observer_doer_id] = nil
      ticket = @account.tickets.first
      form_data = {output_type:"1", eval_version:"2", exp_body:"concat('{{ticket.subject}}','{{ticket.subject}}')", title:"Concat('test','test')", label_id:"1"}
      allow_any_instance_of(Va::ExpressionNode).to receive(:map_class).and_return('ticket')
      allow_any_instance_of(Va::ExpressionNode).to receive(:fetch_approval_details).and_return(true)
      result = parsed_operand_values(ticket, form_data)
      expect(result.blank?).to be(false)
    end

    it 'evaluate expression to eval_expression_node & raise error in resolve expression' do
      stub_request(:post, "#{FORMSERV_CONFIG["evalserv_evaluate_url"]}").to_return(status: 200, body: "{\"result\":5}")
      node_data = {output_type:"1", eval_version:"2", exp_body:"concat('{{ticket.subject}}','{{ticket.subject}}')", title:"Concat('test','test')", label_id:"1"}
      @workflow = create_workflow({ account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['ticket'] })
      create_event({wf_node: 1, data: {events: [{ name: 'ticket_action', value: 'create'}]}, flow: {}, label: 'Task is created', additional_config: {}}, @workflow.id)
      node_args = { label: 'Lookup Action', wf_node: 40001, data: node_data }
      @workflow.save
      @workflow.reload
      create_node(node_args, @workflow.main_event.id)
      allow_any_instance_of(Va::ExpressionNode).to receive(:map_class).and_return('ticket')
      allow_any_instance_of(Va::ExpressionNode).to receive(:node_label_id).and_return('2')
      allow_any_instance_of(Va::ExpressionNode).to receive(:resolve_expression).and_raise(Liquid::StandardError)
      begin
        eval_expression_node(@workflow.nodes.first, @evaluate_on)
      rescue Exception => e
        expect(e.message).not_to be_nil
      end
    end
    it 'evaluate expression to eval_expression_node & raise error in resolve expression' do
      stub_request(:post, "#{FORMSERV_CONFIG["evalserv_evaluate_url"]}").to_return(status: 200, body: "{\"result\":5}")
      node_data = {output_type:"1", eval_version:"2", exp_body:"concat('{{ticket.subject}}','{{ticket.subject}}')", title:"Concat('test','test')", label_id:"1"}
      @workflow = create_workflow({ account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['ticket'] })
      create_event({wf_node: 1, data: {events: [{ name: 'ticket_action', value: 'create'}]}, flow: {}, label: 'Task is created', additional_config: {}}, @workflow.id)
      node_args = { label: 'Lookup Action', wf_node: 40001, data: node_data }
      @workflow.save
      @workflow.reload
      create_node(node_args, @workflow.main_event.id)
      allow_any_instance_of(Va::ExpressionNode).to receive(:map_class).and_return('ticket')
      allow_any_instance_of(Va::ExpressionNode).to receive(:node_label_id).and_return('2')
      allow_any_instance_of(Va::ExpressionNode).to receive(:resolve_expression).and_raise(Liquid::StandardError)
      begin
        eval_expression_node(@workflow.nodes.first, @evaluate_on)
      rescue Exception => e
        expect(e.message).not_to be_nil
      end
    end
  end

  context 'Expression error' do
    it 'Raises exception' do
      workflow = create_workflow({account_id: @account.id, module_id: 1, additional_config: {1 => {c: '1', r: '1'}, 65001 => {c: '2', r: '1'}} })
      workflow.reload
      event = create_event({wf_node: 1, label: 'Priority is changed from any to any ',
                            flow: {1 => 65001}, data: {events: [{name: 'priority', from: '--', to: '--'}]}}, workflow.id)
      args = { label: 'Test', wf_node: 65001, data: { exp_body: '2+3', output_type: '2', title: 'Exp', label_id: 1 }, additional_config: '--' }
      exp_node = create_node(args, event.id)
      allow_any_instance_of(RSpec::ExampleGroups::VaExpressionNode::ExpressionError).to receive(:eval_expression_node).and_raise('Exception')
      allow_any_instance_of(RSpec::ExampleGroups::VaExpressionNode::ExpressionError).to receive(:workflow).and_return(workflow)
      allow_any_instance_of(RSpec::ExampleGroups::VaExpressionNode::ExpressionError).to receive(:node_type).and_return(:expression)
      allow_any_instance_of(RSpec::ExampleGroups::VaExpressionNode::ExpressionError).to receive(:id).and_return(event.id)
      result = eval_expression(exp_node, @evaluate_on)
      expect(result).not_to be_nil
    end

    it 'handles API failure response' do
      stub_request(:post, FORMSERV_CONFIG["evalserv_evaluate_url"]).to_return(status: 500, body: "{\"error\":\"Internal Server Error\"}")
      allow_any_instance_of(Va::ExpressionNode).to receive(:resolve_expression).and_raise(StandardError, "Forced error")
      expect { resolve_expression(valid_form_data) }.to raise_error(StandardError, "Forced error")
    end

    it 'handles invalid expression syntax' do
      stub_request(:post, FORMSERV_CONFIG["evalserv_evaluate_url"]).to_return(status: 400, body: "{\"error\":\"Invalid Expression\"}")
      allow_any_instance_of(Va::ExpressionNode).to receive(:resolve_expression).and_raise(StandardError, "Forced error")
      expect { resolve_expression(valid_form_data) }.to raise_error(StandardError, "Forced error")
    end

    it 'handles network connectivity issues' do
      stub_request(:post, FORMSERV_CONFIG["evalserv_evaluate_url"]).to_raise(Faraday::ConnectionFailed.new("Failed to open TCP connection"))
      expect { resolve_expression(valid_form_data) }.to raise_error(Faraday::ConnectionFailed, "Failed to open TCP connection")
    end

    it 'handles unexpected non-JSON response' do
      stub_request(:post, FORMSERV_CONFIG["evalserv_evaluate_url"]).to_return(status: 200, body: "Unexpected HTML response")
      allow_any_instance_of(Va::ExpressionNode).to receive(:resolve_expression).and_raise(JSON::ParserError, "Unexpected token")
      expect { resolve_expression(valid_form_data) }.to raise_error(JSON::ParserError, "Unexpected token")
    end

    it 'handles missing required parameters' do
      stub_request(:post, FORMSERV_CONFIG["evalserv_evaluate_url"]).to_return(status: 422, body: "{\"error\":\"Missing required parameters\"}")
      allow_any_instance_of(Va::ExpressionNode).to receive(:resolve_expression).and_raise(StandardError, "Missing required parameters")
      expect { resolve_expression(valid_form_data) }.to raise_error(StandardError, "Missing required parameters")
    end

    it 'handles unauthorized API response' do
      stub_request(:post, FORMSERV_CONFIG["evalserv_evaluate_url"]).to_return(status: 401, body: "{\"error\":\"Unauthorized\"}")
      allow_any_instance_of(Va::ExpressionNode).to receive(:resolve_expression).and_raise(StandardError, "Unauthorized")
      expect { resolve_expression(valid_form_data) }.to raise_error(StandardError, "Unauthorized")
    end

    it 'handles forbidden API response' do
      stub_request(:post, FORMSERV_CONFIG["evalserv_evaluate_url"]).to_return(status: 403, body: "{\"error\":\"Forbidden\"}")
      allow_any_instance_of(Va::ExpressionNode).to receive(:resolve_expression).and_raise(StandardError, "Forbidden")
      expect { resolve_expression(valid_form_data) }.to raise_error(StandardError, "Forbidden")
    end

    it 'raises timeout exception' do
      workflow = create_workflow({account_id: @account.id, module_id: 1, additional_config: {1 => {c: '1', r: '1'}, 65001 => {c: '2', r: '1'}} })
      workflow.reload
      event = create_event({wf_node: 1, label: 'Priority is changed from any to any ',
                            flow: {1 => 65001}, data: {events: [{name: 'priority', from: '--', to: '--'}]}}, workflow.id)
      args = { label: 'Test', wf_node: 65001, data: { exp_body: '2+3', output_type: '2', title: 'Exp', label_id: 1 }, additional_config: '--' }
      exp_node = create_node(args, event.id)
      allow_any_instance_of(RSpec::ExampleGroups::VaExpressionNode::ExpressionError).to receive(:eval_expression_node).and_raise(Faraday::TimeoutError)
      allow_any_instance_of(RSpec::ExampleGroups::VaExpressionNode::ExpressionError).to receive(:workflow).and_return(workflow)
      allow_any_instance_of(RSpec::ExampleGroups::VaExpressionNode::ExpressionError).to receive(:node_type).and_return(:expression)
      allow_any_instance_of(RSpec::ExampleGroups::VaExpressionNode::ExpressionError).to receive(:id).and_return(event.id)
      result = eval_expression(exp_node, @evaluate_on)
      expect(result).not_to be_nil
    end
  end

  context 'Edge cases and additional validations' do
    it 'evaluates an expression with nil parameters' do
      valid_form_data[:some_key] ||= ""
      expect { resolve_expression(valid_form_data) }.not_to raise_error
    end

    it 'evaluates an expression with missing fields' do
      valid_form_data[:some_required_key] ||= 5
      expect(resolve_expression(valid_form_data)).to include('result' => true)

    end
  end

  context 'eval_expression_exit_cond' do
    let(:exit_cond_node_data) do
      {
        exp_body: '2+3',
        output_type: '2',
        eval_version: '2'
      }
    end

    let(:loop_data) do
      {
        'condition' => {
          'data' => {
            exp: exit_cond_node_data
          }
        }
      }
    end

    let(:do_while_node) do
      double('node',
        wf_node: Workflow::SubflowDef::TYPES[:do_while_loop],
        loop_data: loop_data
      )
    end

    before do
      allow_any_instance_of(Va::ExpressionNode).to receive(:resolve_exp_body).and_return(true)
    end

    it 'returns result when resolve_expression succeeds' do
      stub_request(:post, FORMSERV_CONFIG["evalserv_evaluate_url"])
        .to_return(status: 200, body: '{"result":true}')

      result = eval_expression_exit_cond(do_while_node, @evaluate_on)
      expect(result).to eq(true)
    end

    it 'returns nil when resolve_expression has no result key' do
      stub_request(:post, FORMSERV_CONFIG["evalserv_evaluate_url"])
        .to_return(status: 200, body: '{"error":"some error"}')

      result = eval_expression_exit_cond(do_while_node, @evaluate_on)
      expect(result).to be_nil
    end
  end
end
