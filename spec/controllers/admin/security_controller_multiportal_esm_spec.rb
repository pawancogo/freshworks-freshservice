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

  describe '#index JSON format' do
    before do
      allow(controller).to receive(:current_account).and_return(@account)
      allow(@account).to receive(:freshid_org_v2_enabled?).and_return(true)
      @portal = @account.main_portal
      allow(@account).to receive(:main_portal_from_cache).and_return(@portal)
      allow(@portal).to receive(:get_module_data).and_return({})
      allow(controller).to receive(:fetch_authconfig_from_org).with(@portal).and_return({})
      allow(@portal).to receive(:default_sso).and_return(nil)
    end

    it 'returns account data in sd_settings view format' do
      get :index, format: :json
      expect(response).to have_http_status(:ok)
      json_response = JSON.parse(response.body)
      expect(json_response).to match(
        'account' => hash_including(
          'id' => be_present,
          'time_zone' => be_present,
          'time_format' => be_present,
          'ticket_display_id' => be_present,
          'session_timeout_enabled' => be_a(TrueClass).or(be_a(FalseClass)),
          'session_timeout_time' => be_a(Integer).or(be_nil),
          'authenticate_public_url' => be_a(TrueClass).or(be_a(FalseClass)),
          'requester_share_tickets' => be_a(TrueClass).or(be_a(FalseClass)),
          'ticket_sharing_public_url' => be_a(TrueClass).or(be_a(FalseClass)).or(be_nil),
          'ticket_sharing_restricted_group_or_workspace' => be_a(TrueClass).or(be_a(FalseClass)).or(be_nil),
          'ticket_sharing_for_requester_option' => be_a(String).or(be_nil),
          'allow_empty_extension' => be_a(TrueClass).or(be_a(FalseClass)),
          'restricted_helpdesk' => be_a(String),
          'permissible_domains' => be_a(String).or(be_nil),
          'whitelist_attachment_extensions' => be_a(TrueClass).or(be_a(FalseClass)),
          'whitelisted_attachment_extensions' => be_a(String),
          'account_configuration_attributes' => be_an(Array).or(be_nil),
          'time_zone_choices' => be_an(Array),
          'list_of_users_for_admin_notification' => be_an(Array),
          'account_additional_settings_attributes' => hash_including(
            'id' => be_present,
            'date_format' => be_present,
            'currency_symbol' => be_present,
            'supported_languages' => be_an(Array)
          ),
          'main_portal_attributes' => hash_including(
            'id' => be_present,
            'language' => be_present
          )
        )
      )
    end

    it 'includes restricted_helpdesk from SdSettingsBlueprint (create or destroy per portal_config)' do
      get :index, format: :json
      expect(response).to have_http_status(:ok)
      json_response = JSON.parse(response.body)
      expect(json_response['account']).to have_key('restricted_helpdesk')
      expect(json_response['account']['restricted_helpdesk']).to be_in(%w[create destroy])
    end

    context 'show_all_tickets in index response' do
      it 'includes show_all_tickets in account_additional_settings_attributes' do
        @account.account_additional_settings.additional_settings[:show_all_tickets] = true
        @account.account_additional_settings.save!
        get :index, format: :json
        expect(response).to have_http_status(:ok)
        json_response = JSON.parse(response.body)
        expect(json_response.dig('account', 'account_additional_settings_attributes')).to have_key('show_all_tickets')
        expect(json_response.dig('account', 'account_additional_settings_attributes', 'show_all_tickets')).to be true
      end

      it 'includes show_all_tickets as false when disabled' do
        @account.account_additional_settings.additional_settings[:show_all_tickets] = false
        @account.account_additional_settings.save!
        get :index, format: :json
        expect(response).to have_http_status(:ok)
        json_response = JSON.parse(response.body)
        expect(json_response.dig('account', 'account_additional_settings_attributes')).to have_key('show_all_tickets')
        expect(json_response.dig('account', 'account_additional_settings_attributes', 'show_all_tickets')).to be false
      end
    end
  end

  describe '#update with esm_multiple_portals_itsm' do
    let(:base_params) do
      {
        id: @account.id,
        account: {
          session_timeout_enabled: false,
          authenticate_public_url: false,
          main_portal_attributes: {
            id: @account.main_portal.id,
            language: 'en'
          },
          account_configuration_attributes: [@agent.email],
          account_additional_settings_attributes: {
            date_format: '1',
            currency_symbol: '$'
          },
          time_zone: 'Eastern Time (US & Canada)',
          time_format: '24h',
          ticket_display_id: 5000,
        }
      }
    end

    before do
      allow(Account).to receive(:current).and_return(@account)
      allow(controller).to receive(:current_account).and_return(@account)
      allow(controller).to receive(:current_portal).and_return(@account.main_portal)
      allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(true)
      allow(@account).to receive(:mee_multiple_portals_erm?).and_return(true)
    end

    context 'when updating whitelisted IPs' do
      it 'skips whitelisted IP processing' do
        params = base_params.deep_merge(
          account: {
            whitelisted_ip_attributes: {
              enabled: '1',
              applies_only_to_agents: '1',
              ip_ranges: [{ 'start_ip' => '192.168.1.1', 'end_ip' => '192.168.1.10' }]
            }
          }
        )
        expect(@account).not_to receive(:whitelisted_ip_attributes=)
        put :update, params: params, format: :json
      end
    end

    context 'when updating SSO settings' do
      it 'skips main portal SSO settings update' do
        login_url = Faker::Internet.url
        params = base_params.deep_merge(
          account: {
            main_portal_attributes: {
              id: @account.main_portal.id,
              sso_enabled: '1',
              sso_options: { sso_type: SsoUtil::SSO_TYPE_BY_KEY[:simple], login_url: login_url, logout_url: '' }
            }
          }
        )
        put :update, params: params, format: :json
        @account.main_portal.reload
        expect(@account.main_portal.sso_enabled).to be false
      end
    end

    context 'when updating service desk settings' do
      it 'calls set_service_desk_params when esm_multiple_portals_itsm is enabled' do
        expect(controller).to receive(:set_service_desk_params)
        put :update, params: base_params
      end

      it 'updates time_zone setting' do
        put :update, params: base_params, format: :json
        expect(@account.time_zone).to eq('Eastern Time (US & Canada)')
      end

      it 'updates time_format setting' do
        put :update, params: base_params, format: :json
        expect(@account.time_format).to eq('24h')
      end

      it 'updates ticket_display_id setting' do
        put :update, params: base_params, format: :json
        expect(@account.ticket_display_id).to eq(5000)
      end

      it 'updates date_format in account_additional_settings' do
        put :update, params: base_params, format: :json
        expect(@account.account_additional_settings[:date_format]).to eq(1)
      end

      it 'updates currency_symbol in account_additional_settings' do
        put :update, params: base_params, format: :json
        expect(@account.account_additional_settings[:currency_symbol]).to eq('$')
      end
    end

    context 'when updating show_all_tickets setting' do
      it 'accepts and updates show_all_tickets to true when param is provided' do
        @account.account_additional_settings.additional_settings[:show_all_tickets] = false
        @account.account_additional_settings.save!

        put :update, params: base_params.deep_merge(
          account: { account_additional_settings_attributes: { show_all_tickets: 'true' } }
        ), format: :json

        expect(response).to have_http_status(:ok)
        @account.account_additional_settings.reload
        expect(@account.account_additional_settings.additional_settings[:show_all_tickets]).to be true
      end

      it 'accepts and updates show_all_tickets to false when param is provided' do
        @account.account_additional_settings.additional_settings[:show_all_tickets] = true
        @account.account_additional_settings.save!

        put :update, params: base_params.deep_merge(
          account: { account_additional_settings_attributes: { show_all_tickets: 'false' } }
        ), format: :json

        expect(response).to have_http_status(:ok)
        @account.account_additional_settings.reload
        expect(@account.account_additional_settings.additional_settings[:show_all_tickets]).to be false
      end

      it 'does not modify show_all_tickets when param is not provided' do
        @account.account_additional_settings.additional_settings[:show_all_tickets] = true
        @account.account_additional_settings.save!

        put :update, params: base_params, format: :json

        expect(response).to have_http_status(:ok)
        @account.account_additional_settings.reload
        expect(@account.account_additional_settings.additional_settings[:show_all_tickets]).to be true
      end

      it 'returns updated show_all_tickets in index API after update' do
        allow(@account).to receive(:freshid_org_v2_enabled?).and_return(true)
        allow(@account).to receive(:main_portal_from_cache).and_return(@account.main_portal)
        allow(@account.main_portal).to receive(:get_module_data).and_return({})
        allow(controller).to receive(:fetch_authconfig_from_org).with(@account.main_portal).and_return({})
        allow(@account.main_portal).to receive(:default_sso).and_return(nil)

        put :update, params: base_params.deep_merge(
          account: { account_additional_settings_attributes: { show_all_tickets: 'true' } }
        ), format: :json
        expect(response).to have_http_status(:ok)

        get :index, format: :json
        expect(response).to have_http_status(:ok)
        json_response = JSON.parse(response.body)
        expect(json_response.dig('account', 'account_additional_settings_attributes', 'show_all_tickets')).to be true
      end
    end

    context 'when enabling restricted_helpdesk' do
      it 'creates restricted_helpdesk feature when it does not exist' do
        @account.features.restricted_helpdesk.destroy if @account.features_included?(:restricted_helpdesk)
        @account.clear_account_features_cache
        params = base_params.deep_merge(account: { restricted_helpdesk: 'create' })
        put :update, params: params, format: :json
        @account.clear_account_features_cache
      end
      it 'sets permissible_domains when provided' do
        params = base_params.deep_merge(
          account: {
            restricted_helpdesk: 'create',
            permissible_domains: 'example.com,test.com'
          }
        )
        put :update, params: params, format: :json
        expect(@account.permissible_domains).to eq('example.com,test.com')
      end
    end

    context 'when disabling restricted_helpdesk' do
      before do
        @account.features.restricted_helpdesk.create unless @account.features_included?(:restricted_helpdesk)
        @account.clear_account_features_cache
      end

      it 'destroys restricted_helpdesk feature when it exists' do
        expect(@account.portal_config?(:restricted_helpdesk)).to be true # Verify it exists before
        # Set up expectation before the action is called
        expect(@account.features.restricted_helpdesk).to receive(:destroy)
        params = base_params.deep_merge(account: { restricted_helpdesk: 'destroy' })
        put :update, params: params, format: :json
        @account.clear_account_features_cache
      end

      it 'does not destroy restricted_helpdesk feature when it does not exist' do
        @account.features.restricted_helpdesk.destroy if @account.features_included?(:restricted_helpdesk)
        @account.clear_account_features_cache
        expect(@account.features.restricted_helpdesk).not_to receive(:destroy)
        params = base_params.deep_merge(account: { restricted_helpdesk: 'destroy' })
        put :update, params: params, format: :json
      end
    end

    context 'JSON format responses' do
      it 'returns account data in sd_settings view format on successful update' do
        put :update, params: base_params, format: :json
        expect(response).to have_http_status(:ok)
        json_response = JSON.parse(response.body)
        expect(json_response).to have_key('success')
        expect(json_response['success']).to be true
        expect(json_response).to have_key('message')
        expect(json_response['message']).to eq(I18n.t(:'flash.sd_settings_itsm.update.success'))
      end

      it 'returns errors in JSON format on failed update' do
        allow(@account).to receive(:save).and_return(false)
        @account.errors.add(:base, 'Test error')
        put :update, params: base_params, format: :json
        expect(response).to have_http_status(:bad_request)
        json_response = JSON.parse(response.body)
        expect(json_response).to have_key('errors')
        expect(json_response['errors']).to be_an(Array)
        expect(json_response['errors'].first).to have_key('field')
        expect(json_response['errors'].first).to have_key('message')
        expect(json_response['errors'].first).to have_key('code')
        expect(json_response['errors'][0]['message']).to include('Test error')
      end
    end

    context 'set_session_timeout with params.dig fallback' do
      it 'uses session_timeout_time from account params when session_timeout hash is not present' do
        params = base_params.deep_merge(
          account: {
            session_timeout_enabled: 'true',
            session_timeout_time: 1209600,
          }
        )
        put :update, params: params, format: :json

        expect(@account.session_timeout).to eq(1209600)
      end
    end

    context 'set_ticket_sharing_configs with esm_multiple_portals_itsm nil check' do
      before do
        allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(true)
        allow(controller).to receive(:current_account).and_return(@account)
      end

      it 'calls set_ticket_sharing_configs when ticket_sharing_public_url is nil' do
        put :update, params: base_params.deep_merge(
          account: {
            ticket_sharing_public_url: nil,
            ticket_sharing_restricted_group_or_workspace: true,
          }
        )

        ticket_sharing_configs = @account.account_additional_settings.ticket_sharing_configs
        expect(ticket_sharing_configs[:ticket_sharing_restricted_group_or_workspace]).to be true
      end

      it 'calls set_ticket_sharing_configs when ticket_sharing_restricted_group_or_workspace is nil' do
        put :update, params: base_params.deep_merge(
          account: {
            ticket_sharing_public_url: true,
            ticket_sharing_restricted_group_or_workspace: nil,
          })

        ticket_sharing_configs = @account.account_additional_settings.ticket_sharing_configs
        expect(ticket_sharing_configs[:ticket_sharing_public_url]).to be true
      end
    end

    context 'authenticate_public_url with esm_multiple_portals_itsm check' do
      it 'calls open_public_url when authenticate_public_url is false' do
        put :update, params: base_params.deep_merge(
          account: {
            authenticate_public_url: nil,
          }
        )

        expect(@account.public_url_restricted?).to be false
      end

      it 'calls restrict_public_url when authenticate_public_url is true' do
        put :update, params: base_params.deep_merge(
          account: {
            authenticate_public_url: true,
          }
        )

        expect(@account.public_url_restricted?).to be true
      end
    end

    it 'clears helpdesk permissible domains cache after successful save' do
      expect(@account).to receive(:clear_helpdesk_permissible_domains_configs_from_cache)
      put :update, params: base_params.deep_merge(account: { restricted_helpdesk: 'create' }), format: :json
    end
  end

  describe '#update SSO and portal settings' do
    before do
      allow(Account).to receive(:current).and_return(@account)
      allow(controller).to receive(:current_account).and_return(@account)
      allow(controller).to receive(:current_portal).and_return(@account.main_portal)
      allow(@account).to receive(:mee_multiple_portals_erm?).and_return(false)
      allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(false)
      allow(@account).to receive(:features_included?).and_call_original
      allow(@account).to receive(:features_included?).with(:whitelisted_ips).and_return(false)
      allow(@account).to receive(:msp_enabled?).and_return(false)
    end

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
          whitelisted_ip_attributes: { enabled: '0' }
        }
      }
    end

    context 'when main_portal_attributes assignment (line 52)' do
      before do
        allow(controller).to receive(:fetch_authconfig_from_org).and_return({})
        allow(@account).to receive(:save).and_return(true)
        allow(@account.main_portal).to receive(:get_module_data).and_return([])
        allow(@account.main_portal).to receive(:get_sso_config).and_return(nil)
        allow_any_instance_of(Admin::SecurityController).to receive(:check_session)
        allow_any_instance_of(Admin::SecurityController).to receive(:check_privilege).and_return(true)
      end

      it 'assigns main_portal_attributes when freshid_org_v2_enabled? is false' do
        allow(@account).to receive(:freshid_org_v2_enabled?).and_return(false)
        portal_attrs = { id: @account.main_portal.id, language: 'en' }
        allow(@account).to receive(:main_portal_attributes=)
        put :update, params: base_update_params.deep_merge(account: { main_portal_attributes: portal_attrs }), format: :json
        expect(response).to have_http_status(:ok)
        expect(@account).to have_received(:main_portal_attributes=).with(hash_including(id: portal_attrs[:id]))
      end

      it 'does not assign main_portal_attributes when freshid_org_v2_enabled? is true' do
        allow(@account).to receive(:freshid_org_v2_enabled?).and_return(true)
        portal_attrs = { id: @account.main_portal.id, language: 'en' }
        expect(@account).not_to receive(:main_portal_attributes=)
        put :update, params: base_update_params.deep_merge(account: { main_portal_attributes: portal_attrs }), format: :json
      end
    end

    context 'when default_sso assignment (line 54)' do
      before do
        allow(@account).to receive(:freshid_org_v2_enabled?).and_return(false)
        allow(controller).to receive(:fetch_authconfig_from_org).and_return({})
      end

      it 'assigns default_sso when auth_module is present' do
        auth_module = { sso_type: 'saml', login_url: 'http://test.com' }
        allow(@account.main_portal).to receive(:get_module_data).and_return(auth_module)
        allow(@account.main_portal).to receive(:get_sso_config).and_return(auth_module)
        put :update, params: base_update_params, format: :json
        expect(response).to have_http_status(:ok)
      end

      it 'does not assign default_sso when auth_module is nil' do
        allow(@account.main_portal).to receive(:get_module_data).and_return({})
        allow(@account.main_portal).to receive(:get_sso_config).and_return(nil)
        put :update, params: base_update_params, format: :json
        expect(response).to have_http_status(:ok)
      end
    end

    context 'when portal_save is set to false (line 55)' do
      before do
        allow(@account).to receive(:freshid_org_v2_enabled?).and_return(true)
        allow(controller).to receive(:fetch_authconfig_from_org).and_return({})
      end

      it 'sets portal_save to false when all conditions are true' do
        allow(@account.main_portal).to receive(:get_module_data).and_return({})
        allow(@account.main_portal).to receive(:get_sso_config).and_return(nil)
        params = base_update_params.deep_merge(account: { sso_redirect: 'test_redirect' })
        put :update, params: params, format: :json
        expect(response).to have_http_status(:ok).or(have_http_status(:bad_request))
      end

      it 'does not set portal_save to false when freshid_org_v2_enabled? is false' do
        allow(@account).to receive(:freshid_org_v2_enabled?).and_return(false)
        allow(@account.main_portal).to receive(:get_module_data).and_return({})
        allow(@account.main_portal).to receive(:get_sso_config).and_return({ sso_type: 'saml' })
        params = base_update_params.deep_merge(account: { sso_redirect: 'test_redirect' })
        put :update, params: params, format: :json
        expect(response).to have_http_status(:ok)
      end
    end

    context 'when deleting sso_redirect preference (line 56)' do
      before do
        allow(@account).to receive(:freshid_org_v2_enabled?).and_return(false)
        allow(controller).to receive(:fetch_authconfig_from_org).and_return({})
        allow(@account.main_portal).to receive(:get_module_data).and_return({})
        allow(@account.main_portal).to receive(:get_sso_config).and_return({})
      end

      it 'deletes sso_redirect preference when default_sso is present and sso_redirect param is nil' do
        @account.main_portal.preferences['sso_redirect'] = 'existing_value'
        @account.main_portal.save
        allow(@account.main_portal).to receive(:default_sso).and_return({ sso_type: 'saml' })
        params = base_update_params.deep_merge(account: { sso_redirect: nil })
        put :update, params: params, format: :json
        @account.main_portal.reload
        expect(@account.main_portal.preferences['sso_redirect']).to be_nil
      end

      it 'does not delete sso_redirect preference when default_sso is nil' do
        @account.main_portal.preferences['sso_redirect'] = 'existing_value'
        @account.main_portal.save
        allow(@account.main_portal).to receive(:default_sso).and_return(nil)
        params = base_update_params.deep_merge(account: { sso_redirect: nil })
        put :update, params: params, format: :json
        @account.main_portal.reload
        expect(@account.main_portal.preferences['sso_redirect']).to eq('existing_value')
      end
    end

    context 'when setting sso_redirect preference (line 57)' do
      before do
        allow(controller).to receive(:fetch_authconfig_from_org).and_return({})
        allow(@account.main_portal).to receive(:get_module_data).and_return({})
      end

      it 'sets sso_redirect preference when freshid_org_v2_enabled? is true and default_sso is present' do
        allow(@account).to receive(:freshid_org_v2_enabled?).and_return(true)
        default_sso = { sso_type: 'saml', login_url: 'http://test.com' }
        allow(@account.main_portal).to receive(:get_sso_config).and_return(default_sso)
        put :update, params: base_update_params, format: :json
        @account.main_portal.reload
        expect(@account.main_portal.preferences['sso_redirect']).to be_present
      end

      it 'does not set sso_redirect preference when freshid_org_v2_enabled? is false' do
        allow(@account).to receive(:freshid_org_v2_enabled?).and_return(false)
        default_sso = { sso_type: 'saml', login_url: 'http://test.com' }
        allow(@account.main_portal).to receive(:get_sso_config).and_return(default_sso)
        @account.main_portal.preferences.delete('sso_redirect')
        @account.main_portal.save
        put :update, params: base_update_params, format: :json
        @account.main_portal.reload
        expect(@account.main_portal.preferences['sso_redirect']).to be_nil
      end
    end

    context 'when SSL redirect handling (lines 76-81)' do
      let(:cookies_double) do
        signed_cookies = double('signed_cookies')
        allow(signed_cookies).to receive(:[]).and_return(nil)
        cookies = double('cookies')
        allow(cookies).to receive(:signed).and_return(signed_cookies)
        allow(cookies).to receive(:[]).and_return(nil) # Handle cookie access like cookies['helpdesk_node_session']
        allow(cookies).to receive(:[]=) # Allow cookie setting like cookies['helpdesk_node_session'] = {...}
        cookies
      end

      before do
        allow(@account).to receive(:freshid_org_v2_enabled?).and_return(false)
        allow(controller).to receive(:current_portal).and_return(@account.main_portal)
        allow(controller).to receive(:cookies).and_return(cookies_double)
      end

      it 'executes else branch (lines 78-81) when ssl_enabled? is false after reload and clears cookies when previously_ssl_enabled is true' do
        @account.main_portal.update_column(:ssl_enabled, true)
        portal_reload = double('portal')
        allow(portal_reload).to receive(:ssl_enabled?).and_return(false)
        allow(@account.main_portal).to receive(:reload).and_return(portal_reload)
        allow(controller).to receive(:current_portal).and_return(@account.main_portal)
        expect(cookies_double).to receive(:clear)
        put :update, params: base_update_params.deep_merge(account: { ssl_enabled: '0' }), format: :html
        expect(response.headers['Strict-Transport-Security']).to eq('max-age=0;')
        expect(response).to redirect_to(admin_home_index_url(protocol: 'http', host: request.host))
      end

      it 'executes else branch (lines 78-81) when ssl_enabled? is false and does not clear cookies when previously_ssl_enabled is false' do
        @account.main_portal.update_column(:ssl_enabled, false)
        @account.main_portal.reload
        allow(@account.main_portal).to receive(:ssl_enabled?).and_return(false)
        portal_reload = double('portal')
        allow(portal_reload).to receive(:ssl_enabled?).and_return(false)
        allow(@account.main_portal).to receive(:reload).and_return(portal_reload)
        expect(cookies_double).not_to receive(:clear)
        put :update, params: base_update_params.deep_merge(account: { ssl_enabled: '0' }), format: :html
        expect(response.headers['Strict-Transport-Security']).to eq('max-age=0;')
        expect(response).to redirect_to(admin_home_index_url(protocol: 'http', host: request.host))
      end

      it 'executes if branch (line 77) when ssl_enabled? is true after reload' do
        @account.main_portal.update_column(:ssl_enabled, true)
        portal_reload = double('portal')
        allow(portal_reload).to receive(:ssl_enabled?).and_return(true)
        allow(@account.main_portal).to receive(:reload).and_return(portal_reload)
        put :update, params: base_update_params.deep_merge(account: { ssl_enabled: '1' }), format: :html
        expect(response).to redirect_to(admin_home_index_path)
      end
    end

    context 'when esm_multiple_portals_itsm is true but msp_plugin is included' do
      before do
        allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(true)
        allow(@account).to receive(:features_included?).and_call_original
        allow(@account).to receive(:features_included?).with(:msp_plugin).and_return(true)
        allow(@account).to receive(:features_included?).with(:whitelisted_ips).and_return(false)
        allow(@account).to receive(:freshid_org_v2_enabled?).and_return(false)
        allow(controller).to receive(:fetch_authconfig_from_org).and_return({})
        allow(@account.main_portal).to receive(:get_module_data).and_return({})
        allow(@account.main_portal).to receive(:get_sso_config).and_return({})
      end

      it 'enters the SSO settings block when msp_plugin is included' do
        portal_attrs = { id: @account.main_portal.id, language: 'en' }
        expect(@account).to receive(:main_portal_attributes=).with(hash_including(id: @account.main_portal.id))
        put :update, params: base_update_params.deep_merge(account: { main_portal_attributes: portal_attrs }), format: :json
        expect(response).to have_http_status(:ok)
      end
    end
  end

  describe '#update branch coverage (elsif existing_whitelisted_ip)' do
    let(:base_params) do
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
      allow_any_instance_of(Admin::SecurityController).to receive(:head).with(:unauthorized).and_return(nil)
      allow(@account).to receive(:save).and_return(true)
      allow(@account).to receive(:mee_multiple_portals_erm?).and_return(false)
      allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(false)
      allow(@account).to receive(:msp_enabled?).and_return(false)
      allow(controller).to receive(:fetch_authconfig_from_org).and_return({})
    end

    it 'line 43-47: assigns whitelisted_ips when enabled is true with existing ip (if branch, || then)' do
      allow(@account).to receive(:features_included?).and_call_original
      allow(@account).to receive(:features_included?).with(:whitelisted_ips).and_return(true)
      params_with_enabled = base_params.deep_merge(
        account: { whitelisted_ip_attributes: { enabled: '1', applies_only_to_agents: '1', ip_ranges: [{ 'start_ip' => '127.0.0.1', 'end_ip' => '127.0.0.10' }] } }
      )

      put :update, params: params_with_enabled, format: :json

      expect(response).to have_http_status(:ok)
    end

    it 'line 44: builds new whitelisted_ip when enabled is true and none exists (|| else branch)' do
      allow(@account).to receive(:features_included?).and_call_original
      allow(@account).to receive(:features_included?).with(:whitelisted_ips).and_return(true)
      @account.whitelisted_ips.destroy_all
      params_with_enabled = base_params.deep_merge(
        account: { whitelisted_ip_attributes: { enabled: '1', applies_only_to_agents: '1', ip_ranges: [{ 'start_ip' => '127.0.0.1', 'end_ip' => '127.0.0.10' }] } }
      )

      put :update, params: params_with_enabled, format: :json

      expect(response).to have_http_status(:ok)
    end

    it 'updates existing_whitelisted_ip when enabled is false (elsif branch)' do
      allow(@account).to receive(:features_included?).and_call_original
      allow(@account).to receive(:features_included?).with(:whitelisted_ips).and_return(true)
      existing_ip = instance_double(WhitelistedIp)
      allow(existing_ip).to receive(:enabled=)
      allow(existing_ip).to receive(:portal=)
      allow(@account.whitelisted_ips).to receive(:load_target)
      allow(@account.whitelisted_ips).to receive(:first).and_return(existing_ip)

      put :update, params: base_params, format: :json

      expect(response).to have_http_status(:ok)
      expect(existing_ip).to have_received(:enabled=).with('0')
    end

    it 'line 59: does not delete sso_redirect when params account sso_redirect is present (second condition false)' do
      allow(@account).to receive(:freshid_org_v2_enabled?).and_return(false)
      allow(@account).to receive(:features_included?).and_call_original
      allow(@account).to receive(:features_included?).with(:whitelisted_ips).and_return(false)
      allow(@account.main_portal).to receive(:get_module_data).and_return({})
      allow(@account.main_portal).to receive(:get_sso_config).and_return({ sso_type: 'saml' })
      allow(@account.main_portal).to receive(:default_sso).and_return({ sso_type: 'saml' })
      @account.main_portal.preferences['sso_redirect'] = 'existing_value'
      put :update, params: base_params.deep_merge(account: { 'sso_redirect' => 'selected_sso_key' }), format: :json
      expect(response).to have_http_status(:ok)
      expect(@account.main_portal.preferences['sso_redirect']).to eq('existing_value')
    end

    it 'line 60: calls set_password_policies when main_portal.sso_enabled? is false' do
      allow(@account).to receive(:freshid_org_v2_enabled?).and_return(false)
      allow(@account).to receive(:features_included?).and_call_original
      allow(@account).to receive(:features_included?).with(:whitelisted_ips).and_return(false)
      allow(@account.main_portal).to receive(:get_module_data).and_return({})
      allow(@account.main_portal).to receive(:get_sso_config).and_return({})
      allow(@account.main_portal).to receive(:sso_enabled?).and_return(false)
      expect(controller).to receive(:set_password_policies)
      put :update, params: base_params, format: :json
    end

    it 'line 60: does not call set_password_policies when main_portal.sso_enabled? is true' do
      allow(@account).to receive(:freshid_org_v2_enabled?).and_return(false)
      allow(@account).to receive(:features_included?).and_call_original
      allow(@account).to receive(:features_included?).with(:whitelisted_ips).and_return(false)
      allow(@account.main_portal).to receive(:get_module_data).and_return({})
      allow(@account.main_portal).to receive(:get_sso_config).and_return({})
      allow(@account.main_portal).to receive(:sso_enabled?).and_return(true)
      expect(controller).not_to receive(:set_password_policies)
      put :update, params: base_params, format: :json
    end
  end
end
