# frozen_string_literal: true

require 'spec_helper'

# FS-378590: Unit coverage for the Redis-mutex paths in add_csat_response.
# The happy-path and archived-ticket cases live in the main tickets_controller_spec.rb.
# This file covers the LockAcquiredError branches that are only reachable when a
# concurrent process holds the lock.
describe ::Support::V2::TicketsController, type: :controller do
  include TicketHelper
  include APIAuthHelper
  include SurveysHelper
  include WorkspaceTicketTypeHelper

  setup :activate_authlogic

  before_all do
    @account.ticket_fields.where(field_type: 'default_workspace').delete_all
  end

  before(:each) do
    allow_any_instance_of(User).to receive(:freshid_v2_create_user?).and_return(false)
  end

  context 'add_csat_response Redis lock contention (FS-378590)' do
    it 'should return survey result via polling path when Redis lock is already held' do
      ticket = create_ticket
      create_ticket_workspace_default_field
      create_csat_survey_result(ticket)
      survey_result = ticket.survey_results.last
      result_id = survey_result.ss_response_id
      survey_id = survey_result.ss_survey_id
      log_in(ticket.requester)
      # locked? returns true once (sleep body executes) then false (loop exits) — covers line 113
      allow(BaseRedis).to receive(:with_lock).and_raise(BaseRedis::LockAcquiredError)
      allow(BaseRedis).to receive(:locked?).and_return(true, false)
      post :add_csat_response, params: { id: ticket.display_id, result_id: result_id, survey_id: survey_id }, format: :json
      expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
    end

    it 'should return success false when lock is contended and survey result is not found after polling' do
      ticket = create_ticket
      create_ticket_workspace_default_field
      result_id = Time.now.to_i
      survey_id = Time.now.to_i
      log_in(ticket.requester)
      # Lock is held and no survey_result exists after polling completes
      allow(BaseRedis).to receive(:with_lock).and_raise(BaseRedis::LockAcquiredError)
      allow(BaseRedis).to receive(:locked?).and_return(false)
      post :add_csat_response, params: { id: ticket.display_id, result_id: result_id, survey_id: survey_id }, format: :json
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(JSON.parse(response.body)).to eq({ 'success' => false })
    end
  end
end
