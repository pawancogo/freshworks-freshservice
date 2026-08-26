# frozen_string_literal: true
require 'spec_helper'

describe FlutterController do
  include MobileHelper

  setup :activate_authlogic

  context 'when user not logged in' do
    it 'access denied' do
      request.user_agent = "#{AppConfig[:app_name]}_Native_Android"
      request.env['PATH_INFO'] = '/f'
      get :index, format: :html
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    end
  end

  context 'when user is logged in' do

    context 'when user is a agent' do

      context 'loads the index page' do
        it 'access denied' do
          api_login
          request.env['PATH_INFO'] = '/f'
          get :index, format: :html
          expect(response).to have_http_status(404)
        end
      end

      context 'loads the specific flutter resource path' do
        it 'access denied' do
          api_login
          request.env['PATH_INFO'] = '/f/solutions/articles/filters/all_articles'
          get :index, params: { path: 'f/solutions/articles/filters/all_articles' }
          expect(response).to have_http_status(404)
        end
      end

    end

    context 'when user is a requester' do

      context 'loads the index page' do
        it 'serves 200 response' do
          @user = create_dummy_customer
          api_login(@user)
          request.env['PATH_INFO'] = '/f'
          get :index, format: :html
          # assert_response(200)
          expect(response).to have_http_status(:ok)
        end
      end

      context 'loads the specific flutter resource path' do
        it 'redirect to flutter app' do
          @user = create_dummy_customer
          api_login(@user)
          request.env['PATH_INFO'] = '/f/solutions/articles/filters/all_articles'
          get :index, params: { path: 'f/solutions/articles/filters/all_articles' }
          expect(response).to have_http_status(:redirect)
          expect(response.headers['Location']).to end_with('solutions/articles/filters/all_articles')
        end
      end

    end

  end

end
