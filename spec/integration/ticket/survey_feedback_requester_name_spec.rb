# frozen_string_literal: true

# FS-373802 — Survey submission agent notification must show the requester's actual name
# (not the generic "Requester" label) in the feedback line used by email and conversations.
#
# Covers TC-61827429: assigned agent email / notification body for survey submission.
require_relative '../../integration_spec_helper'
require 'karafka/testing/rspec/helpers'
require 'helpers/payloads/csat/payload_helper'
require 'middleware/karafka/configuration'

RSpec.describe 'Survey feedback requester name (FS-373802)', type: :request do
  include Integration::Core::TicketApiHelper
  include Integration::UserManagement::RequesterApiHelper
  include ::Karafka::Testing::RSpec::Helpers
  include ::Payloads::Csat::PayloadHelper

  before_all do
    @account = make_account_current
    @admin_user = User.find_by(email: 'sample@freshservice.com')

    Karafka::App.routes.clear
    Karafka::App.routes.draw do
      topic 'fs-373802-survey-feedback-integration' do
        consumer Csat::SurveyConsumer
      end
    end
  end

  after(:all) do
    Karafka::App.routes.clear
  end

  let(:account) { @account }
  let(:admin_user) { @admin_user }
  let(:headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'Authorization' => generate_authorization_header(admin_user)
    }
  end
  let(:read_headers) { headers.except('CONTENT_TYPE', 'Content-Type') }
  let(:consumer) { karafka.consumer_for('fs-373802-survey-feedback-integration') }
  let(:requester_first_name) { 'Survey' }
  let(:requester_last_name) { "Requester#{SecureRandom.hex(3)}" }
  let(:requester_full_name) { "#{requester_first_name} #{requester_last_name}" }
  let(:generic_requester_label) { I18n.t('module_names.Requester') }

  before do
    make_account_current
    allow_any_instance_of(Account).to receive(:csat_survey_serv?).and_return(true)
    allow(account).to receive(:make_current).and_call_original
    allow_any_instance_of(Middleware::Karafka::Multitenancy).to receive(:valid_stack?).and_return(true)
    allow(Rails.env).to receive(:staging?).and_return(true)

    @agent_notification_bodies = []
    allow_any_instance_of(ActionMailer::MessageDelivery).to receive(:deliver_custom) do |delivery|
      @agent_notification_bodies << delivery.message.body.encoded
      true
    end
  end

  after do
    Sidekiq::Worker.clear_all
  end

  def create_test_requester!
    requester_email = "survey.requester.#{SecureRandom.hex(4)}@example.com"
    requester = create_requester!(
      headers: headers,
      first_name: requester_first_name,
      last_name: requester_last_name,
      primary_email: requester_email
    )
    expect(requester['id']).to be_present
    requester['id']
  end

  def create_assigned_ticket!(requester_id:)
    ticket_json = create_ticket!(
      headers: headers,
      subject: "Survey feedback integration #{SecureRandom.hex(4)}",
      description: 'Ticket for FS-373802 survey feedback requester name verification',
      requester_id: requester_id,
      responder_id: admin_user.id,
      status: 2
    )
    expect(ticket_json['id']).to be_present
    ticket_json['id']
  end

  def add_prior_public_reply!(ticket_id:)
    reply_json = create_ticket_reply(
      ticket_id: ticket_id,
      body: { body: 'Prior public reply before survey submission' },
      headers: headers
    )
    expect(response).to have_http_status(:created)
    expect(reply_json.dig('conversation', 'id')).to be_present
  end

  def build_survey_payload(ticket_id:, requester_id:)
    response_updated.tap do |hsh|
      hsh['data']['account_id'] = account.id.to_s
      payload = hsh['data']['payload']
      payload['survey_id'] = "survey-#{SecureRandom.hex(4)}"
      payload['transaction_id'] = ticket_id.to_s
      payload['external_contact_id'] = requester_id.to_s
      payload['response_id'] = "_#{SecureRandom.hex(2)}-#{SecureRandom.hex(2)}"
    end
  end

  def submit_survey_response!(ticket_id:, requester_id:)
    survey_payload = build_survey_payload(ticket_id: ticket_id, requester_id: requester_id)

    Sidekiq::Testing.inline! do
      karafka.produce(survey_payload.to_json)
      consumer.consume
    end
  end

  def feedback_conversation(ticket_id:)
    json = list_ticket_conversations(ticket_id: ticket_id, headers: read_headers)
    expect(response).to have_http_status(:ok)
    conversations = json['conversations'] || []
    conversations.find do |conversation|
      conversation['body'].to_s.include?('submitted the survey response') ||
        conversation['body_text'].to_s.include?('submitted the survey response')
    end
  end

  describe 'assigned agent notification for survey submission' do
    it 'shows the requester actual name when requester has not replied before survey (TC-61827429)',
       testID: '61827429' do
      requester_id = create_test_requester!
      ticket_id = create_assigned_ticket!(requester_id: requester_id)
      submit_survey_response!(ticket_id: ticket_id, requester_id: requester_id)

      feedback = feedback_conversation(ticket_id: ticket_id)
      expect(feedback).to be_present, 'expected a survey feedback conversation on the ticket'
      expect(feedback['body']).to include(requester_full_name)
      expect(feedback['body']).not_to include("#{generic_requester_label} has submitted the survey response")

      expect(@agent_notification_bodies).not_to be_empty,
                                                'expected assigned agent notification email to be sent'
      agent_email_body = @agent_notification_bodies.join("\n")
      expect(agent_email_body).to include(requester_full_name)
      expect(agent_email_body).not_to include("#{generic_requester_label} has submitted the survey response")
    end

    it 'shows the requester actual name when requester had a prior public reply',
       testID: '61827429' do
      requester_id = create_test_requester!
      ticket_id = create_assigned_ticket!(requester_id: requester_id)
      add_prior_public_reply!(ticket_id: ticket_id)
      submit_survey_response!(ticket_id: ticket_id, requester_id: requester_id)

      feedback = feedback_conversation(ticket_id: ticket_id)
      expect(feedback).to be_present
      expect(feedback['body']).to include(requester_full_name)
      expect(feedback['body']).not_to include("#{generic_requester_label} has submitted the survey response")

      expect(@agent_notification_bodies).not_to be_empty,
                                                'expected assigned agent notification email to be sent'
      agent_email_body = @agent_notification_bodies.join("\n")
      expect(agent_email_body).to include(requester_full_name)
      expect(agent_email_body).not_to include("#{generic_requester_label} has submitted the survey response")
    end
  end
end
