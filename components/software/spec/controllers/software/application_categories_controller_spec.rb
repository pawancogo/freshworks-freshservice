require_relative '../../spec_helper'

module Software
  RSpec.describe ApplicationCategoriesController, type: :controller, v2_controller: true do
    routes { Software::Engine.routes }
    include(Software::ApplicationsTestHelper)
    include(JsonPattern)
    before do
      setup
      common_setup
    end
    def common_setup
      Cmdb::ApplicationCategory.destroy_all
    end
    it("suggest") do
      get(:suggest, controller_params)
      assert_response(200)
      actual_response = parse_response(response.body)
      expect([]).to(eq(actual_response["application_categories"]))
    end
    it("suggest for search") do
      tot_count = 4
      ["browser", "communication", "Operating System"].each do |categ|
        (1..tot_count).each { |n| create_category("category_#{categ}_#{n}") }
      end
      get(:suggest, controller_params(:search_term => "category"))
      assert_response(200)
      actual_response = parse_response(response.body)
      expect(ApiConstants::MAX_SUGGEST_RESULTS).to(eq(actual_response["application_categories"].size))
      get(:suggest, controller_params(:search_term => "sys"))
      assert_response(200)
      actual_response = parse_response(response.body)
      expect(tot_count).to(eq(actual_response["application_categories"].size))
      get(:suggest, controller_params(:search_term => "browser"))
      assert_response(200)
      actual_response = parse_response(response.body)
      expect(tot_count).to(eq(actual_response["application_categories"].size))
      get(:suggest, controller_params(:search_term => ("category_browser_" + tot_count.to_s)))
      assert_response(200)
      actual_response = parse_response(response.body)
      expect(1).to(eq(actual_response["application_categories"].size))
    end
    it("suggest for search with search term in q") do
      create_category("New Cat")
      get(:suggest, controller_params(:q => "new cat"))
      assert_response(200)
      actual_response = parse_response(response.body)
      expect(1).to(eq(actual_response["application_categories"].size))
      expect("New Cat").to(eq(actual_response["application_categories"][0]["name"]))
    end
    it("suggest for search with search term in q with response") do
      category_name = Faker::Lorem.characters(number: 15)
      create_category(category_name)
      get(:suggest, controller_params(:q => category_name))
      assert_response(200)
      actual_response = parse_response(response.body)
      expect(1).to(eq(actual_response["application_categories"].size))
      expect(category_name).to(eq(actual_response["application_categories"][0]["name"]))
      expect([:id, :created_at, :updated_at, :name].sort).to(eq(actual_response["application_categories"][0].symbolize_keys.keys.sort))
    end
    it("suggest for search given no of results") do
      (1..5).each { |n| create_category("TextEditor_#{n}") }
      [2, 4].each do |no_of_results|
        get(:suggest, controller_params(:search_term => "texteditor", :no_of_results => ("#{no_of_results}")))
        assert_response(200)
        actual_response = parse_response(response.body)
        expect(no_of_results).to(eq(actual_response["application_categories"].size))
      end
    end
    it("suggest for search given no of results with search term in q") do
      (1..5).each { |n| create_category("Spreedsheeet#{n}") }
      [2, 4].each do |no_of_results|
        get(:suggest, controller_params(:q => "spreedsheeet", :no_of_results => ("#{no_of_results}")))
        assert_response(200)
        actual_response = parse_response(response.body)
        expect(no_of_results).to(eq(actual_response["application_categories"].size))
      end
    end
    it("suggest for search with less than 2 chars") do
      search_term = "a"
      get(:suggest, controller_params(:search_term => search_term))
      assert_response(400)
      match_json([bad_request_error_pattern("search_term", :too_long_too_short, :element_type => "characters", :current_count => search_term.length, :min_count => (ApiConstants::MIN_SUGGEST_TERM_LENGTH), :max_count => (ApiConstants::MAX_LENGTH_STRING))])
    end
    it("suggest for search with more than 255 chars") do
      search_term = ("a" * 256)
      get(:suggest, controller_params(:search_term => search_term))
      assert_response(400)
      match_json([bad_request_error_pattern("search_term", :too_long_too_short, :element_type => "characters", :current_count => search_term.length, :min_count => (ApiConstants::MIN_SUGGEST_TERM_LENGTH), :max_count => (ApiConstants::MAX_LENGTH_STRING))])
    end
    it("suggest for search with less than 2 chars with search term in q") do
      search_term = "a"
      get(:suggest, controller_params(:q => search_term))
      assert_response(400)
      match_json([bad_request_error_pattern("q", :too_long_too_short, :element_type => "characters", :current_count => search_term.length, :min_count => (ApiConstants::MIN_SUGGEST_TERM_LENGTH), :max_count => (ApiConstants::MAX_LENGTH_STRING))])
    end
    it("suggest for search with more than 255 chars with search term in q") do
      search_term = ("a" * 256)
      get(:suggest, controller_params(:q => search_term))
      assert_response(400)
      match_json([bad_request_error_pattern("q", :too_long_too_short, :element_type => "characters", :current_count => search_term.length, :min_count => (ApiConstants::MIN_SUGGEST_TERM_LENGTH), :max_count => (ApiConstants::MAX_LENGTH_STRING))])
    end
    it("suggest with invalid no of results") do
      get(:suggest, controller_params(:no_of_results => "invalid"))
      assert_response(400)
      match_json([bad_request_error_pattern("no_of_results", :invalid_no_of_results, :max_value => (ApiConstants::MAX_SUGGEST_RESULTS), :code => :datatype_mismatch)])
    end
    it("suggest with invalid value for no of results") do
      get(:suggest, controller_params(:no_of_results => 0))
      assert_response(400)
      match_json([bad_request_error_pattern("no_of_results", :invalid_no_of_results, :max_value => (ApiConstants::MAX_SUGGEST_RESULTS))])
    end
    it("suggest with invalid field") do
      get(:suggest, controller_params(:invalid => "invalid"))
      assert_response(400)
      match_json([bad_request_error_pattern("invalid", :invalid_field)])
    end
    after do
      Cmdb::ApplicationCategory.destroy_all
    end
  end
end
