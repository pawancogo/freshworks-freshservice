# frozen_string_literal: true

require 'spec_helper'
require './components/ams/spec/helpers/ams/configs_helper'

describe FreshdeskCore::WorkspaceDestroy do
  include Ams::ConfigsHelper
  include FreshdeskCore::WorkspaceDestroy
  include Itil::RequesterGroupHelper
  include Cmdb::CmdbTestHelper
  include Itil::ItilModuleHelper
  include WorkspaceTestHelper

  it 'return early when blank' do
    instance = Class.new.include(FreshdeskCore::WorkspaceDestroy).new
    expect(Workspace).to receive(:current).and_return(nil)
    expect(instance).not_to receive(:remove_ws_ams_data)
    instance.destroy_workspace
  end

  it 'remove_ws_ams_data' do
    instance = Class.new.include(FreshdeskCore::WorkspaceDestroy).new
    allow(Config).to receive(:alert_management).and_return(true)
    expect(Ams::WorkspaceWorker).to receive(:enqueue)
    instance.remove_ws_ams_data
  end

  it 'purge_ws_communications_s3_data' do
    instance = Class.new.include(FreshdeskCore::WorkspaceDestroy).new
    allow_any_instance_of(Workspace).to receive(:communications).and_return([double(Communication::CommunicationMessage)])
    expect(Communication::DeleteWsCommunicationsWorker).to receive(:enqueue)
    instance.purge_ws_communications_s3_data
  end

  it 'should not delete the workspace' do
    @workspace = @account.workspaces.create({ name: 'Test workspace', account_id: @account.id, state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:hr]})
    Workspace.reset_current
    @workspace.make_current
    workspace_display = @workspace.display_id + 1
    sla_policy = FactoryBot.build(:sla_policies, name: Faker::Lorem.characters(number: 30), description: Faker::Lorem.paragraph, account_id: @account.id, workspace_id: workspace_display)
    sla_policy.save(validate: false)
    sla_policy_id = sla_policy.id
    destroy_workspace
    expect { @account.sla_policies.find(sla_policy_id) }.not_to raise_error(ActiveRecord::RecordNotFound)
    sla_policy.destroy!
    @workspace.destroy!
  end

  it 'should delete the archived Workspaces - without ams' do
    @workspace = @account.workspaces.create({ name: 'Test workspace', account_id: @account.id, state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:hr]})
    @workspace.make_current
    Config.destroy_alert_management!
    sla_policy = FactoryBot.build(:sla_policies, name: Faker::Lorem.characters(number: 30), description: Faker::Lorem.paragraph, account_id: @account.id, workspace_id: @workspace.display_id)
    sla_policy.save(validate: false)
    sla_policy_id = sla_policy.id
    destroy_workspace
    expect { @account.sla_policies.find(sla_policy_id) }.to raise_error(ActiveRecord::RecordNotFound)
  end

  it 'should not delete the email config for primary workspace' do
    @workspace = @account.workspaces.create({ name: 'Primary workspace', account_id: @account.id, state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:hr] })
    @workspace.make_current
    create_primary_email_config if @account.primary_email_config.blank?
    destroy_workspace
    expect(@account.primary_email_config.present?).to be_eql(true)
    @workspace.destroy!
  end

  # it 'should delete the archived Workspaces - with ams' do
  #   @workspace = @account.workspaces.create({ name: 'Test workspace', account_id: @account.id, state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:hr]})
  #   @workspace.make_current
  #   save_alert_config unless Config.alert_management(@workspace)
  #   sla_policy = FactoryBot.build(:sla_policies, name: Faker::Lorem.characters(number: 30), description: Faker::Lorem.paragraph, account_id: @account.id, workspace_id: @workspace.display_id)
  #   sla_policy.save(validate: false)
  #   sla_policy_id = sla_policy.id
  #   batch_size = FreshdeskCore::WorkspaceDestroy::BATCH_SIZE
  #   cut_off = FreshdeskCore::WorkspaceDestroy::REC_DELETION_CUTOFF
  #   FreshdeskCore::WorkspaceDestroy::BATCH_SIZE = 1
  #   FreshdeskCore::WorkspaceDestroy::REC_DELETION_CUTOFF = 1
  #   destroy_workspace
  #   expect { @account.sla_policies.find(sla_policy_id) }.to raise_error(ActiveRecord::RecordNotFound)
  #   expect(::Config.alert_management(@workspace)).not_to be_nil
  #   FreshdeskCore::WorkspaceDestroy::BATCH_SIZE = batch_size
  #   FreshdeskCore::WorkspaceDestroy::REC_DELETION_CUTOFF = cut_off
  # end

  context 'communications' do

    it 'should not enqueue DeleteWsCommunicationsWorker if the communications count is zero' do
      workspace = @account.workspaces.create({ name: 'Test workspace', account_id: @account.id, state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:hr]})
      workspace.make_current
      expect(SidekiqWorker).not_to receive(:enqueue).with(Communication::DeleteWsCommunicationsWorker, { workspace_id: workspace.display_id })
      destroy_workspace
      workspace.destroy
    end
  end

  describe 'post incident reports' do
    context 'when post_incident_reports count is non-zero' do
      before do
        allow(CloudAdapter::Storage).to receive(:read)
        allow(CloudAdapter::Storage).to receive(:store)
        allow(CloudAdapter::Storage).to receive(:delete)
      end

    end

    context 'when post_incident_reports count is zero' do

      it 'should not enqueue DeleteWsPostIncidentReportsWorker' do
        workspace = @account.workspaces.create({ name: 'Test workspace', account_id: @account.id, state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:hr]})
        workspace.make_current
        expect(SidekiqWorker).not_to receive(:enqueue).with(Ticket::PostIncidentReport::DeleteWsWorker, { workspace_id: workspace.display_id })
        destroy_workspace
        workspace.destroy
      end
    end
  end

  describe 'When account mode is MSP', account_mode: :msp do
    let(:workspace) { create_workspace(state: Workspace::WORKSPACE_STATE[:active], primary: true) }
    let(:requester) { add_new_user(@account, {workspace_id: workspace.display_id}) }
    let(:requester_group) { create_requester_group(@account, workspace_id: workspace_id) }
    let(:location) { create_location(workspace_id: workspace_id) }
    let(:department) { create_itil_department(account_id: @account.id, workspace_id: workspace_id) }
    let(:workspace_id) { Workspace.current.display_id }

    before(:each) do
      workspace.make_current
    end

    context 'when the workspace is deleted' do
      it 'removes the requester group' do
        requester_group
        expect(@account.requester_groups.find_by(id: requester_group.id, workspace_id: workspace_id)).to eq(requester_group)
        Workspace.current.update(state: Workspace::WORKSPACE_STATE[:archived])
        destroy_workspace
        expect(@account.requester_groups.find_by(id: requester_group.id, workspace_id: workspace_id)).to be_nil
      end

      it 'removes the location' do
        location
        expect(@account.cmdb_locations.find_by(id: location.id, workspace_id: workspace_id)).to eq(location)
        Workspace.current.update(state: Workspace::WORKSPACE_STATE[:archived])
        destroy_workspace
        expect(@account.cmdb_locations.find_by(id: location.id, workspace_id: workspace_id)).to be_nil
      end

      it 'removes the department' do
        department
        expect(@account.departments.find_by(id: department.id, workspace_id: workspace_id)).to eq(department)
        Workspace.current.update(state: Workspace::WORKSPACE_STATE[:archived])
        destroy_workspace
        expect(@account.departments.find_by(id: department.id, workspace_id: workspace_id)).to be_nil
      end
    end

    context 'when deleting all exclusive associations' do
      let(:new_workspace) { create_workspace(state: Workspace::WORKSPACE_STATE[:active], primary: true) }

      before(:each) do
        requester
        workspace.make_current
      end

      context 'when user does not have access to any other workspace' do
        it 'removes the user along with workspace user associations' do
          expect(workspace.workspace_users.find_by(user_id: requester.id)).to be_present
          expect(@account.users.find_by(id: requester.id)).to be_present
          Workspace.current.update(state: Workspace::WORKSPACE_STATE[:archived])
          destroy_workspace
          expect(workspace.workspace_users.find_by(user_id: requester.id)).to be_nil
          expect(@account.users.find_by(id: requester.id)).to be_nil
        end
      end

      context 'when user has access to other workspaces' do
        before do
          new_workspace
          new_workspace.workspace_users.create(user_id: requester.id)
        end

        it 'removes only the workspace user association' do
          expect(workspace.workspace_users.find_by(user_id: requester.id)).to be_present
          expect(new_workspace.workspace_users.find_by(user_id: requester.id)).to be_present
          expect(@account.users.find_by(id: requester.id)).to be_present
          Workspace.current.update(state: Workspace::WORKSPACE_STATE[:archived])
          destroy_workspace
          expect(workspace.workspace_users.find_by(user_id: requester.id)).to be_present
          expect(@account.users.find_by(id: requester.id)).to be_present
          expect(Workspace.current.workspace_users.find_by(user_id: requester.id)).to be_nil
        end
      end
    end
  end
end
