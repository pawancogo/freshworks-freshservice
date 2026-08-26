# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Solution::ChannelArticlesController do
  routes { Solution::Engine.routes }

  before do
    setup
    stub_private_api
    @user = add_test_agent(@account).make_current
  end

  describe '#index' do
    context 'when folder id is not present' do
      it 'forbids the request' do
        get :index
        assert_response(403)
      end
    end

    context 'when folder id is present' do
      it 'renders the response' do
        get(:index, params: { folder_id: 1 }, format: 'json')
        assert_response(200)
      end
    end
  end

  describe '#show' do
    it 'renders article blueprint' do
      get(:show, params: { id: 1}, format: 'json')
      assert_response(200)
    end
  end
end
