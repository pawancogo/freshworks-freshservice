# frozen_string_literal: true
require 'spec_helper'
RSpec.describe ServiceBot::ExperienceHandler::Slack::PlaceServiceRequestWorker do
  let(:dm_args) do
    {
      params: {
        'action_block' => { 'action_id' => 'FS_SERVICE_BOT_REQUESTED_ITEM_MODAL_SAVE_IN_DM_SUBMIT' },
        'payload_key' => 'dm_payload_value'
      }
    }
  end

  let(:group_args) do
    {
      params: {
        'action_block' => { 'action_id' => 'FS_SERVICE_BOT_REQUESTED_ITEM_MODAL_SAVE_IN_GROUP_SUBMIT' },
        'payload_key' => 'group_payload_value'
      }
    }
  end

  let(:dm_handler_instance) { instance_double(ServiceBot::ExperienceHandler::Slack::ServiceRequest::DmScope::Submit) }
  let(:group_handler_instance) { instance_double(ServiceBot::ExperienceHandler::Slack::ServiceRequest::GroupScope::Submit) }

  before do
    allow(ServiceBot::ExperienceHandler::Slack::ServiceRequest::DmScope::Submit).to receive(:new).and_return(dm_handler_instance)
    allow(ServiceBot::ExperienceHandler::Slack::ServiceRequest::GroupScope::Submit).to receive(:new).and_return(group_handler_instance)
    allow(dm_handler_instance).to receive(:call)
    allow(group_handler_instance).to receive(:call)
  end

  describe '#perform' do
    context 'when action_id is for DM' do
      it 'calls the DM handler with the payload' do
        worker = described_class.new
        worker.perform(dm_args)

        expect(ServiceBot::ExperienceHandler::Slack::ServiceRequest::DmScope::Submit).to have_received(:new).with(payload: dm_args[:params])
        expect(dm_handler_instance).to have_received(:call)
      end
    end

    context 'when action_id is for Group' do
      it 'calls the Group handler with the payload' do
        worker = described_class.new
        worker.perform(group_args)

        expect(ServiceBot::ExperienceHandler::Slack::ServiceRequest::GroupScope::Submit).to have_received(:new).with(payload: group_args[:params])
        expect(group_handler_instance).to have_received(:call)
      end
    end
  end
end
