# frozen_string_literal: true

require_relative '../../../../../spec_helper'
require_relative '../../../../../helpers/ocs/slack_helper'

RSpec.describe Ocs::Slack::DmScope::Message::UpdateHook, type: :serviceobject do
  include TicketHelper
  include Ocs::SlackHelper
  include GroupHelper

  let(:ocs_group) { create_group(@account, { ocs_schedule_id: 1, name: 'ocs group' }) }
  let(:ocs_ticket) { create_ticket({ status: 2, subject: 'ocs ticket' }, ocs_group) }
  let(:params_slack) { ticket_updated_params_slack(action_id: 'acknowledge', oncall_ticket: ocs_ticket) }
  let(:obj_slack) { described_class.new(params_slack) }

  before do
    allow_any_instance_of(Account).to receive(:installed_app_data) do |_account, app_type|
      case app_type
      when :service_bot_slack
        service_bot_stub.first  # Return the Slack object (application_id: 3)
      when :msteams
        service_bot_stub.last   # Return the MS Teams object (application_id: 4)
      else
        service_bot_stub        # Return all if no type specified
      end
    end
  end

  let(:hooks_payload_factory_keys_slack) { [:channel_id, :slack_response_url, :is_markdown, :body] }
  let(:workspace_resource) { double('workspace_resource', configs: { inputs: { channel_id: 'multi-workspace-channel' } }) }
  before do
    allow(ServiceBot::Slack::WorkspaceResource).to receive(:all).and_return([workspace_resource])
  end

  describe 'call' do
    it 'should post ticket updated message successfully for a specified user to slack' do
      expect_any_instance_of(ServiceBot::Actions::SlackHooks).to receive(:call).once.and_return(true)
      expect(obj_slack.send(:template_params).keys).to match_array(ticket_updated_keys)
      expect(obj_slack.send(:update_payload).keys).to match_array(hooks_payload_factory_keys_slack)
      expect(obj_slack.call).to be_truthy
    end
  end

  describe '#servicebot_slack' do
    context 'with multi slack workspace' do
      it 'returns the first slack workspace resource instead of installed_app_data' do
        expect(obj_slack.send(:servicebot_slack)).to eq(workspace_resource)
      end

      it 'uses channel_id from the workspace resource configs' do
        expect(obj_slack.send(:channel_id)).to eq('multi-workspace-channel')
      end
    end
  end

  describe '#channel_id' do
    context 'when servicebot_slack is nil' do
      it 'returns nil' do
        allow(obj_slack).to receive(:servicebot_slack).and_return(nil)
        expect(obj_slack.send(:channel_id)).to be_nil
      end
    end
  end
end
