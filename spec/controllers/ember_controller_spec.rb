# frozen_string_literal: true
require 'spec_helper'

describe EmberController do
  include MobileHelper
  include ClientHelper
  include WorkspacesHelper

  setup :activate_authlogic
  before(:each) do
    allow_any_instance_of(Portal).to receive(:fav_icon_url).and_return(nil)
  end

  it 'should call index' do
    request.env['PATH_INFO'] = '/a/dashboard/default'
    @controller.send(:index)
    assert_response :success
    expect(assigns(:is_ember_page)).to be(true)
  end

  describe '#redirect_to_advanced_itam' do
    it 'returns when path is not mapped to advanced itam' do
      request.env['PATH_INFO'] = '/a/dashboard'
      expect(@controller.send(:redirect_to_advanced_itam)).to be_nil
      expect(response).not_to be_redirect
    end

    it 'redirects to device42 url when module mapping and feature are enabled' do
      request.env['PATH_INFO'] = '/a/cloud-assets'
      allow(@controller).to receive(:current_account).and_return(@account)
      allow(@account).to receive(:itam_powered_from_device42?).and_return(true)
      allow(@account).to receive(:ham_enabled?).and_return(true)
      log_in(@agent)
      get :index
      expect(response).to redirect_to(ItamPathHelper::D42_ITAM_URL_MAP[:resource][:url])
    end

    it 'redirects to access denied when mapped feature is disabled' do
      request.env['PATH_INFO'] = '/a/cloud-assets'
      allow(@controller).to receive(:current_account).and_return(@account)
      allow(@account).to receive(:itam_powered_from_device42?).and_return(true)
      allow(@account).to receive(:ham_enabled?).and_return(false)
      log_in(@agent)
      get :index
      expect(response).to redirect_to(send(Helpdesk::ACCESS_DENIED_ROUTE))
    end
  end

  it 'should return true for path with custom_object when global_bo is enabled' do
    request.env['PATH_INFO'] = '/a/admin/custom_objects'
    @controller.send(:local_module?)
    assert_response :success
  end

  context 'for old sandbox enabled cases' do
    before do
      allow(Account.current).to receive(:old_sandbox?).and_return(true)
    end

    it 'should return true for path with custom_object for old sandbox' do
      request.env['PATH_INFO'] = '/a/admin/custom_objects'
      @controller.send(:local_module?)
      assert_response :success
    end
  end

  it 'should call set selected tab' do
    request.env['PATH_INFO'] = '/a/dashboard/default'
    @controller.send(:set_selected_tab)
    assert_response :success
    expect(assigns(:selected_tab)).to be(:dashboard)
  end

  it 'should call choose layout' do
    request.env['PATH_INFO'] = '/a/dashboard'
    expect(@controller.send(:choose_layout)).to eql('application')
    assert_response :success
  end

  it 'should render ember full page layout' do
    allow_any_instance_of(EmberController).to receive(:ember_full_page?).and_return(true)
    expect(@controller.send(:choose_layout)).to eql('ember_full_page')
    assert_response :success
  end

  it 'should render ember content layout' do
    allow_any_instance_of(EmberController).to receive(:pjax_request?).and_return(true)
    allow_any_instance_of(EmberController).to receive(:modern_ui_path).and_return(ModernUiHelper::MKP_REDIRECT_PATH)
    expect(@controller.send(:choose_layout)).to eql('embercontent')

    allow_any_instance_of(EmberController).to receive(:modern_ui_path).and_return(nil)
    expect(@controller.send(:choose_layout)).to eql('embercontent')
  end

  it 'should call check privilege - logged-in agent' do
    allow_any_instance_of(User).to receive(:requester_with_pm_access?).and_return(true)
    log_in(@agent)
    expect(@controller.send(:check_privilege)).to be_blank
    assert_response :success
  end

  it 'should check sandbox access' do
    allow_any_instance_of(EmberController).to receive(:modern_ui_path).and_return('/sandbox')
    log_in(@agent)
    expect(@controller.send(:can_access_im_sb?)).to be(Account.current.can_show_im?)

    allow_any_instance_of(EmberController).to receive(:modern_ui_path).and_return('/tickets')
    log_in(@agent)
    expect(@controller.send(:can_access_im_sb?)).to be(true)
  end

  it 'should render html when render_ember_app is invoked' do
    allow_any_instance_of(EmberCli::App).to receive(:build).and_return('<body>Test</body')
    allow_any_instance_of(EmberCli::App).to receive(:index_html).and_return(
      HtmlPage::Renderer.new(head: '', body: 'Test', content: +'<body></body').render
    )
    @controller.send :set_response!, ActionDispatch::TestResponse.new
    rendered_html = @controller.send :render_ember_app, :frontend
    expect(rendered_html).to eql('<body>Test</body')
  end

  it 'should call check privilege without pm_access' do
    allow_any_instance_of(User).to receive(:requester_with_pm_access?).and_return(false)
    allow_any_instance_of(EmberController).to receive(:performed?).and_return(false)
    allow_any_instance_of(EmberController).to receive(:redirect_to_support).and_return('/support/solutions')
    allow_any_instance_of(EmberController).to receive(:params).and_return({controller: 'ember', action: 'all'})
    log_in(@agent)
    expect(@controller.send(:check_privilege)).to be_blank
    assert_response :success
    allow_any_instance_of(EmberController).to receive(:performed?).and_return(true)
    expect(@controller.send(:check_privilege)).to be_blank
    assert_response :success

    allow_any_instance_of(EmberController).to receive(:performed?).and_return(false)
    allow_any_instance_of(User).to receive(:requester_with_pm_access?).and_return(true)
    expect(@controller.send(:check_privilege)).to be_blank
  end

  it 'should return from redirect_to_support successfully for requesterroles_constants.rb with pm access' do
    primary_workspace = Workspace.primary_workspace
    test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: [:manage_all_projects])
    ws_info = {
      workspace_info: [
        { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
      ]
    }
    requester_witm_pm_access = add_test_esm_agent(@account, ws_info)
    @account.add_feature(:fr_project)
    @app_id = Integrations::Application.find_by(name: 'freshrelease')
    new_installed_application = FactoryBot.build(:installed_application, application_id: @app_id.id, account_id: @account.id, configs: {inputs: {'api_key': 'dummy', 'pivotal_update': '1', 'webhooks_applicationid': ['1106038']}})
    new_installed_application.save(validate: false)
    log_in(requester_witm_pm_access)
    @controller.send(:redirect_to_support)
    assert_response :success
    response.should_not redirect_to 'support/home'
    response.should_not redirect_to 'support/login'
  end

  context 'when user is not logged in' do
    it 'stores location and redirects to login page' do
      allow_any_instance_of(EmberController).to receive(:redirect_to).and_return('success')
      request.env['PATH_INFO'] = '/a/solutions/articles/filters/all_articles'
      expect(@controller.send(:redirect_to_support)).to eq('success')
      expect(session[:return_to]).to eq('/a/solutions/articles/filters/all_articles')
    end
  end

  context 'for ticket access case for print action' do
    before do
      test_ticket = @account.tickets.first
      allow(@controller).to receive(:params).and_return({ controller: 'ember', action: 'index', rest: "tickets/#{test_ticket.id}/print" })
    end

    it 'should print throw access denied error if user does not have ticket permission' do
      allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(false)
      log_in(@agent)
      get :index, params: controller_params({}, {})[:params]
      flash['error'].should eql 'You are not allowed to access this page!'
      response.should redirect_to Ember::PathConstants::TICKETS_LIST_PATH
    end

    it 'should allow not throw any access denied error if user does have ticket permission' do
      allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(true)
      log_in(@agent)
      expect(@controller.send(:module_access_allowed?)).to be_blank
    end
  end

  context 'for change access case for print action' do
    before do
      test_ticket = @account.itil_changes.first
      allow(@controller).to receive(:params).and_return({ controller: 'ember', action: 'index', rest: "changes/#{test_ticket.id}/print" })
    end

    it 'should print throw access denied error if user does not have ticket permission' do
      allow_any_instance_of(User).to receive(:has_change_permission?).and_return(false)
      log_in(@agent)
      get :index, params: controller_params({}, {})[:params]
      flash['error'].should eql 'You are not allowed to access this page!'
      response.should redirect_to Ember::PathConstants::CHANGES_LIST_PATH
    end
  end

  context 'when user is logged in' do
    context 'when path is /a/solutions' do
      context 'when user is a requester' do
        it 'redirects to support_solution_path' do
          allow_any_instance_of(EmberController).to receive(:redirect_to).with('/support/solutions').and_return('success')
          requester = add_new_user( @account, { active: true } )
          log_in(requester)
          request.env['PATH_INFO'] = '/a/solutions/articles/filters/all_articles'
          expect(@controller.send(:redirect_to_support)).to eq('success')
          expect(session[:return_to]).to be_blank
        end
      end
    end

    context 'when path is /a/solutions/articles/:id' do
      it 'redirects to support_solutions_article_path' do
        allow_any_instance_of(EmberController).to receive(:redirect_to).with('/support/solutions/articles/1').and_return('success')
        log_in(add_new_user( @account, { active: true }))
        request.env['PATH_INFO'] = '/a/solutions/articles/1'
        @controller.send(:redirect_to_support)
        assert_response :success
      end
    end

    context 'when path is /a/solutions/categories/:id/folders/:id' do
      it 'redirects to support_solutions_folder_path' do
        allow_any_instance_of(EmberController).to receive(:redirect_to).with('/support/solutions/folders/1').and_return('success')
        log_in(add_new_user( @account, { active: true }))
        request.env['PATH_INFO'] = '/a/solutions/categories/1/folders/1'
        @controller.send(:redirect_to_support)
        assert_response :success
      end
    end

    context 'when path is /a/solutions/categories/:id' do
      it 'redirects to support_solution_path(id)' do
        allow_any_instance_of(EmberController).to receive(:redirect_to).with('/support/solutions/1').and_return('success')
        log_in(add_new_user( @account, { active: true }))
        request.env['PATH_INFO'] = '/a/solutions/categories/1'
        @controller.send(:redirect_to_support)
        assert_response :success
      end
    end

    context 'when the path is not /a/solutions' do
      it 'stores location and redirects to login page' do
        allow_any_instance_of(EmberController).to receive(:redirect_to).and_return('success')
        requester = add_new_user( @account, { active: true } )
        log_in(requester)
        request.env['PATH_INFO'] = '/a/tickets/view'
        expect(@controller.send(:redirect_to_support)).to eq('success')
        assert_response :success
      end
    end

    %w(tickets changes).each do |module_name|
      context "when the path is #{module_name}" do
        before(:each) do
          if module_name.eql?('changes')
            allow_any_instance_of(Account).to receive(:features_included?).and_return(true)
            allow_any_instance_of(Account).to receive(:features_included?).with(:request_for_change).and_return(true)
            allow_any_instance_of(User).to receive(:user_allowed_req_groups?).and_return(true)
          end
        end

        it 'redirects to list view if id is invalid string' do
          allow_any_instance_of(EmberController).to receive(:redirect_to).with("/support/#{module_name}").and_return('success')
          requester = add_new_user(@account, { active: true })
          log_in(requester)
          request.env['PATH_INFO'] = "/a/#{module_name}/a"
          expect(@controller.send(:redirect_to_support)).to eq('success')
          assert_response :success
        end

        it 'redirects to list view if id is empty' do
          allow_any_instance_of(EmberController).to receive(:redirect_to).and_return('success')
          requester = add_new_user(@account, { active: true })
          log_in(requester)
          request.env['PATH_INFO'] = ''
          expect(@controller.send(:redirect_to_support)).to eq('success')
          assert_response :success
        end

        it 'stores location and redirects to login page if not logged in' do
          allow_any_instance_of(EmberController).to receive(:redirect_to).and_return('success')
          request.env['PATH_INFO'] = "/a/#{module_name}/1"
          expect(@controller.send(:redirect_to_support)).to eq('success')
          expect(session[:return_to]).to eq("/a/#{module_name}/1")
        end

        it "redirects to support_#{module_name}_path(id)" do
          allow_any_instance_of(EmberController).to receive(:redirect_to).with("/support/#{module_name}/1").and_return('success')
          requester = add_new_user(@account, { active: true })
          log_in(requester)
          request.env['PATH_INFO'] = "/a/#{module_name}/1"
          expect(@controller.send(:redirect_to_support)).to eq('success')
          assert_response :success
        end

        it "redirects to support_#{module_name}_path" do
          allow_any_instance_of(EmberController).to receive(:redirect_to).with("/support/#{module_name}").and_return('success')
          requester = add_new_user(@account, { active: true })
          log_in(requester)

          request.env['PATH_INFO'] = "/a/#{module_name}/view/new_and_my_open"
          expect(@controller.send(:redirect_to_support)).to eq('success')
          assert_response :success
        end
      end
    end
  end

  it 'should call redirect to support for ESM enabled custom objects url' do

    global_workspace = Account.current.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
    primary_workspace = Account.current.workspaces.find_by(primary: true)
    log_in(@agent)
    allow_any_instance_of(EmberController).to receive(:params).and_return({workspace_id: primary_workspace.display_id.to_s})
    request.env['PATH_INFO'] = "/ws/#{primary_workspace.display_id}/a/admin/custom_objects"
    @controller.send(:access_module?)
    assert_response :success

    request.env['PATH_INFO'] = "/ws/#{global_workspace.display_id}/a/admin/custom_objects"
    allow_any_instance_of(EmberController).to receive(:redirect_to).and_return('failure')
    allow_any_instance_of(EmberController).to receive(:params).and_return({workspace_id: global_workspace.display_id.to_s})
    @controller.send(:access_module?)
    flash['notice'].should eql 'You are not allowed to access this page!'
    assert_response :success
  ensure

  end

  it 'should call validate_route' do
    allow_any_instance_of(EmberController).to receive(:redirect_to).and_return('success')
    @controller.send(:validate_route)
    assert_response :success
  end

  it 'should call validate_route and esm_global_module with ESM enabled' do
    primary_workspace = Account.current.workspaces.create(
      name: 'LEGAL',
      account_id: Account.current.id,
      state: Workspace::WORKSPACE_STATE[:active],
      template_type: Workspace::TEMPLATE_TYPE[:legal],
      primary: false
    )
    log_in(@agent)
    allow_any_instance_of(Workspace).to receive(:primary_workspace_display_id).and_return(primary_workspace.display_id)
    allow_any_instance_of(EmberController).to receive(:params).and_return({rest: 'admin/workspaces/signup'})
    allow_any_instance_of(EmberController).to receive(:redirect_to).and_return('success')
    @controller.send(:validate_route)
    assert_response :success

    request.env['PATH_INFO'] = '/admin/vendor_fields'
    @controller.send(:ws_url_supported_module?)
    assert_response :success
  ensure
    primary_workspace.destroy
  end

  context 'it should verify the bootstrap_account method in ember helper' do
    it 'should call bootstrap_account' do
      allow_any_instance_of(Subscription).to receive(:not_editable_plan?).and_return(false)
      allow_any_instance_of(Account).to receive(:encrypt_marketplace_gallery_data).and_return({})
      log_in(@agent)
      @controller.bootstrap_account
      assert_response :success

      cloned_instance = Account.current.current_instance || FactoryBot.create(:cloned_instance, { name: 'Prod', status: 'completed' })
      allow_any_instance_of(Account).to receive(:cloned_instance).and_return(cloned_instance)
      allow_any_instance_of(Subscription).to receive(:trial?).and_return(false)
      @controller.bootstrap_account
      assert_response :success

      allow_any_instance_of(Account).to receive(:features_included?).and_return(false)
      @controller.bootstrap_account
      assert_response :success
    end

    it 'should call bootstrap_account - ESM' do
      primary_workspace = Account.current.workspaces.create(
        name: 'LEGAL',
        account_id: Account.current.id,
        state: Workspace::WORKSPACE_STATE[:active],
        template_type: Workspace::TEMPLATE_TYPE[:legal],
        primary: false
      )
      primary_workspace.make_current
      allow_any_instance_of(Account).to receive(:encrypt_marketplace_gallery_data).and_return({})
      allow_any_instance_of(Workspace).to receive(:incident_enabled?).and_return(true)
      allow_any_instance_of(Workspace).to receive(:current).and_return(primary_workspace)
      allow_any_instance_of(Subscription).to receive(:not_editable_plan?).and_return(false)
      log_in(@agent)
      @controller.bootstrap_account
      assert_response :success
      allow_any_instance_of(Account).to receive(:addons_from_cache).and_return({business_agents: 'testagent'})
      allow_any_instance_of(Account).to receive(:feature_from_cache).and_return({alert_management: true})
      assert_response :success
    ensure
    end
    it 'should call bootstrap_account - the signup cloud is ESM' do
      allow_any_instance_of(Account).to receive(:esm_cloud_type?).and_return(true)
      allow_any_instance_of(Subscription).to receive(:not_editable_plan?).and_return(false)
      log_in(@agent)
      bootstrap = @controller.bootstrap_account[:bootstrap]
      expect(bootstrap[:cloud_type]).to eq(Account.current.subscription_from_cache.cloud_type.presence || {})
    end

    it 'should not call not_editable_plan? - ubx flag is enabled' do
      allow_any_instance_of(Account).to receive(:manage_subscription_url).and_return('')
      allow_any_instance_of(Account).to receive(:subscription_url).and_return('')
      allow_any_instance_of(Subscription).to receive(:not_editable_plan?).and_return(true)
      log_in(@agent)
      bootstrap = @controller.bootstrap_account[:bootstrap]
      expect(bootstrap[:subscription][:not_editable_plan]).to eq(true)
    end

    it 'should not call not_editable_plan? - ubx flag is enabled' do
      allow_any_instance_of(Account).to receive(:manage_subscription_url).and_return('')
      allow_any_instance_of(Account).to receive(:subscription_url).and_return('')
      allow_any_instance_of(Account).to receive(:multi_account_msp_enabled?).and_return(true)
      allow_any_instance_of(Subscription).to receive(:not_editable_plan?).and_return(false)
      log_in(@agent)
      bootstrap = @controller.bootstrap_account[:bootstrap]
      expect(bootstrap[:subscription][:not_editable_plan]).to eq(true)
    end

    it 'should call bootstrap_account - collaboration_enabled? flag' do
      allow_any_instance_of(Subscription).to receive(:not_editable_plan?).and_return(false)
      allow_any_instance_of(Account).to receive(:collaboration_enabled?).and_return(true)
      log_in(@agent)
      bootstrap = @controller.bootstrap_account[:bootstrap]
      expect(bootstrap[:collaboration]).to_not be(nil)
    end

    it 'should call bootstrap_account - personalized_onboarding? flag' do
      allow_any_instance_of(Subscription).to receive(:not_editable_plan?).and_return(false)
      allow_any_instance_of(Account).to receive(:personalized_onboarding?).and_return(true)
      log_in(@agent)
      bootstrap = @controller.bootstrap_account[:bootstrap]
      expect(bootstrap[:primary_workspace_ticket_id]).to_not be(nil)
      expect(bootstrap[:first_change_id]).to_not be(nil)
    end

    it 'should call bootstrap_account - trial subscription exists' do
      @account.trial_subscriptions.create!(
        from_plan: SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:starter],
        trial_plan: SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:enterprise],
        status: ExplorePlan::TrialSubscription::TRIAL_STATUSES[:active],
        actor: Account.current.users.first,
        ends_at: Time.now.utc
      )
      allow_any_instance_of(Subscription).to receive(:not_editable_plan?).and_return(false)
      log_in(@agent)
      bootstrap = @controller.bootstrap_account[:bootstrap]

      expect(bootstrap[:subscription][:trial_subscription_active]).to be(ExplorePlan::TrialSubscription::TRIAL_STATUSES[:active])
      expect(bootstrap[:subscription][:trial_subscription_plan]).to be(SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:enterprise])
      expect(bootstrap[:subscription][:skip_validation_type]).to be(current_account.trial_subscriptions.last.skip_validation_type)
    end

    it 'should call bootstrap_account - workspace id is zero/nil to fetch features' do
      allow_any_instance_of(Subscription).to receive(:not_editable_plan?).and_return(false)
      allow_any_instance_of(EmberController).to receive(:cookies).and_return({})
      allow_any_instance_of(Workspace).to receive(:try).and_return(0)
      log_in(@agent)
      bootstrap = @controller.bootstrap_account[:bootstrap]
      expect(bootstrap[:workspace_features]).to eq([])
    end

    it 'should call bootstrap_account' do
      allow_any_instance_of(Subscription).to receive(:not_editable_plan?).and_return(false)
      log_in(@agent)
      bootstrap = @controller.bootstrap_account[:bootstrap]
      expect(bootstrap[:attachment_extension_config][:extensions]).to_not be(nil)
    end

    it 'should call bootstrap_account - access_default_reports? flag' do
      allow_any_instance_of(Subscription).to receive(:not_editable_plan?).and_return(false)
      allow_any_instance_of(Account).to receive(:access_default_reports?).and_return(true)
      log_in(@agent)
      bootstrap = @controller.bootstrap_account[:bootstrap]
      expect(bootstrap[:features].include?('access_default_reports')).to be(true)
    end

    it 'should call bootstrap_account - view_roles_page? flag' do
      allow_any_instance_of(Subscription).to receive(:not_editable_plan?).and_return(false)
      allow_any_instance_of(Account).to receive(:view_roles_page?).and_return(true)
      log_in(@agent)
      bootstrap = @controller.bootstrap_account[:bootstrap]
      expect(bootstrap[:features].include?('view_roles_page')).to be(true)
    end

    it 'should call bootstrap_account - view_roles_page? flag disabled' do
      allow_any_instance_of(Subscription).to receive(:not_editable_plan?).and_return(false)
      allow_any_instance_of(Account).to receive(:view_roles_page?).and_return(false)
      log_in(@agent)
      bootstrap = @controller.bootstrap_account[:bootstrap]
      expect(bootstrap[:features].include?('view_roles_page')).to be(current_account.feature_list_from_cache.include?('view_roles_page'))
    end

    it 'should call bootstrap_account - workflow_feature_enabled? flag' do
      allow_any_instance_of(Subscription).to receive(:not_editable_plan?).and_return(false)
      allow_any_instance_of(Account).to receive(:workflow_feature_enabled?).and_return(true)
      log_in(@agent)
      bootstrap = @controller.bootstrap_account[:bootstrap]
      expect(bootstrap[:features].include?('workflow')).to be(true)
    end

    it 'should call bootstrap_account - agent_ticket_sharing? flag' do
      allow_any_instance_of(Subscription).to receive(:not_editable_plan?).and_return(false)
      log_in(@agent)
      bootstrap = @controller.bootstrap_account[:bootstrap]
      expect(bootstrap[:ticket_sharing_configs]).to eq(Account.current.account_additional_settings_from_cache.ticket_sharing_configs)
    end

    it 'should call bootstrap_account - allow_empty_extension? flag' do
      allow_any_instance_of(Subscription).to receive(:not_editable_plan?).and_return(false)
      allow_any_instance_of(Account).to receive(:allow_empty_extension?).and_return(true)
      log_in(@agent)
      bootstrap = @controller.bootstrap_account[:bootstrap]
      expect(bootstrap[:attachment_extension_config][:extensions].include?('')).to be(true)
    end

    it 'should call bootstrap_account - Redis MOBILE_CONFIGS_API_V2_ENABLED key enabled' do
      BaseRedis.set_key(Redis::RedisKeys::MOBILE_CONFIGS_API_V2_ENABLED, true)
      log_in(@agent)
      bootstrap = @controller.bootstrap_account[:bootstrap]
      expect(bootstrap.key?(:portals)).to be(true)
      expect(bootstrap.key?(:hybrid_view)).to be(true)
      expect(bootstrap.key?(:analytics_enabled)).to be(true)
      expect(bootstrap.key?(:asset)).to be(true)
    ensure
      BaseRedis.del(Redis::RedisKeys::MOBILE_CONFIGS_API_V2_ENABLED)
    end

    it 'should call bootstrap_account - Redis MOBILE_CONFIGS_API_V2_ENABLED key enabled and cmdb feature remove' do
      BaseRedis.set_key(Redis::RedisKeys::MOBILE_CONFIGS_API_V2_ENABLED, true)
      @account.remove_feature(FeatureConstants::CMDB)
      log_in(@agent)
      bootstrap = @controller.bootstrap_account[:bootstrap]
      expect(bootstrap.key?(:portals)).to be(true)
      expect(bootstrap.key?(:hybrid_view)).to be(true)
      expect(bootstrap.key?(:analytics_enabled)).to be(true)
      expect(bootstrap.key?(:asset)).to be(false)
    ensure
      BaseRedis.del(Redis::RedisKeys::MOBILE_CONFIGS_API_V2_ENABLED)
      @account.add_feature(FeatureConstants::CMDB)
    end

    it 'should call bootstrap_account - Redis MOBILE_CONFIGS_API_V2_ENABLED key enabled and cmdb feature remove' do
      BaseRedis.set_key(Redis::RedisKeys::MOBILE_CONFIGS_API_V2_ENABLED, true)
      @account.remove_feature(FeatureConstants::CMDB)
      log_in(@agent)
      bootstrap = @controller.bootstrap_account[:bootstrap]
      expect(bootstrap.key?(:portals)).to be(true)
      expect(bootstrap.key?(:hybrid_view)).to be(true)
      expect(bootstrap.key?(:analytics_enabled)).to be(true)
      expect(bootstrap.key?(:asset)).to be(false)
    ensure
      BaseRedis.del(Redis::RedisKeys::MOBILE_CONFIGS_API_V2_ENABLED)
      @account.add_feature(FeatureConstants::CMDB)
    end

    it 'should call bootstrap_account - and load portal preferences when portal_designer is not enabled' do
      allow_any_instance_of(Account).to receive(:portal_designer?).and_return(false)
      allow_any_instance_of(Subscription).to receive(:not_editable_plan?).and_return(false)
      log_in(@agent)
      bootstrap = @controller.bootstrap_account[:bootstrap]
      expect(bootstrap[:portal][:template_preferences]).to eq(@account.main_portal_from_cache.template.preferences)
    end

    it 'should call bootstrap_account - and load portal preferences when portal_designer is enabled and portal version is not present' do
      allow_any_instance_of(Account).to receive(:portal_designer?).and_return(true)
      allow_any_instance_of(Portal).to receive(:version_id).and_return(nil)
      allow_any_instance_of(Subscription).to receive(:not_editable_plan?).and_return(false)
      log_in(@agent)
      bootstrap = @controller.bootstrap_account[:bootstrap]
      expect(bootstrap[:portal][:template_preferences]).to eq(@account.main_portal_from_cache.template.preferences)
    end

    it 'should call bootstrap_account - and load portal preferences when portal_designer is enabled and portal version is present' do
      allow_any_instance_of(Portal).to receive(:portal_designer?).and_return(true)
      allow_any_instance_of(Subscription).to receive(:not_editable_plan?).and_return(false)
      current_version_bg_color = "##{SecureRandom.hex(3)}"
      @agent.make_current
      @account.main_portal.versions.new(content: { template: { preferences: { bg_color: current_version_bg_color }}, pages: {}}).publish!
      log_in(@agent)
      bootstrap = @controller.bootstrap_account[:bootstrap]
      expect(bootstrap[:portal][:template_preferences][:bg_color]).to eq(current_version_bg_color)
    end

    context 'when account is in MSP mode', account_mode: :msp do
      before do
        log_in(@agent)
      end

      it 'should contain all client ids in the auth token if workspace level app installation is enabled' do
        allow_any_instance_of(Account).to receive(:workspace_level_app_installation_enabled?).and_return(true)
        allow_any_instance_of(Account).to receive(:workspace_form_from_cache).and_return(@account.workspace_form)
        allow_any_instance_of(Account).to receive_messages(fields: [], active_multi_select_fields: [], custom_fields: [], flat_fields: [])
        client1 = create_client(primary: false)
        client2 = create_client(primary: false)
        account = @controller.bootstrap_account
        auth_token_decoded = JWT.decode(account[:bootstrap][:marketplace][:auth_token], MarketplaceConfig::MKP_API_SECRET, true, algorithm: 'HS256').first
        expect(auth_token_decoded['user']['workspace_ids']).to include(client1.display_id, client2.display_id)
      end

      it 'should not contain client ids in the auth token if workspace level app installation is disabled', account_mode: 'msp' do
        allow_any_instance_of(Account).to receive(:workspace_level_app_installation_enabled?).and_return(false)
        log_in(@agent)
        account = @controller.bootstrap_account
        auth_token_decoded = JWT.decode(account[:bootstrap][:marketplace][:auth_token], MarketplaceConfig::MKP_API_SECRET, true, algorithm: 'HS256').first
        expect(auth_token_decoded['user']).not_to have_key('workspace_ids')
      end
    end

    context 'when account is in ITSM mode' do
      let(:workspace1) { create_workspace({name: 'Workspace 1'}) }
      let(:workspace2) { create_workspace({name: 'Workspace 2'}) }
      let(:workspaces) { [workspace1, workspace2] }

      before do
        log_in(@agent)
      end

      it 'should contain accessible workspace ids in the auth token if workspace level app installation is enabled' do
        allow_any_instance_of(Account).to receive(:workspace_level_app_installation_enabled?).and_return(true)
        @agent.workspace_privileges.destroy_all
        workspaces.each { |workspace| @agent.workspace_privileges.create(workspace_id: workspace.display_id) }
        account = @controller.bootstrap_account
        auth_token_decoded = JWT.decode(account[:bootstrap][:marketplace][:auth_token], MarketplaceConfig::MKP_API_SECRET, true, algorithm: 'HS256').first
        expect(auth_token_decoded['user']['workspace_ids']).to eq(workspaces.map(&:display_id))
      end

      it 'should not contain workspace ids in the auth token if workspace level app installation is disabled' do
        allow_any_instance_of(Account).to receive(:workspace_level_app_installation_enabled?).and_return(false)
        workspaces.each { |workspace| @agent.workspace_privileges.create(workspace_id: workspace.display_id) }
        account = @controller.bootstrap_account
        auth_token_decoded = JWT.decode(account[:bootstrap][:marketplace][:auth_token], MarketplaceConfig::MKP_API_SECRET, true, algorithm: 'HS256').first
        expect(auth_token_decoded['user']).not_to have_key('workspace_ids')
      end
    end
  end

  context 'it should verify the bootstrap_user method in ember helper' do
    it 'with sysadmin redis keys should return true if date falls under given inteveral' do
      BaseRedis.set_key(Redis::RedisKeys::SYS_ADMIN_BANNER_TIMELINE, { from: (Time.now.utc - 1.day).iso8601, to: (Time.now.utc + 1.day).iso8601 }.to_json)
      [Faker::Number.number(digits: 4), Faker::Number.number(digits: 4)].each { |account_id| BaseRedis.rpush(Redis::RedisKeys::SYS_ADMIN_BANNER_EXCLUDED_ACCOUNTS, account_id) }
      log_in(@agent)
      user_data = @controller.bootstrap_user
      expect(user_data[:agent][:is_sys_admin_banner_enabled]).to be_truthy
    ensure
      BaseRedis.remove_key(Redis::RedisKeys::SYS_ADMIN_BANNER_TIMELINE)
      BaseRedis.remove_key(Redis::RedisKeys::SYS_ADMIN_BANNER_EXCLUDED_ACCOUNTS)
    end
    it 'with sysadmin redis keys should not return true if date doesnt falls under given inteveral' do
      BaseRedis.set_key(Redis::RedisKeys::SYS_ADMIN_BANNER_TIMELINE, { from: (Time.now.utc + 5.days).iso8601, to: (Time.now.utc + 9.days).iso8601 }.to_json)
      [Faker::Number.number(digits: 4), Faker::Number.number(digits: 4)].each { |account_id| BaseRedis.rpush(Redis::RedisKeys::SYS_ADMIN_BANNER_EXCLUDED_ACCOUNTS, account_id) }
      log_in(@agent)
      user_data = @controller.bootstrap_user
      expect(user_data[:agent][:is_sys_admin_banner_enabled]).to be_falsey
    ensure
      BaseRedis.remove_key(Redis::RedisKeys::SYS_ADMIN_BANNER_TIMELINE)
      BaseRedis.remove_key(Redis::RedisKeys::SYS_ADMIN_BANNER_EXCLUDED_ACCOUNTS)
    end
    it 'with sysadmin redis keys return false while current account added to exclude account' do
      BaseRedis.set_key(Redis::RedisKeys::SYS_ADMIN_BANNER_TIMELINE, { from: (Time.now.utc - 1.day).iso8601, to: (Time.now.utc + 1.day).iso8601 }.to_json)
      [Faker::Number.number(digits: 4), Faker::Number.number(digits: 4), Account.current.id].each { |account_id| BaseRedis.rpush(Redis::RedisKeys::SYS_ADMIN_BANNER_EXCLUDED_ACCOUNTS, account_id) }
      log_in(@agent)
      user_data = @controller.bootstrap_user
      expect(user_data[:agent][:is_sys_admin_banner_enabled]).to be_falsey
    ensure
      BaseRedis.remove_key(Redis::RedisKeys::SYS_ADMIN_BANNER_TIMELINE)
      BaseRedis.remove_key(Redis::RedisKeys::SYS_ADMIN_BANNER_EXCLUDED_ACCOUNTS)
    end
    it 'should call bootstrap_user in ember helper' do
      allow_any_instance_of(Subscription).to receive(:not_editable_plan?).and_return(false)
      log_in(@agent)
      @controller.bootstrap_user
      assert_response :success
      allow_any_instance_of(User).to receive(:requester_with_pm_access?).and_return(true)
      @controller.bootstrap_user
      assert_response :success
    end
    it 'returns workspace ids accessible to agent when bootstrap_user is called' do
      allow_any_instance_of(User).to receive(:allowed_workspace_ids).and_return([4, 5, 6])
      log_in(@agent)
      user_data = @controller.bootstrap_user
      expect(user_data[:agent][:workspace_ids]).to eq([4, 5, 6])
    end

    it 'should call bootstrap_account in ember helper successfully when different apps are installed' do
      log_in(@agent)
      installed_application = Integrations::InstalledApplication.new(configs: {inputs: {'app_key': 'testkey'}})
      allow_any_instance_of(Subscription).to receive(:not_editable_plan?).and_return(false)
      allow_any_instance_of(Account).to receive(:installed_apps_from_cache).and_return(
        {
          dropbox: installed_application,
          box: installed_application,
          google_drive: installed_application,
          freshrelease: installed_application,
          service_bot_slack: installed_application,
          msteams: installed_application,
          zoom: installed_application,
          one_drive: installed_application,
          invalid: nil
        }
      )
      @controller.bootstrap_account
      assert_response :success

      allow_any_instance_of(Account).to receive(:installed_apps_from_cache).and_return(
        {
          dropbox: nil,
          invalid: nil
        }
      )
      @controller.bootstrap_account
      assert_response :success
    end

    it 'should call bootstrap_user in ember helper successfully when different account-level flags are enabled/disabled' do
      log_in(@agent)
      allow_any_instance_of(Account).to receive(:collaboration_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:collab_settings).and_return(Collab::Setting.new)
      allow_any_instance_of(Agent).to receive(:default_dashboard).and_return(Dashboard::Board.none)
      allow_any_instance_of(EmberController).to receive(:year_in_review_enabled?).and_return(true)
      allow_any_instance_of(EmberController).to receive(:year_in_review_hash).and_return({'url' => 'https://freshworks.com'})
      allow_any_instance_of(Collab::Setting).to receive(:key).and_return('testkey')
      allow_any_instance_of(EmberController).to receive(:show_nps_survey?).and_return(true)
      user_data = @controller.bootstrap_user
      expect(user_data[:agent][:groups_and_scope_with_view_change_privilege][:groups]).to eq(@agent.privileged_groups(:view_changes))
      expect(user_data[:agent][:business_calendar]).to_not be(nil)
      expect(user_data[:agent][:has_default_dashboard]).to be(false)
      expect(user_data[:agent][:yir_video_url]).to be('https://freshworks.com')
    end

    it 'should call bootstrap_user in ember helper successfully when Redis MOBILE_CONFIGS_API_V2_ENABLED enabled' do
      log_in(@agent)
      BaseRedis.set_key(Redis::RedisKeys::MOBILE_CONFIGS_API_V2_ENABLED, true)
      user_data = @controller.bootstrap_user
      expect(user_data[:agent].key?(:original_avatar)).to be(true)
      expect(user_data[:agent].key?(:user_group_ids)).to be(true)
      expect(user_data[:agent].key?(:first_name)).to be(true)
    ensure
      BaseRedis.del(Redis::RedisKeys::MOBILE_CONFIGS_API_V2_ENABLED)
    end

    it 'should call bootstrap_user in ember helper successfully when Redis key MOBILE_CONFIGS_API_V2_ENABLED enabled with jws-token' do
      log_in(@agent)
      BaseRedis.set_key(Redis::RedisKeys::MOBILE_CONFIGS_API_V2_ENABLED, true)
      domain = @account.full_domain
      @request.headers['jws-token'] = token_generator domain
      user_data = @controller.bootstrap_user
      expect(user_data[:agent].key?(:original_avatar)).to be(true)
      expect(user_data[:agent].key?(:user_group_ids)).to be(true)
      expect(user_data[:agent].key?(:first_name)).to be(true)
    ensure
      BaseRedis.del(Redis::RedisKeys::MOBILE_CONFIGS_API_V2_ENABLED)
    end

    it 'should call bootstrap_user in ember helper - ESM' do
      allow_any_instance_of(User).to receive(:created_at).and_return(150.days.ago)
      allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
      allow_any_instance_of(Account).to receive(:is_analytics_enabled?).and_return(true)
      allow_any_instance_of(EmberController).to receive(:privilege?).and_return(true)
      primary_workspace = Account.current.workspaces.create(
        name: 'LEGAL',
        account_id: Account.current.id,
        state: Workspace::WORKSPACE_STATE[:active],
        template_type: Workspace::TEMPLATE_TYPE[:legal],
        primary: false
      )
      primary_workspace.make_current
      log_in(@agent)
      allow_any_instance_of(WorkspacePrivilege).to receive(:group_tickets_permission).and_return(false)
      allow_any_instance_of(User).to receive(:requester_with_pm_access?).and_return(false)
      allow_any_instance_of(ActiveSupport::StringInquirer).to receive(:production?).and_return(true)
      @controller.bootstrap_user
      assert_response :success

      allow_any_instance_of(WorkspacePrivilege).to receive(:group_tickets_permission).and_return(true)
      allow_any_instance_of(Agent).to receive(:get_scope).and_return({release: :all_releases})
      allow_any_instance_of(ActiveSupport::StringInquirer).to receive(:production?).and_return(false)
      allow_any_instance_of(ActiveSupport::StringInquirer).to receive(:staging?).and_return(true)
      @controller.bootstrap_user
      assert_response :success

      allow_any_instance_of(User).to receive(:agent?).and_return(false)
      @controller.bootstrap_user
      assert_response :success
    ensure
    end

    it 'should set onboarding flag' do
      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      log_in(@agent)
      user_data = @controller.bootstrap_user
      expect(user_data[:agent][:is_ws_onboarding_enabled]).to be(true)

      allow_any_instance_of(User).to receive(:privilege?).and_return(false)
      allow_any_instance_of(@agent.user_roles.class).to receive(:exists?).and_return(true)
      log_in(@agent)
      user_data = @controller.bootstrap_user
      expect(user_data[:agent][:is_ws_onboarding_enabled]).to be(true)

      allow_any_instance_of(User).to receive(:privilege?).and_return(false)
      allow_any_instance_of(User).to receive(:present?).and_return(false)
      log_in(@agent)
      user_data = @controller.bootstrap_user
      expect(user_data[:agent][:is_ws_onboarding_enabled]).to be(false)
    end
  end

  describe '#validate_route' do

    before do
      allow(@controller).to receive(:params).and_return({ controller: 'ember', action: 'all', rest: 'signup/ws-setup' })
    end

    it 'should redirect to dashboard if ws_setup is already done' do
      additional_settings = @account.account_additional_settings_from_cache.additional_settings || {}
      additional_settings = additional_settings.merge({ single_workspace_mode: true })
      @account.account_additional_settings.update(additional_settings: additional_settings)
      log_in(@agent)
      get :index, params: controller_params({}, {})[:params]
      response.should redirect_to Ember::PathConstants::DASHBOARD_PATH
    end

    it 'should redirect to dashboard if the signup cloud is ESM is not enabled' do
      allow_any_instance_of(Account).to receive(:esm_cloud_type?).and_return(false)
      log_in(@agent)
      get :index, params: controller_params({}, {})[:params]
      response.should redirect_to Ember::PathConstants::DASHBOARD_PATH
    end

    it 'should not redirect to dashboard if valid_ws_setup_page' do
      allow(@controller).to receive(:valid_ws_setup_page?).and_return(true)
      log_in(@agent)
      get :index, params: controller_params({}, {})[:params]
      response.should_not redirect_to Ember::PathConstants::DASHBOARD_PATH
    end
  end

  describe 'Setting ams_enabled_workspaces' do
    let(:workspace1) { Account.current.workspaces.create(display_id: 1) }
    let(:workspace2) { Account.current.workspaces.create(display_id: 2) }
    let(:workspaces) { [workspace1, workspace2] }

    before do
      allow_any_instance_of(Account).to receive(:features_included?).and_return(true)
      allow_any_instance_of(Account).to receive(:features_included?).with(:alert_management).and_return(feature_enabled)
    end

    context 'when alert management feature is enabled' do
      let(:feature_enabled) { true }

      it 'sets account[:ams_enabled_workspaces] to the display IDs of AMS enabled workspaces' do
        allow(::Config).to receive(:alert_management).and_return(true)
        mock_relation = double('ActiveRecord_Relation', order: workspaces, map: [])
        allow(Workspace).to receive(:visible).and_return(mock_relation)
        log_in(@agent)
        bootstrap = @controller.bootstrap_account[:bootstrap]
        expect(bootstrap[:ams_enabled_workspaces]).to eq([workspace1.display_id, workspace2.display_id])
      end
    end

    context 'when alert management feature is not enabled' do
      let(:feature_enabled) { false }

      it 'does not set account[:ams_enabled_workspaces]' do
        log_in(@agent)
        bootstrap = @controller.bootstrap_account[:bootstrap]
        expect(bootstrap[:ams_enabled_workspaces]).to eq(nil)
      end
    end
  end

  context 'when account mode is msp', account_mode: :msp do
    before do
      log_in(@agent)
    end

    it 'does not render surveys for default client' do
      get :index, params: { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, rest: 'admin/surveys', ember_app: 'frontend', controller: 'ember', action: 'all' }
      expect(response).to have_http_status(404)
    end

    it 'should redirect to dashboard if surveys path not triggered' do
      allow(@controller).to receive(:params).and_return({ controller: 'ember', action: 'all', rest: 'signup/ws-setup' })
      get :index, params: controller_params({}, {})[:params]
      response.should redirect_to Ember::PathConstants::DASHBOARD_PATH
    end

    it 'renders slack for non-default clients' do
      # Mock Ember CLI rendering to ensure test passes in CI as EmberCli is not installed in CI environment.
      allow_any_instance_of(EmberCli::App).to receive(:build).and_return('<body>Test</body>')
      allow_any_instance_of(EmberCli::App).to receive(:index_html).and_return('<body>Test</body>')

      get :index, params: { workspace_id: Client::MSP_CLIENT_DISPLAY_ID, rest: 'admin/slack', ember_app: 'frontend', controller: 'ember', action: 'all' }
      expect(response).to have_http_status(:ok)
    end
  end
end
