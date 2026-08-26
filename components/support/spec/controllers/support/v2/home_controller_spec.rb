# frozen_string_literal: true

require 'spec_helper'
require_relative Rails.root.join('components/offboarding/spec/offboarding_helper.rb')

describe Support::V2::HomeController do
  include OffboardingHelper
  setup :activate_authlogic

  before(:each) do
    allow_any_instance_of(Account).to receive(:support_v2?).and_return(true)
  end

  before_all do
    @account = Account.fetch_by_id(@account.id)
    @account.make_current
    @account.features.open_solutions.create
    @account.features.anonymous_tickets.create
    user = add_new_user(@account)
    user.make_current
    @user = create_dummy_customer
  end

  describe 'GET #index' do
    context 'During non_logged_in case' do

      context 'when portal features are open to anybody' do
        it 'renders support_v2 layout' do
          get 'index'
          response.should render_template 'support_v2'
        end
        it 'should redirected to cname support home when skip param flag is not set' do
          get 'index', params: { logged_out: true }
          response.should render_template 'support_v2'
        end
        it 'should redirected to cname support home when there is a login error' do
          get 'index', params: { login_error: true }
          response.should render_template 'support_v2'
        end
      end

      context 'When :open_solutions and :anonymous_ticket features are disabled' do
        it 'redirects to support login' do
          Account.current.features.open_solutions.destroy
          Account.current.features.anonymous_tickets.destroy
          signup_feature = Account.current.features?(:signup_link)
          Account.current.features.signup_link.destroy if signup_feature
          get 'index'
          response.should redirect_to '/support/login'
        ensure
          Account.current.features.signup_link.create if signup_feature
        end

        it 'should redirected to cname support login when skip param flag is set' do
          redis_key = Itil::RedisKeys::SKIP_LOGOUT_PARAM % { account_id: Account.current.id }
          BaseRedis.set_key(redis_key, true)
          Account.current.features.open_solutions.destroy
          Account.current.features.anonymous_tickets.destroy
          signup_feature = Account.current.features?(:signup_link)
          Account.current.features.signup_link.destroy if signup_feature
          get 'index', params: { logged_out: true }
          response.should redirect_to '/support/login'
        ensure
          Account.current.features.signup_link.create if signup_feature
        end
      end
    end

    context 'During logged_in case' do
      it 'renders support_v2 layout' do
        log_in(@user)
        get 'index'
        response.should render_template 'support_v2'
      end
    end

    context 'should logged_in case for employee offboarding flag is enabled' do
      it 'renders support_v2 layout' do
        begin
        enable_offboarding_feature_and_flags
        log_in(@user)
        get 'index'
        response.should render_template 'support_v2'
        ensure
          disable_offboarding_feature_and_flags
          # disabling offboarding flags will disable support v2 flag as well which is relevant for other tests
          @account.enable_support_v2
        end
      end
    end

    context 'when self host google font flag is enabled for account' do
      context 'when all the fonts preferences are same' do
        it 'renders the font from freshservice assets' do
          log_in(@user)
          # stub
          allow_any_instance_of(Portal::Template).to receive(:preferences).and_return({'bg_color' => '#ebeff3', 'header_color' => '#ffffff', 'footer_color' => '#ffffff', 'baseFont' => 'Roboto', 'textColor' => '#12344d', 'headingsFont' => 'Roboto', 'headingsColor' => '#12344d', 'secondaryFont' => 'Roboto', 'secondaryColor' => '#475867', 'linkColor' => '#2c5cc5', 'linkColorHover' => '#283da5', 'nav_background' => '#ffffff', 'nav_active' => '#2c5cc5', 'nav_hover' => '#ebeff3', 'nonResponsive' => 'false', 'fontWeightSemibold' => '700', 'fontWeightBold' => '900', 'headingsWeightSemibold' => '600', 'headingsWeightBold' => '700', 'secondaryWeightSemibold' => '600', 'secondaryWeightBold' => '700'}.with_indifferent_access)
          # stub
          BaseRedis.set_key(Redis::RedisKeys::SELF_HOST_FONT, true)
          get 'index'
          expect(response.body).to include "<link href='https://assets.freshservice.com/portal-fonts/css/v2-roboto.css' rel='stylesheet' type='text/css'>"
          BaseRedis.remove_key(Redis::RedisKeys::SELF_HOST_FONT)
        end
      end
      context 'when more than one google font is preferred' do
        it 'renders multiple fonts from freshservice assets' do
          log_in(@user)
          # stub
          allow_any_instance_of(Portal::Template).to receive(:preferences).and_return({'bg_color' => '#ebeff3', 'header_color' => '#ffffff', 'footer_color' => '#ffffff', 'baseFont' => 'Roboto', 'textColor' => '#12344d', 'headingsFont' => 'Arvo', 'headingsColor' => '#12344d', 'secondaryFont' => 'Lato', 'secondaryColor' => '#475867', 'linkColor' => '#2c5cc5', 'linkColorHover' => '#283da5', 'nav_background' => '#ffffff', 'nav_active' => '#2c5cc5', 'nav_hover' => '#ebeff3', 'nonResponsive' => 'false', 'fontWeightSemibold' => '700', 'fontWeightBold' => '900', 'headingsWeightSemibold' => '600', 'headingsWeightBold' => '700', 'secondaryWeightSemibold' => '600', 'secondaryWeightBold' => '700'}.with_indifferent_access)
          # stub
          BaseRedis.set_key(Redis::RedisKeys::SELF_HOST_FONT, true)
          get 'index'
          expect(response.body).to include "<link href='https://assets.freshservice.com/portal-fonts/css/v2-roboto.css' rel='stylesheet' type='text/css'>"
          expect(response.body).to include "<link href='https://assets.freshservice.com/portal-fonts/css/v2-arvo.css' rel='stylesheet' type='text/css'>"
          expect(response.body).to include "<link href='https://assets.freshservice.com/portal-fonts/css/v2-lato.css' rel='stylesheet' type='text/css'>"
          BaseRedis.remove_key(Redis::RedisKeys::SELF_HOST_FONT)
        end
      end
      context 'loads google font api' do
        it 'when account has GOOGLE_FONT_ACCOUNTS' do
          log_in(@user)
          # stub
          allow_any_instance_of(Portal::Template).to receive(:preferences).and_return({'bg_color' => '#ebeff3', 'header_color' => '#ffffff', 'footer_color' => '#ffffff', 'baseFont' => 'Roboto', 'textColor' => '#12344d', 'headingsFont' => 'Roboto', 'headingsColor' => '#12344d', 'secondaryFont' => 'Roboto', 'secondaryColor' => '#475867', 'linkColor' => '#2c5cc5', 'linkColorHover' => '#283da5', 'nav_background' => '#ffffff', 'nav_active' => '#2c5cc5', 'nav_hover' => '#ebeff3', 'nonResponsive' => 'false', 'fontWeightSemibold' => '700', 'fontWeightBold' => '900', 'headingsWeightSemibold' => '600', 'headingsWeightBold' => '700', 'secondaryWeightSemibold' => '600', 'secondaryWeightBold' => '700'}.with_indifferent_access)
          # stub
          BaseRedis.set_key(Redis::RedisKeys::SELF_HOST_FONT, true)
          BaseRedis.sadd(Redis::RedisKeys::GOOGLE_FONT_ACCOUNTS, @account.id)
          get 'index'
          expect(response.body).to include "<link href='https://fonts.googleapis.com/css2?family=Roboto:wght@400;500;700&display=swap' rel='stylesheet' type='text/css'>"
          BaseRedis.remove_key(Redis::RedisKeys::SELF_HOST_FONT)
        end
      end
    end
    context 'when self host google font flag is disabled for account' do
      context 'when all the fonts preferences are same' do
        it 'render the fonts from google' do
          log_in(@user)
          # stub
          allow_any_instance_of(Portal::Template).to receive(:preferences).and_return({'bg_color' => '#ebeff3', 'header_color' => '#ffffff', 'footer_color' => '#ffffff', 'baseFont' => 'Roboto', 'textColor' => '#12344d', 'headingsFont' => 'Roboto', 'headingsColor' => '#12344d', 'secondaryFont' => 'Roboto', 'secondaryColor' => '#475867', 'linkColor' => '#2c5cc5', 'linkColorHover' => '#283da5', 'nav_background' => '#ffffff', 'nav_active' => '#2c5cc5', 'nav_hover' => '#ebeff3', 'nonResponsive' => 'false', 'fontWeightSemibold' => '700', 'fontWeightBold' => '900', 'headingsWeightSemibold' => '600', 'headingsWeightBold' => '700', 'secondaryWeightSemibold' => '600', 'secondaryWeightBold' => '700'}.with_indifferent_access)
          # stub
          BaseRedis.srem(Redis::RedisKeys::SELF_HOST_FONT_ACCOUNTS, @account.id)
          get 'index'
          expect(response.body).to include "<link href='https://fonts.googleapis.com/css2?family=Roboto:wght@400;500;700&display=swap' rel='stylesheet' type='text/css'>"
        end
      end
      context 'when more than one google font is preferred' do
        it 'renders multiple fonts from google' do
          log_in(@user)
          # stub
          allow_any_instance_of(Portal::Template).to receive(:preferences).and_return({'bg_color' => '#ebeff3', 'header_color' => '#ffffff', 'footer_color' => '#ffffff', 'baseFont' => 'Roboto', 'textColor' => '#12344d', 'headingsFont' => 'Arvo', 'headingsColor' => '#12344d', 'secondaryFont' => 'Lato', 'secondaryColor' => '#475867', 'linkColor' => '#2c5cc5', 'linkColorHover' => '#283da5', 'nav_background' => '#ffffff', 'nav_active' => '#2c5cc5', 'nav_hover' => '#ebeff3', 'nonResponsive' => 'false', 'fontWeightSemibold' => '700', 'fontWeightBold' => '900', 'headingsWeightSemibold' => '600', 'headingsWeightBold' => '700', 'secondaryWeightSemibold' => '600', 'secondaryWeightBold' => '700'}.with_indifferent_access)
          # stub
          BaseRedis.srem(Redis::RedisKeys::SELF_HOST_FONT_ACCOUNTS, @account.id)
          get 'index'
          expect(response.body).to include "<link href='https://fonts.googleapis.com/css2?family=Roboto:wght@400;500;700&family=Arvo:wght@400;700&family=Lato:wght@400;700;900&display=swap' rel='stylesheet' type='text/css'>"
        end
      end
      context 'When domain Not ready exception is raised' do
        it 'renders domain not found error' do
          allow(controller).to receive(:index).and_raise(DomainNotReady)
          get :index
          expect(response).to have_http_status(:not_found)
          expect(response).to render_template('errors/invalid_domain')
        end
      end
    end
  end

  describe 'GET #day_pass' do
    before_all do
      @agent = add_test_agent(@account, occasional: true, role: Role.find_by(name: 'Account Admin').id)
      log_in(@agent)
      @agent.make_current
    end
    context 'when day_pass_revamp flag is enabled' do
      it 'when day pass is granted, render 200 response' do
        allow_any_instance_of(AuthenticationSystem).to receive(:current_user).and_return(@agent)
        allow_any_instance_of(Subscription).to receive(:trial?).and_return(false)
        allow_any_instance_of(User).to receive(:day_pass_granted_on).and_return(false)
        allow_any_instance_of(DayPassConfig).to receive(:are_passes_available?).and_return(true)
        get 'day_pass', format: 'json'
        expect(response.status).to eq 200
        expect(response.body).to eq({success: true}.to_json)
      end
      it 'when day pass is not granted, render 403 response' do
        allow_any_instance_of(AuthenticationSystem).to receive(:current_user).and_return(@agent)
        allow_any_instance_of(Subscription).to receive(:trial?).and_return(false)
        allow_any_instance_of(User).to receive(:day_pass_granted_on).and_return(false)
        allow_any_instance_of(DayPassConfig).to receive(:are_passes_available?).and_return(false)
        allow_any_instance_of(DayPassConfig).to receive(:grant_day_pass).and_return(false)
        get 'day_pass', format: 'json'
        expect(response.status).to eq 403
        expect(response.body).to eq({success: false}.to_json)
      end
    end
  end

  describe 'GET #day_pass' do
    before_all do
      @agent = add_test_agent(@account, occasional: true, role: Role.find_by(name: 'Account Admin').id)
      log_in(@agent)
      @agent.make_current
    end
    context 'when day_pass_revamp flag is enabled' do
      it 'when day pass is granted, render 200 response' do
        allow_any_instance_of(AuthenticationSystem).to receive(:current_user).and_return(@agent)
        allow_any_instance_of(Subscription).to receive(:trial?).and_return(false)
        allow_any_instance_of(User).to receive(:day_pass_granted_on).and_return(false)
        allow_any_instance_of(DayPassConfig).to receive(:are_passes_available?).and_return(true)
        get 'day_pass', format: 'json'
        expect(response.status).to eq 200
        expect(response.body).to eq({success: true}.to_json)
      end
      it 'when day pass is not granted, render 403 response' do
        allow_any_instance_of(AuthenticationSystem).to receive(:current_user).and_return(@agent)
        allow_any_instance_of(Subscription).to receive(:trial?).and_return(false)
        allow_any_instance_of(User).to receive(:day_pass_granted_on).and_return(false)
        allow_any_instance_of(DayPassConfig).to receive(:are_passes_available?).and_return(false)
        allow_any_instance_of(DayPassConfig).to receive(:grant_day_pass).and_return(false)
        get 'day_pass', format: 'json'
        expect(response.status).to eq 403
        expect(response.body).to eq({success: false}.to_json)
      end
    end
  end
end
