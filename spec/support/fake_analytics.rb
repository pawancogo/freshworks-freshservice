# frozen_string_literal: true

require 'sinatra/base'
class FakeAnalytics < Sinatra::Base
  post '/applications/users' do
    status 200
    headers 'Content-Type' => 'application/json'
    body('"User is deleted successfully"')
  end

  post '/applications/updateUser' do
    status 200
    headers 'Content-Type' => 'application/json'
    body('"User Updated Successfully!"')
  end

  post '/applications/reportgroups/transfer-ownership' do
    status 200
    headers 'Content-Type' => 'application/json'
    body('"Ownership transferred successfully for 0 reports"')
  end

  delete '/applications/tenants/:account' do
    status 200
    headers 'Content-Type' => 'application/json'
    body('"Tenant deleted successfully"')
  end

=begin

Specs can override this mocking behavior by stubbing requests as shown in the example below.
In this case, mocking is done by stubing the 'Itil::AnalyticReports::AuthHelper::USER_UPDATE_URL' with the status of 500.
Edit the stub according to the need.

Example:
stub_request(:post, Itil::AnalyticReports::AuthHelper::USER_UPDATE_URL).to_return(status: 500)
stub_request(:post, Itil::AnalyticReports::AuthHelper::TRANSFER_OWNERSHIP_URL).to_return(status: 200)
=end
end
