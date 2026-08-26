# frozen_string_literal: true

require 'spec_helper'

RSpec.describe PortalAccessBlueprint, type: :blueprint do
  include SolutionsHelper

  before do
    @account.make_current
    allow_any_instance_of(PortalAccess).to receive(:push_to_central_v2).and_return(true)
    allow(BaseRedis).to receive(:key_exists?).and_call_original
    allow_any_instance_of(Portal).to receive(:create_cert).and_return(true)
    allow(Fcm::ApiWrapper).to receive(:enqueue_status_poller).and_return(true)
  end

  describe 'view :central_skeleton' do
    let(:category) { create_category(is_default: false) }
    let(:folder) do
      create_folder(
        name: 'Blueprint folder',
        description: 'd',
        visibility: 1,
        category_id: category.id
      )
    end
    let(:portal) do
      @account.portals.create!(
        name: 'Blueprint portal',
        portal_url: "#{Faker::Internet.domain_word}-bp.example.com",
        main_portal: false,
        preferences: {}
      )
    end
    let(:portal_access) { PortalAccess.create!(portal: portal, visible: folder, account_id: @account.id) }

    it 'includes id, portal_id, visible_id, and visible_type' do
      hash = PortalAccessBlueprint.render_as_hash(portal_access, view: :central_skeleton)

      expect(hash).to include(
        id: portal_access.id,
        portal_id: portal.id,
        visible_id: folder.id,
        visible_type: 'Solution::Folder'
      )
    end
  end
end
