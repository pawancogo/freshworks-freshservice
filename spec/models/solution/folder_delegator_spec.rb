# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Solution::FolderDelegator, type: :model do
  include SolutionsHelper

  before do
    @account.make_current
    allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(true)
    allow(Solution::SolutionFolderApproverValidator).to receive(:new).and_return(double(valid?: true))
    allow(BaseRedis).to receive(:key_exists?).and_call_original
    allow_any_instance_of(Portal).to receive(:create_cert).and_return(true)
    allow(Fcm::ApiWrapper).to receive(:enqueue_status_poller).and_return(true)
  end

  let(:category) { create_category(is_default: false) }
  let(:portal_a) do
    @account.portals.create!(
      name: "delegator-pa-#{SecureRandom.hex(4)}",
      portal_url: "#{Faker::Internet.domain_word}-a.example.com",
      main_portal: false,
      preferences: {}
    )
  end
  let(:portal_b) do
    @account.portals.create!(
      name: "delegator-pb-#{SecureRandom.hex(4)}",
      portal_url: "#{Faker::Internet.domain_word}-b.example.com",
      main_portal: false,
      preferences: {}
    )
  end

  def base_params(overrides = {})
    {
      action: 'create',
      department_ids: [],
      group_ids: [],
      requester_group_ids: [],
      manage_by_group_ids: [],
      workspace_ids: [],
      parent_id: nil,
      category_type: false,
      folder_type: false
    }.merge(overrides)
  end

  describe 'portal access validations (ITSM multi-portal)' do
    it 'skips portal_ids required error when access mode is not specific' do
      d = described_class.new(base_params(portal_access_mode: 'all', portal_ids: []), nil)
      d.valid?
      expect(d.errors[:portal_ids]).to be_empty
    end

    it 'adds portal_ids error when mode is specific and portal_ids blank' do
      d = described_class.new(base_params(portal_access_mode: 'specific', portal_ids: []), nil)
      d.valid?
      expect(d.errors[:portal_ids]).to be_present
    end

    it 'adds error when portal_ids include ids not belonging to the account' do
      d = described_class.new(
        base_params(portal_access_mode: 'specific', portal_ids: [portal_a.id, 999_999_999], category: category),
        nil
      )
      d.valid?
      expect(d.errors[:portal_ids]).to be_present
    end

    it 'is valid for specific mode with real portal ids' do
      ws = @account.workspaces_from_cache_by_display_ids[category.workspace_id]
      ws.instance_variable_set(:@portal_ids_with_global_mapping, nil)
      mapped_portal_id = ws.portal_ids_with_global_mapping.first
      expect(mapped_portal_id).to be_present

      d = described_class.new(
        base_params(portal_access_mode: 'specific', portal_ids: [mapped_portal_id], category: category),
        nil
      )
      d.valid?
      expect(d.errors[:portal_ids]).to be_empty
    end

    context 'when folder remains specific but payload omits portal fields (update)' do
      let(:root_folder) do
        create_folder(name: "delegator-root-#{SecureRandom.hex(4)}", description: 'r', visibility: 1, category_id: category.id).tap do |f|
          f.update_columns(portal_access_mode: Solution::Folder.portal_access_modes[:specific], workspace_id: category.workspace_id)
          f.portal_ids = [portal_a.id]
          f.save!(validate: false)
        end
      end

      it 'adds error when portal_ids are not applicable to category workspace while folder is specific' do
        d = described_class.new(base_params(
          portal_access_mode: 'specific',
          portal_ids: [portal_a.id],
          category: category
        ), root_folder)
        display_id = category.workspace_id
        cache_dup = @account.workspaces_from_cache_by_display_ids.dup
        ws = cache_dup[display_id]
        allow(ws).to receive(:portal_ids_with_global_mapping).and_return([portal_b.id])
        allow(@account).to receive(:workspaces_from_cache_by_display_ids).and_return(cache_dup)
        d.valid?
        expect(d.errors[:portal_ids]).to be_present
      end
    end

    context 'applicable_portal_ids_for_folder when category workspace is missing from cache' do
      let(:root_folder) do
        create_folder(name: "delegator-root2-#{SecureRandom.hex(4)}", description: 'r', visibility: 1, category_id: category.id).tap do |f|
          f.update_columns(portal_access_mode: Solution::Folder.portal_access_modes[:specific])
          f.portal_ids = [portal_a.id]
          f.save!(validate: false)
        end
      end

      it 'treats nil cached workspace as no applicable portals (invalid portal fails validation)' do
        allow(@account).to receive(:workspaces_from_cache_by_display_ids).and_return({})
        d = described_class.new(base_params(
          portal_access_mode: 'specific',
          portal_ids: [portal_a.id],
          category: category
        ), root_folder)
        d.valid?
        expect(d.errors[:portal_ids]).to be_present
      end
    end
  end
end
