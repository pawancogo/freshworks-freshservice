# frozen_string_literal: true
require 'rspec'
require 'spec_helper'
RSpec.describe ServiceBot::ExperienceHandler::Msteams::TicketMoreDetails::GetMoreDetails, type: :unit do
  include TicketHelper

  before_all do
    @agent.make_current
    @ticket = create_ticket({subject: 'Test ticket for collab', status: Ticket::TicketField::TicketStatus::OPEN})
  end

  PARAMS = (JSON.parse '{"event":"INTERACTION","action_block":{"payload":{"value":{"data":{"action_id":"FS_SERVICE_BOT_MSTEAMS_TICKET_MORE_DETAILS_IN_GROUP","context_id":"10","type":"task/fetch"}}}}}').with_indifferent_access
  RESPONSE_BODY = (JSON.parse '{"payload_type": "adaptive_card"}').with_indifferent_access

  describe '#call' do
    context 'when required parameters are sent' do
      it 'opens the more details adaptive card' do
        allow(AssetHelper).to receive(:cdn_url).and_return('dummy_url')
        allow_any_instance_of(ServiceBot::Actions::MessagePayloadFactory).to receive(:task_fetch_payload).and_return(RESPONSE_BODY)
        allow(Account.current.tickets).to receive(:find_by).and_return(@ticket)
        get_more_details = ServiceBot::ExperienceHandler::Msteams::TicketMoreDetails::GetMoreDetails.new(params: PARAMS)
        adaptive_card = get_more_details.call
        expect(adaptive_card).to eq(RESPONSE_BODY)
      end
    end

    it 'includes workspace field in ticket_fields', account_mode: :msp do
      allow(AssetHelper).to receive(:cdn_url).and_return('dummy_url')
      allow(Account.current.tickets).to receive(:find_by).and_return(@ticket)
      allow(@ticket).to receive(:workspace_name).and_return('Test Workspace')
      template_params_capture = nil
      allow_any_instance_of(ServiceBot::Actions::MessagePayloadFactory).to receive(:task_fetch_payload) do |instance|
        template_params_capture = instance.instance_variable_get(:@template_params)
        RESPONSE_BODY
      end
      get_more_details = ServiceBot::ExperienceHandler::Msteams::TicketMoreDetails::GetMoreDetails.new(params: PARAMS)
      get_more_details.call
      workspace_key = CustomTranslate.by_strategy('answer_bot.templates.workspace')
      expect(template_params_capture[:ticket_fields]).to have_key(workspace_key)
      expect(template_params_capture[:ticket_fields][workspace_key]).to eq('Test Workspace')
    end

    it 'excludes workspace field from ticket_fields', account_mode: :itsm do
      allow(AssetHelper).to receive(:cdn_url).and_return('dummy_url')
      allow(Account.current.tickets).to receive(:find_by).and_return(@ticket)
      template_params_capture = nil
      allow_any_instance_of(ServiceBot::Actions::MessagePayloadFactory).to receive(:task_fetch_payload) do |instance|
        template_params_capture = instance.instance_variable_get(:@template_params)
        RESPONSE_BODY
      end
      get_more_details = ServiceBot::ExperienceHandler::Msteams::TicketMoreDetails::GetMoreDetails.new(params: PARAMS)
      get_more_details.call
      workspace_key = CustomTranslate.by_strategy('answer_bot.templates.workspace')
      expect(template_params_capture[:ticket_fields]).not_to have_key(workspace_key)
    end
  end
end
