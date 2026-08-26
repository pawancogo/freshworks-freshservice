# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Expression Node Comprehensive Execution', type: :worker do
  include TicketHelper
  include WorkflowsHelper
  include AgentHelper
  include WorkspaceHelper
  include UsersHelper

  setup :activate_authlogic

  before_all do
    @account ||= create_test_account
    @account.make_current
    ActsAsTenant.current_tenant = @account
    @workspace = Workspace.primary_workspace
    @workspace.make_current

    @user = add_new_user(@account, name: 'Mark')
    @agent = User.find_by(email: 'sample@freshservice.com')
    @performer = @account.system_user_from_cache
    S3Helper.enable_s3_stubs
    @account.tags.create!(name: 'India', tag_uses_count: 1)
  end

  before do
    @user.make_current
    allow(Account).to receive(:current).and_return(@account)
    allow(@account).to receive(:er_subflows?).and_return(true)
    allow(@account).to receive(:er_wf_execution_job_id?).and_return(true)
    allow(@account).to receive(:wf_seamless_exe?).and_return(true)
    allow(@account).to receive(:workflow_feature_enabled?).and_return(true)
    allow(@account).to receive(:priority_matrix_enabled?).and_return(false)
  end

  after(:each) do
    RequestStore.clear!
    Thread.current[:scenario_action_log] = nil
  end

  describe 'Expression Node' do
    context 'POSITIVE: Number Expression' do
      it 'evaluates simple arithmetic expression and stores result' do
        workflow = Workflow::WfBase.find_by(name: '[TEST] Expression workflow with placeholders')
        workflow.update!(status: Workflow::STATES[:active])
        captured_body = {}
        allow_any_instance_of(ActsAs::Form::EvalservHttpMethods).to receive(:evalserv_post_method).and_wrap_original do |_, _, body|
          captured_body = body
          OpenStruct.new(status: 200, body: '{"result":"Ticket #Number Expression Test"}')
        end
        ticket = Sidekiq::Testing.inline! do
          create_ticket(
            priority: 1,
            subject: 'Number Expression Test',
            description: 'Testing number expression'
          )
        end
        ticket.reload
        expect(captured_body[:operand_values]).to eq( {'ticket.subject' => ticket.subject})
        expect(ticket.tags.first.name).to eq('Ticket #Number Expression Test')
      end
    end

    context 'Negative: Expression' do
      it 'evaluates simple arithmetic expression and stores result - Invalid error thrown' do
        workflow = Workflow::WfBase.find_by(name: '[TEST] Expression workflow with placeholders')
        workflow.update!(status: Workflow::STATES[:active])
        stub_request(:post, FORMSERV_CONFIG['evalserv_evaluate_url'])
          .to_return(status: 400, body: { error: 'Invalid Syntax' }.to_json)
        ticket = Sidekiq::Testing.inline! do
          create_ticket(
            priority: 1,
            subject: 'Number Expression Test',
            description: 'Testing number expression'
          )
        end
        ticket.reload
        expect(ticket.tags.count).to eq(0)
      end

      it 'Faraday timeout error thrown' do
        workflow = Workflow::WfBase.find_by(name: '[TEST] Expression workflow with placeholders')
        workflow.update!(status: Workflow::STATES[:active])
        stub_request(:post, FORMSERV_CONFIG['evalserv_evaluate_url']).to_raise(Faraday::ConnectionFailed.new('Failed to open TCP connection'))
        ticket = Sidekiq::Testing.inline! do
          create_ticket(
            priority: 1,
            subject: 'Number Expression Test',
            description: 'Testing number expression'
          )
        end
        ticket.reload
        expect(ticket.tags.count).to eq(0)
      end
    end

    context 'Condition with Expression' do
      it 'uses expression in condition node for branching' do
        workflow = Workflow::WfBase.find_by(name: '[TEST] Expression condition')
        workflow.update!(status: Workflow::STATES[:active])
        captured_body = {}
        allow_any_instance_of(ActsAs::Form::EvalservHttpMethods).to receive(:evalserv_post_method).and_wrap_original do |_, _, body|
          captured_body.merge!(body)
          OpenStruct.new(status: 200, body: '{"result": true}')
        end
        ticket = Sidekiq::Testing.inline! do
          create_ticket(priority: 1, subject: 'Number Expression Test')
        end
        ticket.reload
        expect(captured_body[:operand_values]).to eq( {'ticket.priority' => 'Medium'})
        expect(ticket.priority).to eq(3)
      end

      it 'uses expression in condition node for branching - when condition is false' do
        workflow = Workflow::WfBase.find_by(name: '[TEST] Expression condition')
        workflow.update!(status: Workflow::STATES[:active])
        captured_body = {}
        allow_any_instance_of(ActsAs::Form::EvalservHttpMethods).to receive(:evalserv_post_method).and_wrap_original do |_, _, body|
          captured_body.merge!(body)
          OpenStruct.new(status: 200, body: '{"result": false}')
        end
        ticket = Sidekiq::Testing.inline! do
          create_ticket(priority: 1, subject: 'Number Expression Test')
        end
        ticket.reload
        expect(captured_body[:operand_values]).to eq( {'ticket.priority' => 'Medium'})
        expect(ticket.priority).to eq(2)
      end
    end
  end

  describe 'Parser Node' do
    context 'Parse data from ticket field Invalid Data' do
      it 'evaluates simple arithmetic expression and stores result' do
        workflow = Workflow::WfBase.find_by(name: '[TEST] Set parser data to action')
        workflow.update!(status: Workflow::STATES[:active])
        ticket = Sidekiq::Testing.inline! do
          create_ticket(
            priority: 1,
            subject: 'Number Expression Test',
            description: 'Testing number expression',
            responder_id: @agent.id
          )
        end
        ticket.reload
        expect(ticket.description).to eq('')
      end
    end
  end
end
