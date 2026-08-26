# frozen_string_literal: true
require_relative '../../../spec_helper'

RSpec.describe InstanceManagement::Modules::WorkspaceConfiguration, instance_management: true do
  let(:instance) { described_class.new }

  describe '#post_item_import' do
    it 'should handle post import activity' do
      @account = Account.current

      # set redis key only for global worspace
      BaseRedis.set_key_and_expiry("ESM_WORKSPACE::#{Account.current.id}", false)
      @account.workspaces.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID).make_current
      instance.post_item_import
      expect(BaseRedis.get_key("ESM_WORKSPACE::#{Account.current.id}")).to eql('false')

      @account.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).make_current
      instance.post_item_import
      expect(BaseRedis.get_key("ESM_WORKSPACE::#{Account.current.id}")).to eql('true')
    end
  end

  describe '#import' do
    before do
      @account = Account.current
      BaseRedis.set_key_and_expiry("ESM_WORKSPACE::#{Account.current.id}", false)
      @account.workspaces.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID).make_current
    end

    it 'should import workspace with dummy logo' do
      export_hash = instance.safe_send(:export, Workspace.current)
      export_hash[:workspace_logo] ||= {}
      export_hash[:workspace_logo][:content_path] = "dummy_path"

      expect { instance.safe_send(:import, Workspace.current, Workspace.current.api_name, export_hash) }.not_to raise_error
    end

    it 'should import workspace without logo' do
      export_hash = instance.safe_send(:export, Workspace.current)
      export_hash.delete(:workspace_logo)

      expect { instance.safe_send(:import, Workspace.current, Workspace.current.api_name, export_hash) }.not_to raise_error
    end
  end

  describe '#handle_restricted_workspace' do
    let(:workspace) { double('Workspace') }
    let(:leader_api_names) { %w(leader1 leader2) }
    let(:user_ids) { [1, 2] }

    before do
      allow(instance).to receive(:resolve)
        .with(:UserConfiguration, anything, save_partially_completed: true)
        .and_return(*user_ids)
    end

    context 'when workspace is IT-like template' do
      before do
        allow(workspace).to receive(:it_like_template?).and_return(true)
      end

      it 'adds agents with IT template type' do
        expect(workspace).to receive(:add_agent)
          .with(user_ids, true, Workspace::TEMPLATE_TYPE[:it], true)

        instance.send("handle_restricted_workspace", workspace, leader_api_names)
      end

    end

    context 'when workspace is not IT-like template' do
      before do
        allow(workspace).to receive(:it_like_template?).and_return(false)
      end

      it 'adds agents without template type' do
        expect(workspace).to receive(:add_agent)
          .with(user_ids, true, nil, true)

        instance.send("handle_restricted_workspace", workspace, leader_api_names)
      end
    end

    context 'when leaders are blank' do
      let(:leader_api_names) { [] }

      it 'returns without processing' do
        expect(workspace).not_to receive(:add_agent)
        expect(instance).not_to receive(:resolve)

        instance.send("handle_restricted_workspace", workspace, leader_api_names)
      end

      it 'returns nil' do
        expect(instance.send("handle_restricted_workspace", workspace, leader_api_names)).to be_nil
      end
    end

    context 'when leaders are nil' do
      let(:leader_api_names) { nil }

      it 'returns without processing' do
        expect(workspace).not_to receive(:add_agent)
        expect(instance).not_to receive(:resolve)

        instance.send("handle_restricted_workspace", workspace, leader_api_names)
      end

      it 'returns nil' do
        expect(instance.send("handle_restricted_workspace", workspace, leader_api_names)).to be_nil
      end
    end
  end
end
