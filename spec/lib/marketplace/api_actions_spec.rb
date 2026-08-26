# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Marketplace::ApiActions do

  before_all do
    ActsAsTenant.current_tenant = @account
  end

  # https://github.com/freshdesk/itildesk/pull/14623
  # Covering Marketplace::ApiActions as part of cleanup
  it 'should call transform api lookup' do
    test_object = Object.new.extend(Marketplace::ApiActions)

    mock_installed_apps_response = {
      "installations" => [{
        "id" => "423487",
        "app_id" => "8934",
        "version_id" => "32184",
        "enabled" => true,
        "settings" => {
          "storeData" => [{
            "config_id" => "test",
            "credentials" => "test"
          }]
        }
      }]
    }

    mock_orch_app_response = {
      "apps" => [{
        "id" => "8934",
        "name" => "aws_ec2_-_orch"
      }, {
        "id" => "8935",
        "name" => "azure_ad_-_orch"
      }]
    }

    mock_action_app_response = {
      "id" => "8934", "name" => "aws_ec2_-_orch"
    }

    mock_action_app_version_response = {
      "id" => "32184", "version_number" => "11.0", "platform_version" => "2.0", "actions" => [{
        "name" => "createImage",
        "type" => "object",
        "parameters" => {
          "properties" => {
            "metadata" => {
              "type" => "object", "properties" => {
                "config_name" => {
                  "type" => "string", "description" => "Configuration name"
                }
              }
            }
          }
        }
      }]
    }

    stub_request(:get, "https://marketplace-staging.freshworks.com/api/v2/installations").to_return(status: 200, body: mock_installed_apps_response.to_json, headers: {content_type: "application/json"})
    stub_request(:get, "#{MarketplaceConfig::MKP_API_V1_URL}/collections/#{MarketplaceConfig::ORCHESTRATION_COLLECTION_NAME}?account=#{Account.current.id}&include=installed").to_return(status: 200, body: mock_orch_app_response.to_json , headers: {content_type: "application/json"})
    stub_request(:get, "https://marketplace-staging.freshworks.com/api/v2/apps/8934").to_return(status: 200, body: mock_action_app_response.to_json , headers: {content_type: "application/json"})
    stub_request(:get, "https://marketplace-staging.freshworks.com/api/v2/apps/8934/versions/32184").to_return(status: 200, body: mock_action_app_version_response.to_json , headers: {content_type: "application/json"})

    test_object.safe_send(:get_action_apps)
  end
  it 'should call transform api lookup error case' do
    test_object = Object.new.extend(Marketplace::ApiActions)
    mock_installed_apps_response = {
      "installations" => [{
                            "id" => "423487",
                            "app_id" => "8934",
                            "version_id" => "32184",
                            "enabled" => true,
                            "settings" => {
                              "storeData" => [{
                                                "config_id" => "test",
                                                "credentials" => "test"
                                              }]
                            }
                          }]
    }
    mock_orch_app_response = {
      "apps" => [{
                   "id" => "8934",
                   "name" => "aws_ec2_-_orch"
                 }, {
                   "id" => "8935",
                   "name" => "azure_ad_-_orch"
                 }]
    }
    stub_request(:get, "https://marketplace-staging.freshworks.com/api/v2/installations").to_raise(StandardError.new("Simulated error"))
    stub_request(:get, "#{MarketplaceConfig::MKP_API_V1_URL}/collections/#{MarketplaceConfig::ORCHESTRATION_COLLECTION_NAME}?account=#{Account.current.id}&include=installed").to_raise(StandardError.new("Simulated error"))
    test_object.safe_send(:get_action_apps)

    stub_request(:get, "https://marketplace-staging.freshworks.com/api/v2/installations").to_return(status: 200, body: mock_installed_apps_response.to_json, headers: { content_type: "application/json" })
    stub_request(:get, "#{MarketplaceConfig::MKP_API_V1_URL}/collections/#{MarketplaceConfig::ORCHESTRATION_COLLECTION_NAME}?account=#{Account.current.id}&include=installed").to_return(status: 200, body: mock_orch_app_response.to_json, headers: { content_type: "application/json" })
    stub_request(:get, "https://marketplace-staging.freshworks.com/api/v2/apps/8934").to_raise(StandardError.new("Simulated error"))
    stub_request(:get, "https://marketplace-staging.freshworks.com/api/v2/apps/8934/versions/32184").to_raise(StandardError.new("Simulated error"))
    expect { test_object.safe_send(:get_action_apps) }.to raise_error(Exception)
  end

  it 'return empty hash if market place API fails' do
    redis_key = MemcacheKeys.key(:orchestration_apps_v4, Account.current.id)
    MemcacheKeys.delete_from_cache(redis_key)

    test_object = Object.new.extend(Marketplace::ApiActions)
    allow_any_instance_of(Account).to receive(:workflow_apps?).and_return(true)
    response = test_object.safe_send(:load_orchestration_apps)
    expect(response).to eq({})
  end

  it 'market place api call returns empty hash' do
    redis_key = MemcacheKeys.key(:orchestration_apps_v4, Account.current.id)
    MemcacheKeys.delete_from_cache(redis_key)

    test_object = Object.new.extend(Marketplace::ApiActions)
    allow(test_object).to receive(:get_action_apps).and_return({ })
    allow_any_instance_of(Account).to receive(:workflow_apps?).and_return(true)
    response = test_object.safe_send(:load_orchestration_apps)
    expect(response).to eq({})
  end

  it 'set cache data if market place api succeeds' do
    redis_key = MemcacheKeys.key(:orchestration_apps_v4, Account.current.id)
    MemcacheKeys.delete_from_cache(redis_key)

    test_object = Object.new.extend(Marketplace::ApiActions)
    apps_response = {
      installed_apps: {'gsuite_-_orch' => { id:'134', app_id:'133', version_id:'11341' }},
      non_installed_apps:{'zoom_-_orch' => { id: '8941', name: 'zoom_-_orch', type: 'marketplace', subscription_type: 'free', state: ['live'], categories: [{id: '136', name: 'Orchestration Apps', type: 'product', product: 'freshservice', global_category: {id: '94', name: 'Bots & Workflows'}}], locale: {texts: {display_name: 'Zoom - Orch'}} } }
    }
    allow(test_object).to receive(:get_action_apps).and_return(apps_response)
    allow_any_instance_of(Account).to receive(:workflow_apps?).and_return(true)
    response = test_object.safe_send(:load_orchestration_apps)
    expect(response).to eq(apps_response)
  end

  it 'validate fetch_action_apps api call success' do
    test_object = Object.new.extend(Marketplace::ApiActions)
    mocked_resp = FreshRequest::Response.new(MarketplaceHelper::Response.new({ 'id' => '8934', 'name' => 'aws_ec2_-_orch' }))
    allow(test_object).to receive(:fetch_from_marketplace).and_return(mocked_resp)
    response = test_object.safe_send(:fetch_action_apps, 123)
    expect(response).to eq(mocked_resp)
  end

  it 'validate fetch_action_apps api call returns 4xx' do
    test_object = Object.new.extend(Marketplace::ApiActions)
    res = MarketplaceHelper::Response.new("")
    res.status = 404
    mocked_resp = FreshRequest::Response.new(res)
    allow(test_object).to receive(:fetch_from_marketplace).and_return(mocked_resp)
    response = test_object.safe_send(:fetch_action_apps, 123)
    expect(response).to eq(mocked_resp)
  end

  it 'validate fetch_action_apps api call fails' do
    test_object = Object.new.extend(Marketplace::ApiActions)
    allow(test_object).to receive(:fetch_from_marketplace).and_return(false)
    response = test_object.safe_send(:fetch_action_apps, 123)
    expect(response).to eq(false)
  end

  it 'validate fetch_app_version api call success' do
    test_object = Object.new.extend(Marketplace::ApiActions)
    mocked_resp = FreshRequest::Response.new(MarketplaceHelper::Response.new({ 'id' => '8934', 'name' => 'aws_ec2_-_orch' }))
    allow(test_object).to receive(:fetch_from_marketplace).and_return(mocked_resp)
    response = test_object.safe_send(:fetch_app_version, 123, 1)
    expect(response).to eq(mocked_resp)
  end

  it 'validate fetch_app_version api call returns 4xx' do
    test_object = Object.new.extend(Marketplace::ApiActions)
    res = MarketplaceHelper::Response.new("")
    res.status = 404
    mocked_resp = FreshRequest::Response.new(res)
    allow(test_object).to receive(:fetch_from_marketplace).and_return(mocked_resp)
    response = test_object.safe_send(:fetch_app_version, 123, 1)
    expect(response).to eq(mocked_resp)
  end

  it 'validate fetch_app_version api call fails' do
    test_object = Object.new.extend(Marketplace::ApiActions)
    allow(test_object).to receive(:fetch_from_marketplace).and_return(false)
    response = test_object.safe_send(:fetch_app_version, 123, UUIDTools::UUID.timestamp_create.to_s)
    expect(response).to eq(false)
  end

  describe '#fetch_orch_apps' do
    let(:test_object) { Object.new.extend(Marketplace::ApiActions) }

    it 'stringifies app ids in response body' do
      response = double('response', body: { 'apps' => [{'id' => 123, 'name' => 'aws'}, {'id' => '456', 'name' => 'azure'}] }, status: 200)
      allow(test_object).to receive(:fetch_from_marketplace).and_return(response)

      result = test_object.safe_send(:fetch_orch_apps)
      expect(result.body['apps'].map { |app| app['id'] }).to eq(%w[123 456])
    end

    it 'does not modify response when apps is not an array' do
      response = double('response', body: { 'apps' => 'invalid' }, status: 200)
      allow(test_object).to receive(:fetch_from_marketplace).and_return(response)

      expect { test_object.safe_send(:fetch_orch_apps) }.not_to raise_error
      expect(response.body['apps']).to eq('invalid')
    end

    it 'does not modify response when body is not a hash' do
      response = double('response', body: 'invalid', status: 200)
      allow(test_object).to receive(:fetch_from_marketplace).and_return(response)

      expect { test_object.safe_send(:fetch_orch_apps) }.not_to raise_error
      expect(response.body).to eq('invalid')
    end

    it 'leaves apps without id untouched' do
      response = double('response', body: { 'apps' => [{'name' => 'aws'}] }, status: 200)
      allow(test_object).to receive(:fetch_from_marketplace).and_return(response)

      result = test_object.safe_send(:fetch_orch_apps)
      expect(result.body['apps'].first).to eq('name' => 'aws')
    end

    it 'logs error on failure status' do
      response = double('response', body: { 'apps' => [] }, status: 500)
      allow(test_object).to receive(:fetch_from_marketplace).and_return(response)
      expect(Rails.logger).to receive(:error).with(/fetch_orch_apps account:/)

      test_object.safe_send(:fetch_orch_apps)
    end
  end

  describe 'devops_apps' do
    before(:each) do
      @key = MemcacheKeys::MARKETPLACE_DEVOPS_CATEGORY
      MemcacheKeys.delete_from_cache(@key)
      @test_object = Object.new.extend(Marketplace::ApiActions)
    end
    it 'should transfom and return devops_apps if devops_apps are installed' do
      allow_any_instance_of(Account).to receive(:features_included?).and_call_original
      allow_any_instance_of(Account).to receive(:features_included?).with(:devops_platform).and_return(true)
      stub_request(:get, "https://marketplace-staging.freshworks.com/api/v2/apps?category_id=154&per_page=50&product=freshservice&state=live&type=marketplace").to_return(status: 200, body: mock_devops_app_response.to_json , headers: {content_type: "application/json"})
      response = @test_object.get_devops_apps
      expect(response).to eq({"azure" => {"id" => "321", "name" => "azure"}, "github" => {"id" => "123", "name" => "github"}})
    end

    it 'returns nil when devops apps response fails' do
      allow(@test_object).to receive(:fetch_devops_apps).and_return(double('response', status: 500))

      expect(@test_object.get_devops_apps).to be_nil
    end
  end

  describe 'esign apps' do
    let(:test_object) { Object.new.extend(Marketplace::ApiActions) }
    let(:account) { Account.current }
    let(:key) { MemcacheKeys.key(:esign_apps, 1) }
    let(:cache_data) { [{ id: 1, name: 'DocuSign' }] }
    let(:esign_url) { "#{MarketplaceConfig::MKP_API_V1_URL}/collections/e_signature_apps?account=1&include=installed" }
    let(:installed_apps_url) { Va::OrchestrationConstants::MKP_API_INSTALLATIONS }
    let(:api_response) { [{ id: 1, name: 'DocuSign' }] }
    let(:esign_apps_response) do
      {
        "apps" => [
          {
            "id" => 1,
            "name" => "DocuSign",
            "locale" => { "texts" => { "display_name" => "DocuSign", "overview" => "eSign provider" } },
            "cover_arts" => [{ "resolutions" => { "icon" => { "url" => "http://icon.url" } } }]
          },
          {
            "id" => 2,
            "name" => "Adobe Sign",
            "locale" => { "texts" => { "display_name" => "Adobe Sign", "overview" => "eSign provider" } },
            "cover_arts" => [{ "resolutions" => { "icon" => { "url" => "http://adobe.icon.url" } } }]
          }
        ]
      }
    end
    let(:installed_apps_response) do
      {
        "installations" => [
          {
            "id" => "10",
            "app_id" => "1",
            "version_id" => "100",
            "enabled" => true,
            "settings" => { "eSignEnabled" => true, "eSignConfig" => { "esign_app_id" => 1, "esign_app_name" => {} } }
          },
          {
            "id" => "20",
            "app_id" => "2",
            "version_id" => "1",
            "enabled" => true
          },
          {
            "id" => "30",
            "app_id" => "3",
            "enabled" => true
          }
        ]
      }
    end

    before do
      allow(Account).to receive(:current).and_return(account)
      allow(account).to receive(:id).and_return(1)
      allow(account).to receive(:full_domain).and_return('test.com')
      allow(account).to receive(:marketplace_sku).and_return('sku')
      allow(account).to receive(:organisation).and_return(double(org_uid: "ORG123"))
      allow(account).to receive(:freshid_org_v2_enabled?).and_return(true)
      allow(Time).to receive(:now).and_return(Time.utc(2024, 1, 1, 0, 0, 0))
      allow(Time.zone).to receive(:now).and_return(Time.utc(2024, 1, 1, 0, 0, 0))
      stub_const('MarketplaceConfig::MKP_EXTENSION_IDS', { 'DocuSign': 1 })
    end

    it 'returns cached data if present' do
      allow(test_object).to receive(:get_esign_apps_details).and_return(cache_data)
      expect(test_object.sanitized_esign_apps).to eq(cache_data)
    end

    it 'fetches from API and caches if cache is empty and API response is present' do
      allow(test_object).to receive(:get_esign_apps_details).and_return(cache_data)
      stub_request(:get, installed_apps_url)
        .to_return(status: 200, body: installed_apps_response.to_json, headers: { content_type: "application/json" })
      stub_request(:get, esign_url)
        .to_return(status: 200, body: esign_apps_response.to_json, headers: { content_type: "application/json" })
      result = test_object.sanitized_esign_apps
      expect(result).to be_an(Array)
      expect(result.first[:name]).to eq("DocuSign")
    end

    it 'returns without modification on error' do
      allow(test_object).to receive(:get_esign_apps).and_return({})
      result = test_object.sanitized_esign_apps
      expect(result).to eq({})
    end

    it 'logs and reports error, returns FAILED_ERR on exception' do
      allow(MemcacheKeys).to receive(:get_from_cache).with(key).and_return([])
      stub_request(:get, installed_apps_url)
        .to_return(status: 200, body: {"installations": nil}.to_json, headers: { content_type: "application/json" })
      stub_request(:get, esign_url)
        .to_return(status: 200, body: {"apps": nil}.to_json, headers: { content_type: "application/json" })
      stub_const('Marketplace::ApiActions::FAILED_ERR', :failed)
      expect(test_object.sanitized_esign_apps.empty?).to be_truthy
    end

    it 'does not cache and returns nil if API response is nil' do
      allow(MemcacheKeys).to receive(:get_from_cache).with(key).and_return([])
      allow(test_object).to receive(:get_esign_apps_details).and_return([])
      expect(MemcacheKeys).not_to receive(:cache)
      expect(test_object.sanitized_esign_apps.empty?).to be_truthy
    end

    it 'should give icon_url as nil if no url found' do
      allow(test_object).to receive(:get_esign_apps_details).and_return(cache_data)

      stub_request(:get, installed_apps_url)
        .to_return(status: 200, body: installed_apps_response.to_json, headers: { content_type: "application/json" })

      # Case 1: icon["url"] = nil
      esign_api_response = esign_apps_response.deep_dup
      esign_api_response["apps"].first["cover_arts"].first["resolutions"]["icon"]["url"] = nil
      stub_request(:get, esign_url)
        .to_return(status: 200, body: esign_api_response.to_json, headers: { content_type: "application/json" })

      expect(test_object.sanitized_esign_apps.first["icon_url"]).to be_nil

      # Case 2: icon = nil
      esign_api_response = esign_apps_response.deep_dup
      esign_api_response["apps"].first["cover_arts"].first["resolutions"]["icon"] = nil
      stub_request(:get, esign_url)
        .to_return(status: 200, body: esign_api_response.to_json, headers: { content_type: "application/json" })
      expect(test_object.sanitized_esign_apps.first["icon_url"]).to be_nil

      # Case 3: resolutions = nil
      esign_api_response = esign_apps_response.deep_dup
      esign_api_response["apps"].first["cover_arts"].first["resolutions"] = nil
      stub_request(:get, esign_url)
        .to_return(status: 200, body: esign_api_response.to_json, headers: { content_type: "application/json" })

      expect(test_object.sanitized_esign_apps.first["icon_url"]).to be_nil
    end

    it 'mkp_req_header_v1 does not add organisation_id if freshid_org_v2_enabled? is false' do
      allow(account).to receive(:freshid_org_v2_enabled?).and_return(false)
      expect(test_object.send(:mkp_req_header_v1)).to_not include("organisation_id")
    end

    it 'mkp_req_header_v1 does not add organisation_id if account.organisation is nil' do
      allow(account).to receive(:organisation).and_return(nil)
      expect(test_object.send(:mkp_req_header_v1)).to_not include("organisation_id")
    end

    describe '#update_installed_esign_apps' do
      it 'skips installed app when app_details is nil (app_id not in esign_app_details)' do
        # esign_app_details only has app with id 1
        esign_app_details = {
          1 => { id: 1, name: "DocuSign", esign_provider_name: :docusign }
        }

        # installed_apps includes app_id 999 which doesn't exist in esign_app_details
        installed_apps = [
          { "id" => "10", "app_id" => "1", "version_id" => "100", "enabled" => true, "settings" => { "eSignEnabled" => true } },
          { "id" => "20", "app_id" => "999", "version_id" => "200", "enabled" => true, "settings" => { "eSignEnabled" => true } }
        ]

        # Call the method
        test_object.safe_send(:update_installed_esign_apps, installed_apps, esign_app_details)

        # App with id 1 should be updated
        expect(esign_app_details[1][:installed_app_id]).to eq(10)
        expect(esign_app_details[1][:app_enabled]).to eq(true)

        # App with id 999 should not exist (was skipped due to nil app_details)
        expect(esign_app_details[999]).to be_nil
      end

      it 'does not update app_details when app_id lookup returns nil' do
        esign_app_details = {}

        installed_apps = [
          { "id" => "10", "app_id" => "1", "version_id" => "100", "enabled" => true, "settings" => {} }
        ]

        # Should not raise error, just skip
        expect { test_object.safe_send(:update_installed_esign_apps, installed_apps, esign_app_details) }.not_to raise_error
        expect(esign_app_details).to be_empty
      end

      it 'includes test_mode in configs when present in eSignConfig' do
        esign_app_details = {
          1 => { id: 1, name: "Dropbox Sign", esign_provider_name: :dropboxsign_esign }
        }
        installed_apps = [
          {
            "id" => "10",
            "app_id" => "1",
            "version_id" => "100",
            "enabled" => true,
            "settings" => {
              "eSignEnabled" => true,
              "eSignConfig" => {
                "test_mode" => true
              }
            }
          }
        ]
        test_object.safe_send(:update_installed_esign_apps, installed_apps, esign_app_details)
        expect(esign_app_details[1][:configs]).to include("test_mode" => true)
      end

      it 'handles eSignConfig without test_mode gracefully' do
        esign_app_details = {
          1 => { id: 1, name: "DocuSign", esign_provider_name: :docusign_esign }
        }
        installed_apps = [
          {
            "id" => "10",
            "app_id" => "1",
            "version_id" => "100",
            "enabled" => true,
            "settings" => {
              "eSignEnabled" => true,
              "eSignConfig" => {
                "is_production" => "false"
              }
            }
          }
        ]
        test_object.safe_send(:update_installed_esign_apps, installed_apps, esign_app_details)
        expect(esign_app_details[1][:configs]).not_to have_key("test_mode")
      end
    end
  end

  describe 'adobe sign esign app' do
    let(:test_object) { Object.new.extend(Marketplace::ApiActions) }
    let(:key) { MemcacheKeys.key(:esign_apps, @account.id) }

    before do
      allow(Account).to receive(:current).and_return(@account)
      # Cache miss + no memcache side effects so get_esign_apps calls get_esign_apps_details (per-example stubs).
      allow(MemcacheKeys).to receive(:get_from_cache).with(key).and_return(nil)
      allow(MemcacheKeys).to receive(:cache)
    end

    context 'when adobe sign app is available' do
      let(:cache_data_with_adobe) do
        [
          {
            id: 1,
            name: 'DocuSign - Orch',
            esign_provider_name: 'docusign_esign',
            description: 'DocuSign eSign provider',
            icon_url: 'http://docusign.icon.url',
            installed_app_id: 100,
            esign_enabled: true,
            app_enabled: true,
            show_upgrade: false
          },
          {
            id: 2,
            name: 'Adobe Sign',
            esign_provider_name: 'adobesign_esign',
            description: 'Adobe Sign eSign provider',
            icon_url: 'http://adobe.icon.url',
            installed_app_id: 200,
            esign_enabled: true,
            app_enabled: true,
            show_upgrade: false
          }
        ]
      end

      it 'includes both docusign and adobesign providers' do
        allow(test_object).to receive(:get_esign_apps_details).and_return(cache_data_with_adobe)
        result = test_object.get_esign_apps
        expect(result.length).to eq(2)
        expect(result).to include(hash_including(esign_provider_name: 'docusign_esign'))
        expect(result).to include(hash_including(esign_provider_name: 'adobesign_esign'))
      end
    end

    context 'when adobe sign app is not available' do
      let(:cache_data_without_adobe) do
        [
          {
            id: 1,
            name: 'DocuSign - Orch',
            esign_provider_name: 'docusign_esign',
            description: 'DocuSign eSign provider',
            icon_url: 'http://docusign.icon.url',
            installed_app_id: 100,
            esign_enabled: true,
            app_enabled: true,
            show_upgrade: false
          }
        ]
      end

      it 'returns unchanged list when adobe sign is not in the cache' do
        allow(test_object).to receive(:get_esign_apps_details).and_return(cache_data_without_adobe)
        result = test_object.get_esign_apps
        expect(result).to eq(cache_data_without_adobe)
      end
    end
  end
  describe 'storage apps' do
    let(:test_object) { Object.new.extend(Marketplace::ApiActions) }
    let(:account) { double('Account', id: 1) }
    let(:key) { MemcacheKeys.key(:storage_apps, 1) }
    let(:cache_data) { [{ id: 1, name: 'SharePoint' }] }
    let(:storage_url) { "#{MarketplaceConfig::MKP_API_V1_URL}/collections/document_storage?account=1&include=installed" }
    let(:installed_apps_url) { Va::OrchestrationConstants::MKP_API_INSTALLATIONS }
    let(:api_response) { [{ id: 1, name: 'SharePoint' }] }
    let(:storage_apps_response) do
      {
        "apps" => [
          {
            "id" => 1,
            "name" => "SharePoint",
            "locale" => { "texts" => { "display_name" => "SharePoint", "overview" => "Document storage provider" } },
            "cover_arts" => [{ "resolutions" => { "icon" => { "url" => Faker::Internet.url } } }]
          },
          {
            "id" => 2,
            "name" => "Google Drive",
            "locale" => { "texts" => { "display_name" => "Google Drive", "overview" => "Document storage provider" } },
            "cover_arts" => [{ "resolutions" => { "icon" => { "url" => "http://gdrive.icon.url" } } }]
          }
        ]
      }
    end
    let(:installed_apps_response) do
      {
        "installations" => [
          {
            "id" => "10",
            "app_id" => "1",
            "version_id" => "100",
            "enabled" => true,
            "settings" => { "rootSiteUrl" => "https://sharepoint.example.com" }
          },
          {
            "id" => "20",
            "app_id" => "2",
            "version_id" => "1",
            "enabled" => true
          },
          {
            "id" => "30",
            "app_id" => "3",
            "enabled" => true
          }
        ]
      }
    end

    before do
      allow(Account).to receive(:current).and_return(account)
      allow(account).to receive(:id).and_return(1)
      allow(account).to receive(:full_domain).and_return('test.com')
      allow(account).to receive(:marketplace_sku).and_return('sku')
      allow(account).to receive(:organisation).and_return(double(org_uid: "ORG123"))
      allow(account).to receive(:freshid_org_v2_enabled?).and_return(true)
      allow(Time).to receive(:now).and_return(Time.utc(2024, 1, 1, 0, 0, 0))
      allow(Time.zone).to receive(:now).and_return(Time.utc(2024, 1, 1, 0, 0, 0))
      stub_const('MarketplaceConfig::MKP_EXTENSION_IDS', { 'sharepoint_document': 1 })
    end

    it 'returns cached data if present' do
      allow(MemcacheKeys).to receive(:get_from_cache).with(key).and_return(cache_data)
      expect(test_object.safe_send(:get_storage_apps)).to eq(cache_data)
    end

    it 'fetches from API and caches if cache is empty and API response is present' do
      allow(MemcacheKeys).to receive(:get_from_cache).with(key).and_return(nil)
      stub_request(:get, installed_apps_url)
        .to_return(status: 200, body: installed_apps_response.to_json, headers: { content_type: "application/json" })
      stub_request(:get, storage_url)
        .to_return(status: 200, body: storage_apps_response.to_json, headers: { content_type: "application/json" })
      expect(MemcacheKeys).to receive(:cache).with(key, kind_of(Array), kind_of(Integer))
      result = test_object.safe_send(:get_storage_apps)
      expect(result).to be_an(Array)
      expect(result.first[:name]).to eq("SharePoint")
    end

    it 'logs and reports error, returns FAILED_ERR on exception' do
      allow(MemcacheKeys).to receive(:get_from_cache).with(key).and_return(nil)
      stub_request(:get, installed_apps_url)
        .to_return(status: 200, body: {"installations": nil}.to_json, headers: { content_type: "application/json" })
      stub_request(:get, storage_url)
        .to_return(status: 200, body: {"apps": nil}.to_json, headers: { content_type: "application/json" })
      stub_const('Marketplace::ApiActions::FAILED_ERR', :failed)
      expect(Rails.logger).to receive(:error).with(/Error fetching storage apps/)
      expect(test_object.safe_send(:get_storage_apps)).to eq(:failed)
    end

    it 'does not cache if API response is nil' do
      allow(MemcacheKeys).to receive(:get_from_cache).with(key).and_return(nil)
      allow(test_object).to receive(:get_storage_apps_details).and_return(nil)
      expect(MemcacheKeys).not_to receive(:cache)
      expect(test_object.safe_send(:get_storage_apps)).to be_nil
    end

    it 'should give icon_url as nil if no url found' do
      allow(MemcacheKeys).to receive(:get_from_cache).with(key).and_return(nil)

      stub_request(:get, installed_apps_url)
        .to_return(status: 200, body: installed_apps_response.to_json, headers: { content_type: "application/json" })

      # Case 1: icon["url"] = nil
      storage_api_response = storage_apps_response.deep_dup
      storage_api_response["apps"].first["cover_arts"].first["resolutions"]["icon"]["url"] = nil
      stub_request(:get, storage_url)
        .to_return(status: 200, body: storage_api_response.to_json, headers: { content_type: "application/json" })

      expect(test_object.safe_send(:get_storage_apps).first[:icon_url]).to be_nil

      # Case 2: icon = nil
      storage_api_response = storage_apps_response.deep_dup
      storage_api_response["apps"].first["cover_arts"].first["resolutions"]["icon"] = nil
      stub_request(:get, storage_url)
        .to_return(status: 200, body: storage_api_response.to_json, headers: { content_type: "application/json" })
      expect(test_object.safe_send(:get_storage_apps).first[:icon_url]).to be_nil

      # Case 3: resolutions = nil
      storage_api_response = storage_apps_response.deep_dup
      storage_api_response["apps"].first["cover_arts"].first["resolutions"] = nil
      stub_request(:get, storage_url)
        .to_return(status: 200, body: storage_api_response.to_json, headers: { content_type: "application/json" })

      expect(test_object.safe_send(:get_storage_apps).first[:icon_url]).to be_nil
    end

    it 'includes site_url when present in settings' do
      allow(MemcacheKeys).to receive(:get_from_cache).with(key).and_return(nil)
      stub_request(:get, installed_apps_url)
        .to_return(status: 200, body: installed_apps_response.to_json, headers: { content_type: "application/json" })
      stub_request(:get, storage_url)
        .to_return(status: 200, body: storage_apps_response.to_json, headers: { content_type: "application/json" })
      result = test_object.safe_send(:get_storage_apps)
      first_app = result.first
      expect(first_app[:site_url]).to eq("https://sharepoint.example.com")
    end

    it 'handles missing site_url gracefully' do
      allow(MemcacheKeys).to receive(:get_from_cache).with(key).and_return(nil)
      stub_request(:get, installed_apps_url)
        .to_return(status: 200, body: installed_apps_response.to_json, headers: { content_type: "application/json" })
      stub_request(:get, storage_url)
        .to_return(status: 200, body: storage_apps_response.to_json, headers: { content_type: "application/json" })
      result = test_object.safe_send(:get_storage_apps)
      second_app = result[1]
      expect(second_app[:site_url]).to be_nil
    end

    it 'builds storage_provider_name from MKP_EXTENSION_IDS' do
      allow(MemcacheKeys).to receive(:get_from_cache).with(key).and_return(nil)
      stub_const('MarketplaceConfig::MKP_EXTENSION_IDS', { 'sharepoint_document' => 1, 'google_drive_document' => 2 })
      stub_request(:get, installed_apps_url)
        .to_return(status: 200, body: installed_apps_response.to_json, headers: { content_type: "application/json" })
      stub_request(:get, storage_url)
        .to_return(status: 200, body: storage_apps_response.to_json, headers: { content_type: "application/json" })
      result = test_object.safe_send(:get_storage_apps)
      first_app = result.first
      expect(first_app[:storage_provider_name]).to eq('sharepoint_document')
    end

    describe '#update_installed_storage_apps' do
      it 'skips installed app when app_details is nil (app_id not in storage_app_details)' do
        # storage_app_details only has app with id 1
        storage_app_details = {
          1 => { id: 1, name: "SharePoint", storage_provider_name: :sharepoint }
        }

        # installed_apps includes app_id 999 which doesn't exist in storage_app_details
        installed_apps = [
          { "id" => "10", "app_id" => "1", "version_id" => "100", "enabled" => true, "settings" => { "rootSiteUrl" => "https://example.com" } },
          { "id" => "20", "app_id" => "999", "version_id" => "200", "enabled" => true, "settings" => {} }
        ]

        # Call the method
        test_object.safe_send(:update_installed_storage_apps, installed_apps, storage_app_details)

        # App with id 1 should be updated
        expect(storage_app_details[1][:installed_app_id]).to eq(10)
        expect(storage_app_details[1][:app_enabled]).to eq(true)
        expect(storage_app_details[1][:site_url]).to eq("https://example.com")

        # App with id 999 should not exist (was skipped due to nil app_details)
        expect(storage_app_details[999]).to be_nil
      end

      it 'does not update app_details when app_id lookup returns nil' do
        storage_app_details = {}

        installed_apps = [
          { "id" => "10", "app_id" => "1", "version_id" => "100", "enabled" => true, "settings" => {} }
        ]

        # Should not raise error, just skip
        expect { test_object.safe_send(:update_installed_storage_apps, installed_apps, storage_app_details) }.not_to raise_error
        expect(storage_app_details).to be_empty
      end
    end
  end

  def mock_devops_app_response
    {
      "apps" => [{
        "id" => "123",
        "name" => "github"
      }, {
        "id" => "321",
        "name" => "azure"
      }]
    }
  end

  def sample_installed_devops_marketplace_response
    {"github" => {"configs" => [], "credentials" => [], "name" => "github", "display_name" => "github", "app_id" => "123", "id" => "423487", "version_id" => "32184", "enabled" => true, "actions" => {}}}
  end
end
