# frozen_string_literal: true
require 'spec_helper'

describe ReactController do
  setup :activate_authlogic

  before(:each) do
    allow_any_instance_of(Portal).to receive(:fav_icon_url).and_return(nil)
  end

  it 'should call index' do
    request.env['PATH_INFO'] = '/b/'
    @controller.send(:index)
    assert_response :success
    expect(assigns(:is_react_page)).to be(true)
  end

  it 'should call set selected tab' do
    request.env['PATH_INFO'] = '/b/'
    @controller.send(:set_selected_tab)
    assert_response :success
    expect(assigns(:selected_tab)).to be(:react)
  end

  it 'sets selected_tab to :ai_agents when path is ai-studio' do
    request.env['PATH_INFO'] = '/b/ai-studio'
    @controller.send(:set_selected_tab)
    assert_response :success
    expect(assigns(:selected_tab)).to be(:ai_agents)
  end

  it 'should call choose layout' do
    request.env['PATH_INFO'] = '/b/'
    expect(@controller.send(:choose_layout)).to eql('application')
    assert_response :success
  end

  it 'should render react full page layout' do
    allow_any_instance_of(ReactController).to receive(:react_full_page?).and_return(true)
    expect(@controller.send(:choose_layout)).to eql('react_full_page')
    assert_response :success
  end

  it 'should render react content layout' do
    allow_any_instance_of(ReactController).to receive(:pjax_request?).and_return(true)
    allow_any_instance_of(ReactController).to receive(:modern_ui_path).and_return('/b/posts')
    expect(@controller.send(:choose_layout)).to eql('reactcontent')

    allow_any_instance_of(ReactController).to receive(:modern_ui_path).and_return(nil)
    expect(@controller.send(:choose_layout)).to eql('reactcontent')
  end

  it 'when user is not logged in - stores location and redirects to login page' do
    allow_any_instance_of(ReactController).to receive(:redirect_to).and_return('success')
    request.env['PATH_INFO'] = '/b/posts'
    expect(@controller.send(:redirect_to_support)).to eq('success')
    expect(session[:return_to]).to eq('/b/posts')
  end

  it 'should not redirect if agent is logged in' do
    request.env['PATH_INFO'] = '/b/posts'
    log_in(@agent)
    expect(@controller.send(:redirect_to_support)).to eq(nil)
    assert_response :success
  end

  it 'should redirect if requester is logged in' do
    allow_any_instance_of(ReactController).to receive(:redirect_to).and_return('success')
    request.env['PATH_INFO'] = '/b/posts'
    requester = add_new_user(@account, { active: true })
    log_in(requester)
    expect(@controller.send(:redirect_to_support)).to eq('success')
    assert_response :success
  end

  it 'should call check privilege' do
    allow_any_instance_of(ReactController).to receive(:params).and_return({ controller: 'react', action: 'all' })
    allow_any_instance_of(ReactController).to receive(:redirect_to_support).and_return('/support/home')
    log_in(@agent)

    allow_any_instance_of(ReactController).to receive(:performed?).and_return(true)
    expect(@controller.send(:check_privilege)).to be_blank
    assert_response :success

    begin
      allow_any_instance_of(ReactController).to receive(:performed?).and_return(false)
      expect(@controller.send(:check_privilege)).to be_blank
      assert_response :success
    rescue
      assert_response :success
    end
  end

  context 'it should verify the bootstrap_account method in react helper' do
    it 'should call bootstrap_account' do
      log_in(@agent)
      @controller.bootstrap_account
      assert_response :success

      cloned_instance = Account.current.current_instance || FactoryBot.create(:cloned_instance, { name: 'Prod', status: 'completed' })
      allow_any_instance_of(Account).to receive(:cloned_instance).and_return(cloned_instance)
      @controller.bootstrap_account
      assert_response :success
    end
  end

  context 'it should verify the bootstrap_user method in react helper' do
    it 'should call bootstrap_user' do
      log_in(@agent)
      @controller.bootstrap_user
      assert_response :success

      allow_any_instance_of(User).to receive(:agent?).and_return(false)
      @controller.bootstrap_user
      assert_response :success
    end
  end

  it 'should verify esm_admin_module? with shared fields path' do
    log_in(@agent)
    request.env['PATH_INFO'] = '/shared-fields'
    expect(@controller.send(:esm_admin_module?)).to eq(true)
  end

  describe '#ai_agents_module?' do
    it 'returns true when the path matches ai-studio' do
      request.env['PATH_INFO'] = '/b/ai-studio'
      expect(@controller.send(:ai_agents_module?)).to be true
    end

    it 'returns false for non ai-studio paths' do
      request.env['PATH_INFO'] = '/b/'
      expect(@controller.send(:ai_agents_module?)).to be false
    end
  end

  describe '#verify_ai_agents_access' do
    it 'does not redirect when user.show_ai_agents? is true' do
      log_in(@agent)
      allow_any_instance_of(User).to receive(:show_ai_agents?).and_return(true)
      request.env['PATH_INFO'] = '/b/ai-studio'
      @controller.send(:verify_ai_agents_access)
      expect(response).not_to be_redirect
    end

    it 'redirects to root when user.show_ai_agents? is false' do
      log_in(@agent)
      allow(@agent).to receive(:show_ai_agents?).and_return(false)
      request.env['PATH_INFO'] = '/b/ai-studio'
      get :index
      expect(response).to redirect_to(root_path)
    end
  end

  describe 'before_action :verify_ai_agents_access' do
    it 'redirects to root when GET /b/ai-studio and user does not have show_ai_agents access' do
      log_in(@agent)
      allow_any_instance_of(User).to receive(:show_ai_agents?).and_return(false)
      request.env['PATH_INFO'] = '/b/ai-studio'
      get :index
      expect(response).to redirect_to(root_path)
    end

    it 'allows access when GET /b/ai-studio and user has show_ai_agents access' do
      log_in(@agent)
      allow_any_instance_of(User).to receive(:show_ai_agents?).and_return(true)
      request.env['PATH_INFO'] = '/b/ai-studio'
      get :index
      expect(response).not_to be_redirect
    end
  end
end
