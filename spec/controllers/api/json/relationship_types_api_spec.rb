require 'spec_helper'

describe Cmdb::RelationshipTypesController do
  include APIAuthHelper
  include Cmdb::CmdbTestHelper

  setup :activate_authlogic

  let(:relationship) { create_cmdb_relationship } 

  before(:each) do
    http_login(@agent)
  end

  describe "#list" do
    it "should list Relationship Types" do
      5.times { create_cmdb_relationship }
      get :list, :format => 'json'
      result = parse_json(response)
      expect(result.count).to eql(@account.relationship_types.count)
    end

    it 'should add additional info in the response for the account enabled business impact' do
      get :list, format: 'json'
      parse_json(response).first['additional_info'].should_not be_nil
    end
  end
end