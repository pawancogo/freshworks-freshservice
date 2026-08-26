# frozen_string_literal: true

require 'integration_spec_helper'

# TC-61827608 — Verify ticket API returns portal survey quantitative score once
# asynchronous processing completes.
#
# FS-378590 root cause: portal (add_csat_response) and the Karafka consumer
# (ResponseUpdateService) could each run find_by + create concurrently,
# producing two survey_result rows.  The stale placeholder row (no score_data)
# wins because it has the lower primary-key id, so survey_score returns '-'.
#
# Fix: both paths acquire a row lock on the parent ticket record via
# ticket.with_lock before touching survey_results.
#
# The two scenarios exercised here verify the sequential happy-paths that the
# fix must preserve:
#   A) Portal creates placeholder first → consumer updates it with score.
#   B) Consumer creates full row first  → portal finds it and skips creation.
#
# External dependency: FakeSurveyserv (spec/support/fake_surveyserv.rb) stubs
# the surveyserv GET /api/v1/surveys/:survey_id/responses/:response_id used by
# the portal csat_response read-back call.
RSpec.describe 'Portal CSAT survey score in API response (FS-378590)', type: :request do
  let(:requester) do
    FactoryBot.create(
      :user,
      account: @account,
      helpdesk_agent: 0,
      email: "csat-requester-#{SecureRandom.hex(4)}@example.com"
    )
  end

  let(:ticket) do
    FactoryBot.create(
      :ticket,
      account:      @account,
      requester_id: requester.id
    )
  end

  let(:portal_headers) do
    {
      'Content-Type' => 'application/json',
      'Accept'       => 'application/json',
      'HTTP_COOKIE'  => generate_cookie(requester)
    }
  end

  before do
    @account.make_current
    allow_any_instance_of(Account).to receive(:csat_survey_serv?).and_return(true)
    @account.enable_support_v2 unless @account.support_v2_enabled?
  end

  after do
    @account.disable_support_v2 rescue nil
  end

  describe 'sequential portal-first flow (scenario A)' do
    it 'reflects the quantitative score in survey_result after consumer processes; no duplicate row',
       testID: '61827608' do
      survey_id   = SecureRandom.uuid
      response_id = "_#{SecureRandom.hex(6)}"
      t = ticket

      # Step 1 – portal submits survey (creates placeholder row; response_data has
      # no score_data yet because the score hasn't arrived from survey_serv).
      post "/support/v2/tickets/#{t.display_id}/csat_response/#{response_id}",
           params: { survey_id: survey_id }.to_json, headers: portal_headers

      expect(response).to have_http_status(:created), -> { "portal POST failed: #{response.body}" }
      portal_result_id = JSON.parse(response.body).dig('survey_result', 'id')
      expect(portal_result_id).to be_present

      # Step 2 – consumer arrives with fully scored payload (PORTAL channel).
      # ticket.with_lock in ResponseUpdateService serialises with the portal lock,
      # guaranteeing find_by sees the placeholder before deciding whether to create.
      # Re-set Account.current as the previous HTTP request may have cleared it.
      @account.make_current
      Karafka::Csat::ResponseUpdateService.call(
        event: 'response_updated',
        model: consumer_payload(t, survey_id, response_id)
      )

      # Step 3 – exactly one survey_result row (no race-condition duplicate).
      t.reload
      matching = matching_results(t, survey_id, response_id)
      expect(matching.size).to eq(1),
        "Expected 1 survey_result row for survey_id=#{survey_id}, got #{matching.size}"

      # Step 4 – the row has score_data; survey_score must NOT return the '-' hyphen sentinel.
      score = matching.first.survey_score
      expect(score).not_to eq('-'),
        'survey_score returned the stale hyphen sentinel — score_data was not written'
      expect(score).to include(:acquired_score, :total_score)

      # Step 5 – portal csat_response read-back via FakeSurveyserv succeeds.
      get "/support/v2/tickets/#{t.display_id}/csat_response/#{portal_result_id}",
          headers: portal_headers
      expect(response).to have_http_status(:ok), -> { "csat_response GET failed: #{response.body}" }
    end
  end

  describe 'sequential consumer-first flow (scenario B)' do
    it 'does not create a duplicate row when portal submit arrives after consumer',
       testID: '61827608' do
      survey_id   = SecureRandom.uuid
      response_id = "_#{SecureRandom.hex(6)}"
      t = ticket

      # Step 1 – consumer arrives first and creates a full row with score_data.
      Karafka::Csat::ResponseUpdateService.call(
        event: 'response_updated',
        model: consumer_payload(t, survey_id, response_id)
      )

      # Step 2 – portal arrives later; with_lock ensures find_by sees the consumer's
      # row and skips the create branch (no second insert).
      post "/support/v2/tickets/#{t.display_id}/csat_response/#{response_id}",
           params: { survey_id: survey_id }.to_json, headers: portal_headers

      expect(response).to have_http_status(:created), -> { "portal POST failed: #{response.body}" }

      # Step 3 – still exactly one row; score is present.
      t.reload
      matching = matching_results(t, survey_id, response_id)
      expect(matching.size).to eq(1),
        "Expected 1 survey_result row after consumer-first flow, got #{matching.size}"
      expect(matching.first.survey_score).not_to eq('-')
    end
  end

  private

  # Builds a survey_serv response_updated payload for direct service invocation.
  def consumer_payload(ticket, survey_id, response_id)
    {
      'status'                        => 'COMPLETE',
      'transaction_id'                => ticket.display_id.to_s,
      'survey_id'                     => survey_id,
      'response_id'                   => response_id,
      'channel'                       => ::Csat::Constants::PORTAL_CHANNEL,
      'external_contact_id'           => ticket.requester_id.to_s,
      'detailed_response_score'       => {
        'cumulative_given_score' => 4,
        'cumulative_max_score'   => 5,
        'scoring_group'          => 'positive',
        'score_percent'          => 80
      },
      'question_answers'              => {},
      'question_answers_based_on_ids' => {},
      'created_at'                    => Time.now.utc.iso8601,
      'updated_at'                    => Time.now.utc.iso8601,
      'meta'                          => {}
    }
  end

  # Returns survey_results matching the given survey_id + response_id pair.
  def matching_results(ticket, survey_id, response_id)
    ticket.survey_results.select do |sr|
      sr.ss_survey_id.to_s == survey_id.to_s &&
        sr.ss_response_id.to_s == response_id.to_s
    end
  end
end
