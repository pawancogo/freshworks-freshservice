require_relative '../../spec_helper'

module Cmdb
  RSpec.describe VendorFieldsController, type: :controller, v2_controller: true do
    routes { Cmdb::Engine.routes }
    VENDOR_DEFAULT_FIELD_NAMES = ["name", "primary_contact", "phone", "email", "mobile", "description", "address", "country", "state", "city", "zip"]
    include(Cmdb::VendorFieldsTestHelper)
    include(JsonPattern)
    before do
      setup
      @account.vendor_form.destroy if @account.vendor_form
      vendor_form = Itil::VendorForm.new(:name => "Default Vendor Form", :fields => vendor_default_fields)
      vendor_form.save!
    end
    it("index") do
      get(:index, controller_params)
      assert_response(200)
    end
    it("index for default fields") do
      get(:index, controller_params)
      assert_response(200)
      response_data = JSON.parse(response.body)
      expect(vendor_default_fields.size).to(eq(response_data["vendor_fields"].size))
      response_data["vendor_fields"].each do |field|
        expect(true).to(eq(field["default"]))
        expect(true).to(eq(field["required"])) if (field[:name] == "name")
      end
    end
    it("is deleted false for all mandatory fields") do
      get(:index, controller_params)
      assert_response(200)
      response_data = JSON.parse(@response.body)
      response_data["vendor_fields"].each do |field|
        if (field["custom"] == false) and VENDOR_DEFAULT_FIELD_NAMES.include?(field["name"]) then
          expect(false).to(eq(field["deleted"]))
        end
      end
    end
    it("update default fields") do
      get(:index, controller_params)
      assert_response(200)
      response_data = JSON.parse(@response.body)
      size = response_data["vendor_fields"].length
      field_id = response_data["vendor_fields"][(size - 1)]["id"]
      response_data["vendor_fields"][(size - 1)]["required"] = true
      updated_params = { :vendor_field => response_data["vendor_fields"].to_json }
      post(:update, construct_params(updated_params))
      assert_response(200)
      response_data = JSON.parse(@response.body)
      updated_field = response_data["vendor_fields"].select do |field|
        field if (field["id"] == field_id)
      end.first
      expect(true).to(eq(updated_field["required"]))
    end
    it("delete custom field") do
      assert_flag = false
      post(:update, construct_params(vendor_custom_field(true)))
      assert_response(200)
      original_wrapper = controller.class._wrapper_options
      controller.class.wrap_parameters false
      get(:index, controller_params)
      assert_response(200)
      controller.class._wrapper_options = original_wrapper
      json_data = JSON.parse(@response.body)
      json_data["vendor_fields"].each do |field|
        assert_flag = true if (field["label"] == @custom_field_label)
      end
      expect(false).to(eq(assert_flag))
    end
    it("custom default name") do
      assert_flag = false
      params = vendor_custom_field
      updated_params = JSON.parse(params[:vendor_field])
      updated_params[0]["label"] = "\u0BAE\u0B95\u0BBF\u0BB4\u0BCD\u0B9A\u0BCD\u0B9A\u0BBF"
      params[:vendor_field] = updated_params.to_json
      post(:update, construct_params(params))
      assert_response(200)
      original_wrapper = controller.class._wrapper_options
      controller.class.wrap_parameters false
      get(:index, controller_params)
      assert_response(200)
      controller.class._wrapper_options = original_wrapper
      json_data = JSON.parse(@response.body)
      json_data["vendor_fields"].each do |field|
        assert_flag = true if (field["name"] == "cf_")
      end
      expect(false).to(eq(assert_flag))
    end
    it("delete default field") do
      get(:index, controller_params)
      assert_response(200)
      response_data = JSON.parse(@response.body)
      response_data["vendor_fields"][0]["deleted"] = true
      response_data["vendor_fields"][0]["action"] = "delete"
      updated_params = { :vendor_field => response_data["vendor_fields"].to_json }
      post(:update, construct_params(updated_params))
      assert_response(200)
      get(:index, controller_params)
      json_data = JSON.parse(@response.body)
      expect(response_data["vendor_fields"][0]["name"]).to(eq(json_data["vendor_fields"][0]["name"]))
    end
  end
end
