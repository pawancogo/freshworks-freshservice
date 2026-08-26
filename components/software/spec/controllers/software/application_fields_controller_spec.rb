require_relative '../../spec_helper'
Dir.glob("#{Rails.root}/api/app/controllers/cmdb/application_fields_controller.rb") do |file|
  require(file)
end
module Software
  RSpec.describe ApplicationFieldsController, type: :controller, v2_controller: true do
    routes { Software::Engine.routes }
    SAM_DEFAULT_FIELD_NAMES = ["name", "description", "status", "application_type", "manufacturer_id", "category_id", "user_id", "notes"].deep_freeze
    before(:each) do
      setup
    end
    before_all do
      feature_setup
      software_form_setup
    end
    def feature_setup
      @account.features.cmdb.create unless @account.features_included?(:cmdb)
    end
    def software_form_setup
      @account.cmdb_application_form.destroy if @account.cmdb_application_form
      sam_form = @account.build_cmdb_application_form(:name => "Default Software Form".freeze, :fields => Itil::SoftwareDefaultFields.get_default_fields)
      sam_form.module_id = 3
      sam_form.save!
    end
    def request_params
      { :version => "_", :format => :json }
    end
    it("unauthorized access") do
      feature_setup
      @account.features.cmdb.destroy if @account.features_included?(:cmdb)
      get(:index, controller_params)
      assert_response(403)
      @account.features.cmdb.create
    end
    it("valid authorized access") do
      feature_setup
      get(:index, controller_params)
      assert_response(200)
    end
    it("software default fields") do
      name_exists = false
      description_exists = false
      status_exists = false
      application_type_exists = false
      publisher_exists = false
      category_exists = false
      user_exists = false
      notes_exists = false
      get(:index, controller_params)
      assert_response(200)
      response_data = JSON.parse(@response.body)
      response_data["application_fields"].each do |field|
        case field["name"]
        when "name" then
          name_exists = (field["required"] == true)
        when "description" then
          description_exists = true
        when "status" then
          status_exists = true
        when "application_type" then
          application_type_exists = (field["required"] == true)
        when "manufacturer_id" then
          publisher_exists = true
        when "category_id" then
          category_exists = true
        when "user_id" then
          user_exists = true
        when "notes" then
          notes_exists = true
        end
        expect(true).to(eq(field["default"]))
        expect(false).to(eq(field["custom"]))
      end
      expect(true).to(eq(name_exists))
      expect(true).to(eq(description_exists))
      expect(true).to(eq(status_exists))
      expect(true).to(eq(application_type_exists))
      expect(true).to(eq(publisher_exists))
      expect(true).to(eq(category_exists))
      expect(true).to(eq(user_exists))
      expect(true).to(eq(notes_exists))
    end
    it("is deleted false for all mandatory fields") do
      assert_flag = false
      get(:index, controller_params)
      assert_response(200)
      json_data = JSON.parse(@response.body)
      json_data["application_fields"].each do |field|
        if (field["custom"] == false) and SAM_DEFAULT_FIELD_NAMES.include?(field["name"]) then
          expect(false).to(eq(field["deleted"]))
        end
      end
      expect(false).to(eq(assert_flag))
    end
    it("update default fields") do
      get(:index, controller_params)
      assert_response(200)
      response_data = JSON.parse(@response.body)
      size = response_data["application_fields"].length
      field_id = response_data["application_fields"][(size - 1)]["id"]
      response_data["application_fields"][(size - 1)]["required"] = true
      updated_params = { :application_field => response_data["application_fields"].to_json }
      post(:update, construct_params(updated_params))
      assert_response(200)
      response_data = JSON.parse(@response.body)
      updated_field = response_data["application_fields"].select do |field|
        field if (field["id"] == field_id)
      end.first
      expect(true).to(eq(updated_field["required"]))
    end
    it("modify position default fields") do
      get(:index, controller_params)
      assert_response(200)
      response_data = JSON.parse(@response.body)
      size = response_data["application_fields"].length
      field_id1 = response_data["application_fields"][0]
      field_id2 = response_data["application_fields"][(size - 1)]
      response_data["application_fields"][(size - 1)]["position"] = 1
      response_data["application_fields"][0]["position"] = size
      updated_params = { :application_field => response_data["application_fields"].to_json }
      post(:update, construct_params(updated_params))
      assert_response(200)
      response_data = JSON.parse(@response.body)
      updated_field1 = response_data["application_fields"][0]
      updated_field2 = response_data["application_fields"][(size - 1)]
      expect(field_id1["name"]).to(eq(updated_field1["name"]))
      expect(field_id2["name"]).to(eq(updated_field2["name"]))
    end
    it("create custom fields") do
      begin
        (custom_field = get_a_custom_field
        faked_response = { :docId => @account.cmdb_application_form.service_form_id, :form_id => @account.cmdb_application_form.id, :bundle_id => ([]), :account_id => 1, :coll_id => "Cmdb::ApplicationForm", :prod_id => "freshservice_test", :organisation_id => nil, :name => "Default Software Form", :title => "", :description => "", :updated_at => "2023-02-26 11:57:34", :created_at => "2023-02-26 11:57:33", :deleted => false, :active => false, :compressed => false, :fields => ([{ :id => "59db11bd-542b-4b39-90cd-e2f34b8612ac", :account_id => 1, :form_id => @account.cmdb_application_form.id, :parent_id => nil, :name => ("cf_#{@custom_field_label.gsub(" ", "_").underscore}"), :column_name => "cf_decimal01", :label => (@custom_field_label), :type => 1010, :field_options => ({}), :custom => true, :editable => true, :position => 1, :deleted => false, :required => false, :visible => true, :column_type_blob => false, :nodegroup_skip => false, :validatable => true, :builder => true, :internal => true, :derived => false, :encrypted => false, :reference => ({ :form_id => nil, :field_id => nil }), :field_class => "", :choices => ([]), :fields => ([]), :link => "", :regex => ({}), :placeholder => "Enter value for your custom field for unit test", :default_value => nil, :hint => nil, :created_at => "2023-02-26 11:57:34", :updated_at => "2023-02-26 11:57:34" }, { :id => "bbce77df8a82392f0a47b789e097a1aea107", :account_id => 1, :form_id => @account.cmdb_application_form.id, :parent_id => nil, :name => "name", :column_name => nil, :label => "Name", :type => 1001, :field_options => ({}), :custom => false, :editable => true, :position => 2, :deleted => false, :required => true, :visible => true, :column_type_blob => false, :nodegroup_skip => false, :validatable => true, :builder => true, :internal => true, :derived => false, :encrypted => false, :reference => ({ :form_id => nil, :field_id => nil }), :field_class => "", :choices => ([]), :fields => ([]), :link => "", :regex => ({}), :placeholder => "", :default_value => nil, :hint => nil, :created_at => "2023-02-26 11:57:33", :updated_at => "2023-02-26 11:57:34" }, { :id => "118c4eb4376140b71258cd4ed14cbd62a8ef", :account_id => 1, :form_id => @account.cmdb_application_form.id, :parent_id => nil, :name => "description", :column_name => nil, :label => "Description", :type => 1008, :field_options => ({}), :custom => false, :editable => true, :position => 3, :deleted => false, :required => false, :visible => true, :column_type_blob => false, :nodegroup_skip => false, :validatable => true, :builder => true, :internal => true, :derived => false, :encrypted => false, :reference => ({ :form_id => nil, :field_id => nil }), :field_class => "", :choices => ([]), :fields => ([]), :link => "", :regex => ({}), :placeholder => "", :default_value => nil, :hint => nil, :created_at => "2023-02-26 11:57:33", :updated_at => "2023-02-26 11:57:34" }, { :id => "cace61b64d6797447c991f04e639132366fc", :account_id => 1, :form_id => @account.cmdb_application_form.id, :parent_id => nil, :name => "status", :column_name => nil, :label => "Status", :type => 1003, :field_options => ({}), :custom => false, :editable => true, :position => 4, :deleted => false, :required => false, :visible => true, :column_type_blob => false, :nodegroup_skip => false, :validatable => true, :builder => true, :internal => true, :derived => false, :encrypted => false, :reference => ({ :form_id => nil, :field_id => nil }), :field_class => "", :choices => ([]), :fields => ([]), :link => "", :regex => ({}), :placeholder => "", :default_value => nil, :hint => nil, :created_at => "2023-02-26 11:57:33", :updated_at => "2023-02-26 11:57:34" }, { :id => "1a790eb4be0eb66708c6aa6d6c95fee19c49", :account_id => 1, :form_id => @account.cmdb_application_form.id, :parent_id => nil, :name => "application_type", :column_name => nil, :label => "Type", :type => 1003, :field_options => ({}), :custom => false, :editable => true, :position => 5, :deleted => false, :required => true, :visible => true, :column_type_blob => false, :nodegroup_skip => false, :validatable => true, :builder => true, :internal => true, :derived => false, :encrypted => false, :reference => ({ :form_id => nil, :field_id => nil }), :field_class => "", :choices => ([]), :fields => ([]), :link => "", :regex => ({}), :placeholder => "", :default_value => nil, :hint => nil, :created_at => "2023-02-26 11:57:33", :updated_at => "2023-02-26 11:57:34" }, { :id => "2bf119fc304c91d81227185ca863003d9c11", :account_id => 1, :form_id => @account.cmdb_application_form.id, :parent_id => nil, :name => "manufacturer_id", :column_name => nil, :label => "Publisher", :type => 1003, :field_options => ({}), :custom => false, :editable => true, :position => 6, :deleted => false, :required => false, :visible => true, :column_type_blob => false, :nodegroup_skip => false, :validatable => true, :builder => true, :internal => true, :derived => false, :encrypted => false, :reference => ({ :form_id => nil, :field_id => nil }), :field_class => "", :choices => ([]), :fields => ([]), :link => "", :regex => ({}), :placeholder => "", :default_value => nil, :hint => nil, :created_at => "2023-02-26 11:57:33", :updated_at => "2023-02-26 11:57:34" }, { :id => "9bc3648fe85bd79076d1c97dfed60bed8330", :account_id => 1, :form_id => @account.cmdb_application_form.id, :parent_id => nil, :name => "category_id", :column_name => nil, :label => "Category", :type => 1003, :field_options => ({}), :custom => false, :editable => true, :position => 7, :deleted => false, :required => false, :visible => true, :column_type_blob => false, :nodegroup_skip => false, :validatable => true, :builder => true, :internal => true, :derived => false, :encrypted => false, :reference => ({ :form_id => nil, :field_id => nil }), :field_class => "", :choices => ([]), :fields => ([]), :link => "", :regex => ({}), :placeholder => "", :default_value => nil, :hint => nil, :created_at => "2023-02-26 11:57:33", :updated_at => "2023-02-26 11:57:34" }, { :id => "d9a2448e5150c3478f599cbf68ea48c3ec0c", :account_id => 1, :form_id => @account.cmdb_application_form.id, :parent_id => nil, :name => "user_id", :column_name => nil, :label => "Managed By", :type => 1003, :field_options => ({}), :custom => false, :editable => true, :position => 8, :deleted => false, :required => false, :visible => true, :column_type_blob => false, :nodegroup_skip => false, :validatable => true, :builder => true, :internal => true, :derived => false, :encrypted => false, :reference => ({ :form_id => nil, :field_id => nil }), :field_class => "", :choices => ([]), :fields => ([]), :link => "", :regex => ({}), :placeholder => "", :default_value => nil, :hint => nil, :created_at => "2023-02-26 11:57:33", :updated_at => "2023-02-26 11:57:34" }, { :id => "427f313a446c7b462fa872a035d6ed824da9", :account_id => 1, :form_id => @account.cmdb_application_form.id, :parent_id => nil, :name => "notes", :column_name => nil, :label => "Notes", :type => 1008, :field_options => ({}), :custom => false, :editable => true, :position => 9, :deleted => false, :required => false, :visible => true, :column_type_blob => false, :nodegroup_skip => false, :validatable => true, :builder => true, :internal => true, :derived => false, :encrypted => false, :reference => ({ :form_id => nil, :field_id => nil }), :field_class => "", :choices => ([]), :fields => ([]), :link => "", :regex => ({}), :placeholder => "", :default_value => nil, :hint => nil, :created_at => "2023-02-26 11:57:33", :updated_at => "2023-02-26 11:57:34" }]), :avatars => ({}), :version => 2, :form_options => ({ :unique_attributes => "name, label" }) }
        if EnvHelper.mock_formserv? then
          stub_request(:put, /#{FORMSERV_CONFIG["formserv_url"]}/).to_return(:status => 200, :body => faked_response.to_json)
        end
        post(:update, construct_params(custom_field))
        assert_response(200)
        response_data = JSON.parse(@response.body)
        updated_field = response_data["application_fields"].select do |field|
          field if (field["label"] == @custom_field_label)
        end.first
        expect(1).to(eq(updated_field["position"]))
        expect(false).to(eq(updated_field["default"]))
        expect("decimal").to(eq(updated_field["dom_type"]))
        existing_field = response_data["application_fields"].select do |field|
          field if (field["name"] == "name")
        end.first
        expect(2).to(eq(existing_field["position"])))
      ensure
        WebMock.reset!
      end
    end
    it("deleted custom field") do
      assert_flag = false
      post(:update, construct_params(get_a_custom_field(true)))
      assert_response(200)
      original_wrapper = controller.class._wrapper_options
      controller.class.wrap_parameters false
      get(:index, controller_params)
      assert_response(200)
      controller.class._wrapper_options = original_wrapper
      json_data = JSON.parse(@response.body)
      json_data["application_fields"].each do |field|
        assert_flag = true if (field["label"] == @custom_field_label)
      end
      expect(false).to(eq(assert_flag))
    end
    it("custom default name") do
      assert_flag = false
      params = get_a_custom_field
      updated_params = JSON.parse(params[:application_field])
      updated_params[0]["label"] = "\u0645\u0631\u062D\u0628\u0627"
      params[:application_field] = updated_params.to_json
      post(:update, construct_params(params))
      assert_response(200)
      original_wrapper = controller.class._wrapper_options
      controller.class.wrap_parameters false
      get(:index, controller_params)
      assert_response(200)
      controller.class._wrapper_options = original_wrapper
      json_data = JSON.parse(@response.body)
      json_data["application_fields"].each do |field|
        assert_flag = true if (field["name"] == "cf_")
      end
      expect(false).to(eq(assert_flag))
    end
    def get_a_custom_field(deleted = false)
      @custom_field_label = Faker::Name.name
      { :application_field => [{ :default => false, :position => 1, :deleted => deleted, :required => false, :label => (@custom_field_label), :placeholder => "Enter value for your custom field for unit test", :type => 1010, :choices => ([]), :fields => ([]), :field_options => ({}), :dom_type => "decimal", :custom => true }].to_json }
    end
  end
end
