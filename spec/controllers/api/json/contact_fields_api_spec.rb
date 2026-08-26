require 'spec_helper'

describe Admin::ContactFieldsController do
	include APIAuthHelper

	before(:each) do
		request.host = @account.full_domain
		http_login(@agent)
	end

	it "should list all the contact_fields" do
        get :index, :format => 'json'
        result = parse_json(response)
        expected = (response.status == 200) && (compare_api_keys(result.first["contact_field"].keys, APIHelper::CONTACT_FIELDS_ATTRIBS)) 
        expected.should be(true)
	end

end
		
