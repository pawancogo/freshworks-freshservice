# frozen_string_literal: true
require_relative '../../spec_helper'

describe Workato::RecipeUpdater do

  describe '#calling recipe update worker' do
    it 'should call recipe update client service for reactiving recipes post task exhaustion' do
      error_alert_recipe = { id: 123, folder_id: 1, name: 'Error Alert', running: false }
      other_folder_recipe = { id: 132, folder_id: 4, name: 'Import Recipe', running: false }
      allow_any_instance_of(Workato::Client).to(receive(:find_tenant).and_return({id: 1, task_limit: 500}))
      allow_any_instance_of(Workato::Client).to(receive(:fetch_folders).and_return([{id: 1, name: 'BambooHR Integration'}]))
      allow_any_instance_of(Workato::Client).to(receive(:fetch_recipes).and_return([error_alert_recipe, other_folder_recipe]))
      allow_any_instance_of(Workato::Client).to(receive(:make_rest_call).and_return({json_data: {result: [{name: 'Alert Preferences', id: 124, data: {AlertEnabled: true}}]} }))
      described_class.new.perform({ action: 'enable_operational_recipes', recipe_activation: true})
    end

    it 'should call recipe update client service for reactiving recipes excluding error alert recipe post task exhaustion' do
      error_alert_recipe = { id: 123, folder_id: 1, name: 'Error Alert', running: false }
      other_folder_recipe = { id: 132, folder_id: 4, name: 'Import Recipe', running: false }
      allow_any_instance_of(Workato::Client).to(receive(:find_tenant).and_return({id: 1, task_limit: 500}))
      allow_any_instance_of(Workato::Client).to(receive(:fetch_folders).and_return([{id: 1, name: 'BambooHR Integration'}]))
      allow_any_instance_of(Workato::Client).to(receive(:fetch_recipes).and_return([error_alert_recipe, other_folder_recipe]))
      allow_any_instance_of(Workato::Client).to(receive(:make_rest_call).and_return({json_data: { result: [] }}))
      described_class.new.perform({ action: 'enable_operational_recipes', recipe_activation: true})
    end

    it 'should call recipe update client service for activiting alert recipes when alert toggle is enabled' do
      error_alert_recipe = { id: 123, folder_id: 12, name: 'Error Alert', running: false }
      allow_any_instance_of(Workato::Client).to(receive(:make_rest_call).and_return({json_data: { result: [{id: 1}] }}))
      allow_any_instance_of(Workato::Client).to(receive(:fetch_recipes).and_return([error_alert_recipe]))
      described_class.new.perform({ action: 'enable_alert_recipes', pref: true})
    end

    # Test case for components/workato/lib/workato/client.rb#connector_params
    it 'should call connector_params for freshservice provider when enabling connections' do
      connections = [{ 'id' => 123, 'provider' => 'freshservice' }]
      client_instance = Workato::Client.new
      allow(Workato::Client).to receive(:new).and_return(client_instance)

      allow(client_instance).to receive(:full_domain).and_return('test.freshservice.com')
      allow(client_instance).to receive(:current_user).and_return(double(single_access_token: 'test_api_key'))
      allow(client_instance).to receive(:update_connection)

      described_class.new.send(:enable_connections, connections)

      expect(client_instance).to have_received(:full_domain)
      expect(client_instance).to have_received(:current_user)
    end

    # Test case for components/workato/lib/workato/client.rb#connector_params
    it 'should call connector_params for non-freshservice provider' do
      connections = [{ 'id' => 456, 'provider' => 'bamboohr' }]
      client_instance = Workato::Client.new
      allow(Workato::Client).to receive(:new).and_return(client_instance)

      recipe_params = {
        base_url: 'https://api.bamboohr.com',
        header_pair: [{ key: 'Authorization', value: 'placeholder' }]
      }

      stub_const('Workato::Constants::RECIPE_CONNECTION_PARAMS', { bamboohr: recipe_params })
      stub_const('Workato::Constants::TOKEN_PARAM', 'test_token_param')
      stub_const('Workato::WORKATO_CONFIG', { callback_token: 'test_callback_token' })

      freshops_subdomain = { 'test_pod' => 'test-subdomain' }
      base_domain = { 'test' => 'freshservice.com' }

      app_config_mock = double('AppConfig')
      allow(app_config_mock).to receive(:[]).with(:freshops_subdomain).and_return(freshops_subdomain)
      allow(app_config_mock).to receive(:[]).with('base_domain').and_return(base_domain)
      stub_const('AppConfig', app_config_mock)

      pod_config_mock = double('PodConfig')
      allow(pod_config_mock).to receive(:[]).with('CURRENT_POD').and_return('test_pod')
      stub_const('PodConfig', pod_config_mock)

      allow(client_instance).to receive(:update_connection)

      described_class.new.send(:enable_connections, connections)

      expect(app_config_mock).to have_received(:[]).with(:freshops_subdomain)
      expect(pod_config_mock).to have_received(:[]).with('CURRENT_POD')
    end

    # Test case for components/workato/lib/workato/client.rb#fs_connector_params
    it 'should call update_connection with fs_connector_params for freshservice provider' do
      connections = [{ 'id' => 789, 'provider' => 'freshservice' }]

      client_instance = Workato::Client.new
      allow(Workato::Client).to receive(:new).and_return(client_instance)

      mock_account = double('Account', present?: true, full_domain: 'example.freshservice.com')
      mock_user = double('User', single_access_token: 'fs_api_token_123')

      allow(Account).to receive(:current).and_return(mock_account)
      allow(User).to receive(:current).and_return(mock_user)
      allow(client_instance).to receive(:update_connection)

      described_class.new.send(:enable_connections, connections)

      expected_body = {
        input: {
          helpdesk: 'example.freshservice.com',
          is_api_key: 'true',
          api_key: 'fs_api_token_123'
        }
      }

      expect(client_instance).to have_received(:update_connection).with(
        hash_including(
          id: 789,
          body: expected_body
        )
      )
    end
  end
end
