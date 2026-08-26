# frozen_string_literal: true

require 'spec_helper'

describe Support::PreviewController do
  setup :activate_authlogic

  it 'should show a preview of the support portal' do
    login_admin
    get :index
    response.should render_template('support/preview/index')
  end

  describe 'Support V2 Preview' do
    before(:each) do
      allow_any_instance_of(Account).to receive(:support_v2?).and_return(true)
    end

    context 'when preview button is clicked in admin side' do
      it 'should render support preview template' do
        login_admin
        get :index
        expect(response).to have_http_status(:ok)
        expect(response).to render_template 'support/preview/index'
      end

      it 'should render support preview template with page' do
        login_admin
        get :index, params: {page: 1}
        expect(response).to have_http_status(:ok)
        expect(response).to render_template 'support/preview/index'
      end

      it 'should render support preview template with preview_url' do
        login_admin
        get :index, params: {preview_url: '/support/home'}
        expect(response).to have_http_status(:ok)
        expect(response).to render_template 'support/preview/index'
      end

      it 'should render support preview template with try_it_out as true' do
        login_admin
        get :index, params: {try_it_out: 'true'}
        expect(response).to have_http_status(:ok)
        expect(response).to render_template 'support/preview/index'
      end
    end
  end
end
