require_relative '../../spec_helper'

describe Cmdb::ContractTypesController do
  include Cmdb::CmdbTestHelper
  include Cmdb::VendorHelper
	include Contract::ContractConstants

	setup :activate_authlogic

	before_all do
		@cntr_type = @account.cmdb_contract_types.create!({:name => 'Type1', :description => 'Type1 - description'})
	end

	before do
		@account.reload
		login_admin
	end

	describe "#index" do
		it "should go to the New page" do
			get :index, :format => 'html'
			expect(response).to be_successful
			response.body.should =~ /Contract Types/
			#TO-DO : SAM - Temporarily hiding Software License type till SLM GA
			Contract::ContractConstants.type_names.except("Software License").keys.each do |name|
				response.body.should =~ /#{name}/
			end
			response.should render_template "cmdb/contract_types/index"
		end
	end

	describe "#check_name_availability" do
		it "should return true -- meaning the name is available" do
			get :check_name_availability, params: { :name => 'Type2' }, :format => 'json'
			expect(response).to be_successful
			JSON.parse(response.body)["available"].should be_eql(true)
		end

		it "should return false -- name already exists" do
			get :check_name_availability, params: { :name => 'Type1' }, :format => 'json'
			expect(response).to be_successful
			JSON.parse(response.body)["available"].should be_eql(false)
		end
	end

	describe "#destroy" do
		before do
			@account.reload
			@type_has_a_contract = @account.cmdb_contract_types.create!({:name => 'DestroyTest', :description => 'a contract is associated with this.'})
      create_itil_vendor
      @contract = create_contract(contract_type: @type_has_a_contract.contract_type_id, current_data_attributes: { cost: "#{rand(500..4000)}", start_date: "#{Time.zone.today.strftime('%Y/%m/%d')}", end_date: "#{rand(1.year.to_i).seconds.from_now.strftime('%Y/%m/%d')}"})
    end

		it "should destroy a contract type" do
			delete :destroy, params: { :id => @cntr_type.contract_type_id }, :format => 'json'
			@account.cmdb_contract_types.find_by(contract_type_id: @cntr_type.contract_type_id).should be nil
			response.should redirect_to cmdb_contract_types_path
		end

		it "should not destroy a contract type and throws a contract associated error" do
			delete :destroy, params: { :id => @type_has_a_contract.contract_type_id }, :format => 'json'
			@account.cmdb_contract_types.find_by(contract_type_id: @type_has_a_contract.contract_type_id).should_not be nil
			response.should redirect_to cmdb_contract_types_path
			flash[:info].include?("Cannot delete contract type when contracts are associated").should be_truthy
		end
	end
end
