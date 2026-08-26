# frozen_string_literal: true

require_relative '../../../../../../spec_helper'

RSpec.describe Communication::Channels::Zoom::EventHandlers::WorkspaceAppConnected do
  include Communication::ZoomHelper

  let(:zoom_app_with_install_in_progress) do
    Account.current.installed_applications.create(application: application,
                                                    configs: { install_status: :inprogress })
  end

  context 'with valid event params' do
    it 'updates channel_id, tenant_id, app_version and install_status' do
      zoom_app = zoom_app_with_install_in_progress
      expect(zoom_app.configs[:install_status]).to eq(:inprogress)
      expect(zoom_app.configs[:app_version]).to be_nil

      result = described_class.new(params: workspace_app_connected_event_params, application: zoom_app).call

      expect(zoom_app.configs[:install_status]).to eq(:completed)
      expect(zoom_app.configs.dig(:inputs, :channel_id)).to be_present
      expect(zoom_app.configs.dig(:inputs, :tenant_id)).to be_present
      expect(zoom_app.configs[:app_version]).to eq('2')
      expect(result).to be_truthy
    end

    it 'updates app_version even when it was previously set' do
      zoom_app = zoom_app_with_install_in_progress
      zoom_app.configs[:app_version] = '1'
      zoom_app.save!

      result = described_class.new(params: workspace_app_connected_event_params, application: zoom_app).call

      expect(zoom_app.configs[:app_version]).to eq('2')
      expect(result).to be_truthy
    end
  end

  context 'with invalid event params' do
    it 'does not update config and returns nil when channel_id is missing' do
      zoom_app = zoom_app_with_install_in_progress
      invalid_params = workspace_app_connected_event_params.deep_dup
      invalid_params[:client][:channel_id] = nil

      result = described_class.new(params: invalid_params, application: zoom_app).call

      expect(zoom_app.configs[:install_status]).to eq(:inprogress)
      expect(zoom_app.configs.dig(:inputs, :channel_id)).to be_nil
      expect(zoom_app.configs.dig(:inputs, :tenant_id)).to be_nil
      expect(zoom_app.configs[:app_version]).to be_nil
      expect(result).to be_nil
    end

    it 'does not update config and returns nil when channel_unique_id is missing' do
      zoom_app = zoom_app_with_install_in_progress
      invalid_params = workspace_app_connected_event_params.deep_dup
      invalid_params[:client][:channel_unique_id] = nil

      result = described_class.new(params: invalid_params, application: zoom_app).call

      expect(zoom_app.configs[:install_status]).to eq(:inprogress)
      expect(zoom_app.configs.dig(:inputs, :channel_id)).to be_nil
      expect(zoom_app.configs.dig(:inputs, :tenant_id)).to be_nil
      expect(zoom_app.configs[:app_version]).to be_nil
      expect(result).to be_nil
    end

    it 'does not update config when params are completely empty' do
      zoom_app = zoom_app_with_install_in_progress
      result = described_class.new(params: {}, application: zoom_app).call

      expect(zoom_app.configs[:install_status]).to eq(:inprogress)
      expect(zoom_app.configs.dig(:inputs, :channel_id)).to be_nil
      expect(zoom_app.configs.dig(:inputs, :tenant_id)).to be_nil
      expect(zoom_app.configs[:app_version]).to be_nil
      expect(result).to be_nil
    end

    it 'does not set app_version when app_version is missing from params' do
      zoom_app = zoom_app_with_install_in_progress
      params_without_version = workspace_app_connected_event_params.deep_dup
      params_without_version[:client].delete(:app_version)

      result = described_class.new(params: params_without_version, application: zoom_app).call

      expect(zoom_app.configs[:install_status]).to eq(:completed)
      expect(zoom_app.configs.dig(:inputs, :channel_id)).to be_present
      expect(zoom_app.configs.dig(:inputs, :tenant_id)).to be_present
      expect(zoom_app.configs[:app_version]).to be_nil
      expect(result).to be_truthy
    end

    it 'does not set app_version when app_version is nil' do
      zoom_app = zoom_app_with_install_in_progress
      params_with_nil_version = workspace_app_connected_event_params.deep_dup
      params_with_nil_version[:client][:app_version] = nil

      result = described_class.new(params: params_with_nil_version, application: zoom_app).call

      expect(zoom_app.configs[:install_status]).to eq(:completed)
      expect(zoom_app.configs.dig(:inputs, :channel_id)).to be_present
      expect(zoom_app.configs.dig(:inputs, :tenant_id)).to be_present
      expect(zoom_app.configs[:app_version]).to be_nil
      expect(result).to be_truthy
    end

    it 'does not set app_version when app_version is empty string' do
      zoom_app = zoom_app_with_install_in_progress
      params_with_empty_version = workspace_app_connected_event_params.deep_dup
      params_with_empty_version[:client][:app_version] = ''

      result = described_class.new(params: params_with_empty_version, application: zoom_app).call

      expect(zoom_app.configs[:install_status]).to eq(:completed)
      expect(zoom_app.configs.dig(:inputs, :channel_id)).to be_present
      expect(zoom_app.configs.dig(:inputs, :tenant_id)).to be_present
      expect(zoom_app.configs[:app_version]).to be_nil
      expect(result).to be_truthy
    end

    it 'does not set app_version when app_version is whitespace only' do
      zoom_app = zoom_app_with_install_in_progress
      params_with_whitespace_version = workspace_app_connected_event_params.deep_dup
      params_with_whitespace_version[:client][:app_version] = '   '

      result = described_class.new(params: params_with_whitespace_version, application: zoom_app).call

      expect(zoom_app.configs[:install_status]).to eq(:completed)
      expect(zoom_app.configs.dig(:inputs, :channel_id)).to be_present
      expect(zoom_app.configs.dig(:inputs, :tenant_id)).to be_present
      expect(zoom_app.configs[:app_version]).to be_nil
      expect(result).to be_truthy
    end
  end

  context 'without zoom_app' do
    it 'does not update config and returns nil' do
      result = described_class.new(params: workspace_app_connected_event_params, application: nil).call
      expect(result).to be_nil
    end
  end

  context 'when channel_id already exists' do
    it 'does not update config and returns nil' do
      zoom_app = installed_application(channel_id: 'existing_channel_123')

      result = described_class.new(params: workspace_app_connected_event_params, application: zoom_app).call

      expect(zoom_app.configs[:install_status]).to eq(:completed)
      expect(zoom_app.configs.dig(:inputs, :channel_id)).to eq('existing_channel_123')
      expect(zoom_app.configs[:app_version]).to be_nil  # Should not be updated
      expect(result).to be_nil
    end
  end

  context 'logging behavior for app_version' do
    it 'logs missing app_version when app_version is nil' do
      zoom_app = zoom_app_with_install_in_progress
      params_with_nil_version = workspace_app_connected_event_params.deep_dup
      params_with_nil_version[:client][:app_version] = nil

      allow(Rails.logger).to receive(:info)

      described_class.new(params: params_with_nil_version, application: zoom_app).call

      expect(Rails.logger).to have_received(:info).with(
        '[Zoom][WorkspaceAppConnected] Account: 1 - app_version is missing or blank in event data'
      )
    end

    it 'logs missing app_version when app_version is empty string' do
      zoom_app = zoom_app_with_install_in_progress
      params_with_empty_version = workspace_app_connected_event_params.deep_dup
      params_with_empty_version[:client][:app_version] = ''

      allow(Rails.logger).to receive(:info)

      described_class.new(params: params_with_empty_version, application: zoom_app).call

      expect(Rails.logger).to have_received(:info).with(
        '[Zoom][WorkspaceAppConnected] Account: 1 - app_version is missing or blank in event data'
      )
    end

    it 'logs missing app_version when app_version is missing from params' do
      zoom_app = zoom_app_with_install_in_progress
      params_without_version = workspace_app_connected_event_params.deep_dup
      params_without_version[:client].delete(:app_version)

      allow(Rails.logger).to receive(:info)

      described_class.new(params: params_without_version, application: zoom_app).call

      expect(Rails.logger).to have_received(:info).with(
        '[Zoom][WorkspaceAppConnected] Account: 1 - app_version is missing or blank in event data'
      )
    end
  end

  context 'initialization and logging' do
    it 'logs received installation event with account and version information' do
      zoom_app = zoom_app_with_install_in_progress
      params = workspace_app_connected_event_params

      allow(Rails.logger).to receive(:info)

      described_class.new(params: params, application: zoom_app)

      expect(Rails.logger).to have_received(:info).with(
        '[Zoom][WorkspaceAppConnected] Received installation event - Account: 1, Version: 2'
      )
    end

    it 'logs application information during initialization' do
      zoom_app = zoom_app_with_install_in_progress
      params = workspace_app_connected_event_params

      allow(Rails.logger).to receive(:info)

      described_class.new(params: params, application: zoom_app)

      expect(Rails.logger).to have_received(:info).with(
        "[Zoom][WorkspaceAppConnected] Application passed: #{zoom_app.inspect}"
      )
    end

    it 'properly symbolizes keys during initialization' do
      zoom_app = zoom_app_with_install_in_progress
      string_key_params = {
        'client' => {
          'account_id' => '1',
          'channel_id' => 'test_channel',
          'channel_unique_id' => 'test_unique_id',
          'app_version' => '2'
        }
      }

      allow(Rails.logger).to receive(:info)

      instance = described_class.new(params: string_key_params, application: zoom_app)
      result = instance.call

      expect(zoom_app.configs[:install_status]).to eq(:completed)
      expect(zoom_app.configs.dig(:inputs, :channel_id)).to eq('test_channel')
      expect(result).to be_truthy
    end
  end

  context 'channel_id_exists? behavior' do
    it 'logs when channel_id already exists' do
      zoom_app = installed_application(channel_id: 'existing_channel_123')
      params = workspace_app_connected_event_params

      allow(Rails.logger).to receive(:info)

      described_class.new(params: params, application: zoom_app).call

      expect(Rails.logger).to have_received(:info).with(
        '[Zoom][WorkspaceAppConnected] Channel ID already exists - Account: 1, existing channel_id: existing_channel_123'
      )
    end

    it 'returns true when channel_id exists in configs' do
      zoom_app = installed_application(channel_id: 'existing_channel')
      params = workspace_app_connected_event_params

      instance = described_class.new(params: params, application: zoom_app)
      result = instance.send(:channel_id_exists?)

      expect(result).to be_truthy
    end

    it 'returns false when channel_id does not exist in configs' do
      zoom_app = zoom_app_with_install_in_progress
      params = workspace_app_connected_event_params

      instance = described_class.new(params: params, application: zoom_app)
      result = instance.send(:channel_id_exists?)

      expect(result).to be_falsey
    end
  end

  context 'invalid_channel_params? behavior' do
    it 'logs invalid channel params when both are missing' do
      zoom_app = zoom_app_with_install_in_progress
      invalid_params = { client: {} }

      allow(Rails.logger).to receive(:info)

      described_class.new(params: invalid_params, application: zoom_app).call

      expect(Rails.logger).to have_received(:info).with(
        '[Zoom][WorkspaceAppConnected] Invalid channel params - channel_id: , channel_unique_id: '
      )
    end

    it 'returns true when channel_id is missing' do
      zoom_app = zoom_app_with_install_in_progress
      params = { client: { channel_unique_id: 'test_unique_id' } }

      instance = described_class.new(params: params, application: zoom_app)
      result = instance.send(:invalid_channel_params?)

      expect(result).to be_truthy
    end

    it 'returns true when channel_unique_id is missing' do
      zoom_app = zoom_app_with_install_in_progress
      params = { client: { channel_id: 'test_channel_id' } }

      instance = described_class.new(params: params, application: zoom_app)
      result = instance.send(:invalid_channel_params?)

      expect(result).to be_truthy
    end

    it 'returns false when both channel params are present' do
      zoom_app = zoom_app_with_install_in_progress
      params = workspace_app_connected_event_params

      instance = described_class.new(params: params, application: zoom_app)
      result = instance.send(:invalid_channel_params?)

      expect(result).to be_falsey
    end
  end

  context 'memoization behavior' do
    it 'memoizes channel_id value' do
      zoom_app = zoom_app_with_install_in_progress
      params = workspace_app_connected_event_params

      instance = described_class.new(params: params, application: zoom_app)

      # Call twice to test memoization
      first_call = instance.send(:channel_id)
      second_call = instance.send(:channel_id)

      expect(first_call).to eq(second_call)
      expect(first_call).to eq('test_channel_id_123')
    end

    it 'memoizes channel_unique_id value' do
      zoom_app = zoom_app_with_install_in_progress
      params = workspace_app_connected_event_params

      instance = described_class.new(params: params, application: zoom_app)

      # Call twice to test memoization
      first_call = instance.send(:channel_unique_id)
      second_call = instance.send(:channel_unique_id)

      expect(first_call).to eq(second_call)
      expect(first_call).to eq('T022H1EJ9DM')
    end
  end

  context 'edge cases and boundary conditions' do
    it 'handles params with deeply nested nil values' do
      zoom_app = zoom_app_with_install_in_progress
      params = { client: { account_id: nil, channel_id: nil, channel_unique_id: nil, app_version: nil } }

      allow(Rails.logger).to receive(:info)

      result = described_class.new(params: params, application: zoom_app).call

      expect(result).to be_nil
      expect(zoom_app.configs[:install_status]).to eq(:inprogress)
    end

    it 'handles numeric app_version' do
      zoom_app = zoom_app_with_install_in_progress
      params = workspace_app_connected_event_params.deep_dup
      params[:client][:app_version] = 123

      result = described_class.new(params: params, application: zoom_app).call

      expect(zoom_app.configs[:app_version]).to eq(123)
      expect(result).to be_truthy
    end

    it 'preserves existing configs not related to installation' do
      zoom_app = zoom_app_with_install_in_progress
      zoom_app.configs[:custom_setting] = 'preserved_value'
      zoom_app.save!

      described_class.new(params: workspace_app_connected_event_params, application: zoom_app).call

      expect(zoom_app.configs[:custom_setting]).to eq('preserved_value')
      expect(zoom_app.configs[:install_status]).to eq(:completed)
    end

    it 'sets new inputs hash with channel_id and tenant_id' do
      zoom_app = zoom_app_with_install_in_progress
      original_inputs = zoom_app.configs[:inputs]

      described_class.new(params: workspace_app_connected_event_params, application: zoom_app).call

      expect(zoom_app.configs.dig(:inputs, :channel_id)).to eq('test_channel_id_123')
      expect(zoom_app.configs.dig(:inputs, :tenant_id)).to eq('T022H1EJ9DM')
      expect(zoom_app.configs[:inputs]).not_to eq(original_inputs)
    end

    it 'handles missing client section in params' do
      zoom_app = zoom_app_with_install_in_progress
      params = { other: 'data' }

      allow(Rails.logger).to receive(:info)

      result = described_class.new(params: params, application: zoom_app).call

      expect(result).to be_nil
      expect(zoom_app.configs[:install_status]).to eq(:inprogress)
    end
  end

  context 'call method return values' do
    it 'returns nil when zoom_app is nil' do
      result = described_class.new(params: workspace_app_connected_event_params, application: nil).call
      expect(result).to be_nil
    end

    it 'returns nil when channel params are invalid' do
      zoom_app = zoom_app_with_install_in_progress
      invalid_params = workspace_app_connected_event_params.deep_dup
      invalid_params[:client][:channel_id] = nil

      result = described_class.new(params: invalid_params, application: zoom_app).call
      expect(result).to be_nil
    end

    it 'returns nil when channel_id already exists' do
      zoom_app = installed_application(channel_id: 'existing_channel')
      result = described_class.new(params: workspace_app_connected_event_params, application: zoom_app).call
      expect(result).to be_nil
    end

    it 'returns truthy when update is successful' do
      zoom_app = zoom_app_with_install_in_progress
      result = described_class.new(params: workspace_app_connected_event_params, application: zoom_app).call
      expect(result).to be_truthy
    end
  end

  context 'database interaction' do
    it 'saves the zoom_app after updating configs' do
      zoom_app = zoom_app_with_install_in_progress
      expect(zoom_app).to receive(:save!).and_call_original

      described_class.new(params: workspace_app_connected_event_params, application: zoom_app).call
    end

    it 'handles save failure gracefully' do
      zoom_app = zoom_app_with_install_in_progress
      allow(zoom_app).to receive(:save!).and_raise(ActiveRecord::RecordInvalid.new(zoom_app))

      expect do
        described_class.new(params: workspace_app_connected_event_params, application: zoom_app).call
      end.to raise_error(ActiveRecord::RecordInvalid)
    end
  end

  context 'private method accessibility' do
    it 'provides access to params via attr_reader' do
      zoom_app = zoom_app_with_install_in_progress
      params = workspace_app_connected_event_params

      instance = described_class.new(params: params, application: zoom_app)

      expect(instance.send(:params)).to eq(params.deep_symbolize_keys)
    end

    it 'provides access to zoom_app via attr_reader' do
      zoom_app = zoom_app_with_install_in_progress
      params = workspace_app_connected_event_params

      instance = described_class.new(params: params, application: zoom_app)

      expect(instance.send(:zoom_app)).to eq(zoom_app)
    end
  end

  context 'app_version handling variants' do
    it 'handles app_version as string with spaces around' do
      zoom_app = zoom_app_with_install_in_progress
      params = workspace_app_connected_event_params.deep_dup
      params[:client][:app_version] = ' 2.1.0 '

      result = described_class.new(params: params, application: zoom_app).call

      expect(zoom_app.configs[:app_version]).to eq(' 2.1.0 ')
      expect(result).to be_truthy
    end

    it 'handles very long app_version string' do
      zoom_app = zoom_app_with_install_in_progress
      long_version = 'a' * 1000
      params = workspace_app_connected_event_params.deep_dup
      params[:client][:app_version] = long_version

      result = described_class.new(params: params, application: zoom_app).call

      expect(zoom_app.configs[:app_version]).to eq(long_version)
      expect(result).to be_truthy
    end

    it 'handles app_version with special characters' do
      zoom_app = zoom_app_with_install_in_progress
      special_version = '2.1.0-beta+build.123'
      params = workspace_app_connected_event_params.deep_dup
      params[:client][:app_version] = special_version

      result = described_class.new(params: params, application: zoom_app).call

      expect(zoom_app.configs[:app_version]).to eq(special_version)
      expect(result).to be_truthy
    end
  end
end
