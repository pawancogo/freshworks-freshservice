# frozen_string_literal: true

require 'spec_helper'
require Rails.root.join('components/service_bot/spec/helpers/servicebot_mappings_helper.rb')

RSpec.describe ServiceBot::EventHandlers::Msteams::GroupDeleted do
  include ServicebotMappingsHelper

  def request_params
    {
      "event": "GROUP_DELETED",
      "channel_type": "MS_TEAMS",
      "client": {
        "account_domain": "sample@freshservice.com",
        "account_cname": "",
        "account_id": Account.current.id
      },
      "item": {
        "id": "7839866231326675117"
      },
      "version": "channel"
    }
  end

  describe '#GROUP_DELETED event' do
    context 'when item id is present in payload' do
      it 'removes servicebot mappings for the item id' do
        create_servicebot_mappings_msteams
        expect { ServiceBot::EventHandlers::Msteams::GroupDeleted.new(params: request_params).call }.to change { ServicebotMappings.count }.by(-2)
      end
    end

    context 'when item id is not present in payload' do
      it 'does not remove any servicebot mappings' do
        create_servicebot_mappings_msteams
        expect { ServiceBot::EventHandlers::Msteams::GroupDeleted.new(params: request_params.merge(item: { id: nil })).call }.to change { ServicebotMappings.count }.by(0)
      end
    end

    context 'when servicebot mappings not exist for group id' do
      it 'does not remove any servicebot mappings' do
        create_servicebot_mappings_msteams
        expect { ServiceBot::EventHandlers::Msteams::GroupDeleted.new(params: request_params.merge(item: { id: 7839866231326675118 })).call }.to change { ServicebotMappings.count }.by(0)
      end
    end

    context 'when servicebot mappings not exist for channel' do
      it 'does not remove any servicebot mappings' do
        create_servicebot_mapping(@account, { channel: :slack, group_id: 1, external_group_id: 7839866231326675117, additional_settings: {} })
        create_servicebot_mapping(@account, { channel: :slack, group_id: 2, external_group_id: 7839866231326675117, additional_settings: {} })
        expect { ServiceBot::EventHandlers::Msteams::GroupDeleted.new(params: request_params).call }.to change { ServicebotMappings.count }.by(0)
      end
    end

    def create_servicebot_mappings_msteams
      create_servicebot_mapping(@account, { channel: :msteams, group_id: 1, external_group_id: 7839866231326675117, additional_settings: {} })
      create_servicebot_mapping(@account, { channel: :msteams, group_id: 2, external_group_id: 7839866231326675117, additional_settings: {} })
    end
  end
end
