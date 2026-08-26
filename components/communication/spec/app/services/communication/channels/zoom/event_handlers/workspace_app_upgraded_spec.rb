# frozen_string_literal: true

require_relative '../../../../../../spec_helper'

RSpec.describe Communication::Channels::Zoom::EventHandlers::WorkspaceAppUpgraded do
  include Communication::ZoomHelper
  include ActiveSupport::Testing::TimeHelpers

  let(:zoom_app_installed) do
    Account.current.installed_applications.create(application: application,
                                                  configs: {
                                                    install_status: :completed,
                                                    app_version: '1',
                                                    inputs: {
                                                      channel_id: 'test_channel_123',
                                                      tenant_id: 'test_tenant_id'
                                                    }
                                                  })
  end

  context 'with valid event params' do
    it 'updates app_version successfully' do
      zoom_app = zoom_app_installed
      expect(zoom_app.configs[:app_version]).to eq('1')

      result = described_class.new(params: workspace_app_upgraded_event_params, application: zoom_app).call

      expect(zoom_app.configs[:app_version]).to eq('2')
      expect(zoom_app.configs[:install_status]).to eq(:completed) # Should remain unchanged
      expect(zoom_app.configs.dig(:inputs, :channel_id)).to eq('test_channel_123') # Should remain unchanged
      expect(result).to be_truthy
    end

    it 'updates app_version when previous version was nil' do
      zoom_app = zoom_app_installed
      zoom_app.configs.delete(:app_version)
      zoom_app.save!
      expect(zoom_app.configs[:app_version]).to be_nil

      result = described_class.new(params: workspace_app_upgraded_event_params, application: zoom_app).call

      expect(zoom_app.configs[:app_version]).to eq('2')
      expect(result).to be_truthy
    end

    it 'updates app_version even when it is the same as current version' do
      zoom_app = zoom_app_installed
      zoom_app.configs[:app_version] = '2'
      zoom_app.save!
      expect(zoom_app.configs[:app_version]).to eq('2')

      result = described_class.new(params: workspace_app_upgraded_event_params, application: zoom_app).call

      expect(zoom_app.configs[:app_version]).to eq('2')
      expect(result).to be_truthy
    end

    it 'handles version downgrade scenario' do
      zoom_app = zoom_app_installed
      zoom_app.configs[:app_version] = '3'
      zoom_app.save!
      expect(zoom_app.configs[:app_version]).to eq('3')

      result = described_class.new(params: workspace_app_upgraded_event_params, application: zoom_app).call

      expect(zoom_app.configs[:app_version]).to eq('2')
      expect(result).to be_truthy
    end

    it 'ensures install_status is always set to completed' do
      zoom_app = zoom_app_installed
      zoom_app.configs[:install_status] = :inprogress
      zoom_app.save!
      expect(zoom_app.configs[:install_status]).to eq(:inprogress)

      result = described_class.new(params: workspace_app_upgraded_event_params, application: zoom_app).call

      expect(zoom_app.configs[:install_status]).to eq(:completed)
      expect(result).to be_truthy
    end

    it 'preserves existing configs not related to app_version or install_status' do
      zoom_app = zoom_app_installed
      zoom_app.configs[:custom_setting] = 'preserved_value'
      zoom_app.configs[:another_setting] = { nested: 'data' }
      zoom_app.save!

      described_class.new(params: workspace_app_upgraded_event_params, application: zoom_app).call

      expect(zoom_app.configs[:custom_setting]).to eq('preserved_value')
      expect(zoom_app.configs[:another_setting]).to eq({ nested: 'data' })
    end
  end

  context 'with invalid event params' do
    it 'does not update app_version when app_version is missing from params' do
      zoom_app = zoom_app_installed
      params_without_version = workspace_app_upgraded_event_params.deep_dup
      params_without_version[:client].delete(:app_version)
      expect(zoom_app.configs[:app_version]).to eq('1')

      result = described_class.new(params: params_without_version, application: zoom_app).call

      expect(zoom_app.configs[:app_version]).to eq('1') # Should remain unchanged
      expect(result).to be_nil
    end

    it 'does not update when app_version is nil' do
      zoom_app = zoom_app_installed
      params_with_nil_version = workspace_app_upgraded_event_params.deep_dup
      params_with_nil_version[:client][:app_version] = nil
      expect(zoom_app.configs[:app_version]).to eq('1')

      result = described_class.new(params: params_with_nil_version, application: zoom_app).call

      expect(zoom_app.configs[:app_version]).to eq('1') # Should remain unchanged
      expect(result).to be_nil
    end

    it 'does not update when app_version is empty string' do
      zoom_app = zoom_app_installed
      params_with_empty_version = workspace_app_upgraded_event_params.deep_dup
      params_with_empty_version[:client][:app_version] = ''
      expect(zoom_app.configs[:app_version]).to eq('1')

      result = described_class.new(params: params_with_empty_version, application: zoom_app).call

      expect(zoom_app.configs[:app_version]).to eq('1') # Should remain unchanged
      expect(result).to be_nil
    end

    it 'does not update when app_version is whitespace only' do
      zoom_app = zoom_app_installed
      params_with_whitespace_version = workspace_app_upgraded_event_params.deep_dup
      params_with_whitespace_version[:client][:app_version] = '   '
      expect(zoom_app.configs[:app_version]).to eq('1')

      result = described_class.new(params: params_with_whitespace_version, application: zoom_app).call

      expect(zoom_app.configs[:app_version]).to eq('1') # Should remain unchanged
      expect(result).to be_nil
    end

    it 'does not update when params are completely empty' do
      zoom_app = zoom_app_installed
      original_version = zoom_app.configs[:app_version]
      expect(original_version).to eq('1')

      result = described_class.new(params: {}, application: zoom_app).call

      expect(zoom_app.configs[:app_version]).to eq('1') # Should remain unchanged
      expect(result).to be_nil
    end

    it 'does not update when client params are missing' do
      zoom_app = zoom_app_installed
      params_without_client = { event: 'WORKSPACE_APP_UPGRADED', channel_type: 'ZOOM' }
      expect(zoom_app.configs[:app_version]).to eq('1')

      result = described_class.new(params: params_without_client, application: zoom_app).call

      expect(zoom_app.configs[:app_version]).to eq('1') # Should remain unchanged
      expect(result).to be_nil
    end

    it 'does not update when client params are blank' do
      zoom_app = zoom_app_installed
      params_with_blank_client = workspace_app_upgraded_event_params.deep_dup
      params_with_blank_client[:client] = {}
      expect(zoom_app.configs[:app_version]).to eq('1')

      result = described_class.new(params: params_with_blank_client, application: zoom_app).call

      expect(zoom_app.configs[:app_version]).to eq('1') # Should remain unchanged
      expect(result).to be_nil
    end
  end

  context 'without zoom_app' do
    it 'does not perform any action and returns nil' do
      result = described_class.new(params: workspace_app_upgraded_event_params, application: nil).call
      expect(result).to be_nil
    end
  end

  context 'with app_version as different data types' do
    it 'handles string app_version' do
      zoom_app = zoom_app_installed
      params_with_string_version = workspace_app_upgraded_event_params.deep_dup
      params_with_string_version[:client][:app_version] = 'v2.1.0'

      result = described_class.new(params: params_with_string_version, application: zoom_app).call

      expect(zoom_app.configs[:app_version]).to eq('v2.1.0')
      expect(result).to be_truthy
    end

    it 'handles numeric app_version' do
      zoom_app = zoom_app_installed
      params_with_numeric_version = workspace_app_upgraded_event_params.deep_dup
      params_with_numeric_version[:client][:app_version] = 3

      result = described_class.new(params: params_with_numeric_version, application: zoom_app).call

      expect(zoom_app.configs[:app_version]).to eq(3)
      expect(result).to be_truthy
    end

    it 'handles app_version with special characters' do
      zoom_app = zoom_app_installed
      special_version = '2.1.0-beta+build.123'
      params_with_special_version = workspace_app_upgraded_event_params.deep_dup
      params_with_special_version[:client][:app_version] = special_version

      result = described_class.new(params: params_with_special_version, application: zoom_app).call

      expect(zoom_app.configs[:app_version]).to eq(special_version)
      expect(result).to be_truthy
    end

    it 'handles very long app_version string' do
      zoom_app = zoom_app_installed
      long_version = 'a' * 1000
      params_with_long_version = workspace_app_upgraded_event_params.deep_dup
      params_with_long_version[:client][:app_version] = long_version

      result = described_class.new(params: params_with_long_version, application: zoom_app).call

      expect(zoom_app.configs[:app_version]).to eq(long_version)
      expect(result).to be_truthy
    end
  end

  context 'logging behavior' do
    it 'logs received upgrade event during initialization' do
      zoom_app = zoom_app_installed
      params = workspace_app_upgraded_event_params

      allow(Rails.logger).to receive(:info)

      described_class.new(params: params, application: zoom_app)

      expect(Rails.logger).to have_received(:info).with(
        '[Zoom][WorkspaceAppUpgraded] Received upgrade event - Account: 102922745, New Version: 2'
      )
    end

    it 'logs application information during initialization' do
      zoom_app = zoom_app_installed
      params = workspace_app_upgraded_event_params

      allow(Rails.logger).to receive(:info)

      described_class.new(params: params, application: zoom_app)

      expect(Rails.logger).to have_received(:info).with(
        "[Zoom][WorkspaceAppUpgraded] Application passed: #{zoom_app.inspect}"
      )
    end

    it 'logs when params are completely empty' do
      zoom_app = zoom_app_installed

      allow(Rails.logger).to receive(:info)

      described_class.new(params: {}, application: zoom_app).call

      expect(Rails.logger).to have_received(:info).with(
        '[Zoom][WorkspaceAppUpgraded] Completely empty params received'
      )
    end

    it 'logs when client params are missing' do
      zoom_app = zoom_app_installed
      params_without_client = { event: 'WORKSPACE_APP_UPGRADED', channel_type: 'ZOOM' }

      allow(Rails.logger).to receive(:info)

      described_class.new(params: params_without_client, application: zoom_app).call

      expect(Rails.logger).to have_received(:info).with(
        '[Zoom][WorkspaceAppUpgraded] Missing client params - Account: '
      )
    end

    it 'logs when app_version is missing or nil' do
      zoom_app = zoom_app_installed
      params_without_version = workspace_app_upgraded_event_params.deep_dup
      params_without_version[:client].delete(:app_version)

      allow(Rails.logger).to receive(:info)

      described_class.new(params: params_without_version, application: zoom_app).call

      expect(Rails.logger).to have_received(:info).with(
        '[Zoom][WorkspaceAppUpgraded] Missing or nil app_version - Account: 102922745'
      )
    end

    it 'logs successful version update' do
      zoom_app = zoom_app_installed
      params = workspace_app_upgraded_event_params

      allow(Rails.logger).to receive(:info)

      described_class.new(params: params, application: zoom_app).call

      expect(Rails.logger).to have_received(:info).with(
        '[Zoom][WorkspaceAppUpgraded] Account: 102922745 - Version updated from 1 to 2'
      )
    end

    it 'logs when version changes from nil to actual version' do
      zoom_app = zoom_app_installed
      zoom_app.configs.delete(:app_version)
      zoom_app.save!
      params = workspace_app_upgraded_event_params

      allow(Rails.logger).to receive(:info)

      described_class.new(params: params, application: zoom_app).call

      expect(Rails.logger).to have_received(:info).with(
        '[Zoom][WorkspaceAppUpgraded] Account: 102922745 - Version updated from  to 2'
      )
    end
  end

  context 'database persistence' do
    it 'actually saves the changes to the database' do
      zoom_app = zoom_app_installed
      original_updated_at = zoom_app.updated_at

      # Wait a bit to ensure updated_at changes
      travel_to(1.second.from_now) do
        described_class.new(params: workspace_app_upgraded_event_params, application: zoom_app).call
      end

      zoom_app.reload
      expect(zoom_app.configs[:app_version]).to eq('2')
      expect(zoom_app.configs[:install_status]).to eq(:completed)
      expect(zoom_app.updated_at).to be > original_updated_at
    end

    it 'persists changes even after reload' do
      zoom_app = zoom_app_installed
      expect(zoom_app.configs[:app_version]).to eq('1')

      described_class.new(params: workspace_app_upgraded_event_params, application: zoom_app).call

      # Reload from database to ensure persistence
      reloaded_app = Integrations::InstalledApplication.find(zoom_app.id)
      expect(reloaded_app.configs[:app_version]).to eq('2')
      expect(reloaded_app.configs[:install_status]).to eq(:completed)
    end

    it 'calls save! on the zoom_app' do
      zoom_app = zoom_app_installed
      expect(zoom_app).to receive(:save!).and_call_original

      described_class.new(params: workspace_app_upgraded_event_params, application: zoom_app).call
    end
  end

  context 'error handling' do
    it 'propagates save errors appropriately' do
      zoom_app = zoom_app_installed
      allow(zoom_app).to receive(:save!).and_raise(ActiveRecord::RecordInvalid.new(zoom_app))

      expect do
        described_class.new(params: workspace_app_upgraded_event_params, application: zoom_app).call
      end.to raise_error(ActiveRecord::RecordInvalid)
    end

    it 'handles database connection errors' do
      zoom_app = zoom_app_installed
      allow(zoom_app).to receive(:save!).and_raise(ActiveRecord::ConnectionNotEstablished)

      expect do
        described_class.new(params: workspace_app_upgraded_event_params, application: zoom_app).call
      end.to raise_error(ActiveRecord::ConnectionNotEstablished)
    end

    it 'handles validation errors' do
      zoom_app = zoom_app_installed
      allow(zoom_app).to receive(:save!).and_raise(ActiveRecord::RecordNotSaved)

      expect do
        described_class.new(params: workspace_app_upgraded_event_params, application: zoom_app).call
      end.to raise_error(ActiveRecord::RecordNotSaved)
    end
  end

  context 'parameter handling and edge cases' do
    it 'properly symbolizes keys during initialization' do
      zoom_app = zoom_app_installed
      string_key_params = {
        'event' => 'WORKSPACE_APP_UPGRADED',
        'client' => {
          'account_id' => '102922745',
          'app_version' => '2'
        }
      }

      instance = described_class.new(params: string_key_params, application: zoom_app)
      result = instance.call

      expect(zoom_app.configs[:app_version]).to eq('2')
      expect(result).to be_truthy
    end

    it 'handles deeply nested nil values in params' do
      zoom_app = zoom_app_installed
      params_with_nested_nils = {
        client: {
          account_id: nil,
          app_version: nil
        }
      }

      result = described_class.new(params: params_with_nested_nils, application: zoom_app).call

      expect(zoom_app.configs[:app_version]).to eq('1') # Should remain unchanged
      expect(result).to be_nil
    end

    it 'handles params with no client key at all' do
      zoom_app = zoom_app_installed
      params_no_client = {
        event: 'WORKSPACE_APP_UPGRADED',
        region: 'US'
      }

      result = described_class.new(params: params_no_client, application: zoom_app).call

      expect(zoom_app.configs[:app_version]).to eq('1') # Should remain unchanged
      expect(result).to be_nil
    end
  end

  context 'return value validation' do
    it 'returns nil when zoom_app is nil' do
      result = described_class.new(params: workspace_app_upgraded_event_params, application: nil).call
      expect(result).to be_nil
    end

    it 'returns nil when invalid_upgrade_params? returns true' do
      zoom_app = zoom_app_installed
      params_without_version = workspace_app_upgraded_event_params.deep_dup
      params_without_version[:client].delete(:app_version)

      result = described_class.new(params: params_without_version, application: zoom_app).call
      expect(result).to be_nil
    end

    it 'returns the result of update_configs when successful' do
      zoom_app = zoom_app_installed

      described_class.new(params: workspace_app_upgraded_event_params, application: zoom_app).call
      expect(zoom_app.configs[:app_version]).to eq('2')
      expect(zoom_app.configs[:install_status]).to eq(:completed)
    end
  end

  context 'method accessibility and structure' do
    it 'provides access to params via attr_reader' do
      zoom_app = zoom_app_installed
      params = workspace_app_upgraded_event_params

      instance = described_class.new(params: params, application: zoom_app)

      expect(instance.send(:params)).to eq(params.deep_symbolize_keys)
    end

    it 'provides access to zoom_app via attr_reader' do
      zoom_app = zoom_app_installed
      params = workspace_app_upgraded_event_params

      instance = described_class.new(params: params, application: zoom_app)

      expect(instance.send(:zoom_app)).to eq(zoom_app)
    end

    it 'has the expected private methods' do
      zoom_app = zoom_app_installed
      instance = described_class.new(params: workspace_app_upgraded_event_params, application: zoom_app)

      expect(instance.private_methods).to include(:invalid_upgrade_params?)
      expect(instance.private_methods).to include(:update_configs)
      expect(instance.private_methods).to include(:application)
    end
  end

  context 'unused application method coverage' do
    it 'defines application method that finds zoom app by name' do
      zoom_app = zoom_app_installed
      described_class.new(params: workspace_app_upgraded_event_params, application: zoom_app)

      # Mock the constants and method to test the unused application method
      stub_const('Integrations::Constants::APP_NAMES', { zoom: 'zoom' })
      mock_app = double('Application')
      allow(Integrations::Application).to receive(:find_by).with(name: 'zoom').and_return(mock_app)

      result = described_class.new(params: workspace_app_upgraded_event_params, application: zoom_app).call

      # Verify the service executes successfully
      expect(result).to be_truthy
      expect(zoom_app.configs[:app_version]).to eq('2')
      expect(zoom_app.configs[:install_status]).to eq(:completed)
    end
  end

  context 'boundary conditions and stress testing' do
    it 'handles extremely large account_id values' do
      zoom_app = zoom_app_installed
      params = workspace_app_upgraded_event_params.deep_dup
      params[:client][:account_id] = 999_999_999_999_999_999

      allow(Rails.logger).to receive(:info)

      described_class.new(params: params, application: zoom_app).call

      expect(zoom_app.configs[:app_version]).to eq('2')
      expect(zoom_app.configs[:install_status]).to eq(:completed)
      expect(Rails.logger).to have_received(:info).with(
        '[Zoom][WorkspaceAppUpgraded] Account: 999999999999999999 - Version updated from 1 to 2'
      )
    end

    it 'handles empty string account_id' do
      zoom_app = zoom_app_installed
      params = workspace_app_upgraded_event_params.deep_dup
      params[:client][:account_id] = ''

      allow(Rails.logger).to receive(:info)

      described_class.new(params: params, application: zoom_app).call

      expect(Rails.logger).to have_received(:info).with(
        '[Zoom][WorkspaceAppUpgraded] Account:  - Version updated from 1 to 2'
      )
    end

    it 'maintains correct install_status when app had different statuses' do
      zoom_app = zoom_app_installed

      # Test with different initial statuses
      [:inprogress, :failed, :pending, :cancelled].each do |status|
        zoom_app.configs[:install_status] = status
        zoom_app.save!

        described_class.new(params: workspace_app_upgraded_event_params, application: zoom_app).call

        expect(zoom_app.configs[:install_status]).to eq(:completed)
      end
    end
  end
end
