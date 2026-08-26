# frozen_string_literal: true
require_relative '../../spec_helper'

describe Workato::ConnectionsController do
  routes { Workato::Engine.routes }

  before { setup }

  def setup
    super
    allow_any_instance_of(Workato::Client).to(receive(:make_rest_call).and_return({json_data: { result: {id: 1} }}))
    allow_any_instance_of(Workato::Client).to(receive(:fetch_tenant).and_return(nil))
    @account.add_feature :connector_apps
    @account.reload
    @account.clear_account_features_cache
  end

  describe '#index' do
    it 'should list connections' do
      get :index, format: 'json'
      expect(response).to be_successful
    end
  end

  describe '#update' do
    it 'should update connection' do
      put :update, params: {id: 1, provider: 'freshservice'}, format: 'json'
      expect(response).to be_successful
    end
  end
end
