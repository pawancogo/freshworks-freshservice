# frozen_string_literal: true

require 'spec_helper'
require_relative './ticket_filter_response_helper.rb'
RSpec.describe ServiceBot::ExperienceHandler::Slack::HomeTab::Homepage do
  include TicketFilterResponseHelper

  before { @agent.make_current }
  before_all do
    @requester = add_new_user(@account, { active: true })
    @agent = add_test_agent(@account, { role: @account.roles.find_by(name: 'Admin')&.id })
    @account.main_portal_from_cache.make_current
  end

  describe '#call' do
    context 'account is in lower plan' do
      context 'when msp is enabled' do
        context 'when account is a single account esm' do
          it 'returns home page view' do
            allow_any_instance_of(Account).to receive(:esm_or_not_msp?).and_return(true)
            allow_any_instance_of(ServiceBot::ExperienceHandler::Slack::HomeTab::TicketFilter).to receive(:call).and_return('default case')
            expect(ServiceBot::ExperienceHandler::Slack::HomeTab::Homepage.new(params: params).call).to eq('default case')
          end
        end
      end
    end
    context 'when user_experience flag is false' do
      it 'calls ticket filter handler when when filter type is nil' do
        @agent.make_current
        allow_any_instance_of(ServiceBot::ExperienceHandler::Slack::HomeTab::TicketFilter).to receive(:call).and_return('default case')
        expect(ServiceBot::ExperienceHandler::Slack::HomeTab::Homepage.new(params: params).call).to eq('default case')
      end

      it 'calls ticket filter handler when when filter type is tickets' do
        @agent.make_current
        allow_any_instance_of(ServiceBot::ExperienceHandler::Slack::HomeTab::TicketFilter).to receive(:call).and_return('ticket filter')
        expect(ServiceBot::ExperienceHandler::Slack::HomeTab::Homepage.new(params: ticket_filter_payload).call).to eq('ticket filter')
      end

      it 'calls approval filter handler when when filter type is approvals' do
        @agent.make_current
        allow_any_instance_of(ServiceBot::ExperienceHandler::Slack::HomeTab::ApprovalFilter).to receive(:call).and_return('approval filter')
        expect(ServiceBot::ExperienceHandler::Slack::HomeTab::Homepage.new(params: approval_filter_payload).call).to eq('approval filter')
      end
    end

    context 'when user does not access to view home page' do
      it 'sends error card with MSP not supported message for requesters' do
        @requester.make_current
        allow_any_instance_of(Account).to receive(:esm_or_not_msp?).and_return(false)
        profile_unique_id = params.dig(:app_users).first.dig(:profile, :profile_unique_id)
        expect(ServiceBot::ExperienceHandler::Slack::HomeTab::Homepage.new(params: params).call).to eq(response_view({response_type: :home_page_msp_error_view, profile_unique_id: profile_unique_id }))
      end
    end

    context 'when user is not activated in Freshservice' do
      it 'sends error card with user not active message' do
        allow(User).to receive(:call).and_return(nil)
        User.reset_current
        profile_unique_id = params.dig(:app_users).first.dig(:profile, :profile_unique_id)
        expect(ServiceBot::ExperienceHandler::Slack::HomeTab::Homepage.new(params: params).call).to eq(response_view({response_type: :user_not_active_error_view, profile_unique_id: profile_unique_id }))
      end
    end
  end
end
