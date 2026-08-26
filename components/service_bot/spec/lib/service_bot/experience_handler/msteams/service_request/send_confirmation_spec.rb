# frozen_string_literal: true
require 'spec_helper'
require_relative 'payload_helper'
RSpec.describe ServiceBot::ExperienceHandler::Msteams::ServiceRequest::TicketConfirmationWorker do
  include Catalog::ItemHelper
  include PayloadHelper
  include TicketHelper

  describe '#call' do
    context 'when request is from DM' do
      it 'enqueue ticket confirmation message in sidekiq' do
        @agent.make_current
        @account.make_current
        catalog_item = create_service_item(create_service_category.id)
        allow_any_instance_of(ServiceBot::ExperienceHandler::Msteams::ServiceRequest::TicketConfirmation::Dm).to receive(:call).and_return('dm')
        place_req = ServiceBot::ExperienceHandler::Msteams::ServiceRequest::TicketConfirmationWorker.new.perform(place_request_save_payload(display_id: catalog_item.id).merge({ ticket_id: create_ticket(ticket_type: 'Service Request').id, user_email: @agent.email }))
        expect(place_req).to eq('dm')
      end
    end

    context 'when request is from Group' do
      it 'enqueue ticket confirmation message in sidekiq' do
        @agent.make_current
        @account.make_current
        catalog_item = create_service_item(create_service_category.id)
        allow_any_instance_of(ServiceBot::ExperienceHandler::Msteams::ServiceRequest::TicketConfirmation::Group).to receive(:call).and_return('group')
        place_req = ServiceBot::ExperienceHandler::Msteams::ServiceRequest::TicketConfirmationWorker.new.perform(place_request_save_payload(display_id: catalog_item.id, action_id: 'FS_SERVICE_BOT_MSTEAMS_REQUESTED_ITEM_FORM_SUBMIT_IN_GROUP').merge( { ticket_id: create_ticket(ticket_type: 'Service Request').id, user_email: @agent.email }))
        expect(place_req).to eq('group')
      end
    end
  end
end
