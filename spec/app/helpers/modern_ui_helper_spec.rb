# frozen_string_literal: true
require 'rails_helper'
require Rails.root.join('components/intelligent_assignment/spec/helper/intelligent_assignment/policy_helper')

RSpec.describe ModernUiHelper, type: :helper do
  include IntelligentAssignment::PolicyHelper
  include(::WorkspacesHelper)
  before do
    # Set up user, portal, etc.
    user = add_test_agent(@account)
    user.make_current
    allow(helper).to receive(:current_account).and_return(@account)
    allow(helper).to receive(:current_portal).and_return(@account.main_portal)
    allow(helper).to receive(:current_user).and_return(user)
  end

  describe '#bootstrap_account' do
    context 'account' do
      it 'with itsm mode, should return itsm' do
        # Call bootstrap_account
        account = helper.bootstrap_account
        # Expect that the account hash contains the correct mode
        expect(account[:bootstrap][:mode]).to eq('itsm')
      end
    end

    context 'account' do
      it 'with msp mode, should return msp' do
        @account.update(mode: 'msp')
        # Call bootstrap_account
        account = helper.bootstrap_account
        # Expect that the account hash contains the correct mode
        expect(account[:bootstrap][:mode]).to eq('msp')
      end
    end

    context 'marketplace global_data logged_in' do
      it 'includes iana_time_zone and theme_preference inside the nested user hash' do
        user = helper.current_user
        allow(user).to receive(:iana_time_zone).and_return('Asia/Kolkata')
        allow(user).to receive(:theme_preference).and_return('dark')

        logged_in = helper.bootstrap_account[:bootstrap][:marketplace][:global_data][:logged_in]
        expect(logged_in[:agent]['user']).to include(
          'iana_time_zone' => 'Asia/Kolkata',
          'theme_preference' => 'dark'
        )
      end

      it 'returns nil when current_user has no agent record' do
        allow(helper.current_user).to receive(:agent).and_return(nil)
        result = helper.send(:marketplace_logged_in_payload)
        expect(result).to be_nil
      end

      it 'returns agent payload without merging iana_time_zone and theme_preference when user key is not a Hash' do
        allow(helper.current_user).to receive(:as_json).and_return(
          helper.current_user.attributes.except('account_id')
        )
        result = helper.send(:marketplace_logged_in_payload)
        expect(result).to be_a(Hash)
        expect(result[:agent]['user']).to be_nil
      end
    end

    context 'marketplace auth token' do
      context 'when account is in MSP mode', account_mode: :msp do
        it 'should contain sku information in the auth token as msp' do
          # Call bootstrap_account
          account = helper.bootstrap_account
          # Expect that the account hash contains the correct sku information
          auth_token_decoded = JWT.decode(account[:bootstrap][:marketplace][:auth_token], MarketplaceConfig::MKP_API_SECRET, true, algorithm: 'HS256').first
          expect(auth_token_decoded).to include('sku' => 'freshservice_msp')
        end

        it 'should contain sku information in the auth token as msp when d42 is enabled' do
          allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(true)
          account = helper.bootstrap_account
          auth_token_decoded = JWT.decode(account[:bootstrap][:marketplace][:auth_token], MarketplaceConfig::MKP_API_SECRET, true, algorithm: 'HS256').first
          expect(auth_token_decoded).to include('sku' => 'freshservice_msp')
          expect(auth_token_decoded.with_indifferent_access).to include(sku: 'freshservice_msp')
        end
      end

      context 'when account is in ITSM mode' do
        it 'should contain sku information in the auth token as itsm' do
          # Call bootstrap_account
          account = helper.bootstrap_account
          # Expect that the account hash contains the correct sku information
          auth_token_decoded = JWT.decode(account[:bootstrap][:marketplace][:auth_token], MarketplaceConfig::MKP_API_SECRET, true, algorithm: 'HS256').first
          expect(auth_token_decoded).to include('sku' => 'freshservice_itsm')
        end
        it 'should contain sku information in the auth token as itsm_d42 when d42 is enabled' do
          allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(true)
          account = helper.bootstrap_account
          auth_token_decoded = JWT.decode(account[:bootstrap][:marketplace][:auth_token], MarketplaceConfig::MKP_API_SECRET, true, algorithm: 'HS256').first
          expect(auth_token_decoded).to include('sku' => 'freshservice_itsm_d42')
          expect(auth_token_decoded.with_indifferent_access).to include(sku: 'freshservice_itsm_d42')
        end
      end
    end

    context 'freddy_skillset_enabled' do
      it 'includes freddy_skillset_enabled from FreddyConfigs when skillset is enabled' do
        allow(FreddyConfigs).to receive(:skillset_config_enabled?).and_return(true)
        account = helper.bootstrap_account
        expect(account[:bootstrap][:freddy_configs][:freddy_skillset_enabled]).to be true
      end

      it 'includes freddy_skillset_enabled as false when skillset is disabled' do
        allow(FreddyConfigs).to receive(:skillset_config_enabled?).and_return(false)
        account = helper.bootstrap_account
        expect(account[:bootstrap][:freddy_configs][:freddy_skillset_enabled]).to be false
      end
    end

    context 'ai_agent_deployed_channels' do
      it 'includes chat_ai_agent_deployed_channels as a top-level bootstrap section' do
        deployed_channels = { slack: true, msteams: false, gchat: false, support_portal: true }
        allow(@account).to receive(:chat_ai_agent_deployed_channels).and_return(deployed_channels)
        account = helper.bootstrap_account
        expect(account[:bootstrap][:ai_agent_deployed_channels]).to eq(deployed_channels)
      end
    end

    context 'freddy_insights_popup' do
      context 'when FREDDY_INSIGHT_POPUP Redis flag is enabled' do
        it 'appends freddy_insights_popup details' do
          BaseRedis.set_key(Itil::RedisKeys::FREDDY_INSIGHT_POPUP % {region: PodConfig['CURRENT_POD']}, true)
          account = helper.bootstrap_account
          expect(account[:bootstrap][:freddy_configs].keys).to include(:insights_admin_access)
          BaseRedis.set_key(Itil::RedisKeys::FREDDY_INSIGHT_POPUP % {region: PodConfig['CURRENT_POD']}, false)
        end
      end

      context 'when FREDDY_INSIGHT_POPUP Redis flag is disabled' do
        it 'does not append freddy_insights_popup details' do
          BaseRedis.set_key(Itil::RedisKeys::FREDDY_INSIGHT_POPUP % {region: PodConfig['CURRENT_POD']}, nil)
          account = helper.bootstrap_account
          expect(account[:bootstrap][:freddy_configs][:insights_admin_access]).to eq(nil)
        end
      end
    end

    context 'assignment_policy_enabled_workspaces' do
      it 'should return list of workspaces that have active assignment policy' do
        Workspace.create(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:it], state: Workspace::WORKSPACE_STATE[:active], display_id: 3, primary: true)
        create_assignment_policy(assignment_policy_parameter(workspace_id: 2, active: true, module_type: 'ticket'))
        create_assignment_policy(assignment_policy_parameter(workspace_id: 3, active: true, module_type: 'ticket'))
        account = helper.bootstrap_account
        expect(account[:bootstrap][:assignment_policy_enabled_workspaces]).to eq([2, 3])
      end

      it 'should return list of active workspaces that have active assignment policy' do
        Workspace.create(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:it], state: Workspace::WORKSPACE_STATE[:archived], display_id: 4, primary: true)
        create_assignment_policy(assignment_policy_parameter(workspace_id: 2, active: true, module_type: 'ticket'))
        create_assignment_policy(assignment_policy_parameter(workspace_id: 4, active: true, module_type: 'ticket'))
        account = helper.bootstrap_account
        expect(account[:bootstrap][:assignment_policy_enabled_workspaces]).to eq([2])
      end

      it 'should return empty list of workspaces that have active assignment policy' do
        @account.assignment_policies.destroy
        create_assignment_policy(assignment_policy_parameter(workspace_id: 2, active: false, module_type: 'ticket'))
        account = helper.bootstrap_account
        expect(account[:bootstrap][:assignment_policy_enabled_workspaces]).to eq([])
      end
    end
  end

  describe '#bootstrap_account installed_apps' do
    context 'when service_bot_gchat app is installed' do
      it 'includes service_bot_gchat configs in installed_apps' do
        gchat_configs = { 'virtual_agent' => true, 'notifications' => { 'ticket_reply' => true } }
        gchat_app = double('InstalledApp', configs: gchat_configs)
        installed_apps_cache = { service_bot_gchat: gchat_app }
        allow(helper.current_account).to receive(:installed_apps_from_cache).and_return(installed_apps_cache)

        account = helper.bootstrap_account
        expect(account[:bootstrap][:installed_apps][:service_bot_gchat]).to eq(gchat_configs)
      end
    end
  end

  describe '#vue_full_page?' do
    context 'when path matches a pattern in URL_PATH_CHECKER_FOR_FULL_PAGE' do
      let(:matcher) { double('Regexp', match?: true) }

      before do
        allow(Vue::Constants::URL_PATH_CHECKER_FOR_FULL_PAGE).to receive(:any?).and_yield(matcher)
      end

      it 'returns true' do
        expect(helper.vue_full_page?('/some/vue/path')).to be true
      end
    end

    context 'when path does not match any pattern in URL_PATH_CHECKER_FOR_FULL_PAGE' do
      before do
        allow(Vue::Constants::URL_PATH_CHECKER_FOR_FULL_PAGE).to receive(:any?).and_return(false)
      end

      it 'returns false' do
        expect(helper.vue_full_page?('/non/vue/path')).to be false
      end
    end
  end

  describe '#bootstrap_user' do
    context 'agent locale verification' do
      it 'should return updated locale when current user locale changes' do
        allow(helper).to receive(:is_assumed_user?).and_return(false)
        current_user.language = 'en'
        current_user.save(validate: false)
        user_data = helper.bootstrap_user
        expect(user_data[:agent][:language]).to eq('en')
        expect(user_data[:agent][:locale]).to eq('en')
        current_user.language = 'pt-BR'
        current_user.save(validate: false)
        updated_user_data = helper.bootstrap_user
        expect(updated_user_data[:agent][:language]).to eq('pt-br')  # language field is downcased
        expect(updated_user_data[:agent][:locale]).to eq('pt-BR')    # locale field maintains case
      end

      it 'should return reporting_manager as false if user is not reporting manager' do
        allow(helper).to receive(:is_assumed_user?).and_return(false)
        user_data = helper.bootstrap_user
        expect(user_data[:agent][:is_reporting_manager]).to eq(false)
      end

      it 'should return reporting_manager as true if user is reporting manager' do
        allow_any_instance_of(User).to receive(:is_reporting_manager?).and_return(true)
        allow(helper).to receive(:is_assumed_user?).and_return(false)
        allow(helper).to receive(:timesheet_approval_enabled?).and_return(true)
        user_data = helper.bootstrap_user
        expect(user_data[:agent][:is_reporting_manager]).to eq(true)
      end

      it 'should return signup_user as false if the agent is not signup user' do
        allow(helper).to receive(:is_assumed_user?).and_return(false)
        user_data = helper.bootstrap_user
        expect(user_data[:agent][:is_signup_user]).to eq(false)
      end

      it 'should return signup_user as true if the agent is signup user' do
        allow_any_instance_of(Account).to receive(:admin_email).and_return(current_user.email)
        allow(helper).to receive(:is_assumed_user?).and_return(false)
        user_data = helper.bootstrap_user
        expect(user_data[:agent][:is_signup_user]).to eq(true)
      end

      it 'should return signup_user as false if the admin_email is nil' do
        allow_any_instance_of(Account).to receive(:admin_email).and_return(nil)
        allow(helper).to receive(:is_assumed_user?).and_return(false)
        user_data = helper.bootstrap_user
        expect(user_data[:agent][:is_signup_user]).to eq(false)
      end
    end
  end
end
