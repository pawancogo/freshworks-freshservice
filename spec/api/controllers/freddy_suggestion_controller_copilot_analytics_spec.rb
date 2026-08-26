# frozen_string_literal: true

require 'spec_helper'
require_relative('../../../spec/spec_helper')

RSpec.describe FreddySuggestionController, type: :controller, v2_controller: true do
  include Ticket::TicketsTestHelper
  include GroupHelper
  include WorkspacesHelper

  before do
    setup
    Sidekiq::Worker.clear_all
  end

  PI_CONFIG = { 'ticket_response_suggestion': { 'similar_incidents': { state: true }}} unless defined?(PI_CONFIG)

  def ticket_params_hash(opts = {})
    cc_emails = [Faker::Internet.email, Faker::Internet.email]
    subject = Faker::Lorem.words(number: 10).join(' ')
    description = Faker::Lorem.paragraph
    email = Faker::Internet.email
    type = opts[:type] || 'Incident'
    tags = [Faker::Name.name, Faker::Name.name]
    @create_group ||= create_group_with_agents(@account, agent_list: ([@agent.id]))
    params_hash = { email: email, cc_emails: cc_emails, description: description, subject: subject, priority: 2, status: opts[:status] || 3, ticket_type: type, responder_id: opts[:responder_id] || @agent.id, source: 1, tags: tags, due_by: 14.days.since.iso8601, fr_due_by: 1.day.since.iso8601, group_id: @create_group.id }
    params_hash
  end

  def create_similar_tickets(ticket_type: 'Incident')
    @unresolved_ticket1 = create_ticket(ticket_params_hash)
    @unresolved_ticket2 = create_ticket(ticket_params_hash)
    @resolved_ticket1 = create_ticket(ticket_params_hash({status: 4}))
    @resolved_ticket2 = create_ticket(ticket_params_hash({status: 4}))
  end

  def st_freddy_suggestions(resolved_ticket_ids, unresolved_ticket_ids)
    hsh = {'resolved_similar_tickets' => [], 'unresolved_similar_tickets' => []}
    resolved_ticket_ids.each do |id|
      hsh['resolved_similar_tickets'] << { 'ticket_id' => id, 'score' => rand }
    end
    unresolved_ticket_ids.each do |id|
      hsh['unresolved_similar_tickets'] << { 'ticket_id' => id, 'score' => rand }
    end
    hsh
  end

  context 'Similar ticket copilot analytics' do
    it 'sends copilot metrics and central event when suggestions are present' do
      begin
        config = PI_CONFIG.deep_dup
        incident = create_ticket(ticket_params_hash)
        params = { id: incident.display_id }
        create_similar_tickets
        resolved_ticket_ids = [@resolved_ticket1.id, @resolved_ticket2.id]
        unresolved_ticket_ids = [@unresolved_ticket1.id, @unresolved_ticket2.id]
        freddy_resp = st_freddy_suggestions(resolved_ticket_ids, unresolved_ticket_ids)
        @account.configs.predictive_intelligence = config
        @account.reload
        @account.features.predictive_intelligence.create
        @account.enable_mee_log_metrics_to_copilot_log!
        allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
        allow_any_instance_of(MlServiceProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: freddy_resp))

        expect(Freddy::GenerativeAi::PushToCentral).to receive(:new).with(
          model_properties: hash_including(
            feature_type: 'Similar Ticket Suggester',
            action: 'suggestion_available'
          )
        ).and_return(double(call: nil))

        copilot_metrics_instance = instance_double(Copilot::Metrics, call: nil)
        allow(Copilot::Metrics).to receive(:new).and_return(copilot_metrics_instance)

        get(:fetch_similar_ticket_suggestions, params: controller_params(params)[:params])
        assert_response 200

        expect(Copilot::Metrics).to have_received(:new).with(hash_including(type: 'similar_incident_suggester', event_type: 'suggestion_available'))
      ensure
        @account.features.predictive_intelligence.destroy
        @account.configs.destroy_predictive_intelligence!
        @account.clear_mee_log_metrics_to_copilot_log!
        incident.destroy!
        Helpdesk::Ticket.where(id: (unresolved_ticket_ids | resolved_ticket_ids)).destroy_all
      end
    end

    it 'does not send copilot metrics or central event when all suggestions are filtered out' do
      begin
        config = PI_CONFIG.deep_dup
        incident = create_ticket(ticket_params_hash)
        params = { id: incident.display_id }
        create_similar_tickets
        resolved_ticket_ids = [@resolved_ticket1.id, @resolved_ticket2.id]
        unresolved_ticket_ids = [@unresolved_ticket1.id, @unresolved_ticket2.id]
        freddy_resp = st_freddy_suggestions(resolved_ticket_ids, unresolved_ticket_ids)
        @account.configs.predictive_intelligence = config
        @account.reload
        @account.features.predictive_intelligence.create
        allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
        allow_any_instance_of(MlServiceProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: freddy_resp))
        allow_any_instance_of(Freddy::SimilarTickets).to receive(:downvoted_ids).and_return([@resolved_ticket1.display_id, @resolved_ticket2.display_id, @unresolved_ticket1.display_id, @unresolved_ticket2.display_id])

        expect(Freddy::GenerativeAi::PushToCentral).not_to receive(:new)
        expect(Copilot::Metrics).not_to receive(:new)

        get(:fetch_similar_ticket_suggestions, params: controller_params(params)[:params])
        assert_response 200
      ensure
        @account.features.predictive_intelligence.destroy
        @account.configs.destroy_predictive_intelligence!
        incident.destroy!
        Helpdesk::Ticket.where(id: (unresolved_ticket_ids | resolved_ticket_ids)).destroy_all
      end
    end
  end
end
