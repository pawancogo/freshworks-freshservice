# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Portal, type: :model do

  before do
    @account.make_current
    allow(Account).to receive(:current).and_return(@account)
    allow(BaseRedis).to receive(:key_exists?).and_call_original
    allow_any_instance_of(Portal).to receive(:create_cert).and_return(true)
    allow(Fcm::ApiWrapper).to receive(:enqueue_status_poller).and_return(true)
  end

  describe '#friendly_email delegation' do
    let(:portal) { @account.main_portal }

    it 'returns nil when portal has no department (allow_nil: true)' do
      portal.update!(department: nil)
      expect(portal.friendly_email).to be_nil
    end

    it 'delegates friendly_email to department' do
      department = double('Department', friendly_email: 'support@example.com')
      allow(portal).to receive(:department).and_return(department)
      expect(portal.friendly_email).to eq('support@example.com')
    end
  end

  describe '#accessible_solution_categories' do
    let(:portal) { @account.main_portal }

    context 'when multiple_portals_itsm_enabled? is false' do
      before { allow(@account).to receive(:multiple_portals_itsm_enabled?).and_return(false) }

      it 'returns solution_categories directly' do
        expect(portal).to receive(:solution_categories).and_call_original
        portal.accessible_solution_categories
      end

      it 'does not call solution_categories_by_portal_folder_access' do
        allow(portal).to receive(:solution_categories).and_return([])
        expect(portal).not_to receive(:solution_categories_by_portal_folder_access)
        portal.accessible_solution_categories
      end
    end

    context 'when multiple_portals_itsm_enabled? is true' do
      before { allow(@account).to receive(:multiple_portals_itsm_enabled?).and_return(true) }

      it 'delegates to solution_categories_by_portal_folder_access' do
        expect(portal).to receive(:solution_categories_by_portal_folder_access).and_return([])
        portal.accessible_solution_categories
      end
    end
  end

  describe '#solution_categories_by_portal_folder_access' do
    let(:portal) { @account.main_portal }

    it 'uses portal_access_mode :all as one of the filter conditions' do
      all_mode = Solution::Folder.portal_access_modes[:all]
      folder_access_ids = double('FolderAccessScope')
      allow(portal).to receive_message_chain(:folder_accesses, :select).and_return(folder_access_ids)

      category_scope = double('CategoryScope')
      allow(category_scope).to receive(:joins).and_return(category_scope)
      allow(category_scope).to receive(:where).and_return(category_scope)
      allow(category_scope).to receive(:distinct).and_return([])
      stub_const('Solution::Category', category_scope)

      portal.send(:solution_categories_by_portal_folder_access)

      expect(category_scope).to have_received(:where).with(
        'solution_folders.portal_access_mode = :mode OR solution_folders.id IN (:ids)',
        mode: all_mode,
        ids: folder_access_ids
      )
    end

    it 'joins categories with folders' do
      folder_access_ids = double('FolderAccessScope')
      allow(portal).to receive_message_chain(:folder_accesses, :select).and_return(folder_access_ids)

      category_scope = double('CategoryScope')
      allow(category_scope).to receive(:joins).with(:folders).and_return(category_scope)
      allow(category_scope).to receive(:where).and_return(category_scope)
      allow(category_scope).to receive(:distinct).and_return([])
      stub_const('Solution::Category', category_scope)

      portal.send(:solution_categories_by_portal_folder_access)

      expect(category_scope).to have_received(:joins).with(:folders)
    end

    it 'applies distinct to avoid duplicate categories' do
      folder_access_ids = double('FolderAccessScope')
      allow(portal).to receive_message_chain(:folder_accesses, :select).and_return(folder_access_ids)

      category_scope = double('CategoryScope')
      allow(category_scope).to receive(:joins).and_return(category_scope)
      allow(category_scope).to receive(:where).and_return(category_scope)
      expect(category_scope).to receive(:distinct).and_return([])
      stub_const('Solution::Category', category_scope)

      portal.send(:solution_categories_by_portal_folder_access)
    end
  end

  describe '#get_client_ids_from_display_ids' do
    let(:portal) { @account.main_portal }

    it 'returns empty array for blank display_ids' do
      expect(portal.send(:get_client_ids_from_display_ids, [])).to eq([])
      expect(portal.send(:get_client_ids_from_display_ids, nil)).to eq([])
    end

    it 'returns empty array when no display_ids match' do
      allow(@account).to receive(:workspaces_from_cache_by_display_ids).and_return({ 1 => double(id: 101) })
      allow(portal).to receive(:account).and_return(@account)

      result = portal.send(:get_client_ids_from_display_ids, [99])
      expect(result).to eq([])
    end
  end

  describe 'ITSM multi-portal folder unmap and cert guards' do
    include SolutionsHelper

    before do
      allow(BaseRedis).to receive(:key_exists?).with('SUPPORT_V2:1').and_return(true)
    end

    it 'backup_changes captures solution folder ids linked to the portal' do
      portal = @account.main_portal
      allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(true)
      category = create_category(is_default: false)
      folder = create_folder(
        name: "fld-unmap-#{SecureRandom.hex(4)}",
        description: 'd',
        visibility: 1,
        category_id: category.id
      )
      folder.update_columns(portal_access_mode: Solution::Folder.portal_access_modes[:specific], workspace_id: category.workspace_id)
      folder.portal_ids = [portal.id]
      folder.save!(validate: false)

      portal.send(:backup_changes)
      expect(portal.instance_variable_get(:@preserved_folder_before_destroy)).to include(folder.id)
    end

    it 'does not enqueue folder unmap worker when esm_multiple_portals_itsm? is false' do
      portal = @account.portals.build(account_id: @account.id)
      allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(false)
      allow(SidekiqWorker).to receive(:enqueue)
      portal.instance_variable_set(:@preserved_folder_before_destroy, [1])
      portal.send(:enqueue_folder_portal_access_unmap_worker)
      expect(SidekiqWorker).not_to have_received(:enqueue).with(Solution::Folder::UnmapPortalWorker, anything)
    end

    it 'enqueues UnmapPortalWorker when ITSM multi-portal is on and folder ids are present' do
      portal = @account.portals.build(account_id: @account.id)
      allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(true)
      allow(SidekiqWorker).to receive(:enqueue)
      allow(Current::SidekiqPayloadToS3).to receive(:enable_sidekiq_payload_to_s3!)
      portal.instance_variable_set(:@preserved_folder_before_destroy, [7, 8])
      portal.send(:enqueue_folder_portal_access_unmap_worker)
      expect(SidekiqWorker).to have_received(:enqueue).with(Solution::Folder::UnmapPortalWorker, { folder_ids: [7, 8] })
      expect(Current::SidekiqPayloadToS3).not_to have_received(:enable_sidekiq_payload_to_s3!)
    end

    it 'enables Sidekiq payload to S3 when preserved folder ids exceed the payload size limit' do
      portal = @account.portals.build(account_id: @account.id)
      allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(true)
      allow(SidekiqWorker).to receive(:enqueue)
      oversized = (1..(Portal::SIDEKIQ_PAYLOAD_FOLDER_ID_LIMIT + 1)).to_a
      portal.instance_variable_set(:@preserved_folder_before_destroy, oversized)
      expect(Current::SidekiqPayloadToS3).to receive(:enable_sidekiq_payload_to_s3!)
      portal.send(:enqueue_folder_portal_access_unmap_worker)
      expect(SidekiqWorker).to have_received(:enqueue).with(Solution::Folder::UnmapPortalWorker, { folder_ids: oversized })
    end

    it 'delete_cert skips FCM delete when URL uses base host and multiple portals ITSM is enabled' do
      portal = @account.portals.build(account_id: @account.id)
      base_host = Helpdesk::HOST[Rails.env.to_sym]
      portal.instance_variable_set(:@old_object, double(portal_url: "subdomain.#{base_host}"))
      allow(portal).to receive(:account).and_return(@account)
      allow(@account).to receive(:multiple_portals_itsm_enabled?).and_return(true)
      allow(SidekiqWorker).to receive(:enqueue)
      portal.send(:delete_cert)
      expect(SidekiqWorker).not_to have_received(:enqueue).with(FcmWorker, anything)
    end
  end

  describe '#solution_categories scope' do
    let(:portal) { @account.main_portal }

    context 'when multiple_portals_itsm_enabled? is true' do
      before { allow(@account).to receive(:multiple_portals_itsm_enabled?).and_return(true) }

      it 'bypasses portal_id filter in the generated SQL' do
        expect(portal.solution_categories.to_sql).not_to match(/WHERE.*portal_id\s*=/)
      end
    end

    context 'when multiple_portals_itsm_enabled? is false' do
      before { allow(@account).to receive(:multiple_portals_itsm_enabled?).and_return(false) }

      it 'includes portal_id filter in the generated SQL' do
        expect(portal.solution_categories.to_sql).to include('portal_id')
      end
    end
  end

  describe '#has_solution_category?' do
    let(:portal) { @account.main_portal }

    context 'when multiple_portals_itsm_enabled? is true' do
      before { allow(@account).to receive(:multiple_portals_itsm_enabled?).and_return(true) }

      it 'delegates to accessible_solution_categories.from_portal_workspaces.where.exists? and returns true' do
        scope       = double('CategoryScope')
        ws_scope    = double('WSScope')
        where_scope = double('WhereScope')
        allow(portal).to receive(:accessible_solution_categories).and_return(scope)
        allow(scope).to receive(:from_portal_workspaces).and_return(ws_scope)
        allow(ws_scope).to receive(:where).with(id: 99).and_return(where_scope)
        expect(where_scope).to receive(:exists?).and_return(true)
        expect(portal.has_solution_category?(99)).to be true
      end

      it 'returns false when the category is not reachable through any workspace' do
        scope       = double('CategoryScope')
        ws_scope    = double('WSScope')
        where_scope = double('WhereScope')
        allow(portal).to receive(:accessible_solution_categories).and_return(scope)
        allow(scope).to receive(:from_portal_workspaces).and_return(ws_scope)
        allow(ws_scope).to receive(:where).with(id: 99).and_return(where_scope)
        allow(where_scope).to receive(:exists?).and_return(false)
        expect(portal.has_solution_category?(99)).to be false
      end
    end

    context 'when multiple_portals_itsm_enabled? is false' do
      before { allow(@account).to receive(:multiple_portals_itsm_enabled?).and_return(false) }

      it 'returns true when a matching portal solution category record exists' do
        scope = double('PortalSolutionCategoryScope')
        allow(portal).to receive(:accessible_portal_solution_categories).and_return(scope)
        allow(scope).to receive(:find_by).with(solution_category_id: 5).and_return(double('record'))
        expect(portal.has_solution_category?(5)).to be true
      end

      it 'returns nil when no matching portal solution category is found' do
        scope = double('PortalSolutionCategoryScope')
        allow(portal).to receive(:accessible_portal_solution_categories).and_return(scope)
        allow(scope).to receive(:find_by).with(solution_category_id: 5).and_return(nil)
        expect(portal.has_solution_category?(5)).to be_nil
      end
    end
  end

  describe '#accessible_portal_solution_categories' do
    let(:portal) { @account.main_portal }

    context 'when multiple_portals_itsm_enabled? is true' do
      before { allow(@account).to receive(:multiple_portals_itsm_enabled?).and_return(true) }

      it 'returns PortalSolutionCategory.all' do
        all_scope = double('AllScope')
        allow(PortalSolutionCategory).to receive(:all).and_return(all_scope)
        expect(portal.accessible_portal_solution_categories).to eq(all_scope)
      end
    end

    context 'when multiple_portals_itsm_enabled? is false' do
      before { allow(@account).to receive(:multiple_portals_itsm_enabled?).and_return(false) }

      it 'returns portal_solution_categories scoped to this portal' do
        expect(portal).to receive(:portal_solution_categories).and_call_original
        portal.accessible_portal_solution_categories
      end
    end
  end

end
