# frozen_string_literal: true

require 'spec_helper'

RSpec.describe VueController, type: :controller do
  render_views
  setup :activate_authlogic

  describe '#index' do
    it 'sets the is_vue_page flag to true' do
      controller.send(:index)
      assert_response :success
      expect(assigns(:is_vue_page)).to be(true)
    end
  end

  describe '#check_privilege' do

    it 'should redirect to login page if user is not logged in' do
      allow(controller).to receive(:current_user).and_return(nil)
      allow(controller).to receive(:performed?).and_return(true)
      allow(controller).to receive(:store_location_and_login_url).and_return('/login')
      expect(controller).to receive(:redirect_to).with('/login').once
      request.env['PATH_INFO'] = '/itam/'
      expect(controller.send(:check_privilege)).to be_blank
    end

    it 'should not redirect to login page if agent has logged in' do
      log_in(@agent)
      allow(controller).to receive(:performed?).and_return(true)
      request.env['PATH_INFO'] = '/itam/'
      expect(controller.send(:check_privilege)).to be_blank
    end

    it 'should invoke parent class check_privilege if no response is returned in base class check_privilege', focus: true do
      log_in(@agent)
      expect_any_instance_of(ApplicationController).to receive(:check_privilege).once
      allow(controller).to receive(:performed?).and_return(false)
      request.env['PATH_INFO'] = '/itam/'
      expect(controller.send(:check_privilege)).to be_blank
    end
  end

  describe '#redirect_to_support' do

    context 'deny access if flag is not enaled' do

      it 'should deny access and redirect to login url' do
        request.env['PATH_INFO'] = '/itam/'
        expect(controller).to receive(:access_denied)
        controller.send(:deny_access)
      end
    end

    context 'when user is not logged in' do
      before do
        allow(controller).to receive(:current_user).and_return(nil)
        allow(controller).to receive(:store_location_and_login_url).and_return('/login')
      end

      it 'redirects to login page' do
        expect(controller).to receive(:redirect_to).with('/login')
        controller.send(:redirect_to_support)
      end
    end

    context 'when user is an agent' do
      let(:user) { double('User', agent?: true) }

      before do
        allow(controller).to receive(:current_user).and_return(user)
      end

      it 'does not redirect and returns early' do
        expect(controller).not_to receive(:redirect_to)
        controller.send(:redirect_to_support)
      end
    end

    context 'when user is not an agent' do
      let(:user) { double('User', agent?: false) }

      before do
        allow(controller).to receive(:current_user).and_return(user)
        allow(controller).to receive(:support_home_path).and_return('/support')
      end

      it 'redirects to support home path' do
        expect(controller).to receive(:redirect_to).with('/support')
        controller.send(:redirect_to_support)
      end
    end
  end

  describe '#vue_module_name' do

    context 'when modern_ui_path includes a mapped URL' do
      it 'returns the module name based on the path containing /itam/' do
        allow(controller).to receive(:modern_ui_path).and_return('/itam/tickets')
        expect(controller.send(:vue_module_name)).to eq(:vue)
      end
    end

    context 'when modern_ui_path does not include any mapped URL' do
      it 'returns nil when no URL matches' do
        allow(controller).to receive(:modern_ui_path).and_return('/unknown/path')
        expect(controller.send(:vue_module_name)).to be_nil
      end
    end

    context 'when memoization is tested' do
      it 'memoizes the result' do
        allow(controller).to receive(:modern_ui_path).and_return('/itam/tickets')
        # First call
        result1 = controller.send(:vue_module_name)
        # Second call should use memoized value
        result2 = controller.send(:vue_module_name)
        expect(result1).to eq(result2)
        expect(result1).to eq(:vue)
      end
    end
  end

  describe '#choose_layout' do

    context 'pjax_request? is true' do
      before do
        allow(controller).to receive(:pjax_request?).and_return(true)
      end

      it 'returns VUE_CONTENT_LAYOUT' do
        expect(controller.send(:choose_layout)).to eq('vuecontent')
      end
    end

    context 'when pjax_request? is false' do
      before do
        allow(controller).to receive(:pjax_request?).and_return(false)
      end

      it 'calls super and returns the parent layout' do
        expect(controller.send(:choose_layout)).to eq('application')
      end

    end
  end

  describe '#esm_admin_module?' do

    it 'should return false if path is not global module' do
      allow_any_instance_of(ActionDispatch::Request).to receive(:fullpath).and_return('/itam/vendor_fields')
      expect(controller.send(:esm_admin_module?)).to be_falsey
    end

    it 'should return true if path global module' do
      allow_any_instance_of(ActionDispatch::Request).to receive(:fullpath).and_return('/admin/vendor_fields')
      expect(controller.send(:esm_admin_module?)).to be_truthy
    end

  end
end
