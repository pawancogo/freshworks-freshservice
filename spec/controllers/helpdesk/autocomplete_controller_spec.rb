# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Helpdesk::AutocompleteController do
  setup :activate_authlogic

  before(:each) do
    log_in(@agent)
    request.env['HTTP_ACCEPT'] = 'application/json'
  end

  it 'should return the requesters matching the initial text' do
    name = 'HelpdeskRequesterUser AutocompleteController'
    user = add_new_user(@account, { name: name })
    get :requester, params: { q: user.first_name }
    result = JSON.parse(response.body)['results']
    result.should be_an_instance_of(Array)
    result.first['id'].should be_eql(user.id)
    result.first['email'].should be_eql(user.email)
    result.first['value'].should be_eql(user.first_name)
    result.first['phone'].should be_eql(user.phone)
    result.first['mobile'].should be_eql(user.mobile)
  ensure
    user&.destroy
  end
end
