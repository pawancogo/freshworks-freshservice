# frozen_string_literal: true
require 'spec_helper'
require_relative './ticket_filter_response_helper.rb'
RSpec.describe ServiceBot::ExperienceHandler::Slack::HomeTab::TicketFilter do
  include TicketFilterResponseHelper
  include TicketHelper
  include RolesHelper

  before_all do
    @account.main_portal_from_cache.make_current
    @requester = add_new_user(@account, { active: true })
    manage_user_role = create_role(name: Faker::Name.name, privilege_list: %w(work_on_projects view_manage_project_task_reports manage_own_projects admin_tasks manage_tickets reply_ticket view_admin create_changes edit_changes))
    @agent = add_test_agent(@account, role: manage_user_role.id).make_current
  end

  before(:each) do
    @account.tickets.reload.destroy
    @account.tickets.destroy_all
  end

  describe '#call' do
    context 'when user is agent' do

      it 'returns next page as 2, previous as nil when current page is 1 and no of tickets is more than 8' do
        @agent.make_current
        create_test_tickets(no_of_tickets: 9, requester_id: @agent.id)
        ticket_filter = ServiceBot::ExperienceHandler::Slack::HomeTab::TicketFilter.new(params: ticket_filter_payload)
        template_params = ticket_filter.send(:template_params)
        ticket_filter.call
        expect(template_params.dig(:meta, :show_next_button)).to be true
        expect(template_params.dig(:meta, :show_previous_button)).to be false
        expect(template_params.dig(:meta, :next_page)).to be 2
        expect(template_params.dig(:meta, :prev_page)).to be nil
        expect(template_params.dig(:meta, :user_oauth_done)).to be true
      end

      it 'returns next page as 3, previous as 1 when current page is 2 and no of tickets is more than 8' do
        @agent.make_current
        @account.tickets.destroy_all
        create_test_tickets(no_of_tickets: 25, requester_id: @agent.id)
        ticket_filter = ServiceBot::ExperienceHandler::Slack::HomeTab::TicketFilter.new(params: ticket_filter_payload(page: 2))
        template_params = ticket_filter.send(:template_params)
        ticket_filter.call
        expect(template_params.dig(:meta, :show_next_button)).to be true
        expect(template_params.dig(:meta, :show_previous_button)).to be true
        expect(template_params.dig(:meta, :next_page)).to be 3
        expect(template_params.dig(:meta, :prev_page)).to be 1
        expect(template_params.dig(:meta, :user_oauth_done)).to be true
      end

    end

    context 'when user is requester' do

      it 'returns next page as nil, previous as nil when current page is 1 and no of tickets is less than 8' do
        @requester.make_current
        create_test_tickets(no_of_tickets: 2, requester_id: @requester.id)
        ticket_filter = ServiceBot::ExperienceHandler::Slack::HomeTab::TicketFilter.new(params: ticket_filter_payload)
        template_params = ticket_filter.send(:template_params)
        ticket_filter.call
        expect(template_params.dig(:meta, :show_next_button)).to be false
        expect(template_params.dig(:meta, :show_previous_button)).to be false
        expect(template_params.dig(:meta, :next_page)).to be nil
        expect(template_params.dig(:meta, :prev_page)).to be nil
        expect(template_params.dig(:meta, :user_oauth_done)).to be true
      end

      it 'returns next page as 2, previous as nil when current page is 1 and no of tickets is more than 8' do
        @requester.make_current
        create_test_tickets(no_of_tickets: 9, requester_id: @requester.id)
        ticket_filter = ServiceBot::ExperienceHandler::Slack::HomeTab::TicketFilter.new(params: ticket_filter_payload)
        template_params = ticket_filter.send(:template_params)
        ticket_filter.call
        expect(template_params.dig(:meta, :show_next_button)).to be true
        expect(template_params.dig(:meta, :show_previous_button)).to be false
        expect(template_params.dig(:meta, :next_page)).to be 2
        expect(template_params.dig(:meta, :prev_page)).to be nil
        expect(template_params.dig(:meta, :user_oauth_done)).to be true
      end

      it 'returns next page as 3, previous as 1 when current page is 2 and no of tickets is more than 8' do
        @requester.make_current
        create_test_tickets(no_of_tickets: 25, requester_id: @requester.id)
        ticket_filter = ServiceBot::ExperienceHandler::Slack::HomeTab::TicketFilter.new(params: ticket_filter_payload(page: 2))
        template_params = ticket_filter.send(:template_params)
        ticket_filter.call
        expect(template_params.dig(:meta, :show_next_button)).to be true
        expect(template_params.dig(:meta, :show_previous_button)).to be true
        expect(template_params.dig(:meta, :next_page)).to be 3
        expect(template_params.dig(:meta, :prev_page)).to be 1
        expect(template_params.dig(:meta, :user_oauth_done)).to be true
      end
    end

  end

end
