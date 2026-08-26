# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Workflow Seeding Integration', type: :worker do
  setup :activate_authlogic

  include WorkflowsHelper
  include AccountHelper
  include UsersHelper
  include TicketHelper
  include LegoBusinessObjectHelper
  include LegoRecordStoreHelper
  before_all do
    @account ||= create_test_account
    @account.make_current
    ActsAsTenant.current_tenant = @account
    @workspace = Workspace.primary_workspace
    @workspace.make_current
    S3Helper.enable_s3_stubs

    @user = add_new_user(@account, name: 'Mark')
    @head_user = add_new_user(@account, name: 'Sebastian')
    @agent = User.find_by(email: 'sample@freshservice.com')
    account.agent_groups.first.update!(group_id: 3)
    @department = Itil::Department.find_by(api_name: 'development')
    @department.update!(head_id: @head_user.id, workspace_id: 2)
    @second_agent = add_agent(@account, name: 'Dharma Priya', email: Faker::Internet.email, active: 1, role: 1, agent: 1, role_ids: [@account.roles.find_by(name: SpecConstants::ACCOUNT_ADMIN).id.to_s], ticket_permission: 1)
    @performer = @account.system_user_from_cache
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
    allow(@account).to receive(:approvals_writes_to_service?).and_return(true)
  end

  after(:each) do
    RequestStore.clear!
    Thread.current[:scenario_action_log].clear
  end

  describe 'Basic Field checks' do
    context 'Set Basic Fields - priority, group, status, impact and urgency(Direct assignment)' do
      it 'updates all basic fields correctly' do
        workflow = find_workflow_by_name('[TEST] Basic Field Set')
        workflow.update!(status: Workflow::STATES[:active])

        ticket = create_ticket_with_workflow(
          priority: 1,
          subject: 'System down',
          requester_id: @user.id,
          responder_id: @second_agent.id
        )

        ticket.reload
        expect(ticket.priority).to eq(4)
        expect(ticket.urgency).to eq(3)
        expect(ticket.source).to eq(3)
        expect(ticket.impact).to eq(3)
        expect(ticket.department.name).to eq('Finance')
        expect(ticket.group.id).to eq(3)
        expect(ticket.responder.name).to eq(@agent.name)
      end
    end

    context 'Negative group and responder cases' do
      it 'delete the group and responder and remove tag' do
        workflow = find_workflow_by_name('[TEST] Basic Field Set')
        workflow.update!(status: Workflow::STATES[:active])
        Group.find(3).destroy!
        @agent.destroy!
        ticket = create_ticket_with_workflow(
          priority: 1,
          subject: 'System down',
          requester_id: @user.id,
          responder_id: @second_agent.id
        )

        ticket.reload
        expect(ticket.group).to eq(nil)
        expect(ticket.responder.name).to eq(@second_agent.name)
        expect(Thread.current[:scenario_action_log]).to  include(a_string_including('Unable to set the group, consider updating this scenario if the group has been deleted recently'))
        expect(Thread.current[:scenario_action_log]).to  include(a_string_including('Unable to set the agent, consider updating this scenario if the agent has been deleted recently'))
      end

      it 'Wrong group assignment and responder' do
        workflow = find_workflow_by_name('[TEST] Handle nil action types')
        workflow.update!(status: Workflow::STATES[:active])
        group = Group.find(3)
        ticket = create_ticket_with_workflow({
          priority: 1,
          subject: 'System down',
          group_id: '3',
          requester_id: @user.id,
          responder_id: @second_agent.id
        },
          group
        )

        ticket.reload
        expect(ticket.tags.first.name).to eq(ticket.subject)
        expect(ticket.group).to eq(nil)
        expect(ticket.responder).to eq(nil)
        expect(ticket.workspace_id).to eq(2)
      end
    end

    context 'Share ticket and watchers' do
      it 'Share ticket and watchers with custom field' do
        workflow = find_workflow_by_name('[TEST] Set watchers and ticket share')
        workflow.update!(status: Workflow::STATES[:active])
        create_ticket_lookup_field(
          data_source: 2,
          field_alias: 'agents'
        )
        @reporting_manager = add_new_user(@account, name: 'Sheela')
        @user.update!(reporting_manager_id: @reporting_manager.id)
        ticket = create_ticket_with_workflow(
          priority: 1,
          subject: 'System down',
          department_id: @department.id,
          requester_id: @user.id)
        ticket = Helpdesk::Ticket.find(ticket.id)
        expect(ticket.subscriptions.first.user_id).to eq(@agent.id)
        expect(ticket.sharer_subscriptions.pluck(:user_id)).to match_array([1, @head_user.id, @reporting_manager.id])
      end
    end

    context 'Send Emails' do
      it 'Send Email to agent, groups and requester' do
        captured_args = {}
        workflow = find_workflow_by_name('[TEST] Send emails')
        workflow.update!(status: Workflow::STATES[:active])
        expect_any_instance_of(Workflow::ContextManagers::Base).to receive(:collect_action_changes_data).and_wrap_original do |original_method, *args|
          captured_args[:action_changes] = args[3]
          original_method.call(*args)
        end
        create_ticket_with_workflow(
          priority: 1,
          subject: 'System down',
          department_id: @department.id,
          requester_id: @user.id,
          responder_id: @second_agent.id)
        mail_check = captured_args[:action_changes][:send_email_to].first
        expect(mail_check[:users].first).to include(name: @head_user.name)
        mail_check_requester = captured_args[:action_changes][:send_email_to_requester].first
        expect(mail_check_requester).to include(name: @user.name)
        mail_check_agent = captured_args[:action_changes][:send_email_to_agent].first
        expect(mail_check_agent).to include(name: @second_agent.name)
        expect(captured_args[:action_changes][:add_a_cc]).to include('dpriya@freshworks.com')
      end
    end
  end

  describe 'Custom Object Assignment' do
    before(:each) do
      @lego_store = LegoRecordStore.new
      @business_object = populate_locations_bo(
        records: [
          { location_id: 1, name: 'New York HQ', city: 'New York', priority_level: 'high', region: 'East' },
          { location_id: 2, name: 'Austin Branch', city: 'Austin', priority_level: 'normal', region: 'Central' },
          { location_id: 3, name: 'SF Data Center', city: 'San Francisco', priority_level: 'high', region: 'West' }
        ],
        title: 'Locations'
      )
    end
    context 'when high priority location ticket is created' do
      it 'fetches location from LegoRecordStore and sets high priority' do
        workflow = find_workflow_by_name('[TEST] Location Priority Check with Reader')
        workflow.update!(status: Workflow::STATES[:active])
        reader_node = workflow.nodes.find_by(wf_node: 60001)
        reader_node.data[:evaluate_on] = @business_object.id
        reader_node.save!
        setup_lego_stubs(@lego_store)
        ticket = create_ticket_with_workflow(
          subject: 'Issue at NYC office'
        )
        expect(ticket.reload.priority).to eq(3)
        expect(ticket.description).to include('Auto-assigned HIGH priority')
        expect(ticket.description).to include('New York HQ')
        expect(ticket.description).to include('New York')
      end
    end
  end

  private

  def find_workflow_by_name(name)
    workflow = Workflow::WfBase.find_by(name: name)
    raise "Workflow not found: #{name}" unless workflow
    workflow
  end

  def create_ticket_with_workflow(attributes = {}, group = nil)
    Sidekiq::Testing.inline! do
      create_ticket(attributes, group)
    end
  end
end
