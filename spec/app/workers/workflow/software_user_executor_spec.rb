# frozen_string_literal: true
require 'spec_helper'
require Rails.root.join('spec/app/workers/workflow/shared_examples/base_executor_spec.rb')
require Rails.root.join('components/software/spec/spec_helper.rb')
RSpec.describe Workflow::Scheduled::SoftwareUserExecutor do

  include TicketHelper
  include WorkflowsHelper
  include Workflow::FunctionalDataUtil
  include ScheduledWorkflowHelper
  include Software::ApplicationsTestHelper
  include Software::ApplicationUsersTestHelper
  include UsersTestHelper

  include_examples :BaseExecutor, { module_name: 'applicationuser' }

  setup :activate_authlogic
  module_id = Workflow::WF_MODULES_LIST['applicationuser']
  let(:module_name) { 'applicationuser' }

  before(:each) do
    login_admin
  end

  before_all do
    @account = Account.fetch_by_id(@account.id).make_current
    ActsAsTenant.current_tenant = @account
    @account.workspaces.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID).make_current

    @account.all_workflows.where(module_id: module_id).destroy_all
    @account.features.workflow.create

    app_name = 'Box'
    MemoizeUntil.clear_now_for(:day, :di_software_name_vs_ref_id)
    ref_software = Directory::Software.find_or_create_by(name: app_name)
    @app = create_application(name: app_name, directory_ref_id: ref_software&.id)
    src = create_app_source(app_name)
    @app.sources = [src]
    @app.save!
    @user = add_new_user(@account, { name: 'Support' })
  end

  def entity_args
    {}
  end

  def create_schedule_workflow(workspace_id, module_id, entity_args = {})
    workflow_hash = get_schedule_workflow_applicationuser_hash(workspace_id, entity_args[:application]&.id)
    create_consolidated_workflow(workflow_hash)
  end

  def create_schedule_workflow_with_reader(workspace_id, application_id)
    business_object, local_entity = create_test_bo
    allow(Lego::LegoEntity).to receive(:find).and_return(local_entity)
    allow(Lego::LegoRecord).to receive(:where).and_return(record_stub)
    workflow_hash = get_schedule_workflow_with_reader_appuser_hash(workspace_id, business_object.id, application_id)
    create_consolidated_workflow(workflow_hash)
  end

  context 'Scheduled Workflow functional tests - applicationuser' do
    it 'method - table_name' do
      executor = Workflow::Scheduled::SoftwareUserExecutor.new
      inputs = [1, 2, 3, nil]
      inputs.each do |input|
        expect(executor.send(:table_name, input)).to eq('cmdb_application_users')
      end
    end
    it 'method - feature_enabled?' do
      executor = Workflow::Scheduled::SoftwareUserExecutor.new
      inputs = [[Workflow::WfBase.new, true], [nil, true]]
      inputs.each do |input, expected|
        expect(executor.send(:feature_enabled?, input)).to eq(expected)
      end
    end

    it 'method - evaluate_on_list' do
      executor = Workflow::Scheduled::SoftwareUserExecutor.new
      workflow = create_schedule_workflow(Workspace.current.display_id, Workflow::WF_MODULES_LIST[:applicationuser], entity_args)
      inputs = [[Workspace.current, workflow, 0, 100]]
      inputs.each do |input|
        expect(executor.send(:evaluate_on_list, *input)).to all(be_a(Cmdb::ApplicationUser))
      end
      error_inputs = [[nil, nil, 0, 100]]
      error_inputs.each do |input|
        expect(executor.send(:evaluate_on_list, *input)).to all(be_a(Cmdb::ApplicationUser))
      end
    end
  end

  context 'Scheduled Workflow Behavioral tests - applicationuser' do
    it 'Fields filter' do
      # todo # to be uncommented when wf_event_id is added to cmdb_application_users in schema.rb
      # entity_args = { application: @app, user: @user }
      # entity = create_entity(module_id, entity_args)
      # workflow = create_schedule_workflow(Workspace.current.display_id, module_id, entity_args)
      # executor_class = initialize_executor(module_id)
      # args = { account_id: @account.id, workflow_id: workflow.id }

      # spy_instance = spy('Va::Action')
      # allow_any_instance_of(RuleEngine::Action).to receive(:send_email_to).and_wrap_original do |original, *args|
      #   spy_instance.send_email_to(*args)
      #   original.call(*args)
      # end
      # executor_class.new.perform(args)
      # expect(spy_instance).to have_received(:send_email_to).at_least(:once)
    end
    it 'Invalid workspace' do
      entity_args = { app: @app, user: @user }
      create_entity(module_id, entity_args)
      workflow = create_schedule_workflow(Workspace.current.display_id, module_id, entity_args)
      workflow.workspace_id = nil
      workflow.save!(validate: false)
      executor_class = initialize_executor(module_id)
      args = { account_id: @account.id, workflow_id: workflow.id }

      spy_instance = spy('Va::Action')
      allow_any_instance_of(RuleEngine::Action).to receive(:send_email_to).and_wrap_original do |original, *args|
        spy_instance.send_email_to(*args)
        original.call(*args)
      end
      executor_class.new.perform(args)
      expect(spy_instance).not_to have_received(:send_email_to)
    end
    it 'Invalid workflow' do
      entity_args = { app: @app, user: @user }
      create_entity(module_id, entity_args)
      workflow = create_schedule_workflow(Workspace.current.display_id, module_id, entity_args)
      workflow.main_event.main_cond = nil
      workflow.save!(validate: false)
      executor_class = initialize_executor(module_id)
      args = { account_id: @account.id, workflow_id: workflow.id }

      spy_instance = spy('Va::Action')
      allow_any_instance_of(RuleEngine::Action).to receive(:send_email_to).and_wrap_original do |original, *args|
        spy_instance.send_email_to(*args)
        original.call(*args)
      end
      executor_class.new.perform(args)
      expect(spy_instance).not_to have_received(:send_email_to)
    end
    it 'Reader node should not halt the execution' do
      # todo # to be uncommented when wf_event_id is added to cmdb_application_users in schema.rb
      # entity_args = { application: @app, user: @user }
      # create_entity(module_id, entity_args)
      # workflow = create_schedule_workflow_with_reader(Workspace.current.display_id, @app.id)
      # executor_class = initialize_executor(module_id)
      # args = { account_id: @account.id, workflow_id: workflow.id }

      # spy_instance = spy('Va::Action')
      # allow_any_instance_of(RuleEngine::Action).to receive(:send_email_to).and_wrap_original do |original, *args|
      #   spy_instance.send_email_to(*args)
      #   original.call(*args)
      # end
      # executor_class.new.perform(args)
      # expect(spy_instance).to have_received(:send_email_to).at_least(:once)
    end
  end
end
