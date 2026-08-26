# frozen_string_literal: true

require 'spec_helper'

RSpec.describe WorkspaceStrategies::Helpers::Workspace, account_mode: :msp do
  let(:workspace_helper) { described_class }

  describe '#itsm_blocked_workspace??' do
    it 'should return nil for itsm blocked workspaces' do
      expect(workspace_helper.send(:itsm_blocked_workspace?, nil)).to be_nil
    end
  end

  describe '#msp_blocked_workspace?', account_mode: :msp do
    it 'should return true and block if the current workspace is default client' do
      @account.workspaces_from_cache_by_display_ids[Workspace::PRIMARY_WORKSPACE_DISPLAY_ID].make_current
      expect(workspace_helper.send(:msp_blocked_workspace?, nil)).to eq(true)
    end

    it 'should return false and should not block if the current workspace is not default client' do
      @account.msp_client.make_current
      expect(workspace_helper.send(:msp_blocked_workspace?, nil)).to eq(false)
    end

    it 'should return nil if the current workspace is not set' do
      Workspace.reset_current
      expect(workspace_helper.send(:msp_blocked_workspace?, nil)).to be_nil
    end
  end

  describe '#msp_get_client' do
    let(:workspace) { double('Workspace', display_id: 'WS-001') }
    let(:client) { double('::Client', display_id: 'WS-001') }

    it 'returns client with matching display_id' do
      allow(::Client).to receive(:find_by).with(display_id: 'WS-001').and_return(client)

      result = workspace_helper.send(:msp_get_client, workspace)

      expect(result).to eq(client)
      expect(::Client).to have_received(:find_by).with(display_id: 'WS-001')
    end

    it 'returns nil when no client found' do
      allow(::Client).to receive(:find_by).with(display_id: 'WS-001').and_return(nil)

      result = workspace_helper.send(:msp_get_client, workspace)

      expect(result).to be_nil
      expect(::Client).to have_received(:find_by).with(display_id: 'WS-001')
    end
  end
end
