# frozen_string_literal: true

require_relative '../../spec_helper'

module Solution
  RSpec.describe ConfigsController, type: :controller, v2_controller: true do
    routes { Solution::Engine.routes }
    include SolutionsHelper
    include ControllerTestHelper

    let(:draft_status) { Solution::Constants::STATUS_KEYS_BY_TOKEN[:draft] }
    let(:published_status) { Solution::Constants::STATUS_KEYS_BY_TOKEN[:published] }
    let(:config_type) { ::Config::TYPES[:solution_article] }

    def request_params
      { version: '_', format: :json }
    end

    before do
      setup
      stub_private_api
      add_test_agent(@account).make_current
    end

    after do
      @account.configs.where(config_type: config_type).delete_all
    end

    describe 'GET index' do
      it 'returns default draft config when no solution_article config row exists' do
        get :index, params: construct_params({})[:params]
        assert_response(:success)
        body = parse_response(response.body).deep_symbolize_keys
        expect(body[:config].deep_symbolize_keys).to eq({ status: draft_status })
      end

      it 'returns persisted config when a solution_article config exists' do
        @account.configs.create!(
          config_type: config_type,
          config: { status: published_status, custom: true }
        )
        get :index, params: construct_params({})[:params]
        assert_response(:success)
        body = parse_response(response.body).deep_symbolize_keys
        expect(body[:config][:status]).to eq(published_status)
        expect(body[:config][:custom]).to be true
      end
    end

    describe 'POST update' do
      it 'creates the config row when missing and returns 200' do
        new_config = { 'status' => published_status }
        expect do
          post :update, params: construct_params(config: new_config)[:params]
        end.to change { @account.configs.where(config_type: config_type).count }.from(0).to(1)
        assert_response(:success)
        expect(@account.configs.find_by(config_type: config_type).config.symbolize_keys).to include(status: published_status)
      end

      it 'updates an existing solution_article config' do
        row = @account.configs.create!(
          config_type: config_type,
          config: { status: draft_status }
        )
        post :update, params: construct_params(config: { status: published_status })[:params]
        assert_response(:success)
        expect(row.reload.config.symbolize_keys[:status]).to eq(published_status)
      end
    end
  end
end
