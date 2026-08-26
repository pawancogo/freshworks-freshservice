# frozen_string_literal: true
require 'spec_helper'
require_relative './ticket_update_expected_payload_helper.rb'
require_relative './ticket_update_payload_params_helper.rb'
RSpec.describe ServiceBot::ExperienceHandler::Slack::TicketUpdate::UpdateTicketProperties do
  include TicketHelper
  include RolesHelper
  include TicketUpdatePayloadParamsHelper
  include TicketUpdateExpectedPayloadHelper
  include ServiceBot::BlueprintHelpers::Ticket
  include ClientHelper

  before do
    @agent.make_current
    @ticket = create_ticket
  end

  describe '#call' do
    context 'when user with update ticket access and updates the ticket' do
      it 'opens simple message card with a message' do
        open_updated_ticket_form = ServiceBot::ExperienceHandler::Slack::TicketUpdate::UpdateTicketProperties.new(params: updated_ticket_form_params({ ticket: @ticket, status_value: "Resolved", priority_value: "Low"})).call
        expected_template = expected_updated_ticket_form({ticket: @ticket, message: I18n.t('answer_bot.templates.updated_ticket', updated_ticket_link: ServiceBot::Helpers::Ticket::UrlHelper.support_ticket_url(@ticket), human_display_id: @ticket.human_display_id)})
        expect(open_updated_ticket_form[:view]['blocks']).to eq(expected_template)
      end
    end

    context 'when user with update ticket access and updates the ticket' do
      it 'opens simple message card with an error message if updation of ticket is failed' do
        allow_any_instance_of(ServiceBot::ExperienceHandler::Slack::TicketUpdate::UpdateTicketProperties).to receive(:update_ticket_properties).and_return(false)
        open_updated_ticket_form = ServiceBot::ExperienceHandler::Slack::TicketUpdate::UpdateTicketProperties.new(params: updated_ticket_form_params({ ticket: @ticket, status_value: "Resolved", priority_value: "Low"})).call
        expected_template = expected_updated_ticket_form({ticket: @ticket, message: I18n.t('answer_bot.templates.ticket_updation_failed_message')})
        expect(open_updated_ticket_form[:view]['blocks']).to eq(expected_template)
      end
    end

    context 'when user does not have update ticket access and tries to updates the ticket' do
      it 'opens simple message card with an error message' do
        agent_role = create_role({name: "view_contracts", privilege_list: %w(view_admin) })
        @new_agent = add_test_agent(@account, {role: agent_role.id})
        @new_agent.make_current
        allow_any_instance_of(ServiceBot::ExperienceHandler::Slack::TicketUpdate::UpdateTicketProperties).to receive(:update_properties_access?).and_return(false)
        open_updated_ticket_form = ServiceBot::ExperienceHandler::Slack::TicketUpdate::UpdateTicketProperties.new(params: updated_ticket_form_params({ ticket: @ticket, status_value: "Resolved", priority_value: "Low"})).call
        expected_template = expected_updated_ticket_form({ticket: @ticket, message:  I18n.t('answer_bot.templates.ticket_update_access_denied')})
        expect(open_updated_ticket_form[:view]['blocks']).to eq(expected_template)
      end
    end
  end

  describe '#support_url' do
    context 'when account mode is MSP', account_mode: :msp do
      context 'when user is an agent with client portal access' do
        it 'generates support URL using agent portal mapping' do
          expected_url = "https://#{Client.msp_client.portal.host}/support/tickets/#{@ticket.display_id}"
          expect(ServiceBot::Helpers::Ticket::UrlHelper.support_ticket_url(@ticket)).to eq(expected_url)
        end
      end

      context 'when user is a requester' do
        context 'with client portal access' do
          let(:portal) { create_portal }
          let(:client) { create_client(@account, support_portal_id: portal.id) }
          let(:requester) { add_new_user(@account, workspace_id: client.display_id) }
          let(:ticket) { create_ticket(requester_id: requester.id, workspace_id: client.display_id) }

          before do
            allow(requester).to receive(:client).and_return(client)
            requester.make_current
          end

          it 'generates support URL using requester client portal mapping' do
            expected_url = "https://#{client.portal.host}/support/tickets/#{ticket.display_id}"
            expect(ServiceBot::Helpers::Ticket::UrlHelper.support_ticket_url(ticket)).to eq(expected_url)
          end
        end

        context 'without client portal access' do
          let(:requester) { add_new_user(@account) }
          let(:ticket) { create_ticket(requester_id: requester.id) }

          before do
            requester.make_current
          end

          it 'generates support URL using account domain' do
            expected_url = "https://#{@account.full_domain}/support/tickets/#{ticket.display_id}"
            expect(ServiceBot::Helpers::Ticket::UrlHelper.support_ticket_url(ticket)).to eq(expected_url)
          end
        end
      end

      context 'when no current user' do
        let(:portal) { create_portal }
        let!(:client) { create_client(@account, support_portal_id: portal.id) }
        let(:ticket) { create_ticket(workspace_id: client.display_id) }

        before do
          allow(User).to receive(:current).and_return(nil)
        end

        it 'generates support URL using workspace portal mapping' do
          expected_url = "https://#{client.portal.host}/support/tickets/#{ticket.display_id}"
          expect(ServiceBot::Helpers::Ticket::UrlHelper.support_ticket_url(ticket)).to eq(expected_url)
        end
      end

      private

      def create_portal(portal_url = "#{Faker::Internet.domain_name}.com")
        allow_any_instance_of(Portal).to receive(:create_cert).and_return(true)
        allow_any_instance_of(Portal).to receive(:enqueue_ssl_status_poller).and_return(true)
        portal = Portal.new({name: "#{Faker::Lorem.words(number: 1)}", account_id: @account.id, portal_url: portal_url})
        portal.save!
        portal.reload
      end
    end
  end
end
