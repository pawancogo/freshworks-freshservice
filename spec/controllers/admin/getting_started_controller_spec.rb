# frozen_string_literal: true
require 'spec_helper'

describe Admin::GettingStartedController do
  include AttachmentHelper
  include Admin::GettingStartedHelper
  include EmailConfigsHelper
  include ApplicationHelper
  include(WorkspaceTestHelper)

  setup :activate_authlogic

  describe 'getting started controller test' do
    before(:each) do
      login_admin
      stub_attachment_virus_check
      Config.destroy_nuo_progress!
      Config.clear_cache_for(:nuo_progress)
      allow_any_instance_of(Admin::GettingStartedController).to receive(:primary_workspace?).and_return(false)
      @account.reload
    end

    it 'should display getting_started page' do
      get :index
      response.body.should =~ /#{SpecConstants::WELCOME_MSG}/
      expect(response).to be_successful
    end

    it 'should load ws onboarding modal' do
      allow_any_instance_of(Admin::GettingStartedController).to receive(:primary_workspace?).and_return(true)
      get :load_ws_onboarding_modal
      response.should render_template(partial: 'itil/getting_started/enhanced_v5/_ws_onboarding')
    end

    it 'should load ws onboarding modal - Workspace Guide' do
      allow_any_instance_of(Admin::GettingStartedController).to receive(:primary_workspace?).and_return(true)
      get :load_ws_onboarding_modal
      response.should render_template(partial: 'itil/getting_started/enhanced_v5/_ws_onboarding')
    end

    it 'should render ticket_form_manager template' do
      get :onboarding_template, params: { element: 'ticket_form_manager' }
      response.should render_template(partial: 'itil/getting_started/_ticket_form_manager')
    end

    it 'should render automate_workflow template' do
      get :onboarding_template, params: { element: 'automate_workflow' }
      response.should render_template(partial: 'itil/getting_started/_automate_workflow')
    end

    it 'should render publish_workspace template' do
      get :onboarding_template, params: { element: 'publish_workspace' }
      response.should render_template(partial: 'itil/getting_started/_publish_workspace')
    end

    it 'should render publish workspace v2 template' do
      get :onboarding_template, params: { element: 'publish_workspace_v2' }
      response.should render_template(partial: 'itil/getting_started/_publish_workspace_v2')
    end

    it 'should render ws_service_catalog template' do
      get :onboarding_template, params: { element: 'ws_service_catalog' }
      response.should render_template(partial: 'itil/getting_started/_ws_service_catalog')
    end

    it 'should render knowledge_base template' do
      get :onboarding_template, params: { element: 'knowledge_base' }
      response.should render_template(partial: 'itil/getting_started/_knowledge_base')
    end

    it 'should render ws_create_workspace template' do
      get :onboarding_template, params: { element: 'create_workspace' }
      response.should render_template(partial: 'itil/getting_started/_create_workspace')
    end

    it 'should render ws_setup_email template' do
      get :onboarding_template, params: { element: 'ws_setup_email' }
      response.should render_template(partial: 'itil/getting_started/_ws_setup_email')
    end

    it 'should raise error when an invalid element params is passed to onboarding_template' do
      expect { get :onboarding_template, params: { element: Faker::Lorem.characters(number: 5) } }.to raise_error(ActionView::MissingTemplate)
    end

    it 'should render invite_team template' do
      get :onboarding_template, params: { element: 'invite_team' }
      response.should render_template(partial: 'itil/getting_started/_invite_team')
    end

    it 'should return oauth setup email template - Workspace Guide' do
      allow_any_instance_of(Admin::GettingStartedController).to receive(:secondary_workspace?).and_return(true)
      get :onboarding_progress, params: { request_for: 'oauth_setup_email_template' }
      response.should render_template(partial: 'itil/getting_started/_ws_setup_email')
    end

    it 'should process #onboarding_progress?request_for=template request' do
      allow_any_instance_of(Admin::GettingStartedHelper).to receive(:primary_workspace?).and_return(false)
      get :onboarding_progress, params: { request_for: 'template' }
      response.should render_template(partial: 'itil/getting_started/_ws_setup_email')
    end

    it 'should process #onboarding_progress?request_for=score - Workspace Guide' do
      allow_any_instance_of(Admin::GettingStartedController).to receive(:secondary_workspace?).and_return(true)
      Config.destroy_onboarding_progress_ws!
      post :save_progress, params: { completed_item: 'ws_setup_email', item_value: 'it@helpdesk.com' }
      expect(response.status).to eq(200)
      get :onboarding_progress
      expect(response).to be_successful
      expected_output = { 'onboarding_data' => { 'ws_setup_email' => 'it@helpdesk.com' }, 'total' => ws_setup_items.keys.length, 'completed' => 1,
                          'completed_text' => I18n.t('user_onboarding.getting_started.progress', completed: 1, total: ws_setup_items.keys.length)
      }
      expect(JSON.parse(@response.body)).to eq(expected_output)
    end

    it 'should process #onboarding_progress?request_for=score - Workspace Guide when workspace preview is enabled' do
      allow_any_instance_of(Admin::GettingStartedController).to receive(:secondary_workspace?).and_return(true)
      allow_any_instance_of(Admin::GettingStartedHelper).to receive(:workspace_onboarding_guide_v2?).and_return(true)
      Config.destroy_onboarding_progress_ws!
      post :save_progress, params: { completed_item: 'ws_setup_email', item_value: 'it@helpdesk.com' }
      expect(response.status).to eq(200)
      get :onboarding_progress
      expect(response).to be_successful
      expected_output = { 'onboarding_data' => { 'ws_setup_email' => 'it@helpdesk.com' }, 'total' => ws_setup_items.keys.length, 'completed' => 1,
                          'completed_text' => I18n.t('user_onboarding.getting_started.progress', completed: 1, total: ws_setup_items.keys.length)
      }
      expect(JSON.parse(@response.body)).to eq(expected_output)
    end

    it 'should fetch next incomplete step from #onboarding_progress for request_for template' do
      allow_any_instance_of(Admin::GettingStartedController).to receive(:secondary_workspace?).and_return(true)
      allow_any_instance_of(Admin::GettingStartedHelper).to receive(:primary_workspace?).and_return(false)
      Config.destroy_onboarding_progress_ws!
      post :save_progress, params: { completed_item: 'ws_setup_email', item_value: 'it@helpdesk.com' }
      expect(response.status).to eq(200)
      get :onboarding_progress, params: { request_for: 'template' }
      expect(response).to be_successful
    end

    it 'should fetch #progress with show_progress_banner? true' do
      allow_any_instance_of(Admin::GettingStartedController).to receive(:secondary_workspace?).and_return(true)
      allow_any_instance_of(Workspace).to receive(:draft?).and_return(true)
      allow(self).to receive(:percent_completed).and_return(20)
      Config.destroy_onboarding_progress_ws!
      post :save_progress, params: { completed_item: 'ws_service_catalog' }
      expect(response.status).to eq(200)
      get :progress
      expect(response.status).to eq(200)
      expect(JSON.parse(response.body)['basic_setup']['ws_service_catalog']).to eq(true)
    end

    it 'should not #save_progress with invalid completed_item step name' do
      post :save_progress, params: { completed_item: Faker::Lorem.characters(number: 12) }
      expect(response.status).to eq(400)
    end

    it 'should #save_progress for ws service catalog - Workspace Guide' do
      ws = @account.workspaces.create({ name: Faker::Lorem.characters(number: 12), account_id: @account.id, state: Workspace::WORKSPACE_STATE[:draft], template_type: Workspace::TEMPLATE_TYPE[:hr] }).make_current
      post :save_progress, params: { completed_item: 'ws_service_catalog', workspace_id: ws.display_id }
      expect(response).to be_successful
      expect(Config.onboarding_progress_ws_config(ws)[:ws_service_catalog]).to eq(true)
    end

    it 'should #save_progress for active account - Workspace Guide' do
      ws = @account.workspaces.create({ name: Faker::Lorem.characters(number: 12), account_id: @account.id, state: Workspace::WORKSPACE_STATE[:draft], template_type: Workspace::TEMPLATE_TYPE[:hr] }).make_current
      allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
      post :save_progress, params: { completed_item: 'ws_setup_email', item_value: 'it@helpdesk.com', workspace_id: ws.display_id }
      expect(response).to be_successful
      expect(Config.onboarding_progress_ws_config(ws)[:ws_setup_email]).to eq('it@helpdesk.com')
    end

    it 'should render ws_setup_email template for secondary_workspace - Workspace Guide' do
      workspace = @account.workspaces.create({ name: Faker::Lorem.characters(number: 12), account_id: @account.id, state: Workspace::WORKSPACE_STATE[:draft], template_type: Workspace::TEMPLATE_TYPE[:hr] })
      create_email_config({ workspace_id: workspace.display_id })
      Config.destroy_onboarding_progress_ws!
      get :onboarding_template, params: { element: 'ws_setup_email', workspace_id: workspace.display_id }
      response.should render_template(partial: 'itil/getting_started/_ws_setup_email')
    end

    it 'should render ws_setup_email configured_email template for secondary_workspace - Workspace Guide' do
      workspace = @account.workspaces.create({ name: Faker::Lorem.characters(number: 12), account_id: @account.id, state: Workspace::WORKSPACE_STATE[:draft], template_type: Workspace::TEMPLATE_TYPE[:hr] })
      test_email_config = create_email_config({ workspace_id: workspace.display_id })
      post :save_progress, params: { completed_item: 'ws_setup_email', item_value: test_email_config.reply_email, workspace_id: workspace.display_id }
      expect(response.status).to eq(200)
      get :onboarding_template, params: { element: 'ws_setup_email', workspace_id: workspace.display_id }
      response.should render_template(partial: 'itil/getting_started/_ws_setup_email')
    end

    it 'should return the current workspace from cookies' do
      allow(Workspace).to receive(:current).and_return(nil)
      expect(current_workspace).to eq(Workspace.current_workspace(cookies['current_workspace_id']))
    end

    it 'should return available agents ' do
      allow_any_instance_of(Subscription).to receive(:trial?).and_return(false)
      allow_any_instance_of(Subscription).to receive(:agent_limit).and_return(@account.full_time_agents.count + 1)
      expect(available_agents).to eq(@account.subscription.agent_limit - @account.full_time_agents.size)
    end

    it 'should return available business agent licenses' do
      allow_any_instance_of(Account).to receive(:business_agent_type_addon?).and_return(true)
      allow_any_instance_of(Account).to receive(:subscribed_business_agent_licenses).and_return(5)
      expect(available_business_agent_licenses).to eq(@account.subscribed_business_agent_licenses - @account.business_agent_count)
    end

    context 'getting_started_helper#i18n_key_context' do
      it 'returns context for ITSM cloud' do
        expect(i18n_key_context).to eq('')
      end

      it 'returns context for ESM cloud' do
        ::Subscription::CloudTypes.set_current_as(:esm)
        expect(i18n_key_context).to eq('esm_')
      end

      it 'returns context for MSP cloud' do
        allow(Account.current).to receive(:mode).and_return('msp')
        expect(i18n_key_context).to eq('msp_')
      end
    end

    context ' #get_started_progress' do
      it 'should return progress for Onboarding Guide' do
        allow(controller).to receive(:percent_completed).and_return(50)
        get :get_started_progress
        expect(JSON.parse(@response.body)['percentage_completed']).to eq(50)
      end
    end

    it 'should return ws_setup_email template if no step is completed - Workspace Guide' do
      workspace = @account.workspaces.create({ name: Faker::Lorem.characters(number: 12), account_id: @account.id, state: Workspace::WORKSPACE_STATE[:draft], template_type: Workspace::TEMPLATE_TYPE[:hr] })
      allow(Workspace).to(receive(:current).and_return(workspace))
      Config.destroy_onboarding_progress_ws!
      Config.clear_cache_for(:onboarding_progress_ws)
      allow_any_instance_of(Admin::GettingStartedHelper).to receive(:primary_workspace?).and_return(false)
      get :onboarding_progress, params: { request_for: 'template' }
      response.should render_template(partial: 'itil/getting_started/_ws_setup_email')
    ensure
      workspace&.destroy
    end

    context '#personalization' do
      before :all do
        @account = Account.find(@account.id).make_current
      end
      it 'should render personalization template' do
        allow_any_instance_of(Admin::GettingStartedController).to receive(:primary_workspace?).and_return(true)
        get :onboarding_template, params: { element: 'personalization' }
        response.should render_template(partial: 'itil/getting_started/enhanced_v5/_personalization')
      end

      it 'should save progress for personalization' do
        personalization_data = { q1: %w(option1 option3), q2: ['option1'], q3: ['option2'] }.with_indifferent_access
        post :save_progress, params: { completed_item: 'personalization', item_value: personalization_data }
        response.should be_successful
        expect(Config.nuo_progress[:config][:personalization]).to eq(personalization_data)
      end

      context '#load_get_started_page' do
        before :each do
          Config.clear_cache_for(:nuo_progress)
          @nuo_progress = Config.nuo_progress_config
          Config.nuo_progress = {}
        end

        after :all do
          Config.clear_cache_for(:nuo_progress)
          Config.nuo_progress = @nuo_progress
        end

        context 'questionnaire_setup_mandatory - enabled' do
          before :all do
            Account.current.enable_questionnaire_setup_mandatory!
            Account.current.clear_grow_usr_act_mandate!
          end

          it 'should redirect to user-activation-page if signup_user_activation_mandatory flag enabled - user_activation_pending' do
            allow(controller).to receive(:signup_user_activation_mandatory_enabled?).and_return(true)
            allow_any_instance_of(UserEmail).to receive(:verified?).and_return(false)
            allow_any_instance_of(Account).to receive(:grow_usr_act_mandate?).and_return(true)
            get :load_get_started_page
            expect(response.status).to be(302)
            response.should redirect_to(Admin::GettingStartedHelper::SIGNUP_USER_ACTIVATION_URL)
          end

          it 'should render get-started page' do
            get :load_get_started_page
            expect(response.status).to be(200)
          end

          it 'should redirect to onboarding page' do
            populate_personalization_settings
            allow_any_instance_of(Account).to receive(:personalized_onboarding?).and_return(true)
            get :load_get_started_page
            expect(response.status).to be(302)
            response.should redirect_to(Ember::PathConstants::ONBOARDING_GUIDE_PATH)
          end

          it 'should redirect to dashboard page' do
            populate_personalization_settings
            allow_any_instance_of(Account).to receive(:personalized_onboarding?).and_return(false)
            get :load_get_started_page
            expect(response.status).to be(302)
            response.should redirect_to(Ember::PathConstants::DASHBOARD_PATH)
          end
        end

        context 'questionnaire_setup_mandatory - disabled' do
          before :all do
            Account.current.clear_questionnaire_setup_mandatory!
            Account.current.clear_grow_usr_act_mandate!
          end

          it 'should redirect to user-activation-page if signup_user_activation_mandatory flag enabled - user_activation_completed' do
            allow_any_instance_of(UserEmail).to receive(:verified?).and_return(true)
            allow_any_instance_of(Account).to receive(:grow_usr_act_mandate?).and_return(true)
            get :load_get_started_page
            expect(response.status).to be(200)
          end

          it 'should render get-started page' do
            get :load_get_started_page
            expect(response.status).to be(200)
          end

          it 'should redirect to onboarding page' do
            populate_personalization_settings
            allow_any_instance_of(Account).to receive(:personalized_onboarding?).and_return(true)
            get :load_get_started_page
            expect(response.status).to be(302)
            response.should redirect_to(Ember::PathConstants::ONBOARDING_GUIDE_PATH)
          end
        end
      end

      context '#load_user_activation_page' do
        before :each do
          Config.clear_cache_for(:nuo_progress)
          @nuo_progress = Config.nuo_progress_config
          Config.nuo_progress = {}
        end

        after :all do
          Config.clear_cache_for(:nuo_progress)
          Config.nuo_progress = @nuo_progress
        end

        context 'signup_user_activation' do
          before :all do
            Account.current.enable_grow_usr_act_mandate!
          end
          it 'should render user-activation-page - signup_user_activation_mandatory flag enabled - user_activation_pending' do
            allow(controller).to receive(:signup_user_activation_mandatory_enabled?).and_return(true)
            allow_any_instance_of(UserEmail).to receive(:verified?).and_return(false)
            get :load_user_activation_page
            expect(response.status).to be(200)
            controller.instance_variable_get(:@partial_element).should eq(:onboard_user_activation)
          end
          it 'should redirect get-started-page - user_activation_completed' do
            allow_any_instance_of(UserEmail).to receive(:verified?).and_return(true)
            get :load_user_activation_page
            expect(response.status).to be(302)
            response.should redirect_to(Admin::GettingStartedHelper::GET_STARTED_URL)
          end
        end

        context 'signup_user_activation - signup_user_activation_mandatory flag disabled' do
          before :all do
            Account.current.clear_grow_usr_act_mandate!
          end
          it 'should redirect get-started-page - questionaire_pending' do
            get :load_user_activation_page
            expect(response.status).to be(302)
            response.should redirect_to(Admin::GettingStartedHelper::GET_STARTED_URL)
          end
          it 'should redirect onbording-page - questionaire_completed - personalized_onboarding enabled' do
            populate_personalization_settings
            allow_any_instance_of(Account).to receive(:personalized_onboarding?).and_return(true)
            get :load_user_activation_page
            expect(response.status).to be(302)
            response.should redirect_to(Ember::PathConstants::ONBOARDING_GUIDE_PATH)
          end
          it 'should redirect to dashboard-page - questionaire_completed - personalized_onboarding disabled' do
            populate_personalization_settings
            allow_any_instance_of(Account).to receive(:personalized_onboarding?).and_return(false)
            get :load_user_activation_page
            expect(response.status).to be(302)
            response.should redirect_to(Ember::PathConstants::DASHBOARD_PATH)
          end
        end

        context 'signup_user_activation_mandatory flag disabled' do
          it 'should return new onboarding question' do
            allow_any_instance_of(Account).to receive(:grow_onboarding_questions?).and_return(true)
            expect(described_class.new.send(:onboarding_questionnaire)).to eq({
                                                                                q1: { type: "multi-dropdown", num_of_options: 7, has_sub_text: false, id: "primary-focus-select", has_option_sub_text: false },
                                                                                q2: { type: "radio", num_of_options: 6, has_sub_text: false, id: "team-size-radio", has_option_sub_text: false },
                                                                                q3: { type: "dropdown", num_of_options: 11, has_sub_text: false, id: "industry-select", has_option_sub_text: false },
                                                                                q4: { type: "dropdown", num_of_options: 5, has_sub_text: false, id: "role-select", has_option_sub_text: true }
                                                                              })
          end

          it 'should return esm onboarding question' do
            expected_questionarie = { q1: { type: 'radio', num_of_options: 5, has_sub_text: true, id: 'department-radio', has_option_sub_text: false }}
            ::Subscription::CloudTypes.set_current_as(:esm)
            expect(described_class.new.send(:onboarding_questionnaire)).to eq(expected_questionarie)
          end

          it 'should return msp onboarding question' do
            allow(Account.current).to receive(:mode).and_return('msp')
            expect(described_class.new.send(:onboarding_questionnaire)).to eq({
                                                                                q1: { type: 'multi-dropdown', num_of_options: 7, has_sub_text: false, id: 'primary-focus-select', has_option_sub_text: true },
                                                                                q2: { type: 'radio', num_of_options: 6, has_sub_text: false, id: 'team-size-radio', has_option_sub_text: false },
                                                                                q3: { type: 'multi-dropdown', num_of_options: 9, has_sub_text: false, has_option_sub_text: true },
                                                                              })
          end

        end

        context 'workspace field visible to customer' do
          it 'should return true if workspace field is visible to customer' do
            allow(Account.current.ticket_fields).to receive(:find_by).and_return(
              double('TicketField',
                     field_type: 'default_workspace',
                     id: 1,
                     name: 'default_workspace',
                     visible_in_portal: true
              )
            )
            expect(ws_field_visible_to_customer?).to eq(true)
          end
        end
      end

      def populate_personalization_settings
        return if @nuo_progress&.dig(:personalization).present?
        personalization_data = { q1: %w(option1), q2: %w(option1), q3: %w(option1) }.with_indifferent_access
        Config.nuo_progress = (@nuo_progress || {}).merge({ personalization: personalization_data })
      end
    end

    context '#collect_workspace_id' do
      it 'returns default workspace_id as global workspace id when mode is msp', account_mode: :msp do
        expect(described_class.new.send(:collect_workspace_id)).to eq(1)
      end

      it 'returns default workspace_id as nil when mode is itsm and params empty', account_mode: :itsm do
        allow_any_instance_of(Admin::GettingStartedController).to receive(:params).and_return({})
        expect(described_class.new.send(:collect_workspace_id)).to eq(nil)
      end
    end

    context '#questionnaire_pending?' do
      let(:controller_instance) { described_class.new }
      let(:additional_settings) { double('additional_settings') }
      let(:account_additional_settings) { double('account_additional_settings', additional_settings: additional_settings) }

      before do
        @account.make_current
        allow(@account).to receive(:account_additional_settings_from_cache).and_return(account_additional_settings)
      end

      context 'when account is ESM cloud type' do
        before do
          ::Subscription::CloudTypes.set_current_as(:esm)
        end

        it 'returns true when single_workspace_mode key is not present' do
          allow(additional_settings).to receive(:key?).with(:single_workspace_mode).and_return(false)
          expect(controller_instance.send(:questionnaire_pending?)).to eq(true)
        end

        it 'returns false when single_workspace_mode key is present' do
          allow(additional_settings).to receive(:key?).with(:single_workspace_mode).and_return(true)
          expect(controller_instance.send(:questionnaire_pending?)).to eq(false)
        end
      end

      context 'when account is not ESM cloud type' do
        before do
          ::Subscription::CloudTypes.set_current_as(:itsm)
        end

        it 'calls questionnaire_setup_pending?' do
          expect(controller_instance).to receive(:questionnaire_setup_pending?)
          controller_instance.send(:questionnaire_pending?)
        end
      end
    end
  end
end
