# frozen_string_literal: true

require_relative '../../integration_spec_helper'

RSpec.describe 'API for service desk settings update', type: :request do
  # Test user fixture - should be an admin user with permissions to update settings
  let(:user) do
    User.find_by(email: 'sample@freshservice.com')
  end

  # Base headers for HTTP requests
  let(:headers) do
    {
      'Content-Type' => 'application/json',
      'Accept' => 'application/json'
    }
  end

  # Store account reference for use in test examples
  let(:account) { Account.current }

  # Helper method to create a requester via API
  #
  # @param requester_attrs [Hash] Attributes for the requester (e.g., first_name, primary_email)
  # @param headers [Hash] HTTP headers for the request (defaults to auth_headers)
  # @return [User] The created requester user
  def create_requester_via_api(requester_attrs:, headers: auth_headers)
    account.make_current
    post '/api/v2/requesters', params: { api_contact: requester_attrs }.to_json, headers: headers
    expect(response).to have_http_status(:created)
    json_response = JSON.parse(response.body)
    requester_id = json_response['requester']['id']
    account.users.find(requester_id)
  end

  # Helper method to signup a user via API
  #
  # @param user_attrs [Hash] Attributes for the user (e.g., email, first_name, last_name)
  # @param headers [Hash] HTTP headers for the request (defaults to headers)
  # @return [Hash] Response hash with status and user if created
  def signup_via_api(user_attrs:, headers: self.headers)
    signup_params = { user: user_attrs }
    signup_headers = headers.dup
    signup_headers.delete('Content-Type')
    post '/support/signup', params: signup_params, headers: signup_headers
    {
      status: response.status,
      user: account.users.find_by(email: user_attrs[:email])
    }
  end

  def get_csrf_token(path:, headers: self.headers)
    html_headers = headers.dup
    html_headers['Accept'] = 'text/html'
    html_headers.delete('Content-Type')
    get path, headers: html_headers
    csrf_token = nil
    csrf_token ||= session[:_csrf_token] if session
    {
      csrf_token: csrf_token,
      cookie: response.headers['Set-Cookie']
    }
  end

  def login_via_api(email:, password:, headers: self.headers)
    csrf_data = get_csrf_token(path: '/support/login', headers: headers)
    login_headers = headers.dup
    login_headers.delete('Content-Type')
    login_headers['Accept'] = 'text/html'
    login_headers['X-CSRF-Token'] = csrf_data[:csrf_token] if csrf_data[:csrf_token]
    login_headers['Cookie'] = csrf_data[:cookie] if csrf_data[:cookie]
    login_params = {
      user_session: {
        email: email,
        password: password
      },
      authenticity_token: csrf_data[:csrf_token]
    }
    post '/support/login', params: login_params, headers: login_headers
    { status: response.status }
  end

  before do
    # Set up account context
    make_account_current do
      enable_flag('esm_multiple_portals_itsm')
      enable_flag('mee_multiple_portals_erm')
    end
  end

  describe 'PUT /admin/security/:id' do
    # Base update params with minimal required fields for esm_multiple_portals_itsm flag
    let(:update_params) do
      {
        account: {
            session_timeout_enabled: 'false',
            authenticate_public_url: '0',
            main_portal_attributes: {
              id: account.main_portal.id,
              language: 'en'
            },
            account_configuration_attributes: [user.email],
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

    # Authorization headers - can be overridden in individual tests
    let(:auth_headers) do
      headers.merge('Authorization' => generate_authorization_header(user))
    end

    context 'when updating time settings' do
      it 'updates time zone', testID: 'TC-61801191' do
        params = update_params.deep_merge({
          account: {
            time_zone: 'Indiana (East)'
          }
        })
        put "/admin/security/#{account.id}.json", params: params.to_json, headers: auth_headers
        expect(response).to have_http_status(:ok)
        account.reload
        expect(account.time_zone).to eq('Indiana (East)')
      end

      it 'updates time format', testID: 'TC-61801189' do
        params = update_params.deep_merge({
          account: {
            time_format: '24h'
          }
        })
        put "/admin/security/#{account.id}.json", params: params.to_json, headers: auth_headers
        expect(response).to have_http_status(:ok)
        account.reload
        expect(account.account_additional_settings.additional_settings[:time_format]).to eq('24h')
      end
    end

    context 'when updating ticket display ID' do
      it 'updates ticket display ID', testID: 'TC-61801192' do
        params = update_params.deep_merge({
          account: {
            ticket_display_id: 99
          }
        })
        put "/admin/security/#{account.id}.json", params: params.to_json, headers: auth_headers
        expect(response).to have_http_status(:ok)
        account.reload
        expect(account.ticket_display_id).to eq(99)
      end
    end

    context 'when updating ticket sharing settings' do
      it 'enables ticket sharing with public URL', testID: 'TC-61801199' do
        params = update_params.deep_merge({
          account: {
            ticket_sharing_public_url: true,
            ticket_sharing_restricted_group_or_workspace: true,
            requester_share_tickets: true,
            ticket_sharing_for_requester_option: 'all_users'
          }
        })
        put "/admin/security/#{account.id}.json", params: params.to_json, headers: auth_headers
        expect(response).to have_http_status(:ok)
        additional_settings = account.account_additional_settings.reload.additional_settings
        expect(additional_settings[:ticket_sharing_public_url]).to be(true)
        expect(additional_settings[:ticket_sharing_restricted_group_or_workspace]).to be(true)
        expect(additional_settings[:ticket_sharing_for_requester_option]).to eq('all_users')
        expect(account.features_included?(:requester_share_tickets)).to be(true)
      end

      it 'disables ticket sharing settings', testID: 'TC-61801200' do
        params = update_params.deep_merge({
          account: {
            ticket_sharing_public_url: false,
            ticket_sharing_restricted_group_or_workspace: false,
            requester_share_tickets: false
          }
        })
        put "/admin/security/#{account.id}.json", params: params.to_json, headers: auth_headers
        expect(response).to have_http_status(:ok)
        account.reload
        additional_settings = account.account_additional_settings.reload.additional_settings
        account.clear_account_features_cache
        expect(additional_settings[:ticket_sharing_public_url]).to be(false)
        expect(additional_settings[:ticket_sharing_restricted_group_or_workspace]).to be(false)
        expect(account.features_included?(:requester_share_tickets)).to be(false)
      end
    end

    context 'when updating attachment extension settings' do
      it 'updates attachment extension whitelist settings', testID: 'TC-61801210' do
        params = update_params.deep_merge({
          account: {
            allow_empty_extension: true,
            whitelist_attachment_extensions: true,
            whitelisted_attachment_extensions: '.pdf,.txt'
          }
        })
        put "/admin/security/#{account.id}.json", params: params.to_json, headers: auth_headers
        expect(response).to have_http_status(:ok)
        account.make_current
        Config.clear_cache_for(:whitelisted_attachment_extensions)
        account.unset_whitelisted_extensions
        expect(account.allow_empty_extension?).to be(true)
        expect(account.whitelisted_attachment_extensions?).to be(true)
        expect(account.whitelisted_attachment_extensions).to eq(['.pdf', '.txt'])
      end
    end

    context 'when updating additional settings' do
      it 'updates date format', testID: 'TC-61801188' do
        params = update_params.deep_merge({
          account: {
            account_additional_settings_attributes: {
              date_format: '3'
            }
          }
        })
        put "/admin/security/#{account.id}.json", params: params.to_json, headers: auth_headers
        expect(response).to have_http_status(:ok)
        account.reload
        expect(account.account_additional_settings.date_format).to eq(3)
      end

      it 'updates currency symbol', testID: 'TC-61801190' do
        params = update_params.deep_merge({
          account: {
            account_additional_settings_attributes: {
              currency_symbol: '฿'
            }
          }
        })
        put "/admin/security/#{account.id}.json", params: params.to_json, headers: auth_headers
        expect(response).to have_http_status(:ok)
        account.reload
        expect(account.account_additional_settings.currency_symbol).to eq('฿')
      end
    end

    context 'when updating notification emails' do
      it 'updates notification emails', testID: 'TC-61801227' do
        params = update_params.deep_merge({
          account: {
            account_configuration_attributes: [user.email]
          }
        })
        put "/admin/security/#{account.id}.json", params: params.to_json, headers: auth_headers
        expect(response).to have_http_status(:ok)
        account.reload
        expect(account.account_configuration.reload.contact_info[:notification_emails]).to eq([user.email])
      end
    end

    context 'when updating portal attributes' do
      it 'updates main portal language', testID: 'TC-61801186' do
        params = update_params.deep_merge({
          account: {
            main_portal_attributes: {
              id: account.main_portal.id,
              language: 'en'
            }
          }
        })
        put "/admin/security/#{account.id}.json", params: params.to_json, headers: auth_headers
        expect(response).to have_http_status(:ok)
        main_portal = account.main_portal.reload
        expect(main_portal.language).to eq('en')
      end
    end

    context 'when creating requester with inherited settings' do
      before do
        params = update_params.deep_merge({
          account: {
            time_zone: 'Indiana (East)',
            time_format: '24h',
            main_portal_attributes: {
              id: account.main_portal.id,
              language: 'en'
            }
          }
        })
        put "/admin/security/#{account.id}.json", params: params.to_json, headers: auth_headers
      end
      let(:requester_attributes) do
        {
          first_name: 'Jane',
          primary_email: 'jane@example.com'
        }
      end
      let(:created_requester) do
        create_requester_via_api(requester_attrs: requester_attributes, headers: auth_headers)
      end
      it 'inherits language from account settings', testID: 'TC-61801186' do
        expect(created_requester.language).to eq('en')
      end
    end

    context 'when creating ticket with ticket_display_id setting' do
      it 'creates ticket with display_id', testID: 'TC-61801192' do
        params = update_params.deep_merge({
          account: {
            ticket_display_id: 99
          }
        })
        put "/admin/security/#{account.id}.json", params: params.to_json, headers: auth_headers
        requester = create_requester_via_api(
          requester_attrs: {
            first_name: 'Jane',
            primary_email: 'jane@example.com'
          },
          headers: auth_headers
        )
        account.make_current
        ticket = FactoryBot.build(:ticket,
          requester_id: requester.id,
          subject: 'Test Ticket',
          account_id: account.id,
          status: 2,
          priority: 2,
          source: 2,
          ticket_type: 'Incident'
        )
        ticket.build_ticket_body(description: 'Test ticket description')
        ticket.save_ticket
        expect(ticket).to be_persisted
        expect(ticket.display_id).to be_present
        account.reload
        expect(account.ticket_display_id).to eq(99)
        expect(ticket.display_id).to eq(account.ticket_display_id)
      end
    end

    context 'when updating restricted helpdesk and permissible domains' do
      before do
        # Ensure restricted helpdesk is not enabled initially
        account.features.restricted_helpdesk.destroy if account.features_included?(:restricted_helpdesk)
        account.clear_account_features_cache
        account.helpdesk_permissible_domains.destroy_all
        account.clear_helpdesk_permissible_domains_configs_from_cache
      end

      context 'when restricted helpdesk is enabled with permissible domains' do
        let(:unique_suffix) { SecureRandom.hex(4) }
        let!(:allowed_domain_requester) do
          create_requester_via_api(
            requester_attrs: {
              first_name: 'Allowed',
              last_name: 'Requester',
              primary_email: "requester-allowed-#{unique_suffix}@yopmail.com"
            }
          )
        end
        before do
          allow_any_instance_of(Support::SignupsController).to receive(:verify_recaptcha).and_return(true)
          # Now set up restrictions
          params = update_params.deep_merge({
            account: {
              restricted_helpdesk: 'create',
              permissible_domains: 'yopmail.com'
            }
          })
          put "/admin/security/#{account.id}.json", params: params.to_json, headers: auth_headers
          account.reload
          account.clear_account_features_cache
          account.clear_helpdesk_permissible_domains_configs_from_cache
          account.make_current
        end

        it 'allows signup via API for email from permissible domain', testID: 'TC-61801218' do
          result = signup_via_api(
            user_attrs: {
              email: 'newuser@yopmail.com',
              first_name: 'Test',
              last_name: 'User'
            }
          )
          expect(result[:status]).to eq(302)
          expect(result[:user]).to be_present
          expect(account.users.find_by(email: 'newuser@yopmail.com')).to be_present
        end

        it 'allows login via API for email from permissible domain', testID: 'TC-61801217' do
          # Then login
          allowed_domain_requester.password = 'TestPassword123!'
          allowed_domain_requester.password_confirmation = 'TestPassword123!'
          allowed_domain_requester.active = true
          allowed_domain_requester.save!
          login_result = login_via_api(
            email: allowed_domain_requester.email,
            password: 'TestPassword123!'
          )
          expect(login_result[:status]).to eq(302)
        end

      end

      context 'when restricted helpdesk is disabled' do
        let(:unique_suffix) { SecureRandom.hex(4) }
        let!(:requester) do
          create_requester_via_api(
            requester_attrs: {
              first_name: 'Allowed',
              last_name: 'Requester',
              primary_email: "requester-#{unique_suffix}@mail.com"
            }
          )
        end
        before do
          params = update_params.deep_merge({
            account: {
              restricted_helpdesk: false
            }
          })
          put "/admin/security/#{account.id}.json", params: params.to_json, headers: auth_headers
          account.reload
          account.clear_account_features_cache
          account.clear_helpdesk_permissible_domains_configs_from_cache
          account.make_current
        end

        it 'allows signup via API for email from any domain', testID: 'TC-61801214' do
          result = signup_via_api(
            user_attrs: {
              email: 'newuser@mail.com',
              first_name: 'Test',
              last_name: 'User'
            }
          )
          expect(result[:status]).to eq(302)
          expect(account.users.find_by(email: 'newuser@mail.com')).to be_present
        end

        it 'allows login via API for email from any domain', testID: 'TC-61801213' do
          requester.password = 'TestPassword123!'
          requester.password_confirmation = 'TestPassword123!'
          requester.active = true
          requester.save!
          result = login_via_api(
            email: requester.email,
            password: 'TestPassword123!'
          )
          expect(result[:status]).to eq(302)
        end

      end

    end

    context 'when updating authenticate_public_url' do
      let!(:test_requester) do
        create_requester_via_api(
          requester_attrs: {
            first_name: 'Test',
            last_name: 'Requester',
            primary_email: "test-requester-#{SecureRandom.hex(4)}@example.com"
          }
        )
      end
      let!(:test_ticket) do
        account.make_current
        ticket = FactoryBot.build(:ticket,
          requester_id: test_requester.id,
          subject: 'Test Public Ticket',
          account_id: account.id,
          status: 2,
          priority: 2,
          source: 2,
          ticket_type: 'Incident'
        )
        ticket.build_ticket_body(description: 'Test ticket for public URL access')
        ticket.save_ticket
        ticket
      end

      before do
        account.make_current
      end

      context 'when authenticate_public_url is enabled (restricted)' do
        before do
          params = update_params.deep_merge({
            account: {
              authenticate_public_url: true
            }
          })
          put "/admin/security/#{account.id}.json", params: params.to_json, headers: auth_headers
          account.reload
          account.make_current
        end

        it 'redirects to login page when accessing public ticket URL without authentication', testID: 'TC-61801195' do
          # Access public ticket URL without authentication (no cookies in headers)
          get "/public/tickets/#{test_ticket.access_token}", headers: { 'Accept' => 'text/html' }

          expect(response.status).to eq(302) # Redirect
          # Should redirect to login page
          expect(response.location).to match(%r{/support/login})
        end

        it 'allows access to public ticket URL when user is logged in', testID: 'TC-61801196' do
          # Login as the requester
          test_requester.password = 'TestPassword123!'
          test_requester.password_confirmation = 'TestPassword123!'
          test_requester.active = true
          test_requester.save!
          login_result = login_via_api(
            email: test_requester.email,
            password: 'TestPassword123!'
          )
          expect(login_result[:status]).to eq(302) # Successful login

          # Access public ticket URL with authentication
          get "/public/tickets/#{test_ticket.access_token}", headers: { 'Accept' => 'text/html' }

          expect(response.status).to eq(200) # Success
          expect(response.body).to include(test_ticket.subject)
        end
      end

      context 'when authenticate_public_url is disabled (open)' do
        before do
          params = update_params.deep_merge({
            account: {
              authenticate_public_url: false
            }
          })
          put "/admin/security/#{account.id}.json", params: params.to_json, headers: auth_headers
          account.reload
          account.make_current
        end

        it 'allows access to public ticket URL without authentication', testID: 'TC-61801193' do
          # Access public ticket URL without authentication (no cookies in headers)
          get "/public/tickets/#{test_ticket.access_token}", headers: { 'Accept' => 'text/html' }

          expect(response.status).to eq(200) # Success
          expect(response.body).to include(test_ticket.subject)
        end

        it 'allows access to public ticket URL when user is logged in', testID: 'TC-61801196' do
          # Login as the requester
          test_requester.password = 'TestPassword123!'
          test_requester.password_confirmation = 'TestPassword123!'
          test_requester.active = true
          test_requester.save!
          login_result = login_via_api(
            email: test_requester.email,
            password: 'TestPassword123!'
          )
          expect(login_result[:status]).to eq(302) # Successful login

          # Access public ticket URL with authentication
          get "/public/tickets/#{test_ticket.access_token}", headers: { 'Accept' => 'text/html' }

          expect(response.status).to eq(200) # Success
          expect(response.body).to include(test_ticket.subject)
        end
      end
    end
  end

  describe 'GET /admin/servicedesk-settings' do
    let(:get_headers) do
      headers.merge('HTTP_COOKIE' => generate_cookie(user))
    end

    context 'when authenticated' do
      it 'returns successful response', testID: 'TC-61801185' do
        account.make_current
        allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
        get '/admin/servicedesk-settings.json', headers: get_headers
        expect(response).to have_http_status(:ok)
        expect(response.content_type).to eq('application/json; charset=utf-8')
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
    end
  end
end
