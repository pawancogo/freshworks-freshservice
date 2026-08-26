# frozen_string_literal: true
require 'spec_helper'

describe Workflow::SeedOrchWfWorker do
  include Workflow::OrchestrationData
  include WorkspaceHelper
  include WorkspacesHelper
  before_all do
    @wf_position = 0
    @app_name = ''
    Erm::Migrate::CloudDiscoveryPhase2.execute!
  end

  before(:each) do
    allow_any_instance_of(Workflow::WorkflowEvent).to receive(:workflow_activate_dependencies).and_return(true)
    @app_name = nil
    @cleanup = true
  end

  after(:each) do
    cleanup_orch_items
    cleanup_cloud_items
  end

  def cleanup_orch_items
    return unless Workflow::OrchestrationData::ORCH_APPS_MAP[@app_name].present? && @cleanup
    get_seeded_catalog_item.delete_all
    get_seeded_workflow.delete_all
  end

  def cleanup_cloud_items
    return unless Workflow::OrchestrationData::CLOUD_APPS_MAP[@app_name].present? && @cleanup
    get_seeded_cloud_catalog_item.delete_all
    get_seeded_cloud_workflow.delete_all
  end

  def data_ids
    @data_ids ||= {}
  end

  def get_seedable_catalog_item
    items = service_items[Workflow::OrchestrationData::ORCH_APPS_MAP[@app_name]]
    seedable_catalog_item = items.class.eql?(Hash) ? [items[:name]] : items.map { |x| x[:name] }
    seedable_catalog_item
  end

  def get_seedable_cloud_catalog_item
    items = service_items[Workflow::OrchestrationData::CLOUD_APPS_MAP[@app_name]]
    seedable_catalog_item = items.class.eql?(Hash) ? [items[:name]] : items.map { |x| x[:name] }
    seedable_catalog_item
  end

  def get_seeded_catalog_item
    @account.catalog_items.where('name in (?)', get_seedable_catalog_item)
  end

  def get_seeded_cloud_catalog_item
    @account.catalog_items.where('name in (?)', get_seedable_cloud_catalog_item)
  end

  def get_seedable_workflow
    workflows[Workflow::OrchestrationData::ORCH_APPS_MAP[@app_name]].map { |x| x[:name] }
  end

  def get_seedable_cloud_workflow
    workflows[Workflow::OrchestrationData::CLOUD_APPS_MAP[@app_name]].map { |x| x[:name] }
  end

  def get_seeded_workflow
    @account.workflows.where('name in (?)', get_seedable_workflow)
  end

  def get_seeded_cloud_workflow
    @account.workflows.where('name in (?)', get_seedable_cloud_workflow)
  end

  it 'should seed default sample items for AWS EC2 Orch app' do
    @app_name = 'aws_ec2_-_orch'
    Sidekiq::Testing.inline! { Workflow::SeedOrchWfWorker.perform_async({app_name: @app_name, config:{}}) }
    expect(get_seedable_catalog_item.size).to be_eql(get_seeded_catalog_item.size)
    expect(get_seedable_workflow.size).to be_eql(get_seeded_workflow.size)
  end

  it 'should seed default sample items for Azure Cloud Orch app' do
    @app_name = 'azure_cloud_-_orch'
    Sidekiq::Testing.inline! { Workflow::SeedOrchWfWorker.perform_async( {app_name: @app_name, config:{} }) }
    expect(get_seedable_catalog_item.size).to be_eql(get_seeded_catalog_item.size)
    expect(get_seedable_workflow.size).to be_eql(get_seeded_workflow.size)
  end

  it 'should not seed catalog item if workflow item exists' do
    @app_name = 'aws_ec2_-_orch'
    Sidekiq::Testing.inline! { Workflow::SeedOrchWfWorker.perform_async({app_name: @app_name, config:{}}) }
    get_seeded_catalog_item[0].delete
    Sidekiq::Testing.inline! { Workflow::SeedOrchWfWorker.perform_async({app_name: @app_name, config:{}}) }
    expect(get_seedable_catalog_item.size).to be > get_seeded_catalog_item.size
  end

  it 'should not seed workflow if catalog item exists' do
    @app_name = 'aws_ec2_-_orch'
    Sidekiq::Testing.inline! { Workflow::SeedOrchWfWorker.perform_async({app_name: @app_name, config:{}}) }
    get_seeded_workflow[0].delete
    Sidekiq::Testing.inline! { Workflow::SeedOrchWfWorker.perform_async({app_name: @app_name, config:{}}) }
    expect(get_seedable_workflow.size).to be > get_seeded_workflow.size
  end

  it 'should seed catalog and workflow items for enablement of take action' do
    @app_name = 'aws_cloud_discovery'
    @account.reload.enable_itam_deprecated_cloud_actions!
    Sidekiq::Testing.inline! { Workflow::SeedOrchWfWorker.perform_async({ app_name: @app_name, config: {} }) }
    expect(get_seedable_cloud_catalog_item.size).to be_eql(get_seeded_cloud_catalog_item.size)
    expect(get_seedable_cloud_workflow.size).to be_eql(get_seeded_cloud_workflow.size)
  end

  it 'should seed catalog and workflow items for enablement of take action for ESM account' do
    @account.reload.enable_itam_deprecated_cloud_actions!
    allow_any_instance_of(User).to(receive(:user_workspaces_exclude_global).and_return([]))
    @primary_ws = Workspace.primary_workspace
    allow_any_instance_of(Workspace).to receive(:current).and_return(@primary_ws)
    @app_name = 'aws_cloud_discovery'
    Sidekiq::Testing.inline! { Workflow::SeedOrchWfWorker.perform_async({ app_name: @app_name, config: {} }) }
    expect(get_seedable_cloud_catalog_item.size).to be_eql(get_seeded_cloud_catalog_item.size)
    expect(get_seedable_cloud_workflow.size).to be_eql(get_seeded_cloud_workflow.size)
  end

  it 'should seed catalog and workflow items for enablement of take action with existing agent group FS Cloud Agent' do
    @app_name = 'aws_cloud_discovery'
    @account.reload.enable_itam_deprecated_cloud_actions!
    @primary_ws = Workspace.primary_workspace
    cloud_agents_group_params = { name: 'FS Cloud Agent', agent_groups_attributes: [], workspace_id: 2 }
    Group.create!(cloud_agents_group_params)
    allow_any_instance_of(Workspace).to receive(:current).and_return(@primary_ws)
    Sidekiq::Testing.inline! { Workflow::SeedOrchWfWorker.perform_async({ app_name: @app_name, config: {} }) }
    expect(get_seedable_cloud_catalog_item.size).to be_eql(get_seeded_cloud_catalog_item.size)
    expect(get_seedable_cloud_workflow.size).to be_eql(get_seeded_cloud_workflow.size)
  end

  it 'should seed catalog items without any agents in agent group' do
    @app_name = 'aws_cloud_discovery'
    @account.reload.enable_itam_deprecated_cloud_actions!
    allow(Workspace.current).to receive(:users).and_return([])
    allow(Account.current).to receive(:users).and_return([])
    Sidekiq::Testing.inline! { Workflow::SeedOrchWfWorker.perform_async({ app_name: @app_name, config: {} }) }
    expect(get_seedable_cloud_catalog_item.size).to be_eql(get_seeded_cloud_catalog_item.size)
    expect(get_seedable_cloud_workflow.size).to be_eql(get_seeded_cloud_workflow.size)
  end
end
