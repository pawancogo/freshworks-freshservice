# frozen_string_literal: true
require 'spec_helper'

describe Itil::AnalyticReportsController do

  class Request
    def initialize(path)
      @path = path
    end

    def path
      @path
    end
  end

  before(:each) do
    allow_any_instance_of(described_class).to receive(:user_authorization_token).and_return('')
    allow_any_instance_of(described_class).to receive(:current_user).and_return(@agent)
    allow_any_instance_of(described_class).to receive(:classic_ui_enabled?).and_return(true)
    # Ensure the around_action :select_shard finds a shard for @account.full_domain.
    # The local test DB may not have a DomainMapping row for that exact domain
    # (see spec/lib/middleware/trusted_ip_spec.rb for the same pattern).
    # `pod_info: nil` short-circuits ApplicationConcern#determine_pod so the
    # request is served on the current pod instead of attempting a redirect.
    shard = double('Shard', shard_name: ShardMapping.first&.shard_name || 'shard_1', ok?: true, account_id: @account.id, pod_info: nil)
    allow(ShardMapping).to receive(:lookup_with_domain).and_return(shard)
    allow(Sharding).to receive(:run_on_shard).and_yield
  end

  context 'Analytics freshvisuals url - when path present' do
    before(:each) do
      allow_any_instance_of(described_class).to receive(:request).and_return(Request.new('/analytics/reports/MZUots/page/1'))
    end

    it 'should contain route information' do
      route = 'reports/MZUots/page/1'
      class_obj = described_class.new
      class_obj.send(:freshvisuals_url)
      expect(class_obj.instance_variable_get(:@freshvisuals_url)).to include("&route=#{CGI.escape(route)}")
    end
  end

  context 'Analytics freshvisuals url - when path not present' do
    before(:each) do
      allow_any_instance_of(described_class).to receive(:request).and_return(Request.new('/analytics'))
    end

    it 'should not contain route information' do
      class_obj = described_class.new
      class_obj.send(:freshvisuals_url)
      expect(class_obj.instance_variable_get(:@freshvisuals_url)).to_not include('&route=')
    end
  end

  context 'Analytics - Interstellar custom event' do
    it 'should push custom event to FM' do
      allow(Rails.env).to receive(:production?).and_return(true)
      key = Redis::RedisKeys::COMPLETED_FM_EVENTS % { account_id: @account.id }
      BaseRedis.remove_key(key)
      controller.instance_variable_set(:@current_user, @agent)
      get :analytics
      expect(response.status).to eq(200)
      expect((BaseRedis.get_expiry(key) != -1)).to be_truthy
      expect(BaseRedis.get_key(key).to_i).to eq(2**FreshmarketerConcern::FM_EVENT_MAPPINGS['analytics'])
    end
  end

  describe '#set_selected_tab' do
    let(:controller_instance) { described_class.new }

    before do
      allow(controller_instance).to receive(:current_account).and_return(@account)
    end

    context 'when er_unified_analytics is enabled and can_show_insights is true' do
      before do
        allow(@account).to receive(:er_unified_analytics?).and_return(true)
        allow(@account).to receive(:can_show_insights?).and_return(true)
      end

      it 'sets selected_tab to :ai_insights_analytics' do
        controller_instance.send(:set_selected_tab)
        expect(controller_instance.instance_variable_get(:@selected_tab)).to eq(:ai_insights_analytics)
      end
    end

    context 'when er_unified_analytics is enabled and can_show_insights is false' do
      before do
        allow(@account).to receive(:er_unified_analytics?).and_return(true)
        allow(@account).to receive(:can_show_insights?).and_return(false)
      end

      it 'sets selected_tab to :new_analytics' do
        controller_instance.send(:set_selected_tab)
        expect(controller_instance.instance_variable_get(:@selected_tab)).to eq(:new_analytics)
      end
    end

    context 'when er_unified_analytics is disabled' do
      before do
        allow(@account).to receive(:er_unified_analytics?).and_return(false)
      end

      it 'sets selected_tab to :new_analytics' do
        controller_instance.send(:set_selected_tab)
        expect(controller_instance.instance_variable_get(:@selected_tab)).to eq(:new_analytics)
      end
    end
  end

  describe '#ai_insights_unified_analytics?' do
    let(:controller_instance) { described_class.new }

    before do
      allow(controller_instance).to receive(:current_account).and_return(@account)
    end

    it 'returns true only when both er_unified_analytics? and can_show_insights? are true' do
      allow(@account).to receive(:er_unified_analytics?).and_return(true)
      allow(@account).to receive(:can_show_insights?).and_return(true)
      expect(controller_instance.send(:ai_insights_unified_analytics?)).to be true
    end

    it 'returns false when er_unified_analytics? is false' do
      allow(@account).to receive(:er_unified_analytics?).and_return(false)
      allow(@account).to receive(:can_show_insights?).and_return(true)
      expect(controller_instance.send(:ai_insights_unified_analytics?)).to be false
    end

    it 'returns false when can_show_insights? is false' do
      allow(@account).to receive(:er_unified_analytics?).and_return(true)
      allow(@account).to receive(:can_show_insights?).and_return(false)
      expect(controller_instance.send(:ai_insights_unified_analytics?)).to be false
    end
  end

  describe '#set_page_heading' do
    let(:controller_instance) { described_class.new }

    it 'derives the heading translation key from @selected_tab :ai_insights_analytics' do
      controller_instance.instance_variable_set(:@selected_tab, :ai_insights_analytics)
      controller_instance.send(:set_page_heading)
      expect(controller_instance.instance_variable_get(:@page_heading_key)).to eq('header.tabs.ai_insights_analytics')
    end

    it 'derives the heading translation key from @selected_tab :new_analytics' do
      controller_instance.instance_variable_set(:@selected_tab, :new_analytics)
      controller_instance.send(:set_page_heading)
      expect(controller_instance.instance_variable_get(:@page_heading_key)).to eq('header.tabs.new_analytics')
    end
  end

  describe '#insights_subpath_requested?' do
    let(:controller_instance) { described_class.new }

    it 'returns true when the request path is /analytics/freddy-insights' do
      allow(controller_instance).to receive(:request).and_return(Request.new('/analytics/freddy-insights'))
      expect(controller_instance.send(:insights_subpath_requested?)).to be true
    end

    it 'returns true for nested freddy-insights routes' do
      allow(controller_instance).to receive(:request).and_return(Request.new('/analytics/freddy-insights/dashboards/123'))
      expect(controller_instance.send(:insights_subpath_requested?)).to be true
    end

    it 'returns false for /analytics' do
      allow(controller_instance).to receive(:request).and_return(Request.new('/analytics'))
      expect(controller_instance.send(:insights_subpath_requested?)).to be false
    end

    it 'returns false for other analytics subpaths' do
      allow(controller_instance).to receive(:request).and_return(Request.new('/analytics/reports/MZUots/page/1'))
      expect(controller_instance.send(:insights_subpath_requested?)).to be false
    end
  end

  describe '#redirect_stale_insights_path' do
    let(:controller_instance) { described_class.new }

    before do
      allow(controller_instance).to receive(:current_account).and_return(@account)
      allow(controller_instance).to receive(:analytics_path).and_return('/analytics')
    end

    context 'when path is /analytics/freddy-insights' do
      before do
        allow(controller_instance).to receive(:request).and_return(Request.new('/analytics/freddy-insights'))
      end

      context 'and the user cannot show insights' do
        before do
          allow(@account).to receive(:can_show_insights?).and_return(false)
        end

        it 'redirects to analytics_path' do
          expect(controller_instance).to receive(:redirect_to).with('/analytics')
          controller_instance.send(:redirect_stale_insights_path)
        end
      end

      context 'and the user can show insights' do
        before do
          allow(@account).to receive(:can_show_insights?).and_return(true)
        end

        it 'does not redirect' do
          expect(controller_instance).not_to receive(:redirect_to)
          controller_instance.send(:redirect_stale_insights_path)
        end
      end
    end

    context 'when path is /analytics' do
      before do
        allow(controller_instance).to receive(:request).and_return(Request.new('/analytics'))
      end

      context 'and the user cannot show insights' do
        before do
          allow(@account).to receive(:can_show_insights?).and_return(false)
        end

        it 'does not redirect' do
          expect(controller_instance).not_to receive(:redirect_to)
          controller_instance.send(:redirect_stale_insights_path)
        end
      end
    end

    context 'when path is a non-insights analytics subpath' do
      before do
        allow(controller_instance).to receive(:request).and_return(Request.new('/analytics/reports/MZUots/page/1'))
        allow(@account).to receive(:can_show_insights?).and_return(false)
      end

      it 'does not redirect' do
        expect(controller_instance).not_to receive(:redirect_to)
        controller_instance.send(:redirect_stale_insights_path)
      end
    end
  end

  describe 'GET #analytics with stale /analytics/freddy-insights URL' do
    before do
      controller.instance_variable_set(:@current_user, @agent)
      allow(controller).to receive(:current_account).and_return(@account)
      controller.instance_variable_set(:@current_portal, @account.main_portal_from_cache)
    end

    context 'when the account can no longer show insights' do
      before do
        allow(@account).to receive(:can_show_insights?).and_return(false)
      end

      it 'redirects to the analytics path' do
        get :analytics, params: { path: 'freddy-insights' }
        expect(response).to redirect_to(analytics_path)
      end
    end

    context 'when the account can still show insights' do
      before do
        allow(@account).to receive(:can_show_insights?).and_return(true)
      end

      it 'does not redirect and serves the analytics page' do
        get :analytics, params: { path: 'freddy-insights' }
        expect(response).not_to be_redirect
        expect(response.status).to eq(200)
      end
    end
  end

  # Ensures the analytics page header title follows the nav bar label. When the
  # unified analytics flag is ON and Freddy Insights is available, both the
  # nav bar entry and the page heading must resolve to the AI Insights &
  # Analytics string. Otherwise they must fall back to Analytics.
  describe 'GET #analytics page header title' do
    render_views

    before do
      controller.instance_variable_set(:@current_user, @agent)
      allow(controller).to receive(:current_account).and_return(@account)
      # See note in the previous describe block: stubbing current_account
      # bypasses retrieve_current_account, so seed @current_portal so the
      # rendered layout's page_title helper does not blow up.
      controller.instance_variable_set(:@current_portal, @account.main_portal_from_cache)
      allow(@account).to receive(:analytic_reports_migrated?).and_return(true)
    end

    def page_heading
      Nokogiri::HTML(response.body).at_css('h1.page-heading')&.text&.strip
    end

    context 'when er_unified_analytics is enabled and can_show_insights is true' do
      before do
        allow(@account).to receive(:er_unified_analytics?).and_return(true)
        allow(@account).to receive(:can_show_insights?).and_return(true)
      end

      it 'renders the header using the ai_insights_analytics tab label' do
        get :analytics
        expect(response.status).to eq(200)
        expect(assigns(:selected_tab)).to eq(:ai_insights_analytics)
        expect(assigns(:page_heading_key)).to eq('header.tabs.ai_insights_analytics')
        expect(page_heading).to eq(I18n.t('header.tabs.ai_insights_analytics'))
      end
    end

    context 'when er_unified_analytics is enabled and can_show_insights is false' do
      before do
        allow(@account).to receive(:er_unified_analytics?).and_return(true)
        allow(@account).to receive(:can_show_insights?).and_return(false)
      end

      it 'renders the header using the new_analytics tab label' do
        get :analytics
        expect(response.status).to eq(200)
        expect(assigns(:selected_tab)).to eq(:new_analytics)
        expect(assigns(:page_heading_key)).to eq('header.tabs.new_analytics')
        expect(page_heading).to eq(I18n.t('header.tabs.new_analytics'))
      end
    end

    context 'when er_unified_analytics is disabled' do
      before do
        allow(@account).to receive(:er_unified_analytics?).and_return(false)
      end

      it 'renders the header using the new_analytics tab label' do
        get :analytics
        expect(response.status).to eq(200)
        expect(assigns(:selected_tab)).to eq(:new_analytics)
        expect(assigns(:page_heading_key)).to eq('header.tabs.new_analytics')
        expect(page_heading).to eq(I18n.t('header.tabs.new_analytics'))
      end
    end
  end
end
