require_relative '../../spec_helper'

describe Cmdb::FinanceController do
  include Cmdb::CmdbTestHelper

	setup :activate_authlogic

	before do
		@account.reload
		login_admin
	end

	describe "#index" do

		it "should go to the index page" do
			5.times { create_finance_depreciation }
			get :index, :format => 'html'
			expect(response).to be_successful
			response.should render_template "cmdb/finance/index"
			assigns[:depreciations].each do |fd|
				response.body.should =~ /#{fd.name}/
			end 
		end

	end

end
