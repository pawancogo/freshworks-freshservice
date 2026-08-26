# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Solution::Folder::PreserveRemovedGroup, type: :model do
  include SolutionsHelper

  before do
    @account.make_current
    allow(BaseRedis).to receive(:key_exists?).and_call_original
    allow_any_instance_of(Portal).to receive(:create_cert).and_return(true)
    allow(Fcm::ApiWrapper).to receive(:enqueue_status_poller).and_return(true)
  end

  let(:category) { create_category(is_default: false) }
  let(:portal_one) do
    @account.portals.create!(
      name: "prg-p1-#{SecureRandom.hex(4)}",
      portal_url: "#{Faker::Internet.domain_word}-prg1.example.com",
      main_portal: false,
      preferences: {}
    )
  end
  let(:portal_two) do
    @account.portals.create!(
      name: "prg-p2-#{SecureRandom.hex(4)}",
      portal_url: "#{Faker::Internet.domain_word}-prg2.example.com",
      main_portal: false,
      preferences: {}
    )
  end
  let(:folder) do
    create_folder(name: "prg-f-#{SecureRandom.hex(4)}", description: 'f', visibility: 1, category_id: category.id).tap do |f|
      f.update_columns(portal_access_mode: Solution::Folder.portal_access_modes[:specific])
      f.portal_ids = [portal_one.id, portal_two.id]
      f.save!(validate: false)
    end
  end

  describe '#call / #removed_portal_accesses' do
    it 'returns empty portal_accesses when esm_multiple_portals_itsm? is false' do
      allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(false)
      result = described_class.new(folder: folder, params: { portal_ids: [portal_one.id] }).call
      expect(result[:portal_accesses]).to eq([])
    end

    it 'includes portal_access rows removed when portal_ids shrinks' do
      allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(true)
      removed = described_class.new(folder: folder, params: { portal_ids: [portal_one.id] }).call[:portal_accesses]
      expect(removed.map(&:portal_id)).to contain_exactly(portal_two.id)
    end

    it 'returns empty when params portal_ids still lists all current portals' do
      allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(true)
      removed = described_class.new(folder: folder, params: { portal_ids: [portal_one.id, portal_two.id] }).call[:portal_accesses]
      expect(removed).to eq([])
    end

    it 'treats nil portal_ids in params like empty (all portal accesses removed)' do
      allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(true)
      removed = described_class.new(folder: folder, params: { portal_ids: nil }).call[:portal_accesses]
      expect(removed.map(&:portal_id)).to contain_exactly(portal_one.id, portal_two.id)
    end
  end
end
