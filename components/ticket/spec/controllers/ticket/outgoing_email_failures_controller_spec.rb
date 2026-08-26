# frozen_string_literal: true
require_relative '../../spec_helper'

module Ticket
  RSpec.describe OutgoingEmailFailuresController, type: :controller, v2_controller: true do
    routes { Ticket::Engine.routes }
    include(::Ticket::TicketsTestHelper)
    include NoteHelper

    before do
      setup
    end

    def wrap_cname(params = {})
      { outgoing_email_failure: params }
    end

    def delete_all_email_failures
      OutgoingEmailFailure.where(account_id: @account.id).delete_all
    end

    def create_email_failures(object, email_type, failure_reasons)
      failure_reasons.size.times { |i| object.outgoing_email_failures.create({ email_type: email_type, email: Faker::Internet.email, failure_reason: failure_reasons[i] }) }
    end

    it('get list of all email failures for ticket with invalid id') do
      get(:index, controller_params(ticket_id: -1))
      assert_response(400)
    end

    it('get list of all email failures for conversation with invalid id') do
      ticket = create_ticket
      get(:index, controller_params(ticket_id: ticket.display_id, note_id: -1))
      assert_response(404)
    end

    it('get list of all email failures with invalid params') do
      get(:index, controller_params(ticket_id: 1, test1: 1, test2: 1))
      assert_response(400)
      match_json([bad_request_error_pattern(:test1, :invalid_field, message: 'Unexpected/invalid field in request'), bad_request_error_pattern(:test2, :invalid_field, message: 'Unexpected/invalid field in request')])
    end

    it('get list of all email failures for ticket') do
      delete_all_email_failures
      ticket = create_ticket
      failure_reasons = %w(invalid_email_dropped policy_violation recipient_limit_exceeded)
      create_email_failures(ticket, EmailNotification::NEW_TICKET, failure_reasons)
      get(:index, controller_params(ticket_id: ticket.display_id))
      assert_response(200)
      results = JSON.parse(response.body)['email_failure_details']
      expect(results.size).to(eq(failure_reasons.size))
      expect(results.map(&:keys).flatten).to match_array(failure_reasons)
    end

    it('get list of all email failures for ticket and verify latest email failure should come first') do
      delete_all_email_failures
      ticket = create_ticket
      failure1 = ticket.outgoing_email_failures.create({ email_type: EmailNotification::NEW_TICKET, email: Faker::Internet.email, failure_reason: 'invalid_email_dropped', created_at: Time.zone.now.days_ago(4), updated_at: Time.zone.now.days_ago(4) })
      failure2 = ticket.outgoing_email_failures.create({ email_type: EmailNotification::NEW_TICKET_CC, email: Faker::Internet.email, failure_reason: 'policy_violation', created_at: Time.zone.now.days_ago(6), updated_at: Time.zone.now.days_ago(6) })
      failure3 = ticket.outgoing_email_failures.create({ email_type: EmailNotification::TICKET_RESOLVED, email: Faker::Internet.email, failure_reason: 'recipient_limit_exceeded', created_at: Time.zone.now.days_ago(1), updated_at: Time.zone.now.days_ago(1) })
      get(:index, controller_params(ticket_id: ticket.display_id))
      assert_response(200)
      results = JSON.parse(response.body)['email_failure_details']
      expect(results.size).to(eq(3))
      assert_equal([failure3.id, failure1.id, failure2.id], results.map { |h| h.values.first['to_list'].first['id'] })
    end

    it('get list of all email failures for conversation') do
      delete_all_email_failures
      ticket = create_ticket
      note = create_note({source: Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['email'], ticket_id: ticket.id, user_id: @agent.id})
      failure_reasons = %w(invalid_email_bounced domain_blocked mailbox_disabled)
      create_email_failures(note, EmailNotification::REPLY, failure_reasons)
      get(:index, controller_params(ticket_id: ticket.display_id, note_id: note.id))
      assert_response(200)
      results = JSON.parse(response.body)['email_failure_details']
      expect(results.size).to(eq(failure_reasons.size))
      expect(results.map(&:keys).flatten).to match_array(failure_reasons)
    end

    it('should perform mark as delivered') do
      delete_all_email_failures
      ticket = create_ticket
      ticket.schema_less_ticket.header_info[:email_notification_failure] = true
      ticket.schema_less_ticket.save(validate: false)
      failure_reasons = %w(invalid_email_dropped policy_violation recipient_limit_exceeded)
      create_email_failures(ticket, EmailNotification::NEW_TICKET, failure_reasons)
      put(:dismiss, construct_params({ ticket_id: ticket.display_id }, { ids: ticket.outgoing_email_failures.ids }))
      assert_response(200)
      expect(ticket.outgoing_email_failures.size).to(eq(0))
      expect(ticket.reload.schema_less_ticket.header_info).to(eq({}))
    end

  end
end
