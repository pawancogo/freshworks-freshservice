# frozen_string_literal: true

require 'spec_helper'

RSpec.describe PortalAccess, type: :model do
  include SolutionsHelper

  before do
    @account.make_current
    allow_any_instance_of(PortalAccess).to receive(:push_to_central_v2).and_return(true)
    allow(BaseRedis).to receive(:key_exists?).and_call_original
    allow_any_instance_of(Portal).to receive(:create_cert).and_return(true)
    allow(Fcm::ApiWrapper).to receive(:enqueue_status_poller).and_return(true)
  end

  let(:category) { create_category(is_default: false) }
  let(:folder) do
    create_folder(
      name: 'Portal access folder',
      description: 'd',
      visibility: 1,
      category_id: category.id
    ).tap { |f| f.update_column(:portal_access_mode, Solution::Folder.portal_access_modes[:specific]) }
  end
  let(:portal) do
    @account.portals.create!(
      name: 'Secondary portal',
      portal_url: "#{Faker::Internet.domain_word}.example.com",
      main_portal: false,
      preferences: {}
    )
  end

  describe 'associations' do
    it 'belongs to portal and polymorphic visible (folder)' do
      pa = PortalAccess.create!(portal: portal, visible: folder, account_id: @account.id)

      expect(pa.portal).to eq(portal)
      expect(pa.visible).to eq(folder)
      expect(pa.visible_type).to eq('Solution::Folder')
    end
  end

  describe 'validations' do
    it 'is valid with portal_id, visible_type, and visible' do
      pa = PortalAccess.new(portal: portal, visible: folder, account_id: @account.id)

      expect(pa).to be_valid
      expect(pa.save).to be true
    end

    it 'is invalid without portal_id' do
      pa = PortalAccess.new(
        account_id: @account.id,
        portal_id: nil,
        visible_id: folder.id,
        visible_type: 'Solution::Folder'
      )

      expect(pa).not_to be_valid
      expect(pa.errors[:portal_id]).to be_present
    end

    it 'is invalid without visible_type' do
      pa = PortalAccess.new(portal: portal, visible: folder, account_id: @account.id)
      pa.visible_type = nil

      expect(pa).not_to be_valid
      expect(pa.errors[:visible_type]).to be_present
    end

    it 'rejects visible_type not in VISIBLE_TYPES' do
      pa = PortalAccess.new(
        portal: portal,
        account_id: @account.id,
        visible_type: 'Solution::Article',
        visible_id: 1
      )

      expect(pa).not_to be_valid
      expect(pa.errors[:visible_type]).to be_present
    end

    it 'accepts folder visible_type constant' do
      pa = PortalAccess.new(
        portal: portal,
        visible: folder,
        account_id: @account.id,
        visible_type: PortalAccess::VISIBLE_TYPES[:folder]
      )

      expect(pa).to be_valid
    end
  end

  describe 'constants' do
    it 'maps folder to Solution::Folder' do
      expect(PortalAccess::VISIBLE_TYPES[:folder]).to eq('Solution::Folder')
    end
  end
end
