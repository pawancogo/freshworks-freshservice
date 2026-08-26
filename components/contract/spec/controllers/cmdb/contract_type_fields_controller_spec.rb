require_relative '../../spec_helper'

describe Cmdb::ContractTypeFieldsController do
	setup :activate_authlogic

	before_all do
		@account.cmdb_contract_types.where(is_default: false).destroy_all
	end

	before do
		@account.reload
		login_admin
		@cntr_type = @account.cmdb_contract_types.create({name: 'CTFType1', description: 'CTFType1 - description'})
	end

	describe "#new" do
		it "should go to the New page" do
			get :new, :format => 'html'
			expect(response).to be_successful
			response.body.should =~ /New Contract Type/
			response.should render_template "cmdb/contract_type_fields/edit"
		end
	end

	describe "#edit" do
		it "should go to the New page" do
			get :edit, params: { :id => @cntr_type.contract_type_id }, :format => 'html'
			expect(response).to be_successful
			response.body.should =~ /Edit Contract Type/
			response.should render_template "cmdb/contract_type_fields/edit"
		end

		it "should display license fields for software contract type" do
			get :edit, params: { :id => Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software] }, :format => 'html'
			expect(response).to be_successful
			response.body.should =~ /Edit Contract Type/
			response.body.should =~ /License Type/
			response.body.should =~ /License Key/
			response.should render_template "cmdb/contract_type_fields/edit"
		end
	end

	describe "#new contract type" do
		it "should create a new contract type" do
			put :update, params: { :id => 'update', :cmdb_contract_type => { :name => 'New Type'}, :new_form => true, :jsonData => '[]' }, :format => 'html'
			@cntr = @account.cmdb_contract_types.last
			@cntr.name.should be_eql('New Type')
			response.should redirect_to cmdb_contract_types_path
		end
	end

	describe "#update" do
		it "should update the contract type" do
			put :update, params: { id: @cntr_type.contract_type_id, cmdb_contract_type: { name: 'CTFType1 - Updated'}, jsonData: "[{\"label\": \"TestField1\", \"field_type\": \"custom_text\", \"required\": true, \"visible_in_renewal\": true, \"id\": null, \"field_options\": null, \"action\": \"create\", \"custom_field_choices_attributes\": []}]" }, format: 'html'
			@cntr_type.reload
			@cntr_type.name.should be_eql('CTFType1 - Updated')
			response.should redirect_to cmdb_contract_types_path
		end

		it "should fail updating the contract type - because of duplicate fields" do
			put :update, params: { id: @cntr_type.contract_type_id, cmdb_contract_type: { name: 'CTFType1 - Updated'}, jsonData: "[{\"label\": \"TestField1\", \"field_type\": \"custom_text\", \"required\": true, \"visible_in_renewal\": true, \"id\": null, \"field_options\": null, \"action\": \"create\", \"custom_field_choices_attributes\": []}, {\"label\": \"TestField1\", \"field_type\": \"custom_text\", \"required\": true, \"visible_in_renewal\": true, \"id\": null, \"field_options\": null, \"action\": \"create\", \"custom_field_choices_attributes\": []}]" }, format: 'html'
			response.should redirect_to edit_cmdb_contract_type_field_path(@cntr_type.contract_type_id)
			flash[:error].should =~ /Name has already been taken/
			@cntr_type.fields.select {|e| e[:field_type] == CustomFields::Constants::CUSTOM_FIELD_PROPS[:custom_text][:type] }.count.should be_eql(1)
		end

		it "should throw error and discard fields that exceeds field limit while updating the contract type" do
			fields = []
			(1..11).each do |i|
				fields << "{\"label\": \"TextField#{i}\", \"field_type\": \"custom_paragraph\", \"required\": false, \"visible_in_renewal\": false, \"id\": null, \"field_options\": {}, \"action\": \"create\", \"custom_field_choices_attributes\": []}"
			end
			fields_data = "["+fields.join(", ")+"]"
			put :update, params: { :id => @cntr_type.contract_type_id, :cmdb_contract_type => { :name => 'CTFType1 - Updated'}, :jsonData => fields_data }, :format => 'html'
			@cntr_type.reload
			response.should redirect_to edit_cmdb_contract_type_field_path(@cntr_type.contract_type_id)
			flash[:error].should =~ /You are not allowed to create more fields of this type/
			@cntr_type.fields.select {|e| e[:field_type] == CustomFields::Constants::CUSTOM_FIELD_PROPS[:custom_paragraph][:type]  }.count.should be_eql(10)
		end
	end
end
