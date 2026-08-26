# frozen_string_literal: true
require 'spec_helper'
require_relative './update_ticket_helper.rb'
RSpec.describe ServiceBot::ExperienceHandler::Msteams::Group::UpdateTicket do
  include TicketHelper
  include GroupHelper
  include UpdateTicketHelper

  before(:each) do
    @account.make_current
    @agent.make_current
  end

  context 'when there is valid agent assigment to group' do
    it 'should send notifications to channels' do
      ticket = create_ticket({ requester_id: @agent.id, status: 5 }, create_group(@account, { name: 'Support' }))
      post_message_count = 0
      allow_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call) {  post_message_count += 1 }
      ServiceBot::ExperienceHandler::Msteams::Group::UpdateTicket.new(params: payload({ ticket_id: ticket.display_id, selected_agent: @agent.email })).call
      expect(post_message_count).to eq(1)
    end

    it 'should call sidekiq for dm notification' do
      ticket = create_ticket({ requester_id: @agent.id, status: 5 }, create_group(@account, { name: 'Support' }))
      ServiceBot::ExperienceHandler::Msteams::Group::UpdateTicket.new(params: payload({ ticket_id: ticket.display_id, selected_agent: @agent.email })).call
      job = Sidekiq::Queues.jobs_by_queue["to_fresh_pipe_trial"]
      expect(job.size == 1)
    end
  end

  context 'when ticket update gets failed' do
    it 'should return error view' do
      allow_any_instance_of(Helpdesk::Ticket).to receive(:save_ticket!).and_return(false)
      ticket = create_ticket({ requester_id: @agent.id, status: 5 }, create_group(@account, { name: 'Support' }))
      view = ServiceBot::ExperienceHandler::Msteams::Group::UpdateTicket.new(params: payload({ ticket_id: ticket.display_id, selected_agent: @agent.email })).call
      expect(view).to eq(error_view)
    end
  end

  context 'when set_default_locale is true' do
    it 'resets locale' do
      user = add_new_user(@account, { active: true })
      ticket = create_ticket({ requester_id: user.id, responder_id: @agent.id, status: 5 })
      I18n.locale = 'de'
      expect(I18n.t('answer_bot.templates.update')).to eq('Aktualisieren')
      obj = ServiceBot::ExperienceHandler::Msteams::Group::UpdateTicket.new(params: payload({ ticket_id: ticket.display_id, selected_agent: @agent.email, set_locale: true }))
      obj.send(:set_default_locale)
      expect(I18n.t('answer_bot.templates.update')).to eq('Update')
    end
  end
end
