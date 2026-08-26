require 'spec_helper'

RSpec.describe Admin::DepartmentFieldsController do
  include DepartmentFieldsHelper

  setup :activate_authlogic

  before(:each) do
    login_admin
    @default_department_fields = JSON.parse(department_fields_as_json @account.department_form_from_cache.active_fields)
  end

  context "success" do
    it "should go to the index page" do
      get 'index'
      expect(response.body).to match("Customizing your department fields")
      expect(response.body).to match("Domains for this Department")
    end

    it "should go to the department fields json" do
      get 'index', :format => "json"
      data_json = JSON.parse(response.body)
      expect((data_json[0]["label"])).to eql "Department Name"
    end

    it "should create a custom field after sanitizing label text" do
      custom_label = "<svg/onload=alert(1)>SanitizeLabel</svg>"
      put :update, params: { :jsonData => @default_department_fields.push(
          department_cf_params({ :type=>"text", :field_type=>"custom_text", :label=> custom_label}).merge!(:action => "create")
        ).to_json }

      sanitized_label_text = RailsFullSanitizer.sanitize(custom_label)
      expect(assigns(:fields_to_render).detect { |field| field.label == sanitized_label_text }.label).to eql sanitized_label_text
    end
  end
  context 'when account mode is msp', account_mode: :msp do
    it "should go to the index page" do
      get 'index'
      expect(response.body).to match("Customizing your department fields")
      expect(response.body).not_to match("Domains for this Department")
    end
  end

    it "should create a custom field with unique name for label having non-english characters" do
      custom_label = "சிரிப்பு"
      put :update, params: { jsonData: @default_department_fields.push(
          department_cf_params({ type: 'text', field_type: 'custom_text', label: custom_label }).merge!(action: 'create')
        ).to_json }
      expect(assigns(:fields_to_render).detect { |field| field.label == custom_label }.name).not_to eql 'cf_'
    end

  context "failures" do
    it "should throw error while adding duplicate custom field" do
      put :update, params: { :jsonData => @default_department_fields.push(
          department_cf_params({ :type=>"text", :field_type=>"custom_text", :label=> "DuplicateField"}).merge!(:action => "create")
        ).to_json }
      # Stubbing the request here as we are asserting the validation errors which cannot be handled through faked response.
      stub_request(:put, /#{FORMSERV_CONFIG["formserv_url"]}/).to_return(status: 400, body: {"status":400, "code":1015, "message":"Multiple Fields with same attribute cannot be created", "link":"", "developerMessage":"attribute 'name' : 'cf_duplicatefield' already exists"}.to_json) if EnvHelper.mock_formserv?
      put :update, params: { :jsonData => @default_department_fields.push(
          department_cf_params({ :type=>"text", :field_type=>"custom_text", :label=> "DuplicateField"}).merge!(:action => "create")
        ).to_json }
      expect(flash[:error]).to match("#{I18n.t('company_field.name_already_exists', field_name: "DuplicateField")}")
    end

    it "should throw error while adding duplicate custom field in non-english characters" do
      custom_label = 'இளமை'
      put :update, params: { jsonData: @default_department_fields.push(
          department_cf_params({ type: 'text', field_type: 'custom_text', label:  custom_label}).merge!(action: 'create')
        ).to_json }
      # Stubbing the request here as we are asserting the validation errors which cannot be handled through faked response.
      stub_request(:put, /#{FORMSERV_CONFIG["formserv_url"]}/).to_return(status: 400, body: {"status":400, "code":1015, "message":"Multiple Fields with same attribute cannot be created", "link":"", "developerMessage":"attribute 'label' : '#{custom_label}' already exists"}.to_json) if EnvHelper.mock_formserv?
      put :update, params: { jsonData: @default_department_fields.push(
          department_cf_params({ type:'text', field_type:'custom_text', label: custom_label}).merge!(action: 'create')
        ).to_json }
      expect(flash[:error]).to match("#{I18n.t('company_field.name_already_exists', field_name: custom_label)}")
    end

    it "should throw error while updating default field in msp account" do
      @account.features.msp_plugin.create
      # Stubbing the request here as we are asserting the validation errors which cannot be handled through faked response.
      stub_request(:put, /#{FORMSERV_CONFIG["formserv_url"]}/).to_return(status: 400, body: {"status":400, "code":1015, "message":"Multiple Fields with same attribute cannot be created", "link":"", "developerMessage":"attribute 'label' : 'Department Name' already exists"}.to_json) if EnvHelper.mock_formserv?
      put :update, params: { :jsonData => @default_department_fields.push(
          department_cf_params({ :type=>"text", :field_type=>"custom_text", :label=> "Department Name"}).merge!(:action => "create")
        ).to_json }
      expect(flash[:error]).to match("#{I18n.t('company_field.default_field_update_error', default_field_name: "Department Name")}")
      @account.features.msp_plugin.destroy
    end

    it "should delete the existing custom field" do
      custom_label = "DeleteField"
      put :update, params: { :jsonData => @default_department_fields.push(
        department_cf_params({ :type=>"text", :field_type=>"custom_text", :label=> custom_label}).merge!(:action => "create")
        ).to_json }
      expect(assigns(:fields_to_render).detect { |field| field.label == custom_label }.label).to eql custom_label
      @default_department_fields = JSON.parse(department_fields_as_json @account.department_form_from_cache.active_fields)
      put :update, params: { :jsonData => @default_department_fields.push(
          department_cf_params({ :type=>"text", :field_type=>"custom_text", :label=> custom_label}).merge!(:action => "delete", :id => assigns(:fields_to_render).detect { |field| field.label == custom_label }.id)
        ).to_json }
      expect(assigns(:fields_to_render).detect { |field| field.label == custom_label }).to be_nil
    end

    it "should throw error while exceeding max custom field" do
      10.times do |index| @default_department_fields.push(department_cf_params({ :type=>"checkbox", :field_type=>"custom_checkbox", :label=> "Custom Label #{index}"}).merge!(:action => "create")) end
      put :update, params: { :jsonData => @default_department_fields.push(
          department_cf_params({ :type=>"checkbox", :field_type=>"custom_checkbox", :label=> "Custom Field"}).merge!(:action => "create")
        ).to_json }
      expect(flash[:error]).to match("#{I18n.t('company_field.maximum_field_reached', field_name: 'custom_field')}")
    end

    it "should throw error while form updates fails" do
      allow_any_instance_of(DepartmentForm).to receive(:update).and_raise('Exception')
      put :update, params: { :jsonData => @default_department_fields.push(
          department_cf_params({ :type=>"text", :field_type=>"custom_text", :label=> "SanitizeLabel"}).merge!(:action => "create")
        ).to_json }
      expect(flash[:error]).to match("#{I18n.t('company_field.form_error')}")
    end
  end
end
