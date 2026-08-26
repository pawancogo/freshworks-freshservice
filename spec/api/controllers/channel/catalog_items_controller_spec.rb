# frozen_string_literal: true
require 'spec_helper'
require(Rails.root.join('spec/support/channel/catalog_items_test_helper.rb'))
module Channel
  RSpec.describe CatalogItemsController, type: :controller, v2_controller: true do
    include ::Catalog::ItemHelper
    include ::Channel::CatalogItemsTestHelper

    before do
      setup
      common_setup
    end
    @@before_all_run = false
    def common_setup
      return if @@before_all_run
      published = Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published]
      draft = Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:draft]
      @@category = create_service_category
      @@published_catalog_items = []
      3.times do
        (@@published_catalog_items << create_service_item(@@category.id, visibility: published))
      end
      @@draft_catalog_item = create_service_item(@@category.id, visibility: draft)
      @@before_all_run = true
    end
    it "show published catalog item" do
      responseHash = {}
      catalog_item = @@published_catalog_items.first
      get(:show, construct_params(id: catalog_item.id))
      assert_response(200)
      responseHash[:catalog_item] = catalog_item_pattern(catalog_item)
      match_json(responseHash)
    end
    it "show draft catalog item" do
      get(:show, construct_params(id: @@draft_catalog_item.id))
      assert_response(404)
      expect(response.body).to(eq(""))
    end
    it "show invalid catalog item" do
      get(:show, construct_params(id: Random.rand((1000..2000))))
      assert_response(404)
      expect(response.body).to(eq(""))
    end
    it "index with invalid category" do
      get(:index, controller_params(category_id: Random.rand((1000..2000))))
      assert_response(404)
      expect(response.body).to(eq(""))
    end
    it "index without category id" do
      get(:index, controller_params)
      assert_response(404)
      expect(response.body).to(eq(""))
    end

    it 'Should return multiple service items when ids are passed' do
      catalog_ids = current_account.global_catalog_items.map(&:id).take(2)
      allow_any_instance_of(::Catalog::Item).to receive(:custom_field_as_json)
      get(:fetch_catalog_items, params: { ids: catalog_ids }, format: :json)
      expect(response).to have_http_status(:ok)
      expect(parsed_response['catalog_items'].size).to eq(catalog_ids.count)
    end

    it 'Should not return requester groups when invalid ids are passed' do
      fake_ids = ''
      get(:fetch_catalog_items, params: { ids: fake_ids }, format: :json)
      expect(parsed_response['catalog_items'].blank?).to(be(true))
    end

  end
end
