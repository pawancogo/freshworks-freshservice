require 'spec_helper'

describe Cmdb::ItemsController do
  include APIAuthHelper
  include Cmdb::CmdbTestHelper
  include Cmdb::ProductHelper

  setup :activate_authlogic

  before(:each) do
    http_login(@agent)
  end

  let(:ci_type) { create_ci_type }
  let(:config_item) { create_config_item }
  let(:second_config_item) { create_config_item }
  let(:relationship) { create_cmdb_relationship }

  describe "#associate" do
    it "should Associate a Forward Relationship" do
      post :associate, format: :json, params: { id: config_item.display_id, type_id: ["#{second_config_item.id}"], type: "ci_type", relationship_type_id: relationship.id, relationship_type: "forward_relationship" }, content_type: 'application/json'
      result = parse_json(response)
      result_relationship_type_id = result.map { |a| a['relationship_type_id'] }
      result_relationship_type = result.map { |a| a['relationship_type'] }
      expect(result).not_to be_empty
      expect(result_relationship_type_id).to include(relationship.id)
      expect(result_relationship_type).to include('forward_relationship')
    end

    it "should Associate a Backward Relationship" do
      post :associate, format: :json, params: { id: config_item.display_id, type_id: ["#{second_config_item.id}"], type: "ci_type", relationship_type_id: relationship.id, relationship_type: "backward_relationship" }, content_type: 'application/json'
      result = parse_json(response)
      result_relationship_type_id = result.map { |a| a['relationship_type_id'] }
      result_relationship_type = result.map { |a| a['relationship_type'] }
      expect(result).not_to be_empty
      expect(result_relationship_type_id).to include(relationship.id)
      expect(result_relationship_type).to include('backward_relationship')
    end
  end

  describe "#detach_relationship" do
    it "should detach a Relationship" do
      cmdb_ci_rel = create_cmdb_ci_relationship(relationship.id, config_item.id)
      delete :detach_relationship, format: :json, params: { relationship_id: "#{cmdb_ci_rel.id}", id: "#{config_item.display_id}" }, content_type: 'application/json'
      expect(response).to be_successful
      expect(config_item.ci_relationships.find_by(id: cmdb_ci_rel.id)).to be_nil
    end
  end

  describe "#relationships" do
    it "should list relationships of an asset" do
      cmdb_ci_rel = create_cmdb_ci_relationship(relationship.id, config_item.id, second_config_item.id)
      get :relationships, format: :json, params: { id: "#{config_item.display_id}" }, content_type: 'application/json'
      result = parse_json(response)
      expect(result['relationships']).to match_array(config_item.relationships.as_json)
    end
  end

  describe "#list" do
    it "should list assets based on name" do
      config_item.name = "abracadabra#{Time.now.to_i}"
      config_item.save
      get :list, format: :json, params: { field: 'name', q: "#{config_item.name}" }, content_type: 'application/json'
      result = parse_json(response)
      expect(result['config_items'].first['display_id']).to eql(config_item.display_id)
    end

    it "should list assets based on asset_tag" do
      value = "LAP15FDMAC101#{Time.now.to_i}"
      config_item.asset_tag = value
      config_item.save
      get :list, format: :json, params: { field: 'asset_tag', q: value }, content_type: 'application/json'
      result = parse_json(response)
      expect(result['config_items'].first['display_id']).to eql(config_item.display_id)
    end

    it "should list assets based on serial_number" do
      hw_config_item = create_config_item({:ci_type_id => @account.ci_types.hardware})
      serial_number_name = @account.ci_type_fields.select{ |field| field.field_type == 'default_serial_number' }.first.name
      value = "50016001#{Time.now.to_i}"
      hw_config_item.send("#{serial_number_name}=", "#{value}")
      hw_config_item.save
      get :list, format: :json, params: { field: 'serial_number', q: value }, content_type: 'application/json'
      result = parse_json(response)
      expect(result['config_items'].first['display_id']).to eql(hw_config_item.display_id)
    end
  end
end