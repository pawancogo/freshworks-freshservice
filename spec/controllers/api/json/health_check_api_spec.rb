require 'spec_helper'

describe HealthCheckController do
  include APIAuthHelper
  include S3Helper

  before(:each) do
    request.host = @account.full_domain
    http_login(@agent)
    clear_json
    stub_s3_writes
  end

  it "should show success in index" do
    get :index, { :format => 'json' }
    response.body.should =~ /success/
  end
end