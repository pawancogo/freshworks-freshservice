# frozen_string_literal: true

require 'spec_helper'
RSpec.describe IntegrationServices::Services::Freshconnect::AccountUpdater do

  def proxy_obj
    Faraday::Response.new(status: 200, body: {})
  end

  it 'successfuly call to freshconnect teams' do
    allow_any_instance_of(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(proxy_obj)
    response = IntegrationServices::Services::Freshconnect::AccountUpdater.new(params: {portal_id: Account.current.main_portal.id}).call
    expect(response.status).to be 200
  end
end
