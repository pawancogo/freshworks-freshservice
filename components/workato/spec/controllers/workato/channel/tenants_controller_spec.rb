# frozen_string_literal: true
require_relative '../../../spec_helper'

describe Workato::Channel::TenantsController do
  routes { Workato::Engine.routes }

  before { setup }

  def setup
    super
    allow_any_instance_of(Workato::Client).to(receive(:make_rest_call).and_return({ json_data: { id: 1 } }))
    allow_any_instance_of(Account).to(receive(:has_features?)).with([:itil_modules, :devops_platform]).and_return(true)
  end

  describe 'channel workato' do
    it 'should create tenant from devops microservice' do
      post :create, format: 'json'
      expect(response).to be_successful
    end
  end

end
