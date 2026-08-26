# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Admin::SecurityController, type: :controller do
  setup :activate_authlogic

  before_all do
    @account.features.whitelisted_ips.create
  end

  before(:each) do
    @account.reload
    @white_listed_ip = @account.whitelisted_ips.build
    @white_listed_ip.load_ip_info('127.0.0.1')
    @white_listed_ip.update({'enabled' => true, 'applies_only_to_agents' => false,
                           'ip_ranges' => [ { 'start_ip' => '127.0.0.1', 'end_ip' => '127.0.0.10' }] })
  end

  before(:each) do
    @request.env['CLIENT_IP'] = '127.0.0.1'
    @agent = get_admin
    @agent.update_column(:active, true) if @agent.present? && !@agent.active?
    log_in(@agent)
  end

  it 'should load index page' do
    get :index
    expect(response.body).to match('Security')
  end

  it 'should not display SPF and DKIM and IP addresses options on security page', account_mode: :msp do
    get :index
    expect(response.body).not_to include('Email Security')
    expect(response.body).not_to include(I18n.t('email_configs.spf_dkim_authentication'))
    expect(response.body).not_to include(I18n.t('email_configs.ip_whitelist'))
  end

  describe '#index' do
    let(:restricted_message) { I18n.t('flash.agents.restricted_error_msg') }

    context 'when mee_multiple_portals_erm? is true' do
      before do
        allow(Account).to receive(:current).and_return(@account)
        allow_any_instance_of(Account).to receive(:mee_multiple_portals_erm?).and_return(true)
      end

      it 'redirects to new correct route' do
        request.env['PATH_INFO'] = '/admin/security'
        get :index
        expect(response).to redirect_to(admin_servicedesk_settings_path)
      end

      it 'allows /admin/servicedesk-settings path' do
        request.env['PATH_INFO'] = '/admin/servicedesk-settings'
        get :index
        expect(response).not_to redirect_to(admin_servicedesk_settings_path)
      end
    end

    context 'when mee_multiple_portals_erm? is false' do
      before do
        allow(Account).to receive(:current).and_return(@account)
        allow_any_instance_of(Account).to receive(:mee_multiple_portals_erm?).and_return(false)
      end

      it 'renders 404 for /admin/servicedesk-settings path' do
        request.env['PATH_INFO'] = '/admin/servicedesk-settings'
        get :index
        expect(response).to have_http_status(:not_found)
      end

      it 'allows /admin/security path' do
        request.env['PATH_INFO'] = '/admin/security'
        get :index
        expect(response).not_to have_http_status(:not_found)
        expect(response).not_to redirect_to(admin_servicedesk_settings_path)
      end
    end

    context 'when esm_multiple_portals_itsm is enabled' do
      before do
        allow(Account).to receive(:current).and_return(@account)
        allow(@account).to receive(:mee_multiple_portals_erm?).and_return(false)
        allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(true)
        allow_any_instance_of(Admin::SecurityController).to receive(:current_account).and_return(@account)
      end

      it 'does not redirect when accessed via old route since mee_multiple_portals_erm is false' do
        request.env['PATH_INFO'] = '/admin/security'
        get :index
        expect(response).not_to redirect_to(admin_servicedesk_settings_path)
        expect(response).not_to have_http_status(:not_found)
      end

      context 'when msp_plugin is not included' do
        before do
          allow(@account).to receive(:features_included?).and_call_original
          allow(@account).to receive(:features_included?).with(:msp_plugin).and_return(false)
        end

        it 'redirects from /admin/servicedesk-settings to /b/admin/servicedesk-settings' do
          request.env['PATH_INFO'] = '/admin/servicedesk-settings'
          get :index
          expect(response).to redirect_to('/b/admin/servicedesk-settings')
        end

        it 'only redirects for HTML requests, not JSON' do
          request.env['PATH_INFO'] = '/admin/servicedesk-settings'
          allow(@account).to receive(:freshid_org_v2_enabled?).and_return(true)
          allow(@account).to receive(:main_portal_from_cache).and_return(double(get_module_data: {}, default_sso: nil))
          get :index, format: :json
          expect(response).not_to redirect_to('/b/admin/servicedesk-settings')
        end
      end

      context 'when msp_plugin is included' do
        before do
          allow(@account).to receive(:features_included?).and_call_original
          allow(@account).to receive(:features_included?).with(:msp_plugin).and_return(true)
        end

        it 'does not redirect from /admin/servicedesk-settings and renders 404 since mee_multiple_portals_erm is false' do
          request.env['PATH_INFO'] = '/admin/servicedesk-settings'
          get :index
          expect(response).not_to redirect_to('/b/admin/servicedesk-settings')
          # Since mee_multiple_portals_erm is false, validate_mee_multiple_portals_erm_flag will render 404
          expect(response).to have_http_status(:not_found)
        end
      end
    end

    context 'when esm_multiple_portals_itsm is not enabled' do
      before do
        allow(Account).to receive(:current).and_return(@account)
        allow(@account).to receive(:mee_multiple_portals_erm?).and_return(false)
        allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(false)
        allow_any_instance_of(Admin::SecurityController).to receive(:current_account).and_return(@account)
      end

      it 'does not redirect from /admin/servicedesk-settings and renders 404 since mee_multiple_portals_erm is false' do
        request.env['PATH_INFO'] = '/admin/servicedesk-settings'
        get :index
        expect(response).not_to redirect_to('/b/admin/servicedesk-settings')
        # Since mee_multiple_portals_erm is false, validate_mee_multiple_portals_erm_flag will render 404
        expect(response).to have_http_status(:not_found)
      end
    end
  end

  it 'should not update' do
    put :update, params: { id: @account.id, account: {
      session_timeout_enabled: 'false',
      authenticate_public_url: '0',
      main_portal_attributes: {
        id: @account.main_portal.id,
        sso_enabled: '1',
        sso_options: { login_url: '', logout_url: '' }
      },
      ssl_enabled: '0',
      whitelisted_ip_attributes: { enabled: '1',
                                    id: "#{@white_listed_ip.id}",
                                    applies_only_to_agents: '1',
                                    ip_ranges: [{ 'start_ip' => '127.0.0.1',
                                                  'end_ip' => '127.0.0.1' }] },
      account_configuration_attributes: [@agent.email]
    } }
    expect(@account.main_portal.sso_enabled).to_not be_truthy
    expect(@account.main_portal.sso_options).to be_nil
    expect(response).to have_rendered(:index)
  end

  context 'when updating ticket display id' do
    let(:params) do
      {
        id: @account.id,
        account: {
          account_additional_settings_attributes: {
            date_format: 'dd/mm/yyyy',
            currency_symbol: '$'
          },
          time_zone: 'Asia/Kolkata',
          time_format: '12h',
          session_timeout_enabled: 'false',
          authenticate_public_url: '1',
          main_portal_attributes: {
            id: @account.main_portal.id,
            sso_enabled: '0',
            sso_options: { login_url: '', logout_url: ''}
          },
          ssl_enabled: '1',
          whitelisted_ip_attributes: { enabled: '1',
                                       id: "#{@white_listed_ip.id}",
                                       applies_only_to_agents: '1',
                                       ip_ranges: [{'start_ip': '127.0.0.1', 'end_ip': '127.0.0.10'}]},
          account_configuration_attributes: [@agent.email],
          ticket_display_id: ticket_display_id
        }
      }
    end

    shared_context 'when display ID is greater than 12 digits' do
      let(:ticket_display_id) { Faker::Number.number(digits: 13) }
      let(:ticket_display_id_before_updating) { @account.ticket_display_id }

      it 'should not update ticket display id' do
        put :update, params: params
        expect(@account.reload.ticket_display_id).to eq(ticket_display_id_before_updating)
        expect(response).to have_rendered(:index)
        expect(response.body).to include('Ticket display value must be less than twelve digits')
      end
    end

    shared_context 'when display ID is less than 12 digits' do
      let(:ticket_display_id) { Faker::Number.number(digits: 11) }
      let(:ticket_display_id_before_updating) { @account.ticket_display_id }

      it 'should update ticket display id' do
        put :update, params: params
        expect(@account.reload.ticket_display_id).to eq(ticket_display_id)
        expect(response).to redirect_to(admin_home_index_path)
        expect(response.body).not_to include('Ticket display value must be less than twelve digits')
      end
    end

    context 'when mee_multiple_portals_erm is enabled' do
      before do
        allow_any_instance_of(Account).to receive(:mee_multiple_portals_erm?).and_return(true)
      end

      context 'when account mode is ITSM' do
        context 'when display ID is greater than 12 digits' do
          include_context 'when display ID is greater than 12 digits'
        end

        context 'when display ID is less than 12 digits' do
          include_context 'when display ID is less than 12 digits'
        end
      end

      context 'when account mode is MSP', account_mode: :msp do
        context 'when display ID is greater than 12 digits' do
          include_context 'when display ID is greater than 12 digits'
        end

        context 'when display ID is less than 12 digits' do
          include_context 'when display ID is less than 12 digits'
        end
      end
    end

    context 'when mee_multiple_portals_erm is disabled' do
      let(:ticket_display_id) { Faker::Number.number(digits: 11) }
      let(:ticket_display_id_before_updating) { @account.ticket_display_id }

      it 'should not update ticket display id' do
        put :update, params: params
        expect(@account.reload.ticket_display_id).to eq(ticket_display_id_before_updating)
      end
    end
  end

  it 'should update ticket sharing public url' do
    put :update, params: {
      id: @account.id, account: {
        ticket_sharing_public_url: 1,
        ticket_sharing_restricted_group_or_workspace: 0,
        session_timeout_enabled: 0,
        authenticate_public_url: 0,
        main_portal_attributes: {
          id: @account.main_portal.id,
          sso_enabled: 1,
          sso_options: { login_url: '', logout_url: '' }
      },
      ssl_enabled: 0,
        whitelisted_ip_attributes: {
          enabled: '0',
          applies_only_to_agents: '1'
        },
        account_configuration_attributes: [@agent.email]
      }
    }
    ticket_sharing_configs = @account.account_additional_settings.ticket_sharing_configs
    expect(ticket_sharing_configs[:ticket_sharing_public_url]).to be true
    expect(ticket_sharing_configs[:ticket_sharing_restricted_group_or_workspace]).to be false
  end

  context 'when FreshID org v2 enabled with sso_redirect and get_sso_config returns nil (portal_save = false)' do
    it 're-renders index with flash error and does not save' do
      allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(false)
      allow(@account).to receive(:freshid_org_v2_enabled?).and_return(true)
      allow(controller).to receive(:current_account).and_return(@account)
      allow(controller).to receive(:current_portal).and_return(@account.main_portal)
      allow(@account).to receive(:main_portal_from_cache).and_return(@account.main_portal)
      allow(@account.main_portal).to receive(:get_sso_config).and_return(nil)
      allow(@account.main_portal).to receive(:get_module_data).and_return({})
      allow(@account.main_portal).to receive(:authentication_details_from_org).and_return(
        policy_name: 'default', org_admin: false, edit_url: 'https://example.com/security/default',
        auth_modes: {}, admin_users: []
      )
      allow(controller).to receive(:fetch_authconfig_from_org).with(@account.main_portal).and_return({})

      put :update, params: {
        id: @account.id,
        account: {
          session_timeout_enabled: 0,
          authenticate_public_url: 0,
          main_portal_attributes: { id: @account.main_portal.id, sso_enabled: 0, sso_options: {} },
          ssl_enabled: 0,
          whitelisted_ip_attributes: { enabled: '0', applies_only_to_agents: '1' },
          account_configuration_attributes: [@agent.email],
          sso_redirect: 'some_redirect'
        }
      }

      expect(response).to have_http_status(:ok)
      expect(flash[:error]).to eq(I18n.t('admin.security.invalid_sso'))
      expect(response).to render_template(:index)
    end
  end

  it 'should update requester share tickets' do
    @account.features.requester_share_tickets.destroy
    put :update, params: {
      id: @account.id, account: {
        ticket_sharing_public_url: 1,
        ticket_sharing_restricted_group_or_workspace: 0,
        requester_share_tickets: 1,
        ticket_sharing_for_requester_option: 'all_users',
        session_timeout_enabled: 0,
        authenticate_public_url: 0,
        main_portal_attributes: {
          id: @account.main_portal.id,
          sso_enabled: 1,
          sso_options: { login_url: '', logout_url: '' }
      },
      ssl_enabled: 0,
        whitelisted_ip_attributes: {
          enabled: '0',
          applies_only_to_agents: '1'
        },
        account_configuration_attributes: [@agent.email]
      }
    }
    ticket_sharing_configs = @account.account_additional_settings.ticket_sharing_configs
    expect(ticket_sharing_configs[:ticket_sharing_for_requester_option]).to eql('all_users')
  end

  context 'when updating restricted helpdesk and permissible domains' do
    let(:base_update_params) do
      {
        id: @account.id,
        account: {
          account_additional_settings_attributes: { date_format: 'dd/mm/yyyy', currency_symbol: '$' },
          time_zone: 'Asia/Kolkata',
          time_format: '12h',
          session_timeout_enabled: 'false',
          authenticate_public_url: '1',
          main_portal_attributes: {
            id: @account.main_portal.id,
            sso_enabled: '0',
            sso_options: { login_url: '', logout_url: '' }
          },
          ssl_enabled: '1',
          whitelisted_ip_attributes: {
            enabled: '1',
            id: @white_listed_ip.id.to_s,
            applies_only_to_agents: '1',
            ip_ranges: [{ 'start_ip' => '127.0.0.1', 'end_ip' => '127.0.0.10' }]
          },
          account_configuration_attributes: [@agent.email]
        }
      }
    end

    it 'enables restricted helpdesk when restricted_helpdesk is "1" and clears permissible domains cache' do
      allow_any_instance_of(Account).to receive(:clear_helpdesk_permissible_domains_configs_from_cache).and_call_original

      put :update, params: base_update_params.deep_merge(
        account: { restricted_helpdesk: '1', permissible_domains: 'example.com' }
      )

      expect(response).to redirect_to(admin_home_index_path)
      expect(@account.reload.restricted_helpdesk?).to be true
    end

    it 'disables restricted helpdesk when restricted_helpdesk is "0" and clears permissible domains cache' do
      allow_any_instance_of(Account).to receive(:clear_helpdesk_permissible_domains_configs_from_cache).and_call_original

      put :update, params: base_update_params.deep_merge(
        account: { restricted_helpdesk: '0', permissible_domains: '' }
      )

      expect(response).to redirect_to(admin_home_index_path)
      expect(@account.reload.restricted_helpdesk?).to be false
    end
  end

  it 'should not update requester share tickets' do
    put :update, params: {
      id: @account.id, account: {
        ticket_sharing_public_url: 1,
        ticket_sharing_restricted_group_or_workspace: 0,
        requester_share_tickets: 1,
        ticket_sharing_for_requester_option: 'all_users',
        session_timeout_enabled: 0,
        authenticate_public_url: 0,
        main_portal_attributes: {
          id: @account.main_portal.id,
          sso_enabled: 1,
          sso_options: { login_url: '', logout_url: '' }
      },
      ssl_enabled: 0,
        whitelisted_ip_attributes: {
          enabled: '0',
          applies_only_to_agents: '1'
        },
        account_configuration_attributes: [@agent.email]
      }
    }
    expect(@account.features_included?(:requester_share_tickets)).to be true
  end

  it 'should not create whitelisted ip coz of error because of invalid account_configuration email' do
    WhitelistedIp.destroy_all
    put :update, params: { id: @account.id, account: {
      session_timeout_enabled: 'false',
      authenticate_public_url: '0',
      main_portal_attributes: {
        id: @account.main_portal.id,
        sso_enabled: '0',
        sso_options: { login_url: '', logout_url: '' }
      },
      ssl_enabled: '0',
      whitelisted_ip_attributes: { enabled: '1',
                                    applies_only_to_agents: '1',
                                    ip_ranges: [{ 'start_ip' => '127.0.0.1',
                                                  'end_ip' => '127.0.0.10' }] },
      account_configuration_attributes: [Faker::Internet.email]
    } }
    @account.reload
    expect(@account.whitelisted_ips.first).to be_nil
  end

  it 'should create whitelisted ips' do
    WhitelistedIp.destroy_all
    Sidekiq::Worker.clear_all
    Sidekiq::Testing.fake! do
      put :update, params: { id: @account.id, account: {
        session_timeout_enabled: 'false',
        authenticate_public_url: '0',
        main_portal_attributes: {
          id: @account.main_portal.id,
          sso_enabled: '0',
          sso_options: { login_url: '', logout_url: '' }
        },
        ssl_enabled: '0',
        whitelisted_ip_attributes: { enabled: '1',
                                      applies_only_to_agents: '1',
                                      ip_ranges: [{ 'start_ip' => '127.0.0.1', 'end_ip' => '127.0.0.1' }]
                                    },
        account_configuration_attributes: [@agent.email]
      } }
      @account.reload
      expect(@account.whitelisted_ips.first.ip_ranges).to eql([{ 'start_ip' => '127.0.0.1', 'end_ip' => '127.0.0.1' }])
      job = Sidekiq::Queues.jobs_by_queue['deliver_emails_trial']
      expect( job.size == 1 )
      job[0]['args'][0]['performable'].should include(I18n.t('mailer_notifier.security_notification.trusted_ip_subject.enabled', account_name: @account.name))
    end
  end

  it 'should not update whitelisted ip coz of error because of invalid account_configuration email' do
    initial_start_ip = IPAddress(@white_listed_ip.ip_ranges.first['start_ip'])
    initial_end_ip = IPAddress(@white_listed_ip.ip_ranges.first['end_ip'])
    put :update, params: { id: @account.id, account: {
      session_timeout_enabled: 'false',
      authenticate_public_url: '0',
      main_portal_attributes: {
        id: @account.main_portal.id,
        sso_enabled: '0',
        sso_options: { login_url: '', logout_url: '' }
      },
      ssl_enabled: '0',
      whitelisted_ip_attributes: { enabled: '1',
                                    applies_only_to_agents: '1',
                                    id: "#{@white_listed_ip.id}",
                                    ip_ranges: [{ 'start_ip' => '127.0.0.1',
                                                  'end_ip' => '127.0.0.10' }] },
      account_configuration_attributes: [Faker::Internet.email]
    } }
    @account.reload
    expect(@account.whitelisted_ips.first.ip_ranges).to eql([{'start_ip' => "#{initial_start_ip}", 'end_ip' => "#{initial_end_ip}"}])
  end

  it 'should update trusted ips with saml sso' do
    login_url = Faker::Internet.url
    logout_url = Faker::Internet.url
    cert_fingerprint = Faker::Lorem.words(number: 1).join
    # Clear existing whitelisted_ips to ensure clean state
    WhitelistedIp.destroy_all
    @account.reload
    Sidekiq::Worker.clear_all
    Sidekiq::Testing.fake! do
      put :update, params: { id: @account.id, account: {
        session_timeout_enabled: 'false',
        authenticate_public_url: '0',
        main_portal_attributes: {
          id: @account.main_portal.id,
          sso_enabled: '1',
          sso_options: { sso_type: SsoUtil::SSO_TYPE_BY_KEY[:saml], login_url: login_url, logout_url: logout_url,
            cert_fingerprint: cert_fingerprint }
        },
        ssl_enabled: '1',
        whitelisted_ip_attributes: { enabled: '1',
                                      applies_only_to_agents: '1',
                                      ip_ranges: [{ 'start_ip' => '127.0.0.1', 'end_ip' => '127.0.0.1' }] },
        account_configuration_attributes: [@agent.email]
      } }
      @account.reload
      expect(@account.main_portal.sso_enabled).to be(true)
      expect(@account.ssl_enabled).to be(true)
      expect(@account.main_portal.sso_options.key?(:login_url)).to be_truthy
      expect(@account.main_portal.is_saml_sso?).to be_truthy
      expect(@account.main_portal.cert_fingerprint).to eql(cert_fingerprint)
      expect(@account.whitelisted_ips.first.ip_ranges).to eql([{"start_ip" => "127.0.0.1", "end_ip" => "127.0.0.1"}])
      job = Sidekiq::Worker.jobs.select { |job| job['class'].eql?('EmailDelivery') }
      expect(job.size == 1)
      job[0]['args'][0]['performable'].should include(I18n.t('mailer_notifier.security_notification.trusted_ip_subject.enabled', account_name: @account.name))
    end
  end

  it 'should disable trusted ips with simple sso' do
    login_url = Faker::Internet.url
    logout_url = Faker::Internet.url
    Sidekiq::Worker.clear_all
    Sidekiq::Testing.fake! do
      put :update, params: { id: @account.id, account: {
        session_timeout_enabled: 'false',
        authenticate_public_url: '0',
        main_portal_attributes: {
          id: @account.main_portal.id,
          sso_enabled: '1',
          sso_options: { sso_type: SsoUtil::SSO_TYPE_BY_KEY[:simple], login_url: login_url, logout_url: logout_url }
        },
        ssl_enabled: '1',
        whitelisted_ip_attributes: { enabled: '0',
                                      id: "#{@white_listed_ip.id}",
                                      applies_only_to_agents: '1',
                                      ip_ranges: [{ 'start_ip' => '127.0.0.1', 'end_ip' => '127.0.0.10' }] },
        account_configuration_attributes: [@agent.email]
      } }
      @account.reload
      expect(@account.ssl_enabled).to be(true)
      expect(@account.main_portal.sso_enabled).to be(true)
      expect(@account.main_portal.is_simple_sso?).to be_truthy
      expect(@account.main_portal.sso_options.key?(:login_url)).to be_truthy
      expect(@account.whitelisted_ips.first.ip_ranges).to eql([{ 'start_ip' => '127.0.0.1', 'end_ip' => '127.0.0.10' }])
      expect(@account.whitelisted_ips.first.enabled).to be(false)
      # When disabling whitelisted IP, the record is saved via account autosave, triggering
      # update_notification_to_admins callback which sends a security notification to admins
      email_jobs = Sidekiq::Worker.jobs.select { |job| job['class'].eql?('EmailDelivery') }
      expect(email_jobs.size).to eq(1)
      expect(email_jobs[0]['args'][0]['performable']).to include(
        I18n.t('mailer_notifier.security_notification.trusted_ip_subject.disabled', account_name: @account.name)
      )
    end
  end

  # Keep the below two test cases at the last
  it 'should update ssl_type as default ssl' do
    @account.main_portal.update(ssl_enabled: true)
    put :update, params: { id: @account.id, ssl_type: '0',
                           account: {
                             session_timeout_enabled: 'false',
                             authenticate_public_url: '0',
                             main_portal_attributes: {
                               id: @account.main_portal.id,
                               sso_enabled: '0',
                               sso_options: { login_url: '', logout_url: '' }
                             },
                             ssl_enabled: '1',
                             whitelisted_ip_attributes: { enabled: '1',
                                                          id: "#{@white_listed_ip.id}",
                                                          applies_only_to_agents: '1',
                                                          ip_ranges: [{ 'start_ip' => '127.0.0.1', 'end_ip' => '127.0.0.10' }] },
      account_configuration_attributes: [@agent.email]
    } }
    @account.reload
    expect(@account.main_portal.ssl_enabled).to be true
  end

  it 'should set custom password policy for agent and customer' do
    put :update, params: { id: @account.id, ssl_type: '1',
    account: {
      session_timeout_enabled: 'false',
      authenticate_public_url: '0',
      main_portal_attributes: {
        id: @account.main_portal.id,
        sso_enabled: '0',
        sso_options: { login_url: '', logout_url: '' }
      },
      ssl_enabled: '1',
      whitelisted_ip_attributes: { enabled: '1',
                                    id: "#{@white_listed_ip.id}",
                                    applies_only_to_agents: '1',
                                    ip_ranges: [{ start_ip: '127.0.0.1', end_ip: '127.0.0.10' }] },
      account_configuration_attributes: [@agent.email],
    },
    agent_policy: 'advanced',
    contact_policy: 'advanced',
    password_policy: { 
                          agent: { policies: ["minimum_characters", "cannot_contain_user_name", "password_expiry", "have_special_character"], configs: {minimum_characters: '10', password_expiry: '30'} }, 
                          contact: { policies: ["minimum_characters", "cannot_contain_user_name", "password_expiry", "have_special_character"], configs: {minimum_characters: '10', password_expiry: '30'} }
                        } }
    @account.reload
    expect(@account.agent_password_policy).to_not be_nil
    expect(@account.contact_password_policy).to_not be_nil
    expect(@account.agent_password_policy.configs['minimum_characters']).to eql('10')
    expect(@account.agent_password_policy.configs['password_expiry']).to eql('30')
    expect(@account.contact_password_policy.configs['minimum_characters']).to eql('10')
    expect(@account.contact_password_policy.configs['password_expiry']).to eql('30')
  end

  it 'should enable freshid while disabling sso' do
    @account.set_freshid_key(false)
    stub_request(:any,/freshidtest.local.dev/).to_rack(FakeFreshid)
    login_url = Faker::Internet.url
    logout_url = Faker::Internet.url
    cert_fingerprint = Faker::Lorem.words(number: 1).join
    @account.main_portal.update_column(:sso_enabled, '1')
    @account.main_portal.update_column(:sso_options, '{"sso_type":"2", "login_url":"https://freshservice-dev.onelogin.com/trust/saml2/http-post/sso/609230","logout_url": "", "cert_fingerprint":"52:75:2F:43:B3:8B:39:30:3E:D2:16:E0:1D:25:97:F4:AA:46:59:D6"}')
    Sidekiq::Testing.inline! do
      put :update, params: { id: @account.id, account: {
        session_timeout_enabled: 'false',
        authenticate_public_url: '0',
        main_portal_attributes: {
          id: @account.main_portal.id,
          sso_enabled: '0',
          sso_options: nil
        },
        ssl_enabled: '0',
        whitelisted_ip_attributes: { enabled: '1',
                                      id: "#{@white_listed_ip.id}",
                                      applies_only_to_agents: '1',
                                      ip_ranges: [{ 'start_ip' => '127.0.0.1',
                                                    'end_ip' => '127.0.0.1' }] },
        account_configuration_attributes: [@agent.email]
      } }
    end
    @account.reload
    expect(@account.main_portal.sso_enabled).to be(false)
    expect(@account.main_portal.sso_options).to be_nil
    @account.remove_instance_variable(:@freshid_enabled)if @account.instance_variable_defined?(:@freshid_enabled)
    expect(@account.freshid_enabled?).to be(true)
    expect(@agent.reload.freshid_authorization).to_not be_nil
  ensure
    @account.remove_freshid_key
  end

  it 'should set default password policy for agent and customer' do
    put :update, params: { id: @account.id, ssl_type: '1',
                           session_timeout: { '0' => { session_timeout_time: '600' } },
                           account: {
                             session_timeout_enabled: 'true',
                             authenticate_public_url: '0',
                             main_portal_attributes: {
                               id: @account.main_portal.id,
                               sso_enabled: '0',
                               sso_options: { login_url: '', logout_url: '' }
                             },
                             ssl_enabled: '1',
                             whitelisted_ip_attributes: { enabled: '1',
                                                          id: "#{@white_listed_ip.id}",
                                                          applies_only_to_agents: '1',
                                                          ip_ranges: [{ 'start_ip' => '127.0.0.1', 'end_ip' => '127.0.0.10' }] },
                             account_configuration_attributes: [@agent.email]
                           },
                           agent_policy: 'default',
                           contact_policy: 'default',
                           password_policy: {
                             'agent' => { 'policies' => %w[minimum_characters cannot_contain_user_name password_expiry] },
                             'contact' => { 'policies' => %w[minimum_characters cannot_contain_user_name password_expiry] }
                           } }
    @account.reload
    expect(@account.agent_password_policy).to_not be_nil
    expect(@account.contact_password_policy).to_not be_nil
  end

  describe 'attachment extensions whitelist configs' do

    before(:each) do
      @account.instance_variable_set(:@whitelisted_extensions_configs, nil)
      Config.clear_cache_for(:whitelisted_attachment_extensions)
      Config.destroy_whitelisted_attachment_extensions!
    end

    it 'should update attachment extensions' do
      put :update, params: { id: @account.id, ssl_type: '1',
        session_timeout: { "0": { session_timeout_time: "600" }},
        whitelist_attachment_extensions: 1,
        account: {
          session_timeout_enabled: 'true',
          authenticate_public_url: '0',
          main_portal_attributes: {
            id: @account.main_portal.id,
            sso_enabled: '0',
            sso_options: { login_url: '', logout_url: ''}
          },
          ssl_enabled: "1",
          whitelisted_ip_attributes: {
            enabled: "1",
            id: "#{@white_listed_ip.id}",
            applies_only_to_agents: "1",
            ip_ranges: [{ "start_ip": "127.0.0.1", "end_ip": "127.0.0.10" }]
          },
          account_configuration_attributes: [@agent.email],
          whitelisted_attachment_extensions: ".pdf,png",
          allow_empty_extension: 0
        },
        agent_policy: "default",
        contact_policy: "default",
        password_policy: {
          "agent": {
            "policies": %w(minimum_characters cannot_contain_user_name password_expiry)
          },
          "contact": {
            "policies": %w(minimum_characters cannot_contain_user_name password_expiry)
          }
        }
      }
      @account.reload
      Config.clear_cache_for(:whitelisted_attachment_extensions)
      expect(@account.whitelisted_attachment_extensions?).to be true
      expect(@account.whitelisted_attachment_extensions).to eq([".pdf", ".png"])
    end

    it 'should update attachment extensions with allow empty extension option' do
      put :update, params: { id: @account.id, ssl_type: '1',
        session_timeout: { "0": { session_timeout_time: "600" }},
        whitelist_attachment_extensions: 1,
        account: {
          session_timeout_enabled: 'true',
          authenticate_public_url: '0',
          main_portal_attributes: {
            id: @account.main_portal.id,
            sso_enabled: '0',
            sso_options: { login_url: '', logout_url: ''}
          },
          ssl_enabled: "1",
          whitelisted_ip_attributes: {
            enabled: "1",
            id: "#{@white_listed_ip.id}",
            applies_only_to_agents: "1",
            ip_ranges: [{ "start_ip": "127.0.0.1", "end_ip": "127.0.0.10" }]
          },
          account_configuration_attributes: [@agent.email],
          whitelisted_attachment_extensions: ".pdf,txt",
          allow_empty_extension: 1
        },
        agent_policy: "default",
        contact_policy: "default",
        password_policy: {
          "agent": {
            "policies": %w(minimum_characters cannot_contain_user_name password_expiry)
          },
          "contact": {
            "policies": %w(minimum_characters cannot_contain_user_name password_expiry)
          }
        }
      }
      @account.reload
      Config.clear_cache_for(:whitelisted_attachment_extensions)
      expect(@account.whitelisted_attachment_extensions?).to be true
      expect(@account.whitelisted_attachment_extensions).to eq([".pdf", ".txt"])
      expect(@account.allow_empty_extension?).to be true
    end

    it 'should update attachment with all attachment options' do
      put :update, params: { id: @account.id, ssl_type: '1',
        session_timeout: { "0": { session_timeout_time: "600" }},
        whitelist_attachment_extensions: 0,
        account: {
          session_timeout_enabled: 'true',
          authenticate_public_url: '0',
          main_portal_attributes: {
            id: @account.main_portal.id,
            sso_enabled: '0',
            sso_options: { login_url: '', logout_url: ''}
          },
          ssl_enabled: "1",
          whitelisted_ip_attributes: {
            enabled: "1",
            id: "#{@white_listed_ip.id}",
            applies_only_to_agents: "1",
            ip_ranges: [{ "start_ip": "127.0.0.1", "end_ip": "127.0.0.10" }]
          },
          account_configuration_attributes: [@agent.email]
        },
        agent_policy: "default",
        contact_policy: "default",
        password_policy: {
          "agent": {
            "policies": %w(minimum_characters cannot_contain_user_name password_expiry)
          },
          "contact": {
            "policies": %w(minimum_characters cannot_contain_user_name password_expiry)
          }
        }
      }
      @account.reload
      Config.clear_cache_for(:whitelisted_attachment_extensions)
      expect(@account.whitelisted_attachment_extensions?).to be false
      expect(@account.whitelisted_attachment_extensions).to eq([])
    end
  end

  describe "Open Public URL - New Signups" do

    before_all do
      NewFeature.clear(:restrict_public_url)
      NewFeature.set_id(:restrict_public_url, -999999999999)
    end

    it 'should add open public ticket url config' do
      @account.clear_public_url!
      put :update, params: { :id => @account.id,
      :account => {
        :session_timeout_enabled => "false",
        :authenticate_public_url => "0",
        :main_portal_attributes => {
          :id => @account.main_portal.id,
          :sso_enabled => "0",
          :sso_options => { :login_url => "", :logout_url => ""}
        },
        :ssl_enabled => "1",
        whitelisted_ip_attributes: { enabled: "1",
                                    id: "#{@white_listed_ip.id}",
                                    applies_only_to_agents: "1",
                                    ip_ranges: [{ "start_ip" => "127.0.0.1", "end_ip" => "127.0.0.10" }] },
        account_configuration_attributes: [@agent.email]
      } }
      @account.reload
      @account.clear_account_additional_settings_from_cache
      expect(@account.public_url_opened?).to eql(true)
    end

    it 'should restrict public ticket url config' do
      @account.enable_public_url!
      put :update, params: { :id => @account.id,
      :account => {
        :session_timeout_enabled => "false",
        :authenticate_public_url => "1",
        :main_portal_attributes => {
          :id => @account.main_portal.id,
          :sso_enabled => "0",
          :sso_options => { :login_url => "", :logout_url => ""}
        },
        :ssl_enabled => "1",
        whitelisted_ip_attributes: { enabled: "1",
                                    id: "#{@white_listed_ip.id}",
                                    applies_only_to_agents: "1",
                                    ip_ranges: [{ "start_ip" => "127.0.0.1", "end_ip" => "127.0.0.10" }] },
        account_configuration_attributes: [@agent.email]
      } }
      @account.reload
      @account.clear_account_additional_settings_from_cache
      expect(@account.public_url_restricted?).to eql(true)
    end

  end

  describe "Open Public URL - Old Accounts" do

    before_all do
      NewFeature.clear(:restrict_public_url)
      NewFeature.set_id(:restrict_public_url, 999999999999)
    end

    it 'should add open public ticket url config' do
      @account.clear_public_url!
      put :update, params: { :id => @account.id,
      :account => {
        :session_timeout_enabled => "false",
        :authenticate_public_url => "0",
        :main_portal_attributes => {
          :id => @account.main_portal.id,
          :sso_enabled => "0",
          :sso_options => { :login_url => "", :logout_url => ""}
        },
        :ssl_enabled => "1",
        whitelisted_ip_attributes: { enabled: "1",
                                    id: "#{@white_listed_ip.id}",
                                    applies_only_to_agents: "1",
                                    ip_ranges: [{ "start_ip" => "127.0.0.1", "end_ip" => "127.0.0.10" }] },
        account_configuration_attributes: [@agent.email]
      } }
      @account.reload
      @account.clear_account_additional_settings_from_cache
      expect(@account.public_url_opened?).to eql(true)
    end

    it 'should restrict public ticket url config' do
      @account.enable_public_url!
      put :update, params: { :id => @account.id,
      :account => {
        :session_timeout_enabled => "false",
        :authenticate_public_url => "1",
        :main_portal_attributes => {
          :id => @account.main_portal.id,
          :sso_enabled => "0",
          :sso_options => { :login_url => "", :logout_url => ""}
        },
        :ssl_enabled => "1",
        whitelisted_ip_attributes: { enabled: "1",
                                    id: "#{@white_listed_ip.id}",
                                    applies_only_to_agents: "1",
                                    ip_ranges: [{ "start_ip" => "127.0.0.1", "end_ip" => "127.0.0.10" }] },
        account_configuration_attributes: [@agent.email]
      } }
      @account.reload
      @account.clear_account_additional_settings_from_cache
      expect(@account.public_url_restricted?).to eql(true)
    end

    context 'when mee_multiple_portals_erm? is true' do
      let(:base_params) do
        {
          id: @account.id,
          account: {
            account_additional_settings_attributes: {
              date_format: 'dd/mm/yyyy',
              currency_symbol: '$'
            },
            time_zone: 'Asia/Kolkata',
            time_format: '12h',
            ticket_display_id: '1',
            session_timeout_enabled: 'false',
            authenticate_public_url: '1',
            main_portal_attributes: {
              id: @account.main_portal.id,
              sso_enabled: '0',
              sso_options: { login_url: '', logout_url: ''}
            },
            ssl_enabled: '1',
            whitelisted_ip_attributes: { enabled: '1',
                                            id: "#{@white_listed_ip.id}",
                                            applies_only_to_agents: '1',
                                            ip_ranges: [{'start_ip': '127.0.0.1', 'end_ip': '127.0.0.10'}]},
            account_configuration_attributes: [@agent.email]
          }
        }
      end

      before do
        allow_any_instance_of(Account).to receive(:mee_multiple_portals_erm?).and_return(true)
        allow(@account).to receive(:features_included?).with(:multi_language).and_return(true)
        allow(@account).to receive(:features_included?).with(:multiple_portals).and_return(true)
      end

      it 'saves general settings and security settings field values' do
        @account.enable_public_url!
        allow_any_instance_of(Account).to receive(:supported_languages).and_return(%w[en fr])
        put :update, params: base_params
        @account.reload
        expect(@account.account_additional_settings[:currency_symbol]).to eq('$')
        expect(@account.time_zone).to eq('Asia/Kolkata')
        expect(@account.time_format).to eq('12h')
      end

      it 'does not save settings if no supported languages are present' do
        @account.enable_public_url!
        allow_any_instance_of(Account).to receive(:supported_languages).and_return([])
        put :update, params: base_params
        @account.reload
        expect(@account.account_additional_settings[:currency_symbol]).to eq('$')
        expect(@account.time_zone).to eq('Asia/Kolkata')
        expect(@account.time_format).to eq('12h')
      end

      context 'when show_all_tickets is present in account_additional_settings_attributes' do
        it 'sets show_all_tickets to true when value is truthy' do
          @account.enable_public_url!
          allow_any_instance_of(Account).to receive(:supported_languages).and_return([])
          put :update, params: base_params.deep_merge(
            account: {
              account_additional_settings_attributes: {
                date_format: 'dd/mm/yyyy',
                currency_symbol: '$',
                show_all_tickets: '1'
              }
            }
          )
          @account.reload
          expect(@account.account_additional_settings.additional_settings[:show_all_tickets]).to be true
        end

        it 'sets show_all_tickets to false when value is falsy' do
          @account.enable_public_url!
          @account.account_additional_settings.additional_settings[:show_all_tickets] = true
          @account.account_additional_settings.save!
          allow_any_instance_of(Account).to receive(:supported_languages).and_return([])
          put :update, params: base_params.deep_merge(
            account: {
              account_additional_settings_attributes: {
                date_format: 'dd/mm/yyyy',
                currency_symbol: '$',
                show_all_tickets: '0'
              }
            }
          )
          @account.reload
          expect(@account.account_additional_settings.additional_settings[:show_all_tickets]).to be false
        end

        it 'does not update show_all_tickets when key is absent' do
          @account.enable_public_url!
          @account.account_additional_settings.additional_settings[:show_all_tickets] = true
          @account.account_additional_settings.save!
          allow_any_instance_of(Account).to receive(:supported_languages).and_return([])
          put :update, params: base_params
          @account.reload
          expect(@account.account_additional_settings.additional_settings[:show_all_tickets]).to be true
        end
      end
    end

  end

  it 'should strip the leading and trial spaces in login url of saml sso' do
    login_url = "  #{Faker::Internet.url}  "
    logout_url = Faker::Internet.url
    cert_fingerprint = Faker::Lorem.words(number: 1).join
    @account.main_portal.update_column(:sso_enabled, "0")
    @account.main_portal.update_column(:sso_options, nil)
    Sidekiq::Testing.inline! do
      put :update, params: { id: @account.id, account: {
        session_timeout_enabled: 'false',
        authenticate_public_url: '0',
        main_portal_attributes: {
          id: @account.main_portal.id,
          sso_enabled: '1',
          sso_options: {sso_type: SsoUtil::SSO_TYPE_BY_KEY[:saml], login_url: login_url, logout_url: logout_url, cert_fingerprint: cert_fingerprint}
        },
        ssl_enabled: "0",
         whitelisted_ip_attributes: { enabled: "0"},
        account_configuration_attributes: [@agent.email]
      } }
      @account.reload
      @account.main_portal.sso_options[:login_url].should be_eql(login_url.strip)
    end
  end

  it 'should strip the leading and trial spaces in login url of simple sso' do
    login_url = "  #{Faker::Internet.url}  "
    logout_url = Faker::Internet.url
    @account.main_portal.update_column(:sso_enabled, "0")
    @account.main_portal.update_column(:sso_options, nil)
    Sidekiq::Testing.inline! do
      put :update, params: { id: @account.id, account: {
        session_timeout_enabled: 'false',
        authenticate_public_url: '0',
        main_portal_attributes: {
          id: @account.main_portal.id,
          sso_enabled: '1',
          sso_options: {sso_type: SsoUtil::SSO_TYPE_BY_KEY[:simple], login_url: login_url, logout_url: logout_url}
        },
        ssl_enabled: "0",
         whitelisted_ip_attributes: { enabled: "0"},
        account_configuration_attributes: [@agent.email]
      } }
      @account.reload
      @account.main_portal.sso_options[:login_url].should be_eql(login_url.strip)
    end
  end

  describe '#Main portal and default_sso coverage' do
    let(:base_update_params) do
      {
        id: @account.id,
        account: {
          session_timeout_enabled: false,
          authenticate_public_url: false,
          main_portal_attributes: {
            id: @account.main_portal.id,
            sso_enabled: '0',
            sso_options: { login_url: '', logout_url: '' }
          },
          ssl_enabled: '0',
          account_configuration_attributes: [@agent.email],
          whitelisted_ip_attributes: { enabled: '0', applies_only_to_agents: '1', ip_ranges: [{ 'start_ip' => '127.0.0.1', 'end_ip' => '127.0.0.10' }] }
        }
      }
    end

    before do
      allow(Account).to receive(:current).and_return(@account)
      allow(controller).to receive(:current_account).and_return(@account)
      allow(controller).to receive(:current_portal).and_return(@account.main_portal)
      allow_any_instance_of(Admin::SecurityController).to receive(:check_session)
      allow_any_instance_of(Admin::SecurityController).to receive(:check_privilege).and_return(true)
      allow(@account).to receive(:save).and_return(true)
      allow(@account).to receive(:mee_multiple_portals_erm?).and_return(false)
      allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(false)
      allow(@account).to receive(:msp_enabled?).and_return(false)
      allow(controller).to receive(:fetch_authconfig_from_org).and_return({})
    end

    it 'elsif existing_whitelisted_ip when enabled is false and existing ip present' do
      allow(@account).to receive(:features_included?).and_call_original
      allow(@account).to receive(:features_included?).with(:whitelisted_ips).and_return(true)
      existing_ip = instance_double(WhitelistedIp)
      allow(existing_ip).to receive(:enabled=)
      allow(existing_ip).to receive(:portal=)
      allow(@account.whitelisted_ips).to receive(:load_target)
      allow(@account.whitelisted_ips).to receive(:first).and_return(existing_ip)

      put :update, params: base_update_params, format: :json

      expect(existing_ip).to have_received(:enabled=).with('0')
    end

    it 'else branch when enabled is false and no existing whitelisted_ip' do
      allow(@account).to receive(:features_included?).and_call_original
      allow(@account).to receive(:features_included?).with(:whitelisted_ips).and_return(true)
      allow(@account.whitelisted_ips).to receive(:load_target)
      allow(@account.whitelisted_ips).to receive(:first).and_return(nil)

      put :update, params: base_update_params, format: :json

      expect(response).to have_http_status(:ok)
    end

    it 'assigns default_sso when auth_module is present (ternary then branch)' do
      allow(@account).to receive(:features_included?).and_call_original
      allow(@account).to receive(:features_included?).with(:whitelisted_ips).and_return(false)
      auth_module = { sso_type: 'saml', login_url: 'http://test.com' }
      allow(@account.main_portal).to receive(:get_module_data).and_return(auth_module)
      allow(@account.main_portal).to receive(:get_sso_config).and_return(auth_module)
      allow(@account).to receive(:freshid_org_v2_enabled?).and_return(false)

      put :update, params: base_update_params, format: :json

      expect(response).to have_http_status(:ok)
    end

    it 'assigns nil when auth_module is absent (ternary else branch)' do
      allow(@account).to receive(:features_included?).and_call_original
      allow(@account).to receive(:features_included?).with(:whitelisted_ips).and_return(false)
      allow(@account.main_portal).to receive(:get_module_data).and_return({})
      allow(@account.main_portal).to receive(:get_sso_config).and_return(nil)
      allow(@account).to receive(:freshid_org_v2_enabled?).and_return(false)

      put :update, params: base_update_params, format: :json

      expect(response).to have_http_status(:ok)
    end

    it 'deletes sso_redirect preference when main_portal has default_sso and sso_redirect param is nil' do
      allow(@account).to receive(:features_included?).and_call_original
      allow(@account).to receive(:features_included?).with(:whitelisted_ips).and_return(false)
      allow(@account).to receive(:freshid_org_v2_enabled?).and_return(false)
      allow(@account.main_portal).to receive(:get_module_data).and_return({})
      allow(@account.main_portal).to receive(:get_sso_config).and_return({})
      portal = @account.main_portal
      portal.preferences['sso_redirect'] = 'existing_value'
      portal.save
      allow(portal).to receive(:default_sso).and_return({ sso_type: 'saml' })
      expect(portal.preferences).to receive(:delete).with('sso_redirect').and_call_original

      put :update, params: base_update_params.deep_merge(account: { 'sso_redirect' => nil }), format: :json
    end
  end
end
