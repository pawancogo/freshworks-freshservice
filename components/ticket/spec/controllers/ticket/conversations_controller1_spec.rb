# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe Ticket::ConversationsController, type: :controller, v2_controller: true do
  routes { Ticket::Engine.routes }
  include ConversationsTestHelper
  include ControllerTestHelper
  include TicketHelper
  include Ticket::TicketsTestHelper
  include Ticket::TicketsHelper

  before { setup }

  before_all do
    @ticket_agent = add_test_agent(@account, role: Role.find_by(name: 'IT Agent').id)
  end

  def wrap_cname(params)
    { conversation: params }
  end

  let!(:ticket) { create_ticket(ticket_params_hash) }

  context 'Ticket Conversations public API — check_create_privilege (params[:private] boolean casting)' do
    before(:example) do
      login_as(@ticket_agent)
    end

    before_all do
      @agent&.update_column(:active, true) if @agent.present? && !@agent.active?
      @ticket_agent&.update_column(:active, true) if @ticket_agent.present? && !@ticket_agent.active?
    end

    it 'returns 403 when params[:private] is string "false" and user lacks reply_ticket privilege' do
      new_agent = add_test_agent(@account, role: Role.find_by(name: 'Problem Manager').id)
      new_agent.update_column(:active, true) unless new_agent.active?
      login_as(new_agent)
      params_hash = { body: Faker::Lorem.paragraph }
      post :create, construct_params({ id: ticket.display_id, private: 'false' }, params_hash)
      assert_response 403
    end

    it 'returns 403 when params[:private] is boolean false and user lacks reply_ticket privilege' do
      new_agent = add_test_agent(@account, role: Role.find_by(name: 'Problem Manager').id)
      new_agent.update_column(:active, true) unless new_agent.active?
      login_as(new_agent)
      params_hash = { body: Faker::Lorem.paragraph }
      post :create, construct_params({ id: ticket.display_id, private: false }, params_hash)
      assert_response 403
    end
  end
end
