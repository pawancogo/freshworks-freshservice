# frozen_string_literal: true
require 'spec_helper'
module Itil
  RSpec.describe DomainsController, type: :controller, v2_controller: true do
    before do
      setup
      @domain = Itil::Domain.new
      @domain.name = "freshworks.int"
      @domain.account_id = @account.id
      @domain.domain_source = 1
      @domain.save!
    end
    def request_params
      { version: "v2", format: :json }
    end
    it "index" do
      get(:index, controller_params)
      assert_response(200)
      json_data = JSON.parse(@response.body)
      expect(json_data["domains"].length).to(eq(1))
    end
    it "index with valid paginate" do
      get(:index, controller_params(page: 1, per_page: 5))
      assert_response(200)
    end
    it "index with invalid paginate" do
      get(:index, controller_params(page: "invalid", per_page: "invalid"))
      assert_response(400)
    end
    it "index with filter domain source" do
      get(:index, controller_params(filter: ("[{\"condition\":\"domain_source\",\"operator\":\"is\",\"value\":\"#{@domain.domain_source}\"}]")))
      assert_response(200)
      json_data = JSON.parse(@response.body)
      expect(json_data["domains"].length).to(eq(1))
      expect(json_data["domains"][0]["id"]).to(eq(@domain.id))
    end

  end
end
