# frozen_string_literal: true

require 'spec_helper'

# Named Struct so Marshal.dump/load matches production (anonymous Structs are not marshalable).
class PortalAccessMethodsSpecMarshaledPortalRow < Struct.new(:_placeholder)
  def collect_properties_v2
    { some: 'props' }
  end
end

RSpec.describe Solution::Folder, type: :model do
  include SolutionsHelper

  describe 'portal access methods' do
    before do
      @account.make_current
      # Avoid mutating shared account feature rows; the callback only gates on this predicate.
      allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(true)
      allow_any_instance_of(PortalAccess).to receive(:push_to_central_v2).and_return(true)
      allow(BaseRedis).to receive(:key_exists?).and_call_original
      allow_any_instance_of(Portal).to receive(:create_cert).and_return(true)
      allow(Fcm::ApiWrapper).to receive(:enqueue_status_poller).and_return(true)
    end

    let(:category) { create_category(is_default: false) }
    let(:root_folder) do
      create_folder(
        name: "pa-root-#{SecureRandom.hex(4)}",
        description: 'root',
        visibility: 1,
        category_id: category.id
      ).tap do |f|
        f.update_columns(portal_access_mode: Solution::Folder.portal_access_modes[:specific])
      end
    end

    let(:portal_one) do
      @account.portals.create!(
        name: "p1-#{SecureRandom.hex(4)}",
        portal_url: "#{Faker::Internet.domain_word}-p1.example.com",
        main_portal: false,
        preferences: {}
      )
    end

    let(:portal_two) do
      @account.portals.create!(
        name: "p2-#{SecureRandom.hex(4)}",
        portal_url: "#{Faker::Internet.domain_word}-p2.example.com",
        main_portal: false,
        preferences: {}
      )
    end

    describe '#portal_ids= (via update_portal_accesses)' do
      # create_portal_accesses only `build`s PortalAccess rows; they persist when the folder is saved (production sets portal_ids during update flows that save).

      it 'no-ops when folder is not in specific portal access mode' do
        root_folder.update_columns(portal_access_mode: Solution::Folder.portal_access_modes[:all])
        root_folder.portal_ids = [portal_one.id]

        expect(root_folder.reload.portal_accesses).to be_empty
      end

      it 'creates portal_access rows for new portal ids and deduplicates duplicates' do
        root_folder.portal_ids = [portal_one.id, portal_one.id, portal_two.id]
        root_folder.save!(validate: false)

        ids = root_folder.reload.portal_accesses.order(:portal_id).pluck(:portal_id)
        expect(ids).to eq([portal_one.id, portal_two.id])
      end

      it 'removes stale portal_access rows when portal_ids shrink' do
        root_folder.portal_ids = [portal_one.id, portal_two.id]
        root_folder.save!(validate: false)

        root_folder.portal_ids = [portal_two.id]

        expect(root_folder.reload.portal_accesses.pluck(:portal_id)).to eq([portal_two.id])
      end

      it 'clears all portal accesses when given an empty list' do
        root_folder.portal_ids = [portal_one.id]
        root_folder.save!(validate: false)

        root_folder.portal_ids = []

        expect(root_folder.reload.portal_accesses).to be_empty
      end

      it 'treats nil like an empty list for assignment purposes' do
        root_folder.portal_ids = [portal_one.id]
        root_folder.save!(validate: false)

        root_folder.portal_ids = nil

        expect(root_folder.reload.portal_accesses).to be_empty
      end

      it 'marks portal_ids_changed when there is a diff' do
        root_folder.portal_ids = [portal_one.id]
        expect(root_folder.portal_ids_changed).to be true
      end

      it 'does not set portal_ids_changed when assignment is a no-op' do
        root_folder.portal_ids = [portal_one.id]
        root_folder.save!(validate: false)
        root_folder.reload
        root_folder.portal_ids_changed = false
        root_folder.portal_ids = [portal_one.id]

        expect(root_folder.portal_ids_changed).not_to eq(true)
      end

      it 'marks portal_ids_changed when replacing one portal with another (remove and add both run)' do
        root_folder.portal_ids = [portal_one.id]
        root_folder.save!(validate: false)
        root_folder.reload
        root_folder.portal_ids_changed = false

        root_folder.portal_ids = [portal_two.id]
        expect(root_folder.portal_ids_changed).to eq(true)
        root_folder.save!(validate: false)

        expect(root_folder.reload.portal_accesses.pluck(:portal_id)).to eq([portal_two.id])
      end
    end

    describe '#portal_ids' do
      it 'returns [] when root is not in specific portal access mode' do
        root_folder.update_columns(portal_access_mode: Solution::Folder.portal_access_modes[:all])

        expect(root_folder.reload.portal_ids).to eq([])
      end

      it 'returns [] in specific mode when no portal_access rows exist yet' do
        expect(root_folder.portal_ids).to eq([])
      end

      it 'returns saved portal ids when root is in specific mode' do
        root_folder.portal_ids = [portal_one.id, portal_two.id]
        root_folder.save!(validate: false)

        expect(root_folder.reload.portal_ids).to contain_exactly(portal_one.id, portal_two.id)
      end
    end

    describe 'clear_portal_accesses_when_leaving_specific_mode callback' do
      it 'destroys portal_accesses when switching from specific to all' do
        root_folder.portal_ids = [portal_one.id, portal_two.id]
        root_folder.save!(validate: false)
        folder = root_folder.reload
        expect(folder.portal_accesses.count).to eq(2)

        folder.update!(portal_access_mode: :all)

        expect(folder.reload.portal_accesses).to be_empty
        expect(folder.portal_access_mode).to eq('all')
      end

      it 'clear_portal_accesses_when_leaving_specific_mode destroys portal rows when mode is set to all before save' do
        root_folder.portal_ids = [portal_one.id]
        root_folder.save!(validate: false)
        folder = root_folder.reload
        expect(folder.portal_accesses.count).to eq(1)

        folder.portal_access_mode = :all
        folder.send(:clear_portal_accesses_when_leaving_specific_mode)

        expect(folder.portal_accesses.reload).to be_empty
      end

      it 'does not clear portal_accesses when only non-mode attributes change (portal_access_mode_changed? is false)' do
        root_folder.portal_ids = [portal_one.id]
        root_folder.save!(validate: false)
        expect(root_folder.reload.portal_accesses.count).to eq(1)

        root_folder.update!(name: "#{root_folder.name}-renamed")

        expect(root_folder.reload.portal_accesses.count).to eq(1)
        expect(root_folder.portal_access_mode).to eq('specific')
      end

      it 'does not destroy portal_accesses when switching from all to specific' do
        root_folder.portal_ids = [portal_one.id]
        root_folder.save!(validate: false)
        expect(root_folder.reload.portal_accesses.count).to eq(1)

        root_folder.update_columns(portal_access_mode: Solution::Folder.portal_access_modes[:all])
        root_folder.reload.update!(portal_access_mode: :specific)

        expect(root_folder.reload.portal_accesses.count).to eq(1)
        expect(root_folder.portal_access_mode).to eq('specific')
      end

      context 'when esm_multiple_portals_itsm? is false on Account.current' do
        before do
          allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(false)
        end

        it 'does not clear portal_accesses when switching to all (callback early return)' do
          root_folder.portal_ids = [portal_one.id, portal_two.id]
          root_folder.save!(validate: false)
          expect(root_folder.reload.portal_accesses.count).to eq(2)

          root_folder.update!(portal_access_mode: :all)

          expect(root_folder.reload.portal_accesses.count).to eq(2)
          expect(root_folder.portal_access_mode).to eq('all')
        end
      end
    end

    describe '#accessible_in_portal?' do
      before do
        root_folder.portal_ids = [portal_one.id]
        root_folder.save!(validate: false)
      end

      it 'is true when root uses all mapped portals (no portal-specific gate)' do
        root_folder.update_columns(portal_access_mode: Solution::Folder.portal_access_modes[:all])
        allow(Portal).to receive(:current_or_main).and_return(portal_two)

        expect(root_folder.reload.accessible_in_portal?).to be(true)
      end

      it 'is true in specific mode when current portal is among root portal accesses' do
        allow(Portal).to receive(:current_or_main).and_return(portal_one)

        expect(root_folder.reload.accessible_in_portal?).to be(true)
      end

      it 'is false in specific mode when current portal is not mapped on the root' do
        allow(Portal).to receive(:current_or_main).and_return(portal_two)

        expect(root_folder.reload.accessible_in_portal?).to be(false)
      end

      it 'delegates to root for a child folder (same truthiness as root in specific mode)' do
        child = create_folder(
          name: "pa-nested-#{SecureRandom.hex(4)}",
          description: 'n',
          visibility: 1,
          category_id: category.id,
          parent_folder_id: root_folder.id
        )
        allow(Portal).to receive(:current_or_main).and_return(portal_one)

        expect(child.reload.accessible_in_portal?).to be(true)
      end
    end

    describe '#update_search_index_self_and_descendents' do
      it 'reindexes self and each descendant folder' do
        child = create_folder(
          name: "pa-child-#{SecureRandom.hex(4)}",
          description: 'c',
          visibility: 1,
          category_id: category.id,
          parent_folder_id: root_folder.id
        )
        expect(SidekiqWorker).to receive(:enqueue).with(
          Search::Update::FolderArticles,
          hash_including(:current_account_id, folder_id: root_folder.id)
        ).ordered
        expect(SidekiqWorker).to receive(:enqueue).with(
          Search::Update::FolderArticles,
          hash_including(:current_account_id, folder_id: child.id)
        ).ordered

        root_folder.update_search_index_self_and_descendents
      end

      it 'enqueues only for self when there are no descendants' do
        expect(SidekiqWorker).to receive(:enqueue).with(
          Search::Update::FolderArticles,
          hash_including(:current_account_id, folder_id: root_folder.id)
        ).once

        root_folder.update_search_index_self_and_descendents
      end
    end

    describe '#push_access_destroy_to_central (private)' do
      it 'returns immediately when @removed_groups is not set' do
        expect_any_instance_of(PortalAccess).not_to receive(:safe_send)

        root_folder.send(:push_access_destroy_to_central)
      end

      it 'does not push portal payloads when portal_accesses list is empty' do
        expect_any_instance_of(PortalAccess).not_to receive(:safe_send)
        root_folder.instance_variable_set(
          :@removed_groups,
          Marshal.dump(
            group_access: [],
            requester_access: [],
            applicable_to_workspace_accesses: [],
            portal_accesses: []
          )
        )

        root_folder.send(:push_access_destroy_to_central)
      end

      it 'pushes portal_access_destroy for each removed portal access in the preserved payload' do
        row = PortalAccessMethodsSpecMarshaledPortalRow.new(nil)
        expect_any_instance_of(PortalAccessMethodsSpecMarshaledPortalRow).to receive(:safe_send).with(
          :push_to_central_v2,
          hash_including(
            payload_type: 'portal_access_destroy',
            central_operation: 'destroy',
            some: 'props'
          )
        )
        root_folder.instance_variable_set(
          :@removed_groups,
          Marshal.dump(
            group_access: [],
            requester_access: [],
            applicable_to_workspace_accesses: [],
            portal_accesses: [row]
          )
        )
        root_folder.send(:push_access_destroy_to_central)
      end
    end

    describe '#copy_root_fields (private)' do
      it 'returns without copying when there is no ancestry' do
        folder = described_class.new(category_id: 42, visibility: 2)
        allow(folder).to receive(:ancestry).and_return(nil)
        allow(folder).to receive(:new_root).and_return(
          double('Root', category_id: 99, workspace_id: 88, visibility: 3, portal_access_mode: 'specific')
        )

        folder.send(:copy_root_fields)

        expect(folder.category_id).to eq(42)
        expect(folder.visibility).to eq(2)
      end

      it 'copies portal_access_mode from new_root when ITSM multi-portal is enabled' do
        folder = described_class.new
        allow(folder).to receive(:ancestry).and_return('999')
        allow(folder).to receive(:new_root).and_return(
          double(
            'Root',
            category_id: 10,
            workspace_id: 20,
            visibility: 1,
            portal_access_mode: 'specific'
          )
        )
        allow(Account.current).to receive(:esm_multiple_portals_itsm?).and_return(true)
        folder.send(:copy_root_fields)
        expect(folder.category_id).to eq(10)
        expect(folder.workspace_id).to eq(20)
        expect(folder.visibility).to eq(1)
        expect(folder.portal_access_mode).to eq('specific')
      end

      it 'does not assign portal_access_mode when ITSM multi-portal is disabled' do
        folder = described_class.new(portal_access_mode: :all)
        allow(folder).to receive(:ancestry).and_return('999')
        allow(folder).to receive(:new_root).and_return(
          double('Root', category_id: 10, workspace_id: 20, visibility: 1, portal_access_mode: 'specific')
        )
        allow(Account.current).to receive(:esm_multiple_portals_itsm?).and_return(false)
        folder.send(:copy_root_fields)
        expect(folder.portal_access_mode).to eq('all')
      end
    end
  end
end
