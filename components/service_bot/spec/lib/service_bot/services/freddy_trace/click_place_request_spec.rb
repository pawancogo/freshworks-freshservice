# frozen_string_literal: true

require 'spec_helper'
require_relative '../../../service_bot/freddy_callback_handlers/service_items_params_helpers.rb'

RSpec.describe ServiceBot::Services::FreddyTrace::ClickPlaceRequest do
  include ServiceItemsParamsHelpers
  include Catalog::ItemHelper

  def place_request_params
    item = create_service_items(visibility: :published, size: 1)
    { is_helpful: true, event_source: 'freshchannels::ms_teams', item_display_id: item.first.display_id }
  end

  describe '#call' do
    it 'calls ServiceBot::Freddy::Feedback' do
      # stub
      allow_any_instance_of(ServiceBot::Freddy::Feedback).to receive(:call).and_return('success')
      # stub
      place_request = ServiceBot::Services::FreddyTrace::ClickPlaceRequest.new(params: place_request_params)
      expect(place_request.call).to eq('success')
    end
  end
end
