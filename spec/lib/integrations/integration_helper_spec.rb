# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Integrations::IntegrationHelper, type: :helper do
  setup :activate_authlogic

  let(:helper_object) { Object.new.extend(Integrations::IntegrationHelper) }

  before do
    allow(helper_object).to receive(:current_account).and_return(Account.current)
    allow(helper_object).to receive(:select_tag).and_return('<select></select>')
    allow(helper_object).to receive(:options_for_select).and_return([])
    allow(helper_object).to receive(:asset_host_url).and_return('https://test.com')
    allow(helper_object).to receive(:spacer_image_url).and_return('spacer.gif')
  end

  describe '#construct_rules' do
    context 'when data is empty' do
      it 'returns nil for empty data' do
        result = helper_object.construct_rules([], 'default')
        expect(result).to be_nil
      end
    end

    context 'when data contains dropdown type' do
      let(:dropdown_data) do
        [{
          type: 'dropdown',
          name: 'channel_select',
          refer_key: 'channel_id',
          options: [{ 'name' => 'General', 'id' => '1' }, { 'name' => 'Support', 'id' => '2' }]
        }]
      end

      it 'generates dropdown HTML with proper structure' do
        allow(helper_object).to receive(:select_tag).with(
          'channel_select',
          [],
          { class: 'drop_first ', rel: 'dropdown', 'data-refer-key' => 'channel_id' }
        ).and_return('<select name="channel_select" class="drop_first"></select>')

        result = helper_object.construct_rules(dropdown_data, 'test_default')

        expect(result).to include('make_drop rules_wrapper')
        expect(result).to include("data-default-value='test_default'")
        expect(helper_object).to have_received(:select_tag).with(
          'channel_select',
          [],
          { class: 'drop_first ', rel: 'dropdown', 'data-refer-key' => 'channel_id' }
        )
      end
    end

    context 'when data contains multi_select type' do
      let(:multi_select_data) do
        [{
          type: 'multi_select',
          name: 'actions',
          refer_key: 'actions',
          options: [['Create Ticket', 'create'], ['Update Status', 'update']]
        }]
      end

      it 'generates multi_select HTML with proper structure' do
        allow(helper_object).to receive(:select_tag).with(
          'actions',
          [],
          { class: 'drop_second', rel: 'multi_select', 'data-refer-key' => 'actions' }
        ).and_return('<select name="actions" class="drop_second" multiple></select>')

        result = helper_object.construct_rules(multi_select_data, 'default')

        expect(result).to include('make_drop rules_wrapper')
        expect(helper_object).to have_received(:select_tag).with(
          'actions',
          [],
          { class: 'drop_second', rel: 'multi_select', 'data-refer-key' => 'actions' }
        )
      end
    end

    context 'when data contains input_text type' do
      let(:input_text_data) do
        [{
          type: 'input_text',
          name: 'custom_field',
          refer_key: 'custom_value'
        }]
      end

      it 'generates input_text HTML with proper structure' do
        result = helper_object.construct_rules(input_text_data, 'default')

        expect(result).to include('make_drop rules_wrapper')
        expect(result).to include('<input type="text" name="custom_field" class="input_text" rel="input_text" data-refer-key="custom_value">')
      end
    end
  end

  describe '#append_integration_actions' do
    let(:action_hash) { [{ name: 'existing_action', value: 'Existing Action' }] }

    before do
      allow(helper_object).to receive(:fetch_integration_actions).and_return(integration_actions)
    end

    context 'when integration actions are present' do
      let(:integration_actions) { [{ name: 'slack_notify', value: 'Send Slack Notification' }] }

      it 'appends integration actions and separator to action hash' do
        helper_object.append_integration_actions(action_hash, false)

        expect(action_hash).to include({ name: 'slack_notify', value: 'Send Slack Notification' })
        expect(action_hash).to include({ name: -1, value: '-----------------------' })
        expect(action_hash.length).to eq(3) # original + integration + separator
      end

      it 'flattens the action hash after appending' do
        nested_actions = [[{ name: 'nested1', value: 'Nested 1' }]]
        allow(helper_object).to receive(:fetch_integration_actions).and_return(nested_actions)

        helper_object.append_integration_actions(action_hash, false)

        expect(action_hash.flatten).to eq(action_hash)
        expect(action_hash).to include({ name: 'nested1', value: 'Nested 1' })
      end
    end

    context 'when integration actions are not present' do
      let(:integration_actions) { [] }

      it 'does not modify action hash when no integration actions exist' do
        original_length = action_hash.length
        helper_object.append_integration_actions(action_hash, false)

        expect(action_hash.length).to eq(original_length)
        expect(action_hash).not_to include({ name: -1, value: '-----------------------' })
      end
    end
  end

  describe '#fetch_integration_actions' do
    let(:mock_util_obj) { instance_double(Integrations::ActionsUtil) }
    let(:mock_account) { instance_double(Account) }
    let(:mock_installed_app) { instance_double(Object) }
    let(:installed_apps_hash) { { 'slack' => mock_installed_app, 'jira' => mock_installed_app } }

    before do
      allow(Integrations::ActionsUtil).to receive(:new).and_return(mock_util_obj)
      allow(helper_object).to receive(:current_account).and_return(mock_account)
      allow(mock_account).to receive(:installed_apps_hash).and_return(installed_apps_hash)
      allow(helper_object).to receive(:va_rules_controller?).and_return(false)
      allow(helper_object).to receive(:observer_rules_controller?).and_return(false)
      allow(helper_object).to receive(:automations_controller?).and_return(false)

      # Mock the integration list constant
      stub_const('Integrations::Constants::INTEGRATION_LIST', %w[slack jira])
    end

    context 'when app is in integration list and util object responds to app method' do
      before do
        allow(mock_util_obj).to receive(:respond_to?).with('slack').and_return(true)
        allow(mock_util_obj).to receive(:respond_to?).with('jira').and_return(false)
        allow(mock_util_obj).to receive(:send).with('slack', mock_installed_app, anything).and_return({ name: 'slack_action', value: 'Slack Action' })
      end

      it 'processes apps in integration list and collects actions' do
        result = helper_object.fetch_integration_actions(false)

        expect(result).to include({ name: 'slack_action', value: 'Slack Action' })
        expect(mock_util_obj).to have_received(:send).with('slack', mock_installed_app, {
          dispatcher: false,
          observer: false,
          automation: false
        })
      end

      it 'evaluates controller conditions correctly' do
        allow(helper_object).to receive(:va_rules_controller?).and_return(true)

        helper_object.fetch_integration_actions(false)

        expect(mock_util_obj).to have_received(:send).with('slack', mock_installed_app, {
          dispatcher: true,
          observer: false,
          automation: false
        })
      end
    end

    context 'when app is not in integration list' do
      let(:installed_apps_hash) { { 'unknown_app' => mock_installed_app } }

      before do
        allow(mock_util_obj).to receive(:respond_to?).and_return(false)
      end

      it 'skips apps not in integration list' do
        result = helper_object.fetch_integration_actions(false)

        expect(result).to be_empty
      end
    end

    context 'when processing raises an exception' do
      before do
        allow(mock_util_obj).to receive(:respond_to?).and_return(true)
        allow(mock_util_obj).to receive(:send).and_raise(StandardError, 'Integration error')
        allow(Rails.logger).to receive(:debug)
        allow(NewRelic::Agent).to receive(:notice_error)
      end

      it 'handles exceptions gracefully and logs errors' do
        result = helper_object.fetch_integration_actions(false)

        expect(result).to be_empty
        expect(Rails.logger).to have_received(:debug).with(/Error while getting Integration actions/).at_least(:once)
        expect(NewRelic::Agent).to have_received(:notice_error).with(instance_of(StandardError)).at_least(:once)
      end
    end
  end

  describe '#load_integrations_data' do
    let(:ticket_id) { 123 }
    let(:mock_account) { instance_double(Account) }
    let(:mock_installed_app) { double('InstalledApp') }
    let(:mock_user_credentials) { double('UserCredentials') }
    let(:mock_resource) { double('IntegratedResource') }
    let(:mock_integrated_resources) { double('ActiveRecord::Relation') }

    before do
      allow(helper_object).to receive(:current_account).and_return(mock_account)
      allow(mock_account).to receive(:installed_app_data).with('pagerduty').and_return(mock_installed_app)
    end

    context 'when pagerduty integration exists with synced incident' do
      before do
        allow(mock_installed_app).to receive(:user_credentials).and_return([mock_user_credentials])
        allow(mock_installed_app).to receive(:integrated_resources).and_return(mock_integrated_resources)
        allow(mock_integrated_resources).to receive(:where).with(
          local_integratable_id: ticket_id,
          local_integratable_type: 'Helpdesk::Ticket'
        ).and_return(mock_integrated_resources)
        allow(mock_integrated_resources).to receive(:first).and_return(mock_resource)
        allow(mock_user_credentials).to receive(:auth_info).and_return({ account: 'test-account' })
        allow(mock_resource).to receive(:remote_integratable_id).and_return('INC-123')
      end

      it 'generates pagerduty integration widget HTML' do
        result = helper_object.load_integrations_data(ticket_id)

        expect(result).to include('widget clearfix pagerduty')
        expect(result).to include('Incident is synced with PagerDuty')
        expect(result).to include('pagerduty-new.png')
      end

      it 'generates correct pagerduty incident link' do
        result = helper_object.load_integrations_data(ticket_id)

        expected_url = 'https://test-account.pagerduty.com/incidents/INC-123'
        expect(result).to include("href='#{expected_url}'")
        expect(result).to include("target='_blank'")
        expect(result).to include('View details')
      end
    end

    context 'when pagerduty integration exists but no synced incident' do
      before do
        allow(mock_installed_app).to receive(:user_credentials).and_return([mock_user_credentials])
        allow(mock_installed_app).to receive(:integrated_resources).and_return(mock_integrated_resources)
        allow(mock_integrated_resources).to receive(:where).and_return(mock_integrated_resources)
        allow(mock_integrated_resources).to receive(:first).and_return(nil)
      end

      it 'returns empty HTML when no integrated resource exists' do
        result = helper_object.load_integrations_data(ticket_id)

        expect(result).to be_empty
      end
    end

    context 'when pagerduty integration is not installed' do
      before do
        allow(mock_account).to receive(:installed_app_data).with('pagerduty').and_return(nil)
      end

      it 'returns empty HTML when pagerduty is not installed' do
        result = helper_object.load_integrations_data(ticket_id)

        expect(result).to be_empty
      end
    end
  end
end
