# frozen_string_literal: true
require 'spec_helper'
require_relative './update_ticket_helper.rb'
RSpec.describe ServiceBot::ExperienceHandler::Msteams::Group::OpenTicketUpdateForm do
  include TicketHelper
  include GroupHelper
  include UpdateTicketHelper

  before(:each) do
    @account.make_current
    @agent.make_current
  end

  it 'responds with group ticket update form' do
    group = create_group_with_agents(@account, { agent_list: [@agent.id] })
    ticket = create_ticket({ requester_id: @agent.id, status: 5 }, group)
    modal_template = ServiceBot::ExperienceHandler::Msteams::Group::OpenTicketUpdateForm.new(params: update_payload({ ticket_id: ticket.display_id, selected_agent: @agent.email })).call
    expect(modal_template.deep_symbolize_keys!).to eq(expected_payload({ ticket_id: ticket.display_id, agent: @agent }))
  end

  context 'when ticket has agent' do
    it 'give default agent in channel' do
      user = add_new_user(@account, { active: true })
      allow_any_instance_of(Helpdesk::Ticket).to receive(:responder_id).and_return(user.id)
      group = create_group_with_agents(@account, { agent_list: [] })
      ticket = create_ticket({ requester_id: @agent.id, status: 5 }, group)
      update_ticket_modal_obj = ServiceBot::ExperienceHandler::Msteams::Group::OpenTicketUpdateForm.new(params: update_payload({ ticket_id: ticket.display_id, selected_agent: @agent.email }))
      expect(update_ticket_modal_obj.call).to eq(no_agent_group_view)
    end
  end

  it 'should give agent of the ticket' do
    user = add_new_user(@account, { active: true })
    ticket = create_ticket({ requester_id: user.id, responder_id: @agent.id, status: 5 })
    update_ticket_modal_obj = ServiceBot::ExperienceHandler::Msteams::Group::OpenTicketUpdateForm.new(params: update_payload({ ticket_id: ticket.display_id, selected_agent: @agent.email }))
    expect(update_ticket_modal_obj.send(:default_agent)).to eq(@agent.email)
  end

  context 'when set_default_locale is true' do
    it 'resets locale' do
      user = add_new_user(@account, { active: true })
      ticket = create_ticket({ requester_id: user.id, responder_id: @agent.id, status: 5 })
      I18n.locale = 'de'
      expect(I18n.t('answer_bot.templates.update')).to eq('Aktualisieren')
      update_ticket_modal_obj = ServiceBot::ExperienceHandler::Msteams::Group::OpenTicketUpdateForm.new(params: update_payload({ ticket_id: ticket.display_id, selected_agent: @agent.email, set_locale: true }))
      update_ticket_modal_obj.send(:set_default_locale)
      expect(I18n.t('answer_bot.templates.update')).to eq('Update')
    end
  end
end
