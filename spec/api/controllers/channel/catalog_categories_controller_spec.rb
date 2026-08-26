# frozen_string_literal: true
require 'spec_helper'
require(Rails.root.join('spec/support/channel/catalog_items_test_helper.rb'))
module Channel
  RSpec.describe CatalogCategoriesController, type: :controller, v2_controller: true do
    include ::Catalog::ItemHelper
    include ::Channel::CatalogItemsTestHelper

    before do
      setup
      @category = create_service_category
      create_service_item(@category.id)
    end
    it "show category" do
      get(:show, construct_params(id: @category.id))
      assert_response(200)
      response_hash = {}
      response_hash[:catalog_category] = category_pattern(@category)
      match_json(response_hash)
    end
    it "show category with no items" do
      category_without_items = create_service_category
      get(:show, construct_params(id: category_without_items.id))
      assert_response(404)
    end
    it "show invalid category" do
      get(:show, construct_params(id: Random.rand((2000..3000))))
      assert_response(404)
    end
    it "index" do
      get(:index, controller_params(per_page: 100, page: 1))
      all_catalog_category = []
      @account.catalog_categories.visible.order(:name).each do |category|
        (all_catalog_category << category_pattern(category))
      end
      assert_response(200)
      response_hash = {}
      response_hash[:catalog_categories] = all_catalog_category
      match_json(response_hash)
    end
    it "index pagination" do
      get(:index, controller_params(per_page: 3))
      assert_response(200)
      expect(parse_response(response.body)["catalog_categories"].count).to(eq(3))
    end
    it "index pagination exceeds limit" do
      get(:index, controller_params(per_page: 102, page: 1))
      assert_response(400)
    end

  end
end
