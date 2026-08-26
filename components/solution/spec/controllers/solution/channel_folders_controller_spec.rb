# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Solution::ChannelFoldersController do
  routes { Solution::Engine.routes }

  before do
    setup
    stub_private_api
    @user = add_test_agent(@account).make_current
  end

  describe '#index' do
    context 'when category id is not present' do
      it 'forbids the request' do
        get :index
        assert_response(403)
      end
    end

    context 'when category id is present' do
      it 'loads the category' do
        request.headers['Authorization'] = "Token #{JWT.encode({ iss: 'ams', exp: 2.days.from_now.to_i }, ::AuthHelper.get_service_secret('ams'))}"
        get(:index, params: { category_id: 2 }, format: 'json')
        assert_response(200)
        expect(JSON.parse(response.body)['folders'].size).to be_eql(1)
      end
    end

    context 'when the token in the request is not in jwt format' do
      it 'does not consider the request as ml request' do
        @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(@user.single_access_token, 'X')
        get(:index, params: { category_id: 2 }, format: 'json')
        assert_response(200)
        expect(JSON.parse(response.body)['folders'].size).to be_eql(1)
      end
    end

    context 'when the auth header is not available' do
        it 'does not consider the request as ml request' do
          get(:index, params: { category_id: 2 }, format: 'json')
          assert_response(200)
          expect(JSON.parse(response.body)['folders'].size).to be_eql(1)
        end
      end

    context 'when the request comes from an ml service' do
      context 'when the filter param is set as all' do
        it 'loads private folders too' do
          allow(controller).to receive(:ml_request?).and_return(true)
          get(:index, params: { category_id: 2, filter: 'all' }, format: 'json')
          assert_response(200)
          expect(JSON.parse(response.body)['folders'].size).to be_eql(1)
        end
      end

      context 'when the filter param is not set as all' do
        it 'loads only publicly visible folders' do
          allow(controller).to receive(:ml_request?).and_return(true)
          get(:index, params: { category_id: 2 }, format: 'json')
          assert_response(200)
          expect(JSON.parse(response.body)['folders'].size).to be_eql(1)
        end
      end
    end
  end
end
