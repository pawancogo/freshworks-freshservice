require_relative '../../spec_helper'

module Cmdb
  RSpec.describe ApiRelationshipTypesController, type: :controller, v2_controller: true do
    routes { Cmdb::Engine.routes }
    include(Cmdb::RelationshipTypesTestHelper)
    include(JsonPattern)
    before do
      setup
      common_setup
    end
    def common_setup
      @sample_relationship_types = []
      Cmdb::RelationshipTypesTestHelper::RELATIONSHIP_TYPES_PER_ACCOUNT.times do
        (@sample_relationship_types << @account.relationship_types.create(:forward_relationship => Faker::Name.name, :backward_relationship => Faker::Name.name, :downstream_impact => "true", :upstream_impact => "true"))
      end
    end
    it("index") do
      get(:index, controller_params)
      assert_response(200)
    end
    it("index for relationship types") do
      per_page = @account.relationship_types.count
      get(:index, controller_params(:per_page => per_page))
      actual_response = parse_response(response.body)
      @sample_relationship_types.each do |sample_relationship_type|
        assert_includes(actual_response["relationship_types"], construct_relationship_type(sample_relationship_type))
      end
    end
    it("index for relationship type business impact") do
      begin
        (
        per_page = @account.relationship_types.count
        get(:index, controller_params(:per_page => per_page))
        actual_response = parse_response(response.body)
        @sample_relationship_types.each do |sample_relationship_type|
          assert_includes(actual_response["relationship_types"], construct_relationship_type(sample_relationship_type))
        end)
      ensure
      end
    end
    it("index without cmdb") do
      begin
        (@account.features.cmdb.destroy
        @account.reload
        get(:index, controller_params)
        assert_response(403)
        match_json(request_error_pattern(:require_feature, :feature => "Cmdb")))
      ensure
        @account.features.cmdb.create
      end
    end
    it("index with link header") do
      per_page = (@account.relationship_types.count - 1)
      get(:index, controller_params(:per_page => per_page))
      assert_response(200)
      expect((JSON.parse(response.body)["relationship_types"].count == per_page)).to(be_truthy)
      expect(response.headers["Link"]).to(eq("<http://#{@request.host}/api/v2/relationship_types?per_page=#{per_page}&page=2>; rel=\"next\""))
      get(:index, controller_params(:per_page => per_page, :page => 2))
      assert_response(200)
      expect((JSON.parse(response.body)["relationship_types"].count == 1)).to(be_truthy)
      expect(response.headers["Link"]).to(be_nil)
    end
    it("index for relationship types private") do
      stub_private_api
      per_page = @account.relationship_types.count
      get(:index, controller_params(:per_page => per_page))
      actual_response = parse_response(response.body)
      @sample_relationship_types.each do |sample_relationship_type|
        assert_includes(actual_response["relationship_types"], construct_relationship_type(sample_relationship_type))
      end
    end
    after do
      @account.relationship_types.where(:id => (@sample_relationship_types)).delete_all
    end
  end
end
