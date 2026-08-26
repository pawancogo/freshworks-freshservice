# frozen_string_literal: true
require 'spec_helper'

RSpec.describe InstanceManagement::DeleteWorkspaceConfigurations, type: :worker, instance_management: true do
  it 'should validate if workspace api_name and display_id are present' do
    wkr = InstanceManagement::DeleteWorkspaceConfigurations.new

    expect(::Utils::TaggedLogger).to receive(:info)
    wkr.perform({})
  end

  it 'should validate if the api_name and display_id belong to the same workspace' do
    wkr = InstanceManagement::DeleteWorkspaceConfigurations.new
    pws = @account.workspaces.find_by(display_id: Workspace.primary_workspace_display_id)

    expect(::Utils::TaggedLogger).to receive(:info).with(anything, 'DeleteWorkspaceConfigurations', 'RemoveConfig', 'Exception', {nrel: 1})
    expect(::Utils::TaggedLogger).to receive(:info).with(anything, 'DeleteWorkspaceConfigurations', 'RemoveConfig', 'Exception')
    wkr.perform({ws_api_name: pws.api_name, ws_display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID})
  end

  it 'should handle exceptions while updating workspace api_name' do
    wkr = InstanceManagement::DeleteWorkspaceConfigurations.new
    pws = @account.workspaces.find_by(display_id: Workspace.primary_workspace_display_id)

    allow_any_instance_of(Workspace).to receive(:configurations).and_return(InstanceManagement::InstanceConfiguration.none)
    allow(wkr).to receive(:fetch_workspace).and_return(pws)
    allow(pws).to receive(:update_columns).with(api_name: nil).and_raise(StandardError)

    expect(::Utils::TaggedLogger).to receive(:info).with(anything, 'DeleteWorkspaceConfigurations', 'RemoveConfig', 'Exception', 'NullifyApiName', {nrel: 1})
    expect(::Utils::TaggedLogger).to receive(:info).with(anything, 'DeleteWorkspaceConfigurations', 'RemoveConfig', 'Exception', 'NullifyApiName')
    wkr.perform({ws_api_name: pws.api_name, ws_display_id: Workspace.primary_workspace_display_id})
  end

  it 'should delete workspace configurations and configuration dependencies' do
    tbd = []
    wkr = InstanceManagement::DeleteWorkspaceConfigurations.new
    pws = @account.workspaces.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
    pws.entity_api_name.blank? &&
      (pws.safe_send(:set_api_name) || 1) &&
      (pws.save(validate: false) || 1) &&
      (pws = @account.workspaces.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID))
    ca1 = create_instance_config(pws)
    tbd << ca1
    cb1 = create_instance_config(pws)
    tbd << cb1
    cc1 = create_instance_config(pws)
    tbd << cc1
    dep1 = create_instance_config_dependency(ca1, cb1)
    tbd << dep1
    dep2 = create_instance_config_dependency_on(cc1)
    tbd << dep2

    @account = Account.find(@account.id).make_current
    pws = @account.workspaces.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
    wkr.safe_send(:delete_confs, pws)

    @account = Account.find(@account.id).make_current
    expect(@account.instance_configurations.where(id: [ca1.id, cb1.id, cc1.id]).count).to eq(0)
    expect(@account.instance_configuration_dependencies.where(id: [dep1.id, dep2.id]).count).to eq(0)

    ca2 = create_instance_config(pws)
    tbd << ca2
    cb2 = create_instance_config(pws)
    tbd << cb2
    dep2 = create_instance_config_dependency(ca2, cb2)
    tbd << dep2
    allow(InstanceManagement::Utils).to receive(:retry_on_deadlock_timeout).and_raise(StandardError)

    expect(::Utils::TaggedLogger).to receive(:info).at_least(2).times

    pws = @account.workspaces.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
    wkr.safe_send(:delete_confs, pws)
  ensure
    tbd.select { |i| !i.id }.each { |i| i.try(:delete) }
  end

  it 'should delete workspace config sets and config set items' do
    tbd = []
    obj = Object.new.extend(FreshdeskCore::WorkspaceDestroy)
    pws = @account.workspaces.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
    pws.entity_api_name.blank? &&
      (pws.safe_send(:set_api_name) || 1) &&
      (pws.save(validate: false) || 1) &&
      (pws = @account.workspaces.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID))
    cs1 = create_config_set(pws)
    tbd << cs1
    csi1 = create_config_set_item(pws, cs1)
    tbd << csi1
    allow_any_instance_of(Workspace).to receive(:current).and_return(pws)

    @account = Account.find(@account.id).make_current
    obj.safe_send(:delete_workspace_config_sets)

    @account = Account.find(@account.id).make_current
    expect(@account.config_sets.find_by(id: cs1.id)).to be_blank
    expect(@account.config_set_items.find_by(id: csi1.id)).to be_blank

    cs2 = create_config_set(pws)
    tbd << cs2
    csi2 = create_config_set_item(pws, cs2)
    tbd << csi2
    allow(InstanceManagement::Utils).to receive(:retry_on_deadlock_timeout).and_raise(StandardError)

    expect(::Utils::TaggedLogger).to receive(:info).at_least(2).times

    @account = Account.find(@account.id).make_current
    obj.safe_send(:delete_workspace_config_sets)
  ensure
    tbd.select { |i| !i.id }.each { |i| i.try(:delete) }
  end

  it 'should retry queries on deadlock errros' do
    expect(::Utils::TaggedLogger).to receive(:info).at_least(3).times

    expect do
      InstanceManagement::Utils.retry_on_deadlock_timeout do
        raise 'deadlock occured'
      end
    end.to raise_error

    expect do
      InstanceManagement::Utils.retry_on_deadlock_timeout
    end.to raise_error
  end

  it 'skip populating instance configuration when RequestStore context is set' do
    ::Utils::TaggedLogger.info(Faker::Lorem.characters(number: 100), nrel: 1, sout: 1, sdt: 1)
    ::Utils::TaggedLogger.info(Faker::Lorem.characters(number: 100), nrel: 1)
    expect(::Utils::TaggedLogger).to receive(:info).with(anything, 'RemoveConfig')
    RequestStore.store[:skip_inst_config_action] = true
    @account.ticket_fields.first.send(:populate_configuration)
  ensure
    RequestStore.store[:skip_inst_config_action] = nil
  end

  def create_instance_config(workspace)
    c = InstanceManagement::InstanceConfiguration.new
    c.account_id = @account.id
    c.workspace_api_name = workspace.entity_api_name
    c.entity_id = Faker::Number.number(digits: 5).to_i
    c.entity_api_name = Faker::Lorem.characters(number: 20)
    c.entity_type = Faker::Lorem.characters(number: 20)
    c.module_type = Faker::Lorem.characters(number: 20)
    c.title = Faker::Lorem.characters(number: 20)
    c.visible = 1
    c.save(validate: false)
    c
  end

  def create_instance_config_dependency(con1, con2)
    dep = InstanceManagement::InstanceConfigurationDependency.new
    dep.account_id = @account.id
    dep.configuration_id = con1.id
    dep.dependent_configuration_id = con2.id
    dep.save(validate: false)
    dep
  end

  def create_instance_config_dependency_on(con1)
    dep = InstanceManagement::InstanceConfigurationDependency.new
    dep.account_id = @account.id
    dep.configuration_id = Faker::Number.number(digits: 5).to_i
    dep.dependent_configuration_id = con1.id
    dep.save(validate: false)
    dep
  end

  def create_config_set(workspace)
    cs = InstanceManagement::ConfigSet.new
    cs.name = Faker::Lorem.characters(number: 10)
    cs.operation_type = :export_set
    cs.operation_context = :clone_account
    cs.source_instance_id = @account.id
    cs.target_account_id = @account.id
    cs.target_instance_id = @account.id
    cs.workspace_id = workspace.display_id
    def cs.validate_cloned_instance; end
    def cs.validate_target_account_acl; end
    def cs.initialize_export_set; end
    cs.save!
    cs
  end

  def create_config_set_item(workspace, config_set)
    c = InstanceManagement::ConfigSetItem.new
    c.account_id = @account.id
    c.workspace_api_name = workspace.api_name
    c.config_set_id = config_set.id
    c.entity_api_name = Faker::Lorem.characters(number: 20)
    c.module_type = 'UserConfiguration'
    c.title = Faker::Lorem.characters(number: 10)
    c.save(validate: false)
    c
  end
end
