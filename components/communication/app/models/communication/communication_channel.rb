# frozen_string_literal: true
module Communication
  class CommunicationChannel < ApplicationRecord
    include ::UtilityConcerns::CentralService

    self.table_name = 'communication_channels'
    belongs_to_account
    belongs_to :workspace, class_name: '::Workspace', primary_key: :display_id, inverse_of: :communications
    belongs_to :communication, class_name: 'Communication::CommunicationMessage', inverse_of: :communication_channels

    central_publishable central_target: :communication, blueprint: CommunicationMessageBlueprint

    enum channel_type: { email: 1, zoom: 2 }

    concerned_with :central_v2_methods
    include ::Communication::CommunicationChannel::CentralV2Methods

    def channel_hash
      {
        id: CommunicationChannel.channel_types[channel_type.to_sym],
        name: channel_type
      }
    end

    def enrich_notifiers_with_type_info
      notifiers.each do |notifier|
        type_id = notifier['type']
        type_name = Communication::Constants::NOTIFIER_TYPES_BY_ID[notifier['type']]
        notifier['type'] = {
          id: type_id,
          name: type_name
        }
      end
    end
  end
end
