require 'spec_helper'
describe Itil::AccountSettingsController do
	include Itil::OthersRedis
	setup :activate_authlogic

	before_all do
		only_admin_role = @account.roles.find_by(name: 'IT Agent')
		@only_admin_accset_agent = add_agent(@account, { name: "1#{Faker::Name.name}",
                                            				 email: 'accset_only_admin@yopmail.com',
                                            				 ticket_permission: 1,
                                            				 role_ids: ["#{only_admin_role.id}"] })
	end

	before(:each) do
    @agent.update_column(:active, true) unless @agent.active?
		log_in(@agent)
		@account.reload
	end

	describe 'when msp not enabled' do
		before_all do
			@account.remove_feature(:msp_enable)
		end

		it 'renders error message when msp disabled' do
			post :enable_msp_plugin
			response.should render_template /errors\/non_covered_feature/
			response.body.should =~ /feature is not supported in your plan/
		end
	end


	describe 'POST #enable_msp_plugin' do

		it 'renders "error" message' do
			allow_any_instance_of(Account).to receive(:add_feature).with(:msp_plugin).and_return(false)
			post :enable_msp_plugin
			flash[:notice].should eql I18n.t("account_settings.msp_enable_error")
		end

		it 'should fail to enable_msp_plugin when admin without manage_account privilege performs operation' do
			log_in(@only_admin_accset_agent)
			post :enable_msp_plugin
			expect(flash[:notice]).to be_eql(I18n.t("flash.general.access_denied"))
			@account.features_included?(:msp_plugin).should be_falsey
		end

		it 'renders "enabled" message' do
			post :enable_msp_plugin
			@account.reset_feature_from_cache_variable
			flash[:notice].should eql I18n.t("account_settings.msp_enable")
			@account.features_included?(:msp_plugin).should be_truthy
		end

		it 'renders "already enabled" message' do
      @account.features.msp_plugin.create
			@account.reset_feature_from_cache_variable
			post :enable_msp_plugin
			flash[:notice].should eql I18n.t("account_settings.msp_already_present")
		end
	end

	describe 'POST #disable_msp_plugin' do

		it 'renders "disabled" message' do
			post :disable_msp_plugin
			flash[:notice].should eql I18n.t('account_settings.msp_disable')
			@account.reset_feature_from_cache_variable
			@account.features_included?(:msp_plugin).should be_falsey
			response.should redirect_to '/account'
		end
	end

	describe 'GET #show_msp_details' do

		it 'renders msp details ' do
			get :show_msp_details
			response.should render_template 'itil/account_settings/msp_details'
		end

		it 'should fail to render msp details when admin without manage_account privilege performs operation' do
			log_in(@only_admin_accset_agent)
			get :show_msp_details
			expect(flash[:notice]).to be_eql(I18n.t("flash.general.access_denied"))
		end

		it 'renders msp details without Employee Onboarding feature loss info when feature is not present' do
			@account.remove_feature(:employee_onboarding)
			get :show_msp_details
			response.body.should_not =~ /#{I18n.t('accounts.show.msp_details_eob')}/
		end

		it 'renders msp details' do
			@account.add_feature (:msp_plugin)
			get :show_msp_details
			response.should render_template 'itil/account_settings/service_desk_details'
		end
	end

	describe 'Enqueque remove features worker on msp disable' do

		it 'should enqueque remove features worker on msp disable' do

			post :enable_msp_plugin
			@account.reset_feature_from_cache_variable
			flash[:notice].should eql I18n.t("account_settings.msp_enable")
			@account.features_included?(:msp_plugin).should be_truthy
			response.should redirect_to '/account'
			post :disable_msp_plugin
			job = Sidekiq::Queues.jobs_by_queue["heavyjob_high"]
			success = false
			job.each do |value|
				next unless value["class"] == "Billing::Features::RemoveFeaturesWorker"
				success = true
				break
			end
			expect( success == true )
			flash[:notice].should eql I18n.t('account_settings.msp_disable')
			@account.reset_feature_from_cache_variable
			@account.features_included?(:msp_plugin).should be_falsey
			response.should redirect_to '/account'

		end
	end

	describe '#handle_journeys_feature' do
		before do
			allow(controller).to receive(:current_account).and_return(@account)
			allow(@account).to receive(:plan_name).and_return(:pro)
			allow(@account).to receive(:clear_account_features_cache)
		end

		context 'when msp_enabled is true and journeys feature is present' do
			before do
				allow(@account).to receive(:features_included?).with(:journeys).and_return(true)
			end

			it 'removes journeys feature and clears cache' do
				expect(@account).to receive(:remove_feature).with(:journeys)
				expect(@account).to receive(:clear_account_features_cache)
				controller.send(:handle_journeys_feature, true)
			end
		end

		context 'when msp_enabled is false, plan is pro/enterprise, and journeys not present' do
			before do
				allow(@account).to receive(:features_included?).with(:journeys).and_return(false)
			end

			it 'adds journeys feature and clears cache' do
				expect(@account).to receive(:add_feature).with(:journeys)
				expect(@account).to receive(:clear_account_features_cache)
				controller.send(:handle_journeys_feature, false)
			end
		end

		context 'when msp_enabled is false, plan is pro/enterprise' do
			before do
				allow(@account).to receive(:plan_name).and_return(:pro)
				allow(@account).to receive(:features_included?).with(:journeys).and_return(true)
			end

			it 'only clears cache, does not add or remove journeys feature' do
				expect(@account).not_to receive(:add_feature)
				expect(@account).not_to receive(:remove_feature)
				expect(@account).to receive(:clear_account_features_cache)
				controller.send(:handle_journeys_feature, false)
			end
		end
	end
end

describe Itil::AccountSettingsController do
  include Itil::OthersRedis
  setup :activate_authlogic
  before(:each) do
    @account.reload; @account.add_feature(:msp_enable) unless @account.features_included?(:msp_enable)
    @agent.reload; @agent.update_column(:active, true) unless @agent.active?
    log_in(@agent); @account.reload
    allow_any_instance_of(Itil::AccountSettingsController).to receive(:multi_account_msp_enabled?).and_return(false)
    allow_any_instance_of(Itil::AccountSettingsController).to receive(:allowed_to_access?).and_return(true)
    allow_any_instance_of(Itil::AccountSettingsController).to receive(:can_restrict?).and_return(false)
    allow(@account).to receive(:freshid_v2_migration_in_progress?).and_return(false); allow(@account).to receive(:business_agent_type_addon?).and_return(false); allow(@account).to receive(:esm_cloud_type?).and_return(false); allow(@account).to receive(:has_sandbox?).and_return(false); allow(@account).to receive(:is_sandbox?).and_return(false)
  end
  describe '#render_account_mode_switch_failed' do
    let(:precheck) { { applicable: true, valid: false, portals_to_review: [{ id: 1, name: 'Portal' }], solution_categories_to_review: [{ id: 2, name: 'Category' }] } }
    before do
      allow(I18n).to receive(:t).and_wrap_original do |method, *args|
        (args[0] == 'account_settings.msp_enable_error') ? 'generic enable error' : method.call(*args)
      end
    end
    context 'when params[:esm] is true' do
      it 'renders 422 JSON with review lists and error message' do
        allow(controller).to receive(:params).and_return(ActionController::Parameters.new(esm: 'true'))
        expect(controller).to receive(:render).with(json: { valid: false, portals_to_review: precheck[:portals_to_review], solution_categories_to_review: precheck[:solution_categories_to_review], errors: [{ message: 'generic enable error' }] }, status: :unprocessable_entity)
        controller.send(:render_account_mode_switch_failed, esm: true, precheck: precheck, error_message: 'account_settings.msp_enable_error')
      end
    end
    context 'when params[:esm] is not true' do
      it 'sets flash error and redirects to account_url' do
        allow(controller).to receive(:params).and_return(ActionController::Parameters.new({})); allow(controller).to receive(:account_url).and_return('/account')
        expect(controller).to receive(:redirect_to).with('/account')
        controller.send(:render_account_mode_switch_failed, esm: false, precheck: precheck, error_message: 'account_settings.msp_enable_error')
        expect(flash[:error]).to eq('generic enable error')
      end
    end
  end
  describe 'GET #mode_switch_details' do
    it 'calls AccountMode::EsmToMsp#precheck and renders success merged into the payload' do
      allow(controller).to receive(:current_account).and_return(@account)
      payload = { applicable: true, valid: true, portals_to_review: [{ id: 1, name: 'Secondary' }], solution_categories_to_review: [{ id: 2, name: 'Cat' }] }
      esm_to_msp = instance_double(AccountMode::EsmToMsp)
      expect(AccountMode::EsmToMsp).to receive(:new).with(@account).and_return(esm_to_msp); expect(esm_to_msp).to receive(:precheck).and_return(payload)
      expect(controller).to receive(:render).with(json: { success: true }.merge(payload), status: :ok)
      controller.send(:mode_switch_details)
    end
  end
  describe 'POST #enable_msp_plugin ESM / precheck' do
    before do
      allow(@account).to receive(:features_included?).and_wrap_original do |method, *args|
        (args[0] == :msp_plugin) ? false : method.call(*args)
      end
    end
    it 'returns render_account_mode_switch_failed with esm nil when precheck invalid and params[:esm] is absent' do
      allow(controller).to receive(:current_account).and_return(@account); allow(controller).to receive(:params).and_return(ActionController::Parameters.new({}))
      allow(@account).to receive(:multiple_portals_feature_enabled?).and_return(true); allow(@account).to receive(:portals).and_return(double(count: 2))
      precheck = { applicable: true, valid: false, portals_to_review: [{ id: 1, name: 'P' }], solution_categories_to_review: [{ id: 2, name: 'C' }] }
      esm_to_msp = instance_double(AccountMode::EsmToMsp)
      expect(AccountMode::EsmToMsp).to receive(:new).with(@account).and_return(esm_to_msp); expect(esm_to_msp).to receive(:precheck).and_return(precheck)
      expect(@account).not_to receive(:add_feature)
      expect(controller).to receive(:render_account_mode_switch_failed).with(esm: nil, precheck: precheck, error_message: 'account_settings.msp_enable_error')
      controller.send(:enable_msp_plugin)
    end
    it 'returns render_account_mode_switch_failed with esm: true when precheck invalid and params[:esm] is true' do
      allow(controller).to receive(:current_account).and_return(@account); allow(controller).to receive(:params).and_return(ActionController::Parameters.new(esm: 'true'))
      allow(@account).to receive(:multiple_portals_feature_enabled?).and_return(true); allow(@account).to receive(:portals).and_return(double(count: 2))
      precheck = { applicable: true, valid: false, portals_to_review: [{ id: 1, name: 'P' }], solution_categories_to_review: [{ id: 2, name: 'C' }] }
      esm_to_msp = instance_double(AccountMode::EsmToMsp)
      expect(AccountMode::EsmToMsp).to receive(:new).with(@account).and_return(esm_to_msp); expect(esm_to_msp).to receive(:precheck).and_return(precheck)
      expect(@account).not_to receive(:add_feature)
      expect(controller).to receive(:render_account_mode_switch_failed).with(esm: true, precheck: precheck, error_message: 'account_settings.msp_enable_error')
      controller.send(:enable_msp_plugin)
    end
    it 'calls AccountMode::EsmToMsp#call when esm and multiple_portals_feature_enabled' do
      allow(controller).to receive(:current_account).and_return(@account); allow(controller).to receive(:params).and_return(ActionController::Parameters.new(esm: 'true')); allow(I18n).to receive(:t).and_call_original
      precheck_service = instance_double(AccountMode::EsmToMsp); call_service = instance_double(AccountMode::EsmToMsp)
      allow(AccountMode::EsmToMsp).to receive(:new).with(@account).and_return(precheck_service, call_service)
      allow(precheck_service).to receive(:precheck).and_return(applicable: false, valid: true, portals_to_review: [], solution_categories_to_review: [])
      expect(call_service).to receive(:call)
      allow(@account).to receive(:add_feature).with(:msp_plugin).and_return(true); allow(@account).to receive(:multiple_portals_feature_enabled?).and_return(true); allow(@account).to receive(:portals).and_return(double(count: 2))
      allow(@account).to receive(:freshid_v2_key_exists?).and_return(false); allow(@account).to receive(:process_msp_to_freshid_v2_migration)
      allow(controller).to receive(:convert_to_single_workspace_mode); allow(controller).to receive(:enable_acl_pro_features); allow(controller).to receive(:handle_journeys_feature); allow(controller).to receive(:render)
      controller.send(:enable_msp_plugin)
    end
    it 'does not call AccountMode::EsmToMsp#call when esm is not true even if multiple_portals_feature_enabled' do
      allow(controller).to receive(:current_account).and_return(@account); allow(controller).to receive(:params).and_return(ActionController::Parameters.new({})); allow(I18n).to receive(:t).and_call_original
      esm_to_msp = instance_double(AccountMode::EsmToMsp)
      allow(AccountMode::EsmToMsp).to receive(:new).with(@account).and_return(esm_to_msp)
      allow(esm_to_msp).to receive(:precheck).and_return(applicable: false, valid: true, portals_to_review: [], solution_categories_to_review: [])
      expect(esm_to_msp).not_to receive(:call)
      allow(@account).to receive(:add_feature).with(:msp_plugin).and_return(true); allow(@account).to receive(:multiple_portals_feature_enabled?).and_return(true); allow(@account).to receive(:portals).and_return(double(count: 2))
      allow(@account).to receive(:freshid_v2_key_exists?).and_return(false); allow(@account).to receive(:process_msp_to_freshid_v2_migration)
      allow(controller).to receive(:convert_to_single_workspace_mode); allow(controller).to receive(:enable_acl_pro_features); allow(controller).to receive(:handle_journeys_feature)
      allow(controller).to receive(:account_url).and_return('/account'); allow(controller).to receive(:redirect_to)
      controller.send(:enable_msp_plugin)
    end
    it 'does not invoke EsmToMsp#call when multiple_portals_feature_enabled is false' do
      allow(controller).to receive(:current_account).and_return(@account); allow(controller).to receive(:params).and_return(ActionController::Parameters.new(esm: 'true')); allow(I18n).to receive(:t).and_call_original
      service = AccountMode::EsmToMsp.new(@account)
      allow(AccountMode::EsmToMsp).to receive(:new).with(@account).and_return(service)
      allow(@account).to receive(:add_feature).with(:msp_plugin).and_return(true); allow(@account).to receive(:multiple_portals_feature_enabled?).and_return(false); allow(@account).to receive(:portals).and_return(double(count: 2))
      allow(@account).to receive(:freshid_v2_key_exists?).and_return(false); allow(@account).to receive(:process_msp_to_freshid_v2_migration)
      allow(controller).to receive(:convert_to_single_workspace_mode); allow(controller).to receive(:enable_acl_pro_features); allow(controller).to receive(:handle_journeys_feature); allow(controller).to receive(:render)
      expect(service).not_to receive(:call)
      controller.send(:enable_msp_plugin)
    end
  end
  describe 'POST #disable_msp_plugin when MSP→ITSM portal count blocks' do
    before { allow(@account).to receive(:multiple_portals_feature_enabled?).and_return(true) }
    context 'when params[:esm] is true' do
      it 'renders 422 JSON with portal count error message' do
        allow(controller).to receive(:current_account).and_return(@account); allow(controller).to receive(:params).and_return(ActionController::Parameters.new(esm: 'true'))
        count = Workspace::MSP_TO_ITSM_PORTAL_HARD_MAX + 1
        portal_count_result = { allowed: false, count: count, max: Workspace::MSP_TO_ITSM_PORTAL_HARD_MAX }
        msp_to_esm = instance_double(AccountMode::MspToEsm)
        expect(AccountMode::MspToEsm).to receive(:new).with(@account).and_return(msp_to_esm); expect(msp_to_esm).to receive(:precheck).and_return(portal_count_result)
        expect(I18n).to receive(:t).with('account_settings.msp_to_itsm_too_many_portals', **portal_count_result).and_return('too many portals')
        expect(controller).to receive(:render).with(json: { errors: [{ message: 'too many portals' }] }, status: :unprocessable_entity)
        controller.send(:disable_msp_plugin)
      end
    end
    context 'when portal count blocks and params[:esm] is not true (else branch)' do
      before do
        msp_to_esm = instance_double(AccountMode::MspToEsm)
        allow(AccountMode::MspToEsm).to receive(:new).with(@account).and_return(msp_to_esm)
        allow(msp_to_esm).to receive(:precheck).and_return(allowed: false, count: Workspace::MSP_TO_ITSM_PORTAL_HARD_MAX + 1, max: Workspace::MSP_TO_ITSM_PORTAL_HARD_MAX)
      end
      it 'sets flash[:error] and redirects to account_url' do
        allow(controller).to receive(:params).and_return(ActionController::Parameters.new({})); allow(controller).to receive(:current_account).and_return(@account); allow(controller).to receive(:account_url).and_return('/account')
        expect(I18n).to receive(:t).with('account_settings.msp_to_itsm_too_many_portals', hash_including(allowed: false, count: Workspace::MSP_TO_ITSM_PORTAL_HARD_MAX + 1, max: Workspace::MSP_TO_ITSM_PORTAL_HARD_MAX)).and_return('too many portals')
        expect(controller).to receive(:redirect_to).with('/account')
        controller.disable_msp_plugin
        expect(flash[:error]).to eq('too many portals')
      end
    end
    context 'when portal count allows disable' do
      it 'calls disable_msp and renders JSON success when esm is true' do
        allow(controller).to receive(:current_account).and_return(@account); allow(controller).to receive(:params).and_return(ActionController::Parameters.new(esm: 'true'))
        msp_to_esm = instance_double(AccountMode::MspToEsm)
        allow(AccountMode::MspToEsm).to receive(:new).with(@account).and_return(msp_to_esm)
        allow(msp_to_esm).to receive(:precheck).and_return(allowed: true, count: 2, max: Workspace::MSP_TO_ITSM_PORTAL_HARD_MAX)
        expect(@account).to receive(:disable_msp); allow(@account).to receive(:restricted_groups_in_secondary_workspaces?).and_return(true); allow(controller).to receive(:handle_journeys_feature)
        allow(I18n).to receive(:t).and_wrap_original do |method, *args|
          args.first.to_s.include?('msp_disable') ? 'disabled' : method.call(*args)
        end
        expect(controller).to receive(:render).with(json: { success: true })
        controller.send(:disable_msp_plugin)
      end
      it 'calls disable_msp and redirects to account when esm is not true' do
        allow(controller).to receive(:current_account).and_return(@account); allow(controller).to receive(:params).and_return(ActionController::Parameters.new({}))
        msp_to_esm = instance_double(AccountMode::MspToEsm)
        allow(AccountMode::MspToEsm).to receive(:new).with(@account).and_return(msp_to_esm)
        allow(msp_to_esm).to receive(:precheck).and_return(allowed: true, count: 2, max: Workspace::MSP_TO_ITSM_PORTAL_HARD_MAX)
        expect(@account).to receive(:disable_msp); allow(@account).to receive(:restricted_groups_in_secondary_workspaces?).and_return(true); allow(controller).to receive(:handle_journeys_feature)
        allow(I18n).to receive(:t).and_wrap_original do |method, *args|
          args.first.to_s.include?('msp_disable') ? 'disabled' : method.call(*args)
        end
        allow(controller).to receive(:account_url).and_return('/account'); expect(controller).to receive(:redirect_to).with('/account')
        controller.send(:disable_msp_plugin)
      end
    end
  end
  describe 'POST #enable_msp_plugin branch coverage (via #send)' do
    before do
      allow(controller).to receive(:current_account).and_return(@account)
      allow(@account).to receive(:features_included?).and_wrap_original do |method, *args|
        (args[0] == :msp_plugin) ? false : method.call(*args)
      end
    end
    def stub_enable_success_path!(controller)
      allow(@account).to receive(:freshid_v2_key_exists?).and_return(false); allow(@account).to receive(:process_msp_to_freshid_v2_migration); allow(@account).to receive(:freshid_phase3_enabled?).and_return(true)
      allow(controller).to receive(:convert_to_single_workspace_mode); allow(controller).to receive(:enable_acl_pro_features); allow(controller).to receive(:handle_journeys_feature)
    end
    it 'skips precheck when multi-portal but only one portal; still runs EsmToMsp#call when esm' do
      allow(controller).to receive(:params).and_return(ActionController::Parameters.new(esm: 'true')); allow(@account).to receive(:multiple_portals_feature_enabled?).and_return(true); allow(@account).to receive(:portals).and_return(double(count: 1))
      allow(@account).to receive(:add_feature).with(:msp_plugin).and_return(true)
      stub_enable_success_path!(controller)
      svc = instance_double(AccountMode::EsmToMsp)
      expect(AccountMode::EsmToMsp).to receive(:new).with(@account).and_return(svc); expect(svc).to receive(:call)
      allow(controller).to receive(:render)
      controller.send(:enable_msp_plugin)
    end
    it 'sets flash to esm_msp_enable when not multiportal and esm param after add_feature' do
      allow(controller).to receive(:params).and_return(ActionController::Parameters.new(esm: 'true')); allow(@account).to receive(:multiple_portals_feature_enabled?).and_return(false); allow(@account).to receive(:portals).and_return(double(count: 1))
      allow(@account).to receive(:add_feature).with(:msp_plugin).and_return(true)
      stub_enable_success_path!(controller); allow(controller).to receive(:render)
      controller.send(:enable_msp_plugin)
      expect(flash[:notice]).to eq(I18n.t('account_settings.esm_msp_enable'))
    end
    it 'sets flash to msp_enable when not multiportal and no esm param after add_feature' do
      allow(controller).to receive(:params).and_return(ActionController::Parameters.new({})); allow(@account).to receive(:multiple_portals_feature_enabled?).and_return(false); allow(@account).to receive(:portals).and_return(double(count: 1))
      allow(@account).to receive(:add_feature).with(:msp_plugin).and_return(true)
      stub_enable_success_path!(controller); allow(controller).to receive(:account_url).and_return('/account'); allow(controller).to receive(:redirect_to)
      controller.send(:enable_msp_plugin)
      expect(flash[:notice]).to eq(I18n.t('account_settings.msp_enable'))
    end
    it 'does not set flash notice when esm_multiple_portals_itsm after add_feature' do
      allow(controller).to receive(:params).and_return(ActionController::Parameters.new(esm: 'true')); allow(@account).to receive(:multiple_portals_feature_enabled?).and_return(false); allow(@account).to receive(:portals).and_return(double(count: 1))
      allow(@account).to receive(:add_feature).with(:msp_plugin).and_return(true)
      allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(true)
      stub_enable_success_path!(controller); allow(controller).to receive(:render)
      controller.send(:enable_msp_plugin)
      expect(flash[:notice]).to be_nil
    end
    it 'returns JSON success when add_feature fails and esm is true' do
      allow(controller).to receive(:params).and_return(ActionController::Parameters.new(esm: 'true')); allow(@account).to receive(:multiple_portals_feature_enabled?).and_return(false); allow(@account).to receive(:portals).and_return(double(count: 1))
      allow(@account).to receive(:add_feature).with(:msp_plugin).and_return(false)
      expect(controller).to receive(:render).with(json: { success: true })
      controller.send(:enable_msp_plugin)
    end
    it 'flashes msp_enable_error when add_feature fails and esm is not true' do
      allow(controller).to receive(:params).and_return(ActionController::Parameters.new({})); allow(@account).to receive(:multiple_portals_feature_enabled?).and_return(false); allow(@account).to receive(:portals).and_return(double(count: 1))
      allow(@account).to receive(:add_feature).with(:msp_plugin).and_return(false); allow(controller).to receive(:account_url).and_return('/account'); allow(controller).to receive(:redirect_to)
      controller.send(:enable_msp_plugin)
      expect(flash[:notice]).to eq(I18n.t('account_settings.msp_enable_error'))
    end
    it 'returns JSON success false when msp_plugin already present and esm' do
      allow(controller).to receive(:params).and_return(ActionController::Parameters.new(esm: 'true'))
      allow(@account).to receive(:features_included?).and_wrap_original do |method, *args|
        (args[0] == :msp_plugin) ? true : method.call(*args)
      end
      expect(controller).to receive(:render).with(json: { success: false })
      controller.send(:enable_msp_plugin)
    end
    it 'flashes msp_already_present when msp_plugin already and esm is not true' do
      allow(controller).to receive(:params).and_return(ActionController::Parameters.new({}))
      allow(@account).to receive(:features_included?).and_wrap_original do |method, *args|
        (args[0] == :msp_plugin) ? true : method.call(*args)
      end
      allow(controller).to receive(:account_url).and_return('/account'); allow(controller).to receive(:redirect_to)
      controller.send(:enable_msp_plugin)
      expect(flash[:notice]).to eq(I18n.t('account_settings.msp_already_present'))
    end
  end
  describe 'POST #disable_msp_plugin i18n branches (via #send)' do
    before { allow(controller).to receive(:current_account).and_return(@account) }
    it 'uses esm_msp_disable when not multiportal and esm param' do
      allow(controller).to receive(:params).and_return(ActionController::Parameters.new(esm: 'true')); allow(@account).to receive(:multiple_portals_feature_enabled?).and_return(false)
      expect(@account).to receive(:disable_msp); allow(@account).to receive(:restricted_groups_in_secondary_workspaces?).and_return(true); allow(controller).to receive(:handle_journeys_feature)
      expect(controller).to receive(:render).with(json: { success: true })
      controller.send(:disable_msp_plugin)
      expect(flash[:notice]).to eq(I18n.t('account_settings.esm_msp_disable'))
    end
    it 'uses msp_disable when not multiportal and no esm param' do
      allow(controller).to receive(:params).and_return(ActionController::Parameters.new({})); allow(@account).to receive(:multiple_portals_feature_enabled?).and_return(false)
      expect(@account).to receive(:disable_msp); allow(@account).to receive(:restricted_groups_in_secondary_workspaces?).and_return(true); allow(controller).to receive(:handle_journeys_feature)
      allow(controller).to receive(:account_url).and_return('/account'); allow(controller).to receive(:redirect_to)
      controller.send(:disable_msp_plugin)
      expect(flash[:notice]).to eq(I18n.t('account_settings.msp_disable'))
    end
    it 'does not set flash notice when esm_multiple_portals_itsm after disable_msp' do
      allow(controller).to receive(:params).and_return(ActionController::Parameters.new(esm: 'true')); allow(@account).to receive(:multiple_portals_feature_enabled?).and_return(false)
      expect(@account).to receive(:disable_msp); allow(@account).to receive(:restricted_groups_in_secondary_workspaces?).and_return(true)
      allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(true); allow(controller).to receive(:handle_journeys_feature)
      expect(controller).to receive(:render).with(json: { success: true })
      controller.send(:disable_msp_plugin)
      expect(flash[:notice]).to be_nil
    end
  end
end
