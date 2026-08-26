# frozen_string_literal: true
class UbxVaSessionBlueprint < ApplicationBlueprint
  view :central_skeleton do

    field :payload do |_obj, options|
      {
        identifier: options[:identifier],
        event_type: options[:event_type],
        consumption_detail: options[:consumption_detail],
        uuid: options[:uuid]
      }
    end

    field(:region) { |_obj, _options| PodConfig['CURRENT_REGION'] }

    field :routing_key, if: ->(_field_name, _item, _options) { Rails.env.staging? } do
      routing_key
    end
  end

  private

  def self.routing_key
    Billing::UBX_CONFIG['va_session_int'] ? Ubx::Constants::VA_SESSION_INT_ROUTING : nil
  end
end
