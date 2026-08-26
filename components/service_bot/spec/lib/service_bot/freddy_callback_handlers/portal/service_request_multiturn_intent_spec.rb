# frozen_string_literal: true

require 'rails_helper'
require_relative '../portal/service_items_params_helpers.rb'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Portal::ServiceRequestMultiturnIntent, type: :unit do
  include ServiceBot::FreddyCallbackHandlers::Portal::ServiceItemsParamsHelpers

  def intent_meta
    service_item = create_service_items(visibility: :published, size: 1)
    {"service_item_id": service_item.map(&:id), "fields": [], "status": "POST_FORM_FILLING_CONFIRM"}
  end

  describe '#process' do
    context 'when impacted_by_acl' do
      it 'returns fewer than passed items' do
        add_new_user(@account).make_current
        allow_any_instance_of(ServiceBot::Rts::PushToRts).to receive(:call).and_return(true)
        ServiceBot::FreddyCallbackHandlers::Portal::ServiceRequestMultiturnIntent.new(params: payload(options: {intent_meta: intent_meta, intent_type: 'service_request_multiturn'} )).call
      end
    end
  end
end
