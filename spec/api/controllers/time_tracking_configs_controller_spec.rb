# frozen_string_literal: true

require 'spec_helper'

RSpec.describe TimeTrackingConfigsController, type: :controller, v2_controller: true do
  include JsonPattern

  setup :activate_authlogic

  before do
    setup
    stub_private_api
    login_admin
    @global_workspace = Account.current.workspaces.find_by(display_id: (Workspace::GLOBAL_WORKSPACE_DISPLAY_ID))
    @global_workspace.make_current
  end

  def wrap_cname(params)
    { time_tracking_config: params }
  end

  describe '#index', account_mode: :msp do
    # Classification: High Importance
    # Type: Happy Path
    # Scenario: Get all time tracking configurations
    # Impact: Core business functionality
    it 'returns all configurations when no module parameter is provided' do
      get :index, params: controller_params()[:params]
      expect(response).to have_http_status(:ok)
      expect(parsed_response['config']).to be_present
      expect(parsed_response['config']).to include('time_sheet_configs')
      expect(parsed_response['config']).to include('ticket_time_entry_configs')
    end

    # Classification: High Importance
    # Type: Happy Path
    # Scenario: Get ticket module configuration
    # Impact: Module-specific configuration access
    it 'returns ticket module configuration when module=ticket' do
      get :index, params: controller_params({ module: 'ticket' })[:params]

      expect(response).to have_http_status(:ok)
      expect(parsed_response['config']).to be_present
      expect(parsed_response['config']).to include('time_sheet_configs')
      expect(parsed_response['config']).to include('ticket_time_entry_configs')
    end

    # Classification: High Importance
    # Type: Edge Case
    # Scenario: Invalid module parameter provided
    # Impact: Input validation and error handling
    it 'returns error for invalid module parameter' do
      get :index, params: controller_params({ module: 'invalid_module' })[:params]

      expect(response).to have_http_status(:bad_request)
    end

    # Classification: High Importance
    # Type: Edge Case
    # Scenario: ITIL module access without proper feature
    # Impact: Feature access control
    it 'returns error when accessing ITIL module without itil_modules feature' do
      @account.features.itil_modules.destroy
      get :index, params: controller_params({ module: 'problem' })[:params]

      expect(response).to have_http_status(:forbidden)
    end

    it 'returns only ticket configs for accounts without itil_modules feature' do
      @account.features.itil_modules.destroy
      get :index, params: controller_params()[:params]
      expect(response).to have_http_status(:ok)
      expect(parsed_response['config']).to be_present
      expect(parsed_response['config']).to include('time_sheet_configs')
      expect(parsed_response['config']).to include('ticket_time_entry_configs')
      expect(parsed_response['config']).not_to include('problem_time_entry_configs')
      expect(parsed_response['config']).not_to include('change_time_entry_configs')
      expect(parsed_response['config']).not_to include('release_time_entry_configs')
    end
  end

  describe '# index with itil_modules feature for msp account', account_mode: :msp do

    # Classification: High Importance
    # Type: Happy Path
    # Scenario: ITIL module access with proper feature
    # Impact: Feature access control
    it 'returns ITIL module configuration when itil_modules feature is enabled' do
      allow_any_instance_of(Account).to receive(:features_included?).with(:itil_modules).and_return(true)
      allow(Config).to receive(:time_tracking_config).and_return({
        time_sheet_configs: { start_day_of_week: 1 },
        ticket_time_entry_configs: { auto_start_timer: false,  disable_time_tracking_by_status_ids: [4, 5]},
        problem_time_entry_configs: { auto_start_timer: false,  disable_time_tracking_by_status_ids: [4, 5]},
        change_time_entry_configs: { auto_start_timer: false,  disable_time_tracking_by_status_ids: [4, 5]},
        release_time_entry_configs: { auto_start_timer: false,  disable_time_tracking_by_status_ids: [4, 5]}
      })
      get :index, params: controller_params()[:params]

      expect(response).to have_http_status(:ok)
      expected_keys = %w[time_sheet_configs ticket_time_entry_configs problem_time_entry_configs change_time_entry_configs release_time_entry_configs]
      expected_keys.each do |exp_key|
        expect(parsed_response['config']).to include(exp_key)
      end
    end
  end

  describe '# index when config data is not seeded', account_mode: :msp do
    # Classification: High Importance
    # Type: Edge Case
    # Scenario: MSP access but data not seeded
    # Impact: Safe fallback behavior
    it 'returns empty config when data is not seeded' do
      allow(Config).to receive(:time_tracking_config).and_return(nil)
      get :index, params: controller_params()[:params]
      expect(response).to have_http_status(:ok)
      expect(parsed_response['config']).to be_empty
    end
  end

  describe '# index for ITSM account (denied by before_action_for_account)', account_mode: :itsm do
    it 'returns 403 with require_feature code' do
      get :index, params: controller_params()[:params]

      expect(response).to have_http_status(:forbidden)
      expect(parsed_response['code']).to eq('require_feature')
    end
  end

  describe '#update', account_mode: :msp do
    let(:valid_config_params) do
      {
        time_sheet_configs: { start_day_of_week: 2 },
        ticket_time_entry_configs: { auto_start_timer: true, disable_time_tracking_by_status_ids: [1, 2] }
      }
    end

    # Classification: High Importance
    # Type: Happy Path
    # Scenario: Successfully update time tracking configuration
    # Impact: Core business functionality
    it 'updates time tracking configuration successfully' do
      put(:update, params: wrap_cname(valid_config_params), format: :json)

      expect(response).to have_http_status(:ok)
      expect(parsed_response['config']).to be_present
      expect(parsed_response['config']['time_sheet_configs']['start_day_of_week']).to eq(2)
      expect(parsed_response['config']['ticket_time_entry_configs']['auto_start_timer']).to eq(true)
    end

    it 'updates time tracking configuration for all modules successfully' do
      all_module_configs = {
        time_sheet_configs: { start_day_of_week: 3 },
        ticket_time_entry_configs: { auto_start_timer: true, disable_time_tracking_by_status_ids: [1, 2] },
        change_time_entry_configs: { auto_start_timer: true, disable_time_tracking_by_status_ids: [1, 2] },
        problem_time_entry_configs: { auto_start_timer: true, disable_time_tracking_by_status_ids: [1, 2] },
        release_time_entry_configs: { auto_start_timer: true, disable_time_tracking_by_status_ids: [1, 2] }
      }
      put(:update, params: wrap_cname(all_module_configs), format: :json)

      expect(response).to have_http_status(:ok)
      expect(parsed_response['config']).to be_present
      expect(parsed_response['config']['time_sheet_configs']['start_day_of_week']).to eq(3)
      %w[ticket problem change release].each do |mod|
        expect(parsed_response['config']["#{mod}_time_entry_configs"]['auto_start_timer']).to eq(true)
        expect(parsed_response['config']["#{mod}_time_entry_configs"]['disable_time_tracking_by_status_ids']).to eq([1, 2])
      end
    end

    it 'should fail when the time_sheet_configs contains invalid values for start_day_of_week' do
      invalid_config_params = {
        time_sheet_configs: { start_day_of_week: 8 }
      }
      put(:update, params: wrap_cname(invalid_config_params), format: :json)

      expect(response).to have_http_status(:bad_request)
      expect(parsed_response['description']).to eq('Validation failed')
      expect(parsed_response['errors'][0]).to eq({'field' => 'time_sheet_configs', 'message' => 'It should be of type Integer', 'code' => 'invalid_value', 'nested_field' => 'time_sheet_configs.start_day_of_week'})
    end

    it 'should fail when the params contains invalid keys' do
      invalid_config_params = {
        time_sheet_configs_invalid: { start_day_of_week: 6 },
        time_sheet_configs: { start_day_of_week: 5 }
      }
      put(:update, params: wrap_cname(invalid_config_params), format: :json)

      expect(response).to have_http_status(:unprocessable_entity)
      expect(parsed_response['message']).to include('Failed to update time entries configs.')
    end

    it 'should fail when the time_sheet_configs contains invalid keys' do
      invalid_config_params = {
        time_sheet_configs: { end_day_of_week: 5 }
      }
      put(:update, params: wrap_cname(invalid_config_params), format: :json)

      expect(response).to have_http_status(:unprocessable_entity)
      expect(parsed_response['message']).to include('Failed to update time entries configs.')
    end

    it 'should fail when the ticket_time_entry_configs contains invalid keys' do
      invalid_config_params = {
        ticket_time_entry_configs: { auto_stop_timer: true }
      }
      put(:update, params: wrap_cname(invalid_config_params), format: :json)

      expect(response).to have_http_status(:unprocessable_entity)
      expect(parsed_response['message']).to include('Failed to update time entries configs.')
    end

    it 'should not update when the ticket_time_entry_configs contains invalid values for the keys' do
      invalid_config_params = {
        ticket_time_entry_configs: { disable_time_tracking_by_status_ids: 'String' }
      }
      put(:update, params: wrap_cname(invalid_config_params), format: :json)

      expect(response).to have_http_status(:bad_request)
      expect(parsed_response['description']).to eq('Validation failed')
      expect(parsed_response['errors'][0]).to eq({'field' => 'ticket_time_entry_configs', 'message' => 'It should be of type Array', 'code' => 'datatype_mismatch', 'nested_field' => 'ticket_time_entry_configs.disable_time_tracking_by_status_ids'})
    end

    it 'should not update when the change_time_entry_configs contains invalid values for the keys' do
      invalid_config_params = {
        change_time_entry_configs: { disable_time_tracking_by_status_ids: 'String' }
      }
      put(:update, params: wrap_cname(invalid_config_params), format: :json)

      expect(response).to have_http_status(:bad_request)
      expect(parsed_response['description']).to eq('Validation failed')
      expect(parsed_response['errors'][0]).to eq({'field' => 'change_time_entry_configs', 'message' => 'It should be of type Array', 'code' => 'datatype_mismatch', 'nested_field' => 'change_time_entry_configs.disable_time_tracking_by_status_ids'})
    end

    # Classification: High Importance
    # Type: Edge Case
    # Scenario: Update fails due to validation error
    # Impact: Error handling and data integrity
    it 'returns error when update fails' do
      allow(Config).to receive(:time_tracking=).and_raise(StandardError.new('Database error'))

      put(:update, params: wrap_cname(valid_config_params), format: :json)

      expect(response).to have_http_status(:unprocessable_entity)
      expect(parsed_response['message']).to include('Failed to update time entries configs.')
    end

    # Classification: High Importance
    # Type: Happy Path
    # Scenario: Update with module parameter
    # Impact: Module-specific configuration updates
    it 'updates module-specific configuration when module parameter is provided' do
      module_params = {
        ticket_time_entry_configs: { auto_start_timer: true, disable_time_tracking_by_status_ids: [1, 2] }
      }

      put(:update, params: wrap_cname(module_params).merge(module: 'ticket'), format: :json)

      expect(response).to have_http_status(:ok)
      expect(parsed_response['config']).to be_present
      expect(parsed_response['config']['ticket_time_entry_configs']['auto_start_timer']).to eq(true)
      expect(parsed_response['config']['ticket_time_entry_configs']['disable_time_tracking_by_status_ids']).to eq([1, 2])
    end

    it 'updates module-specific configuration even when module parameter is not provided' do
      module_params = {
          ticket_time_entry_configs: { auto_start_timer: true, disable_time_tracking_by_status_ids: [1, 2] }
      }

      put(:update, params: wrap_cname(module_params), format: :json)

      expect(response).to have_http_status(:ok)
      expect(parsed_response['config']).to be_present
      expect(parsed_response['config']['ticket_time_entry_configs']['auto_start_timer']).to eq(true)
      expect(parsed_response['config']['ticket_time_entry_configs']['disable_time_tracking_by_status_ids']).to eq([1, 2])
    end

    # Classification: High Importance
    # Type: Edge Case
    # Scenario: Missing module configuration
    # Impact: Input validation
    it 'returns error when module configuration is missing' do
      module_params = {
        time_sheet_configs: { start_day_of_week: 2 }
      }

      put(:update, params: wrap_cname(module_params).merge(module: 'ticket'), format: :json)

      expect(response).to have_http_status(:unprocessable_entity)
      expect(parsed_response['message']).to include('Failed to update time entries configs.')
    end

    context 'with itil_modules feature' do
      # Classification: High Importance
      # Type: Happy Path
      # Scenario: Update ITIL module configuration
      # Impact: ITIL module configuration updates
      it 'updates ITIL module configuration when itil_modules feature is enabled' do
        module_params = {
          problem_time_entry_configs: { auto_start_timer: true, disable_time_tracking_by_status_ids: [1, 2] }
        }
        allow(Config).to receive(:time_tracking_config).and_return({
          time_sheet_configs: { start_day_of_week: 1 },
          ticket_time_entry_configs: { auto_start_timer: false,  disable_time_tracking_by_status_ids: [4, 5]},
          problem_time_entry_configs: { auto_start_timer: false,  disable_time_tracking_by_status_ids: [4, 5]},
          change_time_entry_configs: { auto_start_timer: false,  disable_time_tracking_by_status_ids: [4, 5]},
          release_time_entry_configs: { auto_start_timer: false,  disable_time_tracking_by_status_ids: [4, 5]}
        })
        allow_any_instance_of(Account).to receive(:features_included?).with(anything).and_return(true)
        allow_any_instance_of(Account).to receive(:features_included?).with(:itil_modules).and_return(true)
        put(:update, params: wrap_cname(module_params).merge(module: 'problem'), format: :json)

        expect(response).to have_http_status(:ok)
        expect(parsed_response['config']).to be_present
        expect(parsed_response['config']['problem_time_entry_configs']['auto_start_timer']).to eq(true)
      end

      it 'should update the configs even if the time_sheet_configs are provided' do
        module_params = {
          problem_time_entry_configs: { auto_start_timer: true, disable_time_tracking_by_status_ids: [1, 2] },
          time_sheet_configs: { start_day_of_week: 2 }
        }
        allow(Config).to receive(:time_tracking_config).and_return({
          time_sheet_configs: { start_day_of_week: 1 },
          ticket_time_entry_configs: { auto_start_timer: false,  disable_time_tracking_by_status_ids: [4, 5]},
          problem_time_entry_configs: { auto_start_timer: false,  disable_time_tracking_by_status_ids: [4, 5]},
          change_time_entry_configs: { auto_start_timer: false,  disable_time_tracking_by_status_ids: [4, 5]},
          release_time_entry_configs: { auto_start_timer: false,  disable_time_tracking_by_status_ids: [4, 5]}
        })
        allow_any_instance_of(Account).to receive(:features_included?).with(anything).and_return(true)
        allow_any_instance_of(Account).to receive(:features_included?).with(:itil_modules).and_return(true)
        put(:update, params: wrap_cname(module_params).merge(module: 'problem'), format: :json)

        expect(response).to have_http_status(:ok)
        expect(parsed_response['config']).to be_present
        expect(parsed_response['config']['problem_time_entry_configs']['auto_start_timer']).to eq(true)
        expect(parsed_response['config']['time_sheet_configs']).to be_present
        expect(parsed_response['config']['time_sheet_configs']['start_day_of_week']).to eq(2)
      end
    end
  end

  describe '#update endpoint without feature' do
    let(:valid_config_params) do
      {
        time_sheet_configs: { start_day_of_week: 2 },
        ticket_time_entry_configs: { auto_start_timer: true, disable_time_tracking_by_status_ids: [1, 2] }
      }
    end

    it 'return 404 when the temp feature is not present' do
      put(:update, params: wrap_cname(valid_config_params), format: :json)

      expect(response).to have_http_status(:forbidden)
      expect(parsed_response['code']).to eq('require_feature')
    end
  end

  describe 'private methods' do
    let(:controller_instance) { described_class.new }

    before do
      # Mock the request and account dependencies
      allow(controller_instance).to receive(:request).and_return(double(host: 'test.example.com'))
      allow(controller_instance).to receive(:current_account).and_return(@account)
      allow(controller_instance).to receive(:request_host).and_return('test.example.com')

      # Mock Portal.fetch_by_url to avoid subscription system issues
      allow(Portal).to receive(:fetch_by_url).and_return(@account.portals.first)
    end

    describe '#valid_module?' do
      # Classification: High Importance
      # Type: Happy Path
      # Scenario: Valid module parameter
      # Impact: Input validation
      it 'returns true for valid module' do
        expect(controller_instance.send(:valid_module?, 'ticket')).to be_truthy
        expect(controller_instance.send(:valid_module?, 'problem')).to be_truthy
        expect(controller_instance.send(:valid_module?, 'change')).to be_truthy
        expect(controller_instance.send(:valid_module?, 'release')).to be_truthy
      end

      # Classification: High Importance
      # Type: Edge Case
      # Scenario: Invalid module parameter
      # Impact: Input validation
      it 'returns false for invalid module' do
        expect(controller_instance.send(:valid_module?, 'invalid')).to be_falsey
        expect(controller_instance.send(:valid_module?, nil)).to be_falsey
        expect(controller_instance.send(:valid_module?, '')).to be_falsey
      end
    end

    describe '#itil_module?' do
      # Classification: High Importance
      # Type: Happy Path
      # Scenario: ITIL module identification
      # Impact: Feature access control
      it 'returns true for ITIL modules' do
        expect(controller_instance.send(:itil_module?, 'problem')).to be_truthy
        expect(controller_instance.send(:itil_module?, 'change')).to be_truthy
        expect(controller_instance.send(:itil_module?, 'release')).to be_truthy
      end

      # Classification: High Importance
      # Type: Happy Path
      # Scenario: Non-ITIL module identification
      # Impact: Feature access control
      it 'returns false for non-ITIL modules' do
        expect(controller_instance.send(:itil_module?, 'ticket')).to be_falsey
        expect(controller_instance.send(:itil_module?, 'invalid')).to be_falsey
      end
    end

    describe '#current_configs' do
      # Classification: High Importance
      # Type: Happy Path
      # Scenario: Return filtered configs based on features
      # Impact: Feature-based configuration filtering

      before do
        allow(Portal).to receive(:fetch_by_url).and_return(@account.portals.first)
      end

      it 'filters ITIL configs when feature not enabled' do
        allow(@account).to receive(:features_included?).with(:itil_modules).and_return(false)
        allow(Config).to receive(:time_tracking_config).and_return({
          time_sheet_configs: { start_day_of_week: 1 },
          ticket_time_entry_configs: { auto_start_timer: false },
          problem_time_entry_configs: { auto_start_timer: false }
        })

        result = controller_instance.send(:current_configs)

        expect(result).to include(:time_sheet_configs, :ticket_time_entry_configs)
        expect(result).not_to include(:problem_time_entry_configs)
      end

      # Classification: High Importance
      # Type: Happy Path
      # Scenario: Return all configs when feature enabled
      # Impact: Feature-based configuration filtering
      it 'returns all configs when ITIL feature enabled' do
        allow(@account).to receive(:features_included?).with(:itil_modules).and_return(true)
        allow(Config).to receive(:time_tracking_config).and_return({
          time_sheet_configs: { start_day_of_week: 1 },
          ticket_time_entry_configs: { auto_start_timer: false },
          problem_time_entry_configs: { auto_start_timer: false }
        })

        result = controller_instance.send(:current_configs)

        expect(result).to include(:time_sheet_configs, :ticket_time_entry_configs, :problem_time_entry_configs)
      end
    end
  end
end
