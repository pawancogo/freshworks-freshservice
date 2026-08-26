# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Solution::CategoryDrop, type: :model do
  include SolutionsHelper
  include WorkspaceHelper

  setup :activate_authlogic

  before_all do
    @account.make_current
    @category = create_category(
      name: Faker::Lorem.sentence(word_count: 3),
      description: Faker::Lorem.sentence(word_count: 3),
      is_default: false
    )
    @portal = @account.main_portal
  end

  let(:drop) { described_class.new(@category) }

  describe '#folders' do
    before { @account.make_current }

    context 'when multiple_portals_itsm_enabled? is true' do
      before { allow(@account).to receive(:multiple_portals_itsm_enabled?).and_return(true) }

      it 'resolves current_portal via Portal.current_or_main' do
        expect(Portal).to receive(:current_or_main).and_return(@portal)
        drop.folders
      end

      it 'calls from_portal_workspaces on the folder scope' do
        allow(Portal).to receive(:current_or_main).and_return(@portal)
        folder_scope = double('FolderScope')
        visible_scope = double('VisibleScope', to_a: [])
        allow(@category).to receive(:folders).and_return(folder_scope)
        expect(folder_scope).to receive(:from_portal_workspaces).and_return(visible_scope)
        allow(visible_scope).to receive(:visible).and_return([])
        drop.folders
      end

      it 'passes the resolved portal as the portal: keyword argument to visible()' do
        allow(Portal).to receive(:current_or_main).and_return(@portal)
        folder_scope = double('FolderScope')
        workspace_scope = double('WorkspaceScope')
        allow(@category).to receive(:folders).and_return(folder_scope)
        allow(folder_scope).to receive(:from_portal_workspaces).and_return(workspace_scope)
        expect(workspace_scope).to receive(:visible).with(User.current, portal: @portal).and_return([])
        drop.folders
      end
    end

    context 'when multiple_portals_itsm_enabled? is false' do
      before { allow(@account).to receive(:multiple_portals_itsm_enabled?).and_return(false) }

      it 'does not call Portal.current_or_main' do
        folder_scope = double('FolderScope')
        workspace_scope = double('WorkspaceScope')
        allow(@category).to receive(:folders).and_return(folder_scope)
        allow(folder_scope).to receive(:from_portal_workspaces).and_return(workspace_scope)
        allow(workspace_scope).to receive(:visible).and_return([])
        expect(Portal).not_to receive(:current_or_main)
        drop.folders
      end

      it 'passes nil as the portal: keyword argument to visible()' do
        folder_scope = double('FolderScope')
        workspace_scope = double('WorkspaceScope')
        allow(@category).to receive(:folders).and_return(folder_scope)
        allow(folder_scope).to receive(:from_portal_workspaces).and_return(workspace_scope)
        expect(workspace_scope).to receive(:visible).with(User.current, portal: nil).and_return([])
        drop.folders
      end
    end
  end

  describe '#folders_count' do
    before { @account.make_current }

    it 'accumulates into RequestStore visible_folders_count' do
      RequestStore.store[:visible_folders_count] = 0
      folder_scope = double('FolderScope')
      workspace_scope = double('WorkspaceScope')
      allow(@account).to receive(:multiple_portals_itsm_enabled?).and_return(false)
      allow(@category).to receive(:folders).and_return(folder_scope)
      allow(folder_scope).to receive(:from_portal_workspaces).and_return(workspace_scope)
      allow(workspace_scope).to receive(:visible).and_return([double, double])

      drop.folders_count

      expect(RequestStore.store[:visible_folders_count]).to eq(2)
    end
  end
end
