require_relative '../../spec_helper'
RSpec.describe Billing::UbxValidationController, type: :controller, v2_controller: true do
  routes { Billing::Engine.routes }
  include(::Billing::UbxValidationHelper)

  def wrap_cname(params = {})
    { ubx_validation: params }
  end

  before do
    setup
    common_setup
  end

  before(:each) do
    @account.make_current
    login_admin
  end
  # rubocop:disable Cop/CopDisableFinder, Metrics/AbcSize
  def common_setup
    @controller.request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(AppConfig[:billing_subdomain][:username], AppConfig[:billing_subdomain][:password])
    @controller.instance_variable_set(:@current_account, @account)
    @controller.instance_variable_set(:@account_id, @account.id)
    allow_any_instance_of(Account).to receive(:freshid_account_id).and_return(Faker::Number.number(digits: 6))
    allow_any_instance_of(::Subscription).to receive(:ubx_subscription_id).and_return(Faker::Number.number(digits: 6))
    allow_any_instance_of(Account).to receive(:multi_account_msp_enabled?).and_return(false)
  end
  # rubocop:enable Cop/CopDisableFinder, Metrics/AbcSize
  after(:all) do
    User.reset_current
  end
  # rubocop:disable Cop/CopDisableFinder, Metrics/AbcSize
  def stub_entities(entities)
    BaseRedis.set_key((@account.copilot_license_key), 0)
    entities.each do |entity, value|
      case entity
      when :total_assets
        allow_any_instance_of(::Subscription).to receive(:total_assets).and_return(value)
      when :full_time_agents
        allow_any_instance_of(Account).to receive(:full_time_agents).and_return(value)
      when :occasional_agents
        allow(Account.current.agents).to receive(:occasional_agents).and_return(value)
      when :subscribed_business_agent_licenses
        allow_any_instance_of(Account).to receive(:subscribed_business_agent_licenses).and_return(value)
      when :business_agent_count
        allow_any_instance_of(Account).to receive(:business_agent_count).and_return(value)
      when :issued_requester_pm_licenses
        allow_any_instance_of(::Subscription).to receive(:issued_requester_pm_licenses).and_return(value)
      when :freddy_copilot_licenses
        allow(BaseRedis).to receive(:get_key).with(@account.copilot_license_key).and_return(value)
      when :features_included
        allow_any_instance_of(Account).to receive(:features_included?).and_return(true)
        allow_any_instance_of(Account).to receive(:features_included?).with(value).and_return(true)
      end
    end
  end
  # rubocop:enable Cop/CopDisableFinder, Metrics/AbcSize

  context 'validation api' do
    it("validation agent error") do
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
      stub_entities(full_time_agents: ([1, 2, 3, 4, 5]))
      post(:valid_subscription_change, construct_params({ fid_account_id: @account.freshid_account_id }.merge(subscription_change_params(plan_quantity: 4))))
      assert_response(400)
      expect(JSON.parse(response.body)['error']['message']).to(eq(I18n.t('activerecord.errors.ubx.invalid_subscription_change', entities_count: entities_count(agents: 5), entities: error_entity_msg([:agents]))))
    end
    it("validation asset error") do
      begin
        allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
        stub_entities(total_assets: 1000)
        req_params = { addons: ([{ id: '500_packet_monthly', quantity: 1, unit_price: 100 }]) }
        post(:valid_subscription_change, construct_params({ fid_account_id: @account.freshid_account_id }.merge(subscription_change_params(req_params))))
        assert_response(400)
        expect(JSON.parse(response.body)['error']['message']).to(eq(I18n.t('activerecord.errors.ubx.invalid_subscription_change', entities_count: entities_count(assets: 1000), entities: error_entity_msg([:assets]))))
      ensure
      end
    end
    it("validation fr project error") do
      begin
        allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
        stub_entities(issued_requester_pm_licenses: 1000, features_included: :fr_project)
        req_params = { addons: ([{ id: ::SubscriptionPlan::FR_PROJECT_ADDON_INFO[:addon_id], quantity: 5, unit_price: 100 }]) }
        post(:valid_subscription_change, construct_params({ fid_account_id: @account.freshid_account_id }.merge(subscription_change_params(req_params))))
        assert_response(400)
        expect(JSON.parse(response.body)['error']['message']).to(eq(I18n.t('activerecord.errors.ubx.invalid_subscription_change', entities_count: entities_count(requester_pm_licenses: 1000), entities: error_entity_msg([:requester_pm_licenses]))))
      ensure
      end
    end
    it("validation agent asset error") do
      begin
        allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
        stub_entities(full_time_agents: ([1, 2, 3, 4, 5]), total_assets: 1000)
        req_params = { addons: ([{ id: '500_packet_v3', quantity: 1, unit_price: 100 }]), plan_quantity: 4 }
        post(:valid_subscription_change, construct_params({ fid_account_id: @account.freshid_account_id }.merge(subscription_change_params(req_params))))
        assert_response(400)
        expect(JSON.parse(response.body)['error']['message']).to(eq(I18n.t('activerecord.errors.ubx.invalid_subscription_change', entities_count: entities_count(assets: 1000, agents: 5), entities: error_entity_msg([:assets, :agents]))))
      ensure

      end
    end
    it("validation agent fr project error") do
      begin
        allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
        stub_entities(full_time_agents: ([1, 2, 3, 4, 5]), issued_requester_pm_licenses: 1000, features_included: :fr_project)
        req_params = { addons: ([{ id: ::SubscriptionPlan::FR_PROJECT_ADDON_INFO[:addon_id], quantity: 5, unit_price: 100 }]), plan_quantity: 4 }
        post(:valid_subscription_change, construct_params({ fid_account_id: @account.freshid_account_id }.merge(subscription_change_params(req_params))))
        assert_response(400)
        expect(JSON.parse(response.body)['error']['message']).to(eq(I18n.t('activerecord.errors.ubx.invalid_subscription_change', entities_count: entities_count(requester_pm_licenses: 1000, agents: 5), entities: error_entity_msg([:requester_pm_licenses, :agents]))))
      ensure

      end
    end
    it("validation agent fr project asset error") do
      begin
        allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
        stub_entities(full_time_agents: ([1, 2, 3, 4, 5]), issued_requester_pm_licenses: 1000, total_assets: 1000, features_included: :fr_project)
        req_params = { addons: ([{ id: ::SubscriptionPlan::FR_PROJECT_ADDON_INFO[:addon_id], quantity: 5, unit_price: 100 }, { id: '500_packet_v3', quantity: 1, unit_price: 100 }]), plan_quantity: 4 }
        post(:valid_subscription_change, construct_params({ fid_account_id: @account.freshid_account_id }.merge(subscription_change_params(req_params))))
        assert_response(400)
        expect(JSON.parse(response.body)['error']['message']).to(eq(I18n.t('activerecord.errors.ubx.invalid_subscription_change', entities_count: entities_count(assets: 1000, requester_pm_licenses: 1000, agents: 5), entities: error_entity_msg([:assets, :requester_pm_licenses, :agents]))))
      ensure

      end
    end
    it("validation agent for sprout error") do
      begin
        allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
        stub_entities(full_time_agents: ([1, 2, 3]))
        post(:valid_subscription_change, construct_params({ fid_account_id: @account.freshid_account_id }.merge(subscription_change_params(plan_id: 'sprout_monthly', plan_quantity: 5))))
        assert_response(400)
        expect(JSON.parse(response.body)['error']['message']).to(eq(I18n.t('activerecord.errors.ubx.sprout_agent_quantity')))
      ensure

      end
    end
    it('validation agent for sprout should not error with less than subscrribed') do
      begin
        allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
        stub_entities(full_time_agents: ([1, 2, 3]))
        post(:valid_subscription_change, construct_params({ fid_account_id: @account.freshid_account_id }.merge(subscription_change_params(plan_id: 'sprout_monthly', plan_quantity: 2))))
        assert_response(200)
      ensure

      end
    end
    it("validation agent sprout pass") do
      begin
        allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
        stub_entities(full_time_agents: ([1, 2, 3]))
        post(:valid_subscription_change, construct_params({ fid_account_id: @account.freshid_account_id }.merge(subscription_change_params(plan_id: 'sprout_monthly', plan_quantity: 3))))
        assert_response(200)
      ensure

      end
    end
    it("validation msp enabled") do
      begin
        allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
        allow_any_instance_of(Account).to(receive(:multi_account_msp_enabled?).and_return(true))
        stub_entities(full_time_agents: ([1, 2, 3]))
        post(:valid_subscription_change, construct_params({ fid_account_id: @account.freshid_account_id }.merge(subscription_change_params(plan_id: 'enterprise', plan_quantity: 3))))
        assert_response(400)
        expect(JSON.parse(response.body)['error']['message']).to(eq(I18n.t('activerecord.errors.ubx.msp_online_validation')))
      ensure

      end
    end
    it("validation non recurring addon msp enabled") do
      begin
        allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
        allow_any_instance_of(Account).to(receive(:multi_account_msp_enabled?).and_return(true))
        post(:valid_non_recurring_addon, construct_params({ fresh_id_account_id: @account.freshid_account_id }.merge(non_recurring_addon_params(quantity: 3))))
        expected_response = { result: 'unauthorized', error: ({ addon_id: 'fs_orch_pack', message: I18n.t('activerecord.errors.ubx.msp_online_validation') }) }
        assert_response(401)
        match_json(expected_response)
      ensure

      end
    end
    it("validation non recurring addon") do
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
      post(:valid_non_recurring_addon, construct_params({ fresh_id_account_id: @account.freshid_account_id }.merge(non_recurring_addon_params(quantity: 3))))
      expected_response = { result: 'authorized' }
      assert_response(200)
      expect(JSON.parse(response.body)['result']).to(be_truthy)
      match_json(expected_response)
    end
    it("validation non recurring addon skip and offline skip param") do
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
      @controller.request.headers['x-forwarded-actor'] = JSON.generate('email' => @agent.email, 'client_id' => (FRESHID_V2_CLIENT_ID))
      post(:valid_non_recurring_addon, construct_params({ fresh_id_account_id: @account.freshid_account_id }.merge(non_recurring_addon_params(quantity: 4, online: false, product_misc: ({ skip_validation: true, skip_offline_validation: true })))))
      expected_response = { result: 'authorized', skip_offline_validation: true }
      assert_response(200)
      expect(JSON.parse(response.body)['skip_offline_validation']).to(be_truthy)
      match_json(expected_response)
    end
    it("validation non recurring addon skip and offline skip param with msp") do
      begin
        allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
        allow_any_instance_of(Account).to(receive(:multi_account_msp_enabled?).and_return(true))
        set_x_forwarded_actor
        post(:valid_non_recurring_addon, construct_params({ fresh_id_account_id: @account.freshid_account_id }.merge(non_recurring_addon_params(quantity: 4, online: false, product_misc: ({ skip_validation: true, skip_offline_validation: true })))))
        expected_response = { result: 'authorized', skip_offline_validation: true }
        assert_response(200)
        expect(JSON.parse(response.body)['skip_offline_validation']).to(be_truthy)
        match_json(expected_response)
      ensure

      end
    end
    it('validation on non recurring addon api') do
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
      set_x_forwarded_actor
      expect(@controller).to receive(:set_validation_current_user).at_least(1)
      expect(@controller).to receive(:valid_current_action?).and_return true
      post(:valid_non_recurring_addon, construct_params({ fresh_id_account_id: @account.freshid_account_id }.merge(non_recurring_addon_params(quantity: 3))))
      expected_response = { result: 'authorized' }
      assert_response(200)
      expect(JSON.parse(response.body)['result']).to(be_truthy)
      match_json(expected_response)
    end
    it("validation non recurring addon without mandatory params") do
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
      post(:valid_non_recurring_addon, construct_params(fresh_id_account_id: @account.freshid_account_id))
      assert_response(400)
      expect(JSON.parse(response.body)['error']['message']).to(eq('Something went wrong. Please try again later.'))
    end
    it("validation non recurring addon with invalid organisation datatype") do
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
      post(:valid_non_recurring_addon, construct_params(fresh_id_account_id: @account.freshid_account_id).merge(non_recurring_addon_params(organisation_id: 'dummy_value', quantity: 'Nine', addon_id: 1234, online: 'onlie', currency: 1233)))
      assert_response(400)
      expect(JSON.parse(response.body)['error']['message']).to(eq('Something went wrong. Please try again later.'))
    end
    it("validation non recurring addon with invalid quantity datatype") do
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
      post(:valid_non_recurring_addon, construct_params(fresh_id_account_id: @account.freshid_account_id).merge(non_recurring_addon_params(quantity: 'Nine', addon_id: 1234, online: 'onlie', currency: 1233)))
      assert_response(400)
      expect(JSON.parse(response.body)['error']['message']).to(eq('Something went wrong. Please try again later.'))
    end
    it("validation non recurring addon with invalid addon id datatype") do
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
      post(:valid_non_recurring_addon, construct_params(fresh_id_account_id: @account.freshid_account_id).merge(non_recurring_addon_params(addon_id: 1234, online: 'onlie', currency: 1233)))
      assert_response(400)
      expect(JSON.parse(response.body)['error']['message']).to(eq('Something went wrong. Please try again later.'))
    end
    it("validation non recurring addon with invalid online datatype") do
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
      post(:valid_non_recurring_addon, construct_params(fresh_id_account_id: @account.freshid_account_id).merge(non_recurring_addon_params(online: 'onlie', currency: 1233)))
      assert_response(400)
      expect(JSON.parse(response.body)['error']['message']).to(eq('Something went wrong. Please try again later.'))
    end
    it("validation non recurring addon with invalid currency datatype") do
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
      post(:valid_non_recurring_addon, construct_params(fresh_id_account_id: @account.freshid_account_id).merge(non_recurring_addon_params(currency: 1233)))
      assert_response(400)
      expect(JSON.parse(response.body)['error']['message']).to(eq('Something went wrong. Please try again later.'))
    end
    it("validation non recurring addon with invalid fs account id") do
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
      @controller.instance_variable_set(:@current_account, nil)
      @controller.instance_variable_set(:@account_id, nil)
      post(:valid_non_recurring_addon, construct_params(fresh_id_account_id: '1234').merge(non_recurring_addon_params(addon_id: 1234, online: 'onlie', currency: 1233)))
      assert_response(404)
    end
    it("validation agent with msp downgrade") do
      begin
        allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
        allow_any_instance_of(Account).to(receive(:multi_account_msp_enabled?).and_return(true))
        stub_entities(full_time_agents: ([1, 2, 3, 4, 5]), issued_requester_pm_licenses: 1000, features_included: :fr_project)
        req_params = { addons: ([{ id: ::SubscriptionPlan::FR_PROJECT_ADDON_INFO[:addon_id], quantity: 5, unit_price: 100 }]), plan_quantity: 4, end_of_term: true }
        post(:valid_subscription_change, construct_params({ fid_account_id: @account.freshid_account_id }.merge(subscription_change_params(req_params))))
        assert_response(400)
        expect(JSON.parse(response.body)['error']['message']).to(eq(I18n.t('activerecord.errors.ubx.msp_online_validation')))
      ensure

      end
    end
    it("skip validation when downgrade") do
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
      post(:valid_subscription_change, construct_params({ fid_account_id: @account.freshid_account_id }.merge(subscription_change_params(end_of_term: true))))
      assert_response(200)
    end
    it("skip validation with param") do
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
      @controller.request.headers['x-forwarded-actor'] = JSON.generate('email' => @agent.email, 'client_id' => (FRESHID_V2_CLIENT_ID))
      post(:valid_subscription_change, construct_params({ fid_account_id: @account.freshid_account_id }.merge(request: ({ product_misc: ({ skip_validation: true }) }))))
      assert_response(200)
    end
    it("validation message language") do
      begin
        allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
        stub_entities(full_time_agents: ([1, 2, 3, 4, 5]))
        @agent.update(language: 'fr')
        @controller.request.headers['x-forwarded-actor'] = JSON.generate('email' => @agent.email)
        post(:valid_subscription_change, construct_params({ fid_account_id: @account.freshid_account_id }.merge(subscription_change_params(plan_quantity: 4))))
        expect(JSON.parse(response.body)['error']['message']).to(eq(I18n.t('activerecord.errors.ubx.invalid_subscription_change', entities_count: entities_count(agents: 5), entities: error_entity_msg([:agents]))))
      ensure
        (
        @agent.update(language: 'en')
        I18n.locale = 'en')
      end
    end
    it("validation message language response code") do
      begin
        allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
        stub_entities(full_time_agents: ([1, 2, 3, 4, 5]))
        @agent.update(language: 'fr')
        @controller.request.headers['x-forwarded-actor'] = JSON.generate('email' => @agent.email)
        post(:valid_subscription_change, construct_params({ fid_account_id: @account.freshid_account_id }.merge(subscription_change_params(plan_quantity: 4))))
        assert_response(400)
        expect(:fr).to(eq(I18n.locale))
      ensure
        (
        @agent.update(language: 'en')
        I18n.locale = 'en')
      end
    end
    it("validation skip with client id") do
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
      @controller.request.headers['x-forwarded-actor'] = JSON.generate('email' => @agent.email, 'client_id' => (FRESHID_V2_CLIENT_ID))
      post(:valid_subscription_change, construct_params({ fid_account_id: @account.freshid_account_id }.merge(subscription_change_params(plan_quantity: 4, product_misc: ({ skip_validation: true })))))
      assert_response(200)
      expect(JSON.parse(response.body)['result']).to(be_truthy)
    end
    it("validation skip with mkp client id") do
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
      @controller.request.headers['x-forwarded-actor'] = JSON.generate('email' => @agent.email, 'client_id' => (MarketplaceConfig::CLIENT_ID_FRESHID_V2))
      post(:valid_subscription_change, construct_params({ fid_account_id: @account.freshid_account_id }.merge(subscription_change_params(plan_quantity: 4, product_misc: ({ skip_validation: true })))))
      assert_response(200)
      expect(JSON.parse(response.body)['result']).to(be_truthy)
    end
    it("validation skip with mkp client id with msp") do
      begin
        allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
        allow_any_instance_of(Account).to(receive(:multi_account_msp_enabled?).and_return(true))
        @controller.request.headers['x-forwarded-actor'] = JSON.generate('email' => @agent.email, 'client_id' => (MarketplaceConfig::CLIENT_ID_FRESHID_V2))
        post(:valid_subscription_change, construct_params({ fid_account_id: @account.freshid_account_id }.merge(subscription_change_params(plan_quantity: 4, product_misc: ({ skip_validation: true })))))
        assert_response(200)
        expect(JSON.parse(response.body)['result']).to(be_truthy)
      ensure

      end
    end
    it("validation skip and offline skip param") do
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
      @controller.request.headers['x-forwarded-actor'] = JSON.generate('email' => @agent.email, 'client_id' => (FRESHID_V2_CLIENT_ID))
      post(:valid_subscription_change, construct_params({ fid_account_id: @account.freshid_account_id }.merge(subscription_change_params(plan_quantity: 4, product_misc: ({ skip_validation: true, skip_offline_validation: true }), current_subscription: ({ auto_collection: (Billing::Constants::OFFLINE) })))))
      assert_response(200)
      expect(JSON.parse(response.body)['result']).to(be_truthy)
      expect(JSON.parse(response.body)['skip_offline_validation']).to(be_truthy)
    end
    it("validation skip and offline skip param with msp") do
      begin
        allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
        allow_any_instance_of(Account).to(receive(:multi_account_msp_enabled?).and_return(true))
        set_x_forwarded_actor
        post(:valid_subscription_change, construct_params({ fid_account_id: @account.freshid_account_id }.merge(subscription_change_params(plan_quantity: 4, product_misc: ({ skip_validation: true, skip_offline_validation: true }), current_subscription: ({ auto_collection: (Billing::Constants::OFFLINE) })))))
        assert_response(200)
        expect(JSON.parse(response.body)['result']).to(be_truthy)
        expect(JSON.parse(response.body)['skip_offline_validation']).to(be_truthy)
      ensure

      end
    end

    it 'uses should return nil of non-orchestration pack' do
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
      @account.subscription.transaction_limit = { orchestration: 1 }
      @account.subscription.save(validate: false)
      get(:usage, construct_params(fid_account_id: @account.freshid_account_id, addon_id: 'test'))
      assert_response(200)
      match_json(nil)
    end

    it("roles and permission without freshid account ids") do
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
      freshid_user_id = Faker::Number.number(digits: 18)
      get(:access, controller_params(freshid_user_id: freshid_user_id, fid_account_ids: ''.to_json))
      assert_response(200)
      match_json([])
    end
    it("roles with ubx subscription id") do
      begin
        allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
        freshid_user_id = Faker::Number.number(digits: 18)
        freshid_account_id = Faker::Number.number(digits: 18).to_s
        org = create_org(freshid_account_id, freshid_user_id)
        get(:access, construct_params(freshid_user_id: freshid_user_id, fid_account_ids: freshid_account_id.to_json, fs_role: 'billing_admin'.to_json))
        expected_response = [{ fid_account_id: freshid_account_id, has_access: false }]
        assert_response(200)
        match_json(expected_response)
      ensure
        Organisation.find_by(id: org.id)&.destroy
      end
    end

    it 'role api access failed' do
      begin
        allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
        freshid_user_id = Faker::Number.number(digits: 18)
        freshid_account_id = Faker::Number.number(digits: 18).to_s
        org = create_org(freshid_account_id, freshid_user_id)

        allow_any_instance_of(Billing::ServiceObjects::Role).to receive(:org_account_access?).and_raise(StandardError)
        expect(Rails.logger).to receive(:tagged).with(/UBX-VALIDATION-CONTROLLER/).at_least(:once)
        get(:access, construct_params(freshid_user_id: freshid_user_id, fid_account_ids: freshid_account_id.to_json, fs_role: 'billing_admin'.to_json))
        assert_response(200)
      ensure
        Organisation.find_by(id: org.id)&.destroy
      end
    end

    it("roles and permission without space in params") do
      begin
        allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
        freshid_user_id = Faker::Number.number(digits: 18)
        freshid_account_ids = Array.new(2) { Faker::Number.number(digits: 18) }
        response_arr = []
        freshid_account_ids.each do |id|
          (response_arr << { freshid_account_id: id, access: (rand(id.to_i) == 0) })
        end
        allow_any_instance_of(Billing::ServiceObjects::Role).to(receive(:access?).and_return(response_arr))
        get(:access, construct_params(freshid_user_id: freshid_user_id, fid_account_ids: freshid_account_ids.join(',').to_json, fs_role: 'billing_admin'.to_json))
        assert_response(200)
        match_json(response_arr)
      ensure

      end
    end
    it("roles without ubx subscription id") do
      begin
        allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
        freshid_user_id = Faker::Number.number(digits: 18)
        freshid_account_id = Faker::Number.number(digits: 18).to_s
        organisation = Organisation.create(name: Faker::Lorem.word, msp_org: true, org_uid: Faker::Number.number(digits: 18))
        OrgAccount.create(account_id: @account.id, org_id: organisation.id, freshid_account_id: freshid_account_id)
        get(:access, construct_params(freshid_user_id: freshid_user_id, fid_account_ids: freshid_account_id.to_json, fs_role: 'billing_admin'.to_json))
        expected_response = [{ fid_account_id: freshid_account_id, has_access: false }]
        assert_response(200)
        match_json(expected_response)
      ensure
        Organisation.find_by(id: organisation.id).destroy
      end
    end

    it("account without ubx subscription id") do
      begin
        allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
        allow_any_instance_of(::Subscription).to(receive(:ubx_subscription_id).and_return(nil))
        post(:valid_subscription_change, construct_params({ fid_account_id: @account.freshid_account_id }.merge(subscription_change_params)))
        assert_response(403)
      ensure

      end
    end
    it("validation for esm addon addition in valid plan and ineligible account") do
      begin
        allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
        allow_any_instance_of(Billing::Handler::Entities::BusinessAgent).to(receive(:business_agent_plan?).and_return(true))
        allow_any_instance_of(Billing::Handler::Entities::BusinessAgent).to(receive(:eligible_for_esm_addon?).and_return(false))
        req_params = { addons: ([{ id: (::SubscriptionPlan::BUSINESS_AGENT_ADDON_ID), quantity: 2, unit_price: 3900 }]) }
        post(:valid_subscription_change, construct_params({ fid_account_id: @account.freshid_account_id }.merge(subscription_change_params(req_params))))
        assert_response(400)
        expect(JSON.parse(response.body)['error']['message']).to(eq(I18n.t('activerecord.errors.ubx.business_agent_invalid_plan')))
      ensure

      end
    end
    it("validation for esm addon addition in invalid plan") do
      begin
        allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
        req_params = { plan_id: 'growth_monthly', addons: ([{ id: (::SubscriptionPlan::BUSINESS_AGENT_ADDON_ID), quantity: 2, unit_price: 3900 }]) }
        post(:valid_subscription_change, construct_params({ fid_account_id: @account.freshid_account_id }.merge(subscription_change_params(req_params))))
        assert_response(400)
        expect(JSON.parse(response.body)['error']['message']).to(eq(I18n.t('activerecord.errors.ubx.business_agent_invalid_plan')))
      ensure

      end
    end
    it("validation for esm addon addition in valid plan and eligible account") do
      begin
        allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
        allow_any_instance_of(Billing::Handler::Entities::BusinessAgent).to(receive(:business_agent_plan?).and_return(true))
        allow_any_instance_of(Billing::Handler::Entities::BusinessAgent).to(receive(:eligible_for_esm_addon?).and_return(true))
        req_params = { addons: ([{ id: (::SubscriptionPlan::BUSINESS_AGENT_ADDON_ID), quantity: 5, unit_price: 3900 }]) }
        post(:valid_subscription_change, construct_params({ fid_account_id: @account.freshid_account_id }.merge(subscription_change_params(req_params))))
        assert_response(200)
      ensure

      end
    end
    it("validation for esm addon addition in valid plan and eligible account with business agents") do
      begin
        allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
        allow_any_instance_of(Billing::Handler::Entities::BusinessAgent).to(receive(:business_agent_plan?).and_return(true))
        allow_any_instance_of(Billing::Handler::Entities::BusinessAgent).to(receive(:eligible_for_esm_addon?).and_return(true))
        stub_entities(subscribed_business_agent_licenses: 5, business_agent_count: 4)
        req_params = { addons: ([{ id: (::SubscriptionPlan::BUSINESS_AGENT_ADDON_ID), quantity: 10, unit_price: 3900 }]) }
        post(:valid_subscription_change, construct_params({ fid_account_id: @account.freshid_account_id }.merge(subscription_change_params(req_params))))
        assert_response(200)
      ensure

      end
    end
    it("validation for esm addon reduction in valid plan and eligible account") do
      begin
        allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
        allow_any_instance_of(Billing::Handler::Entities::BusinessAgent).to(receive(:eligible_for_esm_addon?).and_return(true))
        stub_entities(subscribed_business_agent_licenses: 5, business_agent_count: 4)
        req_params = { plan_id: 'enterprise_monthly', addons: ([{ id: (::SubscriptionPlan::BUSINESS_AGENT_ADDON_ID), quantity: 2, unit_price: 3900 }]) }
        post(:valid_subscription_change, construct_params({ fid_account_id: @account.freshid_account_id }.merge(subscription_change_params(req_params))))
        assert_response(400)
        expect(JSON.parse(response.body)['error']['message']).to(eq(I18n.t('activerecord.errors.ubx.reduce_business_agent_addon_quantity', count: @account.business_agent_count)))
      ensure

      end
    end
    it("validation when no change in esm addon in valid plan and eligible account") do
      begin
        allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
        allow_any_instance_of(Billing::Handler::Entities::BusinessAgent).to(receive(:eligible_for_esm_addon?).and_return(true))
        stub_entities(subscribed_business_agent_licenses: 5, business_agent_count: 4)
        req_params = { plan_id: 'enterprise_monthly', addons: ([{ id: (::SubscriptionPlan::BUSINESS_AGENT_ADDON_ID), quantity: 4, unit_price: 3900 }]) }
        post(:valid_subscription_change, construct_params({ fid_account_id: @account.freshid_account_id }.merge(subscription_change_params(req_params))))
        assert_response(200)
      ensure

      end
    end
    it("validation for esm addon removal in valid plan and eligible account") do
      begin
        allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
        allow_any_instance_of(Billing::Handler::Entities::BusinessAgent).to(receive(:eligible_for_esm_addon?).and_return(true))
        stub_entities(plan_id: 'enterprise_monthly', subscribed_business_agent_licenses: 5, business_agent_count: 4)
        post(:valid_subscription_change, construct_params({ fid_account_id: @account.freshid_account_id }.merge(subscription_change_params)))
        assert_response(400)
        expect(JSON.parse(response.body)['error']['message']).to(eq(I18n.t('activerecord.errors.ubx.remove_business_agent_addon', count: @account.business_agent_count)))
      ensure

      end
    end
    it("validation for esm addon removal in invalid plan") do
      begin
        allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
        allow_any_instance_of(Billing::Handler::Entities::BusinessAgent).to(receive(:business_agent_plan?).and_return(false))
        stub_entities(subscribed_business_agent_licenses: 5, business_agent_count: 4)
        post(:valid_subscription_change, construct_params({ fid_account_id: @account.freshid_account_id }.merge(subscription_change_params)))
        assert_response(200)
      ensure

      end
    end

    it('validation for backward call') do
      begin
        allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
        allow_any_instance_of(Billing::Handler::Entities::BusinessAgent).to(receive(:business_agent_plan?).and_return(false))
        stub_entities(subscribed_business_agent_licenses: 5, business_agent_count: 4)
        set_x_source
        post(:valid_subscription_change, construct_params({ fid_account_id: @account.freshid_account_id }.merge(subscription_change_params({ plan_id: 'businessteam_pro_monthly' }))))
        assert_response(400)
        expect(JSON.parse(response.body)['error']['message']).to match(I18n.t('activerecord.errors.ubx.invalid_essentials_plan_change'))
      ensure
      end
    end

    it('validation for backward call for core plan') do
      begin
        allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
        allow_any_instance_of(Billing::Handler::Entities::BusinessAgent).to(receive(:business_agent_plan?).and_return(false))
        set_x_source
        post(:valid_subscription_change, construct_params({ fid_account_id: @account.freshid_account_id }.merge(subscription_change_params({ plan_id: 'core_monthly' }))))
        assert_response(400)
        expect(JSON.parse(response.body)['error']['message']).to match(I18n.t('activerecord.errors.ubx.invalid_msps_plan_change'))
      ensure
      end
    end

    it('validation for backward call for core plan change to enterprise plan') do
      begin
        allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
        @account.subscription.subscription_plan_id = SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:core]
        @account.subscription.save(validate: false)
        @account.clear_subscription_from_cache
        @account.subscription.reload
        set_x_source
        post(:valid_subscription_change, construct_params({ fid_account_id: @account.freshid_account_id }.merge(subscription_change_params({ plan_id: 'enterprise_monthly' }))))
        assert_response(400)
        expect(JSON.parse(response.body)['error']['message']).to match(I18n.t('activerecord.errors.ubx.invalid_msps_plan_change'))
      ensure
        @account.subscription.subscription_plan_id = SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:enterprise]
        @account.subscription.save!
      end
    end

    it('validation for esm to itsm cloud type changes') do
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
      allow_any_instance_of(Billing::Handler::Entities::BusinessAgent).to(receive(:eligible_for_esm_addon?).and_return(true))
      allow_any_instance_of(Billing::Helper::CloudTypeChangeHelper).to(receive(:hash_dump).and_return(hash_dump(10, 0, 0, 0, true, [])))
      @account.reload
      @account.subscription.plan_id = SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:businessteampro]
      @account.subscription.agent_limit = 10
      @account.subscription.save(validate: false)
      @account.clear_subscription_from_cache
      post(:valid_subscription_change, construct_params({ fid_account_id: @account.freshid_account_id }.merge(subscription_change_params({ plan_id: 'enterprise_monthly' }))))
      assert_response(400)
    end

    it 'should call Billing.engine_url_for' do
      expect(controller).to receive_message_chain(:billing_engine, :url_for).with(only_path: false)
      controller.send(:engine_url_for)
    end
  end

  describe '#cbv2_to_fs_plan_id' do
    context 'when plan_id starts with "freshservice"' do
      it 'converts freshservice_pro_monthly to pro_monthly' do
        plan_id = 'freshservice_pro_monthly'
        expect(controller.send(:cbv2_to_fs_plan_id, plan_id)).to eq('pro_monthly')
      end

      it 'converts freshservice_starter_yearly to starter_yearly' do
        plan_id = 'freshservice_starter_yearly'
        expect(controller.send(:cbv2_to_fs_plan_id, plan_id)).to eq('starter_yearly')
      end
    end

    context 'when plan_id contains businessteam product name' do
      it 'converts businessteam_pro_monthly to businessteampro_monthly' do
        plan_id = 'businessteam_pro_monthly'
        expect(controller.send(:cbv2_to_fs_plan_id, plan_id)).to eq('businessteampro_monthly')
      end
    end

    context 'when billing cycle is halfyearly' do
      it 'converts halfyearly to half_yearly for freshservice plans' do
        plan_id = 'freshservice_pro_halfyearly'
        expect(controller.send(:cbv2_to_fs_plan_id, plan_id)).to eq('pro_half_yearly')
      end

      it 'converts businessteam_pro_halfyearly to businessteampro_half_yearly' do
        plan_id = 'businessteam_pro_halfyearly'
        expect(controller.send(:cbv2_to_fs_plan_id, plan_id)).to eq('businessteampro_half_yearly')
      end
    end
  end

  describe 'compute-plan-details api' do
    before_all do
      @primary_ws_id = @account.workspaces.primary_workspace.display_id
      @global_ws_id = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
      @account_admin_role_id = @account.roles.account_admin_role.id
    end

    let(:default_plan_quantity) { 25 }

    let(:addons_arr) { [{name: 'test_addon', quantity: 10}] }
    context 'invalid plan switch' do
      it('businessteampro plan switch') do
        allow_any_instance_of(Account).to receive(:multi_workspace_mode?).and_return(false)
        @account.reload
        @account.subscription.plan_id = SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:businessteampro]
        @account.subscription.agent_limit = default_plan_quantity
        @account.subscription.save(validate: false)
        @account.clear_subscription_from_cache
        agents_hash = create_test_agents(false, false)
        post(:compute_plan_details, construct_params({ fid_account_id: @account.freshid_account_id, new_subscription: { plan_id: nil, addons: addons_arr } }))
        parsed_response = JSON.parse(response.body)
        expect(parsed_response.deep_symbolize_keys!).to(eq({error: {message: 'Invalid plan switch payload, plan_id is required'}}))
        cleanup_agents(agents_hash)
      end
    end
  end
  describe 'auto-recharge apis' do
    before_all do
      addon_obj = @account.addon_configurations.connector_app_config.first_or_initialize(
        non_recurring_addon: AddonConfigConstants::NON_RECURRING_ADDONS[:connector_app_tasks],
        auto_recharge_enabled: true,
        recharge_quantity: 3
      )
      addon_obj.save
    end

    context 'auto-recharge api' do
      it('update auto-recharge addon') do
        allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
        req_params = { addons: [{ id: 'connector_app_tasks', quantity: 1 }] }
        addon = { id: 'connector_app_tasks', quantity: 1 }
        allow_any_instance_of(Account).to receive(:addons).and_return(req_params[:addons])
        allow(req_params[:addons]).to receive(:find_by).and_return(addon)
        post(:auto_recharge, construct_params({ fid_account_id: @account.freshid_account_id }.merge('autorecharge_enabled': true, 'auto_recharge_value': 5, organisation_id: 12345678, quantity: 3, addon_id: 'freshservice_connector_app_tasks_auto_recharge_usd', online: true, currency: 'USD')))
        assert_response(200)
      end

      it('should not update auto-recharge addon with invalid params') do
        allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
        req_params = { addons: [{ id: 'connector_app_tasks', quantity: 1 }] }
        addon = { id: 'connector_app_tasks', quantity: 1 }
        allow_any_instance_of(Account).to receive(:addons).and_return(req_params[:addons])
        allow(req_params[:addons]).to receive(:find_by).and_return(addon)
        post(:auto_recharge, construct_params({ fid_account_id: @account.freshid_account_id }.merge('autorecharge_enabled': true, 'auto_recharge_value': 6, organisation_id: 12345678, quantity: 3, addon_id: 'freshservice_connector_app_tasks_auto_recharge_usd', online: true, currency: 'USD')))
        assert_response(400)
      end

      it('should not update auto-recharge addon with no base addon') do
        allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
        post(:auto_recharge, construct_params({ fid_account_id: @account.freshid_account_id }.merge('autorecharge_enabled': true, 'auto_recharge_value': 6, organisation_id: 12345678, quantity: 3, addon_id: 'freshservice_connector_app_tasks_auto_recharge_usd', online: true, currency: 'USD')))
        assert_response(400)
      end

      it('should not update auto-recharge addon with incorrect addon_id') do
        allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
        req_params = { addons: [{ id: 'connector_app_tasks_2', quantity: 1 }] }
        addon = { id: 'connector_app_tasks_2', quantity: 1 }
        allow_any_instance_of(Account).to receive(:addons).and_return(req_params[:addons])
        allow(req_params[:addons]).to receive(:find_by).and_return(addon)
        post(:auto_recharge, construct_params({ fid_account_id: @account.freshid_account_id }.merge('autorecharge_enabled': true, 'auto_recharge_value': 5, organisation_id: 12345678, quantity: 3, addon_id: 'freshservice_connector_app_tasks_auto_recharge_usd_usd', online: true, currency: 'USD')))
        assert_response(400)
      end

      it('should not update auto-recharge addon with invalid params') do
        allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
        allow_any_instance_of(AddonConfiguration).to receive(:save).and_return(false)
        req_params = { addons: [{ id: 'connector_app_tasks_2', quantity: 1 }] }
        addon = { id: 'connector_app_tasks_2', quantity: 1 }
        allow_any_instance_of(Account).to receive(:addons).and_return(req_params[:addons])
        allow(req_params[:addons]).to receive(:find_by).and_return(addon)
        post(:auto_recharge, construct_params({ fid_account_id: @account.freshid_account_id }.merge('autorecharge_enabled': true, 'auto_recharge_value': 5, organisation_id: 12345678, quantity: 3, addon_id: 'freshservice_connector_app_tasks_auto_recharge_usd', online: true, currency: 'USD')))
        assert_response(200)
      end
    end

    context 'usage api' do
      before do
        allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
      end

      context 'with valid addon_id' do
        it 'renders data for usage api' do
          get(:usage, construct_params(fid_account_id: @account.freshid_account_id, addon_id: 'freshservice_connector_app_tasks_auto_recharge_usd'))
          assert_response(200)
        end
      end

      context 'with invalid addon_id' do
        it 'should not render data for usage api with invalid id' do
          get(:usage, construct_params(fid_account_id: @account.freshid_account_id, addon_id: 'dummy_id'))
          assert_response(200)
        end
      end

      context 'when there is no addon config' do
        before do
          allow_any_instance_of(Account).to receive(:addon_configurations).and_return(nil)
        end

        it 'renders data for usage api' do
          get(:usage, construct_params(fid_account_id: @account.freshid_account_id, addon_id: 'freshservice_connector_app_tasks_auto_recharge_usd'))
          assert_response(200)
        end
      end

      context 'when addon_id matches FSITIM addon id regex' do
        before do
          itim_usage_data = { free_itim_provided: 100, total_itim_consumed: 1.0, total_itim_count_including_free_and_paid: 120, itim_packs_required: 0, plan_name: "enterprise" }
          allow(Billing::Service::ItimService).to receive(:fetch_itim_usage_details).and_return(itim_usage_data)
        end

        it 'calls device42_usage when addon_id includes FSITIM addon id regex TC-61807585' do
          get(:usage, construct_params(fid_account_id: @account.freshid_account_id, addon_id: 'fsitim_growth_usd_annual'))
          expect(Billing::Service::ItimService).to have_received(:fetch_itim_usage_details)
          assert_response(200)
        end
      end
    end
  end

  private

  def create_org(freshid_account_id, freshid_user_id)
    organisation = Organisation.create(name: Faker::Lorem.word, msp_org: true, org_uid: Faker::Number.number(digits: 18))
    allow_any_instance_of(Account).to receive(:freshid_account_id).and_return(Faker::Number.number(digits: 6))
    allow_any_instance_of(Account).to receive(:freshid_account_id).and_return(Faker::Number.number(digits: 6))
    OrgAccount.create(account_id: @account.id, org_id: organisation.id, freshid_account_id: freshid_account_id)
  end
  def set_x_forwarded_actor
    @controller.request.headers['x-forwarded-actor'] = JSON.generate('email' => @agent.email, 'client_id' => (FRESHID_V2_CLIENT_ID))
  end
  def set_x_source
    @controller.request.headers['x-source'] = 'external'
  end
end
