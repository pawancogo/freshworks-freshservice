require 'spec_helper'

RSpec.describe Itil::MultiplePortalsController do
  include Freshid::V2::MspUtil
  include Itil::ItilModuleHelper
  include Cmdb::CmdbTestHelper

  setup :activate_authlogic
  context "Testing a freshid enabled, MSP portal" do
    before_all do
      RSpec::Mocks.with_temporary_scope do
      @temp = @account
      Account.reset_current_account
      freshid_exception_message = ""
      begin
        @freshid_v2_account = create_test_account('Freshid V2 MSP Account', 'freshid-v2-mspaccount-test', freshid_v2_account: true)
        allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
        @skip_freshid_test_cases = true if @freshid_v2_account.organisation.nil?
      rescue => e
        @skip_freshid_test_cases = true
        freshid_exception_message = e.message
      end
      skip("FreshID Server Down !! Skipping !! - Message - #{freshid_exception_message}") if @skip_freshid_test_cases
      @freshid_agent_role = @freshid_v2_account.roles.find_by(name: SpecConstants::AGENT)
      @freshid_v2_account.enable_freshid_phase3!
      @freshid_v2_account.make_current
      @freshid_v2_account.add_feature(:msp_plugin)
      @freshid_v2_account.enable_skip_portal_cname_chk!
      @department = create_department
      end
    end

    before(:each) do
      allow_any_instance_of(Fcm::ApiWrapper).to receive(:create_certificate).and_return({status: true})
      allow_any_instance_of(Portal).to receive(:enqueue_ssl_status_poller).and_return(true)
      @url = "#{Faker::Internet.domain_name}.com"
      @acct_admin ||= begin
                        acct_admin = @freshid_v2_account.send(:acct_admin)
                        activate_freshid_user(acct_admin)
                        acct_admin.reload
                      end
      request.host = @freshid_v2_account.full_domain
      log_in(@acct_admin)
      clear_json
    end

    after(:all) do
      RSpec::Mocks.with_temporary_scope do
      allow(CloudAdapter::Storage).to receive(:batch_delete_with_prefix).and_return(true) unless @skip_freshid_test_cases
      @account = @temp
      @account.make_current
      end
    end

    it 'Account creation check & phase3 flag check' do
      @freshid_v2_account.should_not be nil
      @freshid_v2_account.freshid_phase3?.should be true
    end

    it 'creating new multi portal creates freshid portal key in freshservice' do
      post :create, params: { :product => { :portal_attributes => change_params(@url).merge(sso_params)} }
      @portal1 = @account.portals.find_by(portal_url: @url)
      @portal1.portal_url.should_not be nil
      @portal1.preferences[:freshid_portal].should_not be nil
      @portal1.preferences[:freshid_portal][:portal_id].should_not be nil
    end

    it 'compare the portal details in fresh service and freshId' do
      @portal1 = @account.portals.find_by(portal_url: @url)
      if @portal1.blank?
        change_param = change_params(@url)
        body = {
           :account_id => (account.freshid_v2_sso_migration? ? account.freshid_v2_sso_migration_details[:freshid_account_id] : account.freshid_account_id),
           'name' => change_param[:name],
           'url' => "https://" << @url
        }
        expect(Freshid::V2::Models::Portal).to receive(:create).with(body, account.organisation_domain)
        post :create, params: {product: {portal_attributes: change_param.merge(sso_params)}}
        @portal1 = @account.portals.find_by(portal_url: @url)
      end
    end

    it 'updating the portal retains the freshid portal key' do
      stub_request(:get, "https://#{@account.organisation_domain}/api/v2/authentications").to_return(status: 200, body: '', headers: {})
      @portal1 = @account.portals.find_by(portal_url: @url)
      if @portal1.blank?
        post :create, params: {product: {portal_attributes: change_params(@url).merge(sso_params)}}
        @portal1 = @account.portals.find_by(portal_url: @url)
      end
      portal_url = Faker::Internet.domain_name << ".com"
      body = {
        :account_id => (account.freshid_v2_sso_migration? ? account.freshid_v2_sso_migration_details[:freshid_account_id] : account.freshid_account_id),
        'url' => "#{@portal1.url_protocol}://" << portal_url
      }
      expect_any_instance_of(Freshid::V2::Models::Portal).to receive(:update).with(body)
      put :update, params: { id: @portal1.id, product: { portal_attributes: { portal_url: portal_url } } }
    end

    it 'check entry point details of portal from freshid are updated in freshservice' do
      stub_request(:get, "https://#{@freshid_v2_account.organisation_domain}/api/v2/authentications").to_return(status: 200, body: '', headers: {})
      @portal1 = @freshid_v2_account.portals.find_by(portal_url: @url)
      @organisation = @freshid_v2_account.organisation
      if @portal1.blank?
        post :create, params: {product: {portal_attributes: change_params(@url).merge(sso_params)}}
        @portal1 = @freshid_v2_account.portals.find_by(portal_url: @url)
      end
      @portal1.portal_url.should_not be nil
      slug = rand(1e10...1e13).to_i.to_s
      entrypoint_id = rand(1e17...1e18).to_i.to_s
      entrypoint_updated_event_response = sample_entrypoint_event_callback_response(slug, entrypoint_id)
      update_portals(entrypoint_updated_event_response)
      @portal1.reload
      @portal1.preferences.dig(:freshid_portal, :entrypoint, :id).should eql(entrypoint_id)
      @portal1.preferences.dig(:freshid_portal, :entrypoint, :url).should eql("https://#{@freshid_v2_account.organisation_domain}/login/auth/#{slug}")
      @freshid_v2_account.make_current
    end

    it 'check portal details from freshid are updated in freshservice' do
      stub_request(:get, "https://#{@freshid_v2_account.organisation_domain}/api/v2/authentications").to_return(status: 200, body: '', headers: {})
      @portal1 = @freshid_v2_account.portals.find_by(portal_url: @url)
      @organisation = @freshid_v2_account.organisation
      if @portal1.blank?
        post :create, params: {product: {portal_attributes: change_params(@url).merge(sso_params)}}
        @portal1 = @freshid_v2_account.portals.find_by(portal_url: @url)
      end
      @portal1.portal_url.should_not be nil
      portal_id = rand(1e17...1e18).to_i.to_s
      portal_updated_event_response = sample_portal_updated_event_callback_response(portal_id)
      update_portal_id(portal_updated_event_response)
      @portal1.reload
      @portal1.preferences.dig(:freshid_portal, :portal_id).should eql(portal_id)
      @freshid_v2_account.make_current
    end

    it 'check entry point of portals from freshid are cleared at freshservice' do
      stub_request(:get, "https://#{@freshid_v2_account.organisation_domain}/api/v2/authentications").to_return(status: 200, body: '', headers: {})
      @portal1 = @freshid_v2_account.portals.find_by(portal_url: @url)
      @organisation = @freshid_v2_account.organisation
      if @portal1.blank?
        post :create, params: {product: {portal_attributes: change_params(@url).merge(sso_params)}}
        @portal1 = @freshid_v2_account.portals.find_by(portal_url: @url)
      end
      @portal1.portal_url.should_not be nil
      slug = rand(1e10...1e13).to_i.to_s
      entrypoint_id = rand(1e17...1e18).to_i.to_s
      entrypoint_updated_event_response = sample_entrypoint_event_callback_response(slug, entrypoint_id)
      update_portals(entrypoint_updated_event_response)
      @portal1.reload
      @portal1.preferences.dig(:freshid_portal, :entrypoint, :id).should eql(entrypoint_id)
      @portal1.preferences.dig(:freshid_portal, :entrypoint, :url).should eql("https://#{@freshid_v2_account.organisation_domain}/login/auth/#{slug}")
      update_entrypoint_cleanup([], entrypoint_updated_event_response)
      @portal1.reload
      @portal1.preferences.dig(:freshid_portal, :entrypoint).should be nil
      @freshid_v2_account.make_current
    end

    it 'check entry point details of excluded portals are not cleared at freshservice' do
      stub_request(:get, "https://#{@freshid_v2_account.organisation_domain}/api/v2/authentications").to_return(status: 200, body: '', headers: {})
      @portal1 = @freshid_v2_account.portals.find_by(portal_url: @url)
      @organisation = @freshid_v2_account.organisation
      if @portal1.blank?
        post :create, params: {product: {portal_attributes: change_params(@url).merge(sso_params)}}
        @portal1 = @freshid_v2_account.portals.find_by(portal_url: @url)
      end
      @portal1.portal_url.should_not be nil
      slug = rand(1e10...1e13).to_i.to_s
      entrypoint_id = rand(1e17...1e18).to_i.to_s
      entrypoint_updated_event_response = sample_entrypoint_event_callback_response(slug, entrypoint_id)
      exclude_portal = update_portals(entrypoint_updated_event_response).flatten.compact
      @portal1.reload
      @portal1.preferences.dig(:freshid_portal, :entrypoint, :id).should eql(entrypoint_id)
      @portal1.preferences.dig(:freshid_portal, :entrypoint, :url).should eql("https://#{@freshid_v2_account.organisation_domain}/login/auth/#{slug}")
      update_entrypoint_cleanup(exclude_portal, entrypoint_updated_event_response)
      @portal1.reload
      @portal1.preferences.dig(:freshid_portal, :entrypoint, :id).should eql(entrypoint_id)
      @portal1.preferences.dig(:freshid_portal, :entrypoint, :url).should eql("https://#{@freshid_v2_account.organisation_domain}/login/auth/#{slug}")
      @freshid_v2_account.make_current
    end

    it 'check entry point details of all portals in the account are cleared' do
      stub_request(:get, "https://#{@freshid_v2_account.organisation_domain}/api/v2/authentications").to_return(status: 200, body: '', headers: {})
      @portal1 = @freshid_v2_account.portals.find_by(portal_url: @url)
      @organisation = @freshid_v2_account.organisation
      if @portal1.blank?
        post :create, params: {product: {portal_attributes: change_params(@url).merge(sso_params)}}
        @portal1 = @freshid_v2_account.portals.find_by(portal_url: @url)
      end
      slug = rand(1e10...1e13).to_i.to_s
      entrypoint_id = rand(1e17...1e18).to_i.to_s
      entrypoint_updated_event_response = sample_entrypoint_event_callback_response(slug, entrypoint_id)
      update_portals(entrypoint_updated_event_response)
      @portal1.reload
      @portal1.preferences.dig(:freshid_portal, :entrypoint, :id).should eql(entrypoint_id)
      clear_entry_point_info(@freshid_v2_account)
      @portal1.reload
      @portal1.preferences.dig(:freshid_portal, :entrypoint).should be nil
      @freshid_v2_account.make_current
    end

    it 'check entry point details of portals are cleared on entry point deleted event callback' do
      stub_request(:get, "https://#{@freshid_v2_account.organisation_domain}/api/v2/authentications").to_return(status: 200, body: '', headers: {})
      @portal1 = @freshid_v2_account.portals.find_by(portal_url: @url)
      @organisation = @freshid_v2_account.organisation
      if @portal1.blank?
        post :create, params: {product: {portal_attributes: change_params(@url).merge(sso_params)}}
        @portal1 = @freshid_v2_account.portals.find_by(portal_url: @url)
      end
      slug = rand(1e10...1e13).to_i.to_s
      entrypoint_id = rand(1e17...1e18).to_i.to_s
      entrypoint_updated_event_response = sample_entrypoint_event_callback_response(slug, entrypoint_id)
      update_portals(entrypoint_updated_event_response)
      @portal1.reload
      @portal1.preferences.dig(:freshid_portal, :entrypoint, :id).should eql(entrypoint_id)
      entrypoint_deleted_event_response = sample_entrypoint_event_callback_response(slug, entrypoint_id, "ENTRYPOINT_DELETED")
      update_portals(entrypoint_deleted_event_response)
      @portal1.reload
      @portal1.preferences.dig(:freshid_portal, :entrypoint).should be nil
      @freshid_v2_account.make_current
    end

    it 'check default sso details are cleared on entry point deleted event callback' do
      stub_request(:get, "https://#{@freshid_v2_account.organisation_domain}/api/v2/authentications").to_return(status: 200, body: '', headers: {})
      @portal1 = @freshid_v2_account.portals.find_by(portal_url: @url)
      if @portal1.blank?
        post :create, params: {product: {portal_attributes: change_params(@url).merge(sso_params)}}
        @portal1 = @account.portals.find_by(portal_url: @url)
      end
      portal_preferences = @portal1.preferences
      payload = {}
      payload['id'] = Faker::Number.number(digits: 10).to_i
      payload['uri'] = "https://#{Account.current.organisation_domain}/sp/SAML/356058714028148175/login"
      payload['display_name'] = 'Azure AD Before'
      portal_preferences['sso_redirect'] = payload
      @portal1.update_column(:preferences, portal_preferences)
      @organisation = @freshid_v2_account.organisation
      if @portal1.blank?
        post :create, params: {product: {portal_attributes: change_params(@url).merge(sso_params)}}
        @portal1 = @freshid_v2_account.portals.find_by(portal_url: @url)
      end
      slug = rand(1e10...1e13).to_i.to_s
      entrypoint_id = rand(1e17...1e18).to_i.to_s
      entrypoint_updated_event_response = sample_entrypoint_event_callback_response(slug, entrypoint_id)
      update_portals(entrypoint_updated_event_response)
      @portal1.reload
      @portal1.preferences.dig(:freshid_portal, :entrypoint, :id).should eql(entrypoint_id)
      entrypoint_deleted_event_response = sample_entrypoint_event_callback_response(slug, entrypoint_id, "ENTRYPOINT_DELETED", payload['id'])
      update_portals(entrypoint_deleted_event_response)
      @portal1.reload
      @portal1.preferences.dig(:freshid_portal, :entrypoint).should be nil
      expect(@portal1.default_sso).to eq(nil)
      @freshid_v2_account.make_current
    end
  end

  def change_params(url)
    {
        :portal_url => url,
        :name => "#{Faker::Lorem.words(number: 1).join}",
        :solution_category_id => @account.solution_categories.map(&:id),
        :preferences =>{},
        :department_id => @department.id,
        :language => "en",
        :main_portal => false,
        :account_id => @account.id,
        :sso_options => nil
    }
  end

  def sso_params
    {
        ssl_enabled: "1", sso_enabled: "1", sso_options: {
        sso_type: "2", login_url: "https://freshservice-dev.onelogin.com/trust/saml2/http-post/sso/609230",
        logout_url: "", cert_fingerprint: "52:75:2F:43:B3:8B:39:30:3E:D2:16:E0:1D:25:97:F4:AA:46:59:D6"
    }
    }
  end

  def sample_entrypoint_event_callback_response(slug, entrypoint_id, event_type = "ENTRYPOINT_UPDATED", auth_module_id = nil)
    {
        "entrypoint": {
            "entrypoint_id": entrypoint_id,
            "title": "fs_v2_entry_point",
            "slug": slug,
            "user_type": "AGENT",
            "accounts": [
                {
                    "create_time": "2021-02-18T06:00:31Z",
                    "update_time": "2021-02-18T06:04:03Z",
                    "id": @freshid_v2_account.freshid_account_id,
                    "organisation_id": @freshid_v2_account.organisation.org_uid,
                    "product_id": FRESHID_V2_PRODUCT_ID,
                    "name": @freshid_v2_account.name,
                    "domain": @freshid_v2_account.full_domain,
                    "status": "ACTIVATED",
                    "bundle_identifier": "282390889904742640",
                    "anchor": true,
                    "unified_url_enabled": false,
                    "account_transfer_enabled": true
                }
            ],
            "modules": [
                {
                    "enabled": true,
                    "config": {
                                 "display_name": "Login with password",
                                 "ui_redirect_uri": "https://share-csvimporttest1.myfreshworks.dev/sp/PASSWORD/342266914962866383/login",
                                 "sso_title": 'Azure AD'
                              },
                    "organisation_id": @freshid_v2_account.organisation.org_uid,
                    "id": auth_module_id
                }
            ],
            "portals": [
                {
                    "id": @portal1.preferences.dig(:freshid_portal, :portal_id),
                    "name": @portal1.name,
                    "url": "#{@portal1.url_protocol}://#{@portal1.portal_url}",
                    "organisation_id": @freshid_v2_account.organisation.org_uid,
                    "account_id": @freshid_v2_account.freshid_account_id
                }
            ],
            "entrypoint_enabled": "false",
            "organisation_id": @freshid_v2_account.organisation.org_uid,
            "entrypoint_url":  "https://#{@freshid_v2_account.organisation_domain}/login/auth/#{slug}",
            "has_image": false
        },
        "event_type": event_type
    }
  end

  def sample_portal_updated_event_callback_response(portal_id)
    {
        "portal":{
            "id": portal_id,
            "name": @portal1.name,
            "url": "#{@portal1.url_protocol}://#{@portal1.portal_url}",
            "account_id": @freshid_v2_account.freshid_account_id,
            "organisation_id": @freshid_v2_account.organisation.org_uid
        },
        "event_type": "PORTAL_UPDATED",
        "organisation_id": @freshid_v2_account.organisation.org_uid
    }
  end
end
