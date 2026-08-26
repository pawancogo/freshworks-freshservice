# frozen_string_literal: true
require 'spec_helper'
RSpec.describe Ticket::CommunicationsController, type: :controller, v2_controller: true do
  routes { Ticket::Engine.routes }
  include JsonPattern
  include ConversationsTestHelper
  include ControllerTestHelper
  include TicketHelper
  include Ticket::TicketsTestHelper
  include Ticket::TicketsHelper
  include AttachmentHelper
  include NoteTestHelper
  include WorkspacesHelper
  include WorkspaceHelper
  include Catalog::ItemHelper
  include SurveysHelper

  before { setup }

  before_all do
    @ticket_agent = add_test_agent(@account, role: Role.find_by(name: 'IT Agent').id)
    @file = fixture_file_upload('/attachment.txt', 'text/plain')
    @ticket = create_ticket(ticket_params_hash)
    @communication = create_test_communication
    @communication_channel = create_test_communication_channel
    @note_params_hash = create_note_params_hash
  end

  def create_test_communication
    commnctn = FactoryBot.create(:communication,
                                 account_id: Account.current.id,
                                 object_id: @ticket.display_id,
                                 object_type: 1,
                                 sender_email: Faker::Internet.email,
                                 sender_id: Faker::Number.number(digits: 5).to_i,
                                 workspace_id: Faker::Number.number(digits: 2).to_i,
                                 created_at: Time.current,
                                 updated_at: Time.current
    )
    commnctn.attachments.build(content: @file, description: Faker::Lorem.characters(number: 10), account_id: @account.id)
    commnctn.save
    commnctn
  end

  def create_test_communication_channel
    FactoryBot.create(:communication_channel,
                      communication_id: @communication.id,
                      channel_type: Communication::ZoomConstants::ZOOM_CHANNEL_TYPE,
                      meta_info: {
                        Communication::ZoomConstants::META_INFO_STATUS_KEY => Communication::ZoomConstants::ZOOM_MEETING_CREATED_STATUS,
                        Communication::ZoomConstants::TRANSCRIPT_COUNT_KEY_NAME => 2 },
                      created_at: Time.current,
                      updated_at: Time.current
    )
  end

  def create_test_communication_artifacts
    FactoryBot.create(:communication_artifacts,
                      communication_id: @communication.id,
                      account_id: Account.current.id,
                      workspace_id: Faker::Number.number(digits: 2).to_i,
                      recording_start_time: Faker::Time.backward(days: 100, period: :evening),
                      recording_end_time: Faker::Time.backward(days: 2, period: :evening),
                      artifact_id: Faker::Lorem.characters(number: 6),
                      created_at: Time.current,
                      updated_at: Time.current)
  end

  def create_note_params_hash
    body = Faker::Lorem.paragraph
    email = [agent_email, Account.current.users.technicians.first.email]
    {
      body: body,
      note_text: body,
      note_action_type: 'COMMUNICATION_NOTE',
      notify_emails: email,
      private: true,
      communication: {
        id: @communication.id,
        channel_title: 'Meeting_2',
        context_id: @ticket.display_id,
        context: 'tickets',
        channel: 'zoom'
      }
    }
  end

  def agent_email
    @agent.email
  end

  def wrap_cname(params)
    { communication: params }
  end

  context 'Ticket Conversations private API' do
    before(:example) do
      login_as(@ticket_agent)
      allow_any_instance_of(User).to receive(:privilege?).with(any_args).and_return(true)
      allow(Current).to receive(:private_api?).and_return(true)
      @request_params = { version: 'v2', format: :json, id: @ticket.display_id }
    end

    it 'Test private note with invalid request body format' do
      post :create_communication_note, construct_params({ id: @ticket.display_id }, @note_params_hash)
      assert_response 400
    end

    it 'Test private note with valid request without artifacts' do
      params_hash = @request_params.merge!(@note_params_hash)
      post(:create_communication_note, params: params_hash)
      assert_response 400
    end

    it 'Test private note without attachments' do
      @communication_artifacts = create_test_communication_artifacts
      params_hash = @request_params.merge!(@note_params_hash)
      post(:create_communication_note, params: params_hash)
      assert_response 200
    end

    it 'Test private note with user_id' do
      @communication_artifacts = create_test_communication_artifacts
      request_params_user = { version: 'v2', format: :json }.merge!(id: @ticket.display_id, user_id: @ticket_agent.id)
      params_hash = request_params_user.merge!(@note_params_hash)
      post(:create_communication_note, params: params_hash)
      assert_response 200
    end

    it 'Test private note without communication id' do
      params_hash = @request_params.merge!(@note_params_hash)
      params_hash[:communication] = {}
      post(:create_communication_note, params: params_hash)
      assert_response 400
    end

    it 'Test private note with attachments' do
      @communication_artifacts = create_test_communication_artifacts
      @shared_attachments = FactoryBot.create(:shared_attachment,
                                              shared_attachable_type: 'Communication::CommunicationArtifact',
                                              shared_attachable_id: @communication_artifacts.id,
                                              account_id: Account.current.id,
                                              attachment_id: @communication.attachments.first.id,
                                              created_at: Time.current,
                                              updated_at: Time.current)
      params_hash = @request_params.merge!(@note_params_hash)
      allow(Helpdesk::SharedAttachment).to receive(:find_by).and_return(@shared_attachments)
      post(:create_communication_note, params: params_hash)
      assert_response 200
    end

    it 'Test private note with empty attachment id in shared resource' do
      @communication_artifacts = create_test_communication_artifacts
      @shared_attachments = FactoryBot.create(:shared_attachment,
                                              shared_attachable_type: 'Communication::CommunicationArtifact',
                                              shared_attachable_id: @communication_artifacts.id,
                                              account_id: Account.current.id,
                                              created_at: Time.current,
                                              updated_at: Time.current)
      params_hash = @request_params.merge!(@note_params_hash)
      allow(Helpdesk::SharedAttachment).to receive(:find_by).and_return(@shared_attachments)
      post(:create_communication_note, params: params_hash)
      assert_response 200
    end

    it 'Test private note with valid request with empty request body' do
      @communication_artifacts = FactoryBot.create(:communication_artifacts,
                                                   communication_id: @communication.id,
                                                   account_id: Account.current.id,
                                                   workspace_id: Faker::Number.number(digits: 2).to_i,
                                                   recording_start_time: Faker::Time.backward(days: 20, period: :evening),
                                                   recording_end_time: Faker::Time.forward(days: 2, period: :evening),
                                                   artifact_id: Faker::Lorem.characters(number: 6),
                                                   created_at: Time.current,
                                                   updated_at: Time.current)
      allow(Communication::CommunicationArtifact).to receive(:find_by).and_return(@communication_artifacts)
      params_hash = @request_params.merge!(@note_params_hash)
      params_hash[:body] = ''
      params_hash[:note_text] = ''

      post(:create_communication_note, params: params_hash)
      assert_response 200
    end

    it 'Test private note with invalid utf-8 request body' do
      @communication_artifacts = FactoryBot.create(:communication_artifacts,
                                                   communication_id: @communication.id,
                                                   account_id: Account.current.id,
                                                   workspace_id: Faker::Number.number(digits: 2).to_i,
                                                   recording_start_time: Faker::Time.backward(days: 20, period: :evening),
                                                   recording_end_time: Faker::Time.forward(days: 2, period: :evening),
                                                   artifact_id: Faker::Lorem.characters(number: 6),
                                                   created_at: Time.current,
                                                   updated_at: Time.current)
      allow(Communication::CommunicationArtifact).to receive(:find_by).and_return(@communication_artifacts)
      params_hash = @request_params.merge!(@note_params_hash)
      params_hash[:body] = 'Invalid byte \x80 sequence'
      post(:create_communication_note, params: params_hash)
      assert_response 200
    end

    it 'Test private note with invalid utf-8 request body' do
      @communication_artifacts = FactoryBot.create(:communication_artifacts,
                                                   communication_id: @communication.id,
                                                   account_id: Account.current.id,
                                                   workspace_id: Faker::Number.number(digits: 2).to_i,
                                                   recording_start_time: Faker::Time.backward(days: 20, period: :evening),
                                                   recording_end_time: Faker::Time.forward(days: 2, period: :evening),
                                                   artifact_id: Faker::Lorem.characters(number: 6),
                                                   created_at: Time.current,
                                                   updated_at: Time.current)
      allow(Communication::CommunicationArtifact).to receive(:find_by).and_return(@communication_artifacts)
      params_hash = @request_params.merge!(@note_params_hash)
      post(:create_communication_note, params: params_hash)
      assert_response 200
    end

    it 'Test public note with valid request with summary type request body' do
      @communication_artifacts = FactoryBot.create(:communication_artifacts,
                                                   communication_id: @communication.id,
                                                   account_id: Account.current.id,
                                                   workspace_id: Faker::Number.number(digits: 2).to_i,
                                                   recording_start_time: Faker::Time.backward(days: 20, period: :evening),
                                                   recording_end_time: Faker::Time.forward(days: 2, period: :evening),
                                                   artifact_id: Faker::Lorem.characters(number: 6),
                                                   created_at: Time.current,
                                                   updated_at: Time.current)
      allow(Communication::CommunicationArtifact).to receive(:find_by).and_return(@communication_artifacts)
      params_hash = @request_params.merge!(@note_params_hash)
      params_hash[:note_action_type] = 'COMMUNICATION_SUMMARY'
      post(:create_communication_note, params: params_hash)
      assert_response 400
    end

    it 'Test public note with invalid request validation' do
      params_hash = @request_params.merge!(@note_params_hash)
      params_hash[:note_action_type] = 1234
      post(:create_communication_note, params: params_hash)
      assert_response 400
    end

    it 'Test private note with valid request with type empty in request body' do
      @communication_artifacts = FactoryBot.create(:communication_artifacts,
                                                   communication_id: @communication.id,
                                                   account_id: Account.current.id,
                                                   workspace_id: Faker::Number.number(digits: 2).to_i,
                                                   recording_start_time: Faker::Time.backward(days: 20, period: :evening),
                                                   recording_end_time: Faker::Time.forward(days: 2, period: :evening),
                                                   artifact_id: Faker::Lorem.characters(number: 6),
                                                   created_at: Time.current,
                                                   updated_at: Time.current)
      allow(Communication::CommunicationArtifact).to receive(:find_by).and_return(@communication_artifacts)
      params_hash = @request_params.merge!(@note_params_hash)
      params_hash[:note_action_type] = ''
      post(:create_communication_note, params: params_hash)
      assert_response 200
    end

    it 'Test unauthorised public api' do
      allow(Current).to receive(:private_api?).and_return(false)
      params_hash = @request_params.merge!(@note_params_hash)
      post(:create_communication_note, params: params_hash)
      assert_response 403
    end

    it 'Test private note with valid request invalid ticket id in request body' do
      @ticket_not_associated = create_ticket(ticket_params_hash)
      @request_params_invalid = { version: 'v2', format: :json, id: @ticket_not_associated.display_id }
      params_hash = @request_params_invalid.merge!(@note_params_hash)
      post(:create_communication_note, params: params_hash)
      assert_response 400
    end

    it 'Test private note with request with invalid communication id' do
      invalid_communication_id_notes_params = create_note_params_hash
      invalid_communication_id_notes_params[:communication][:id] = Faker::Number.number(digits: 2).to_i
      params_hash = @request_params.merge!(invalid_communication_id_notes_params)
      post(:create_communication_note, params: params_hash)
      assert_response 400
    end

    it 'Test private note with invalid ticket id' do
      @request_params_random_ticket = { version: 'v2', format: :json, id: 'ABC' }
      params_hash = @request_params_random_ticket.merge!(@note_params_hash)
      post(:create_communication_note, params: params_hash)
      assert_response 400
    end

    it 'Test private note with with invalid communication id in channel fetch' do
      @communication_invalid_channel =
        FactoryBot.create(:communication_channel,
                          communication_id: Faker::Number.number(digits: 2).to_i,
                          channel_type: Communication::ZoomConstants::ZOOM_CHANNEL_TYPE,
                          meta_info: {
                            Communication::ZoomConstants::META_INFO_STATUS_KEY => Communication::ZoomConstants::ZOOM_MEETING_CREATED_STATUS,
                            Communication::ZoomConstants::TRANSCRIPT_COUNT_KEY_NAME => 2 },
                          created_at: Time.current,
                          updated_at: Time.current
        )
      params_hash = @request_params.merge!(@note_params_hash)
      allow(Communication::CommunicationChannel).to receive(:find_by).and_return(nil)
      post(:create_communication_note, params: params_hash)
      assert_response 400
    end

    it 'Test private note with with invalid communication id in artifacts fetch' do
      @communication_test_invalid = create_test_communication
      @communication_artifacts_invalid = FactoryBot.create(:communication_artifacts,
                                                           communication_id: @communication_test_invalid.id,
                                                           account_id: Account.current.id,
                                                           workspace_id: Faker::Number.number(digits: 2).to_i,
                                                           recording_start_time: Faker::Time.backward(days: 10, period: :evening),
                                                           recording_end_time: Faker::Time.forward(days: 2, period: :evening),
                                                           created_at: Time.current,
                                                           updated_at: Time.current)
      allow(Communication::CommunicationArtifact).to receive(:find_by).and_return(@communication_artifacts_invalid)
      params_hash = @request_params.merge!(@note_params_hash)
      post(:create_communication_note, params: params_hash)
      assert_response 400
    end

    it 'Test private note with no transcripts count in channels' do
      @communication_test_no_transcripts = create_test_communication
      @communication_channel_no_transcripts =
        FactoryBot.create(:communication_channel,
                          communication_id: @communication_test_no_transcripts.id,
                          channel_type: Communication::ZoomConstants::ZOOM_CHANNEL_TYPE,
                          meta_info: {
                            Communication::ZoomConstants::META_INFO_STATUS_KEY => Communication::ZoomConstants::ZOOM_MEETING_CREATED_STATUS
                          },
                          created_at: Time.current,
                          updated_at: Time.current
        )
      allow(Communication::CommunicationChannel).to receive(:find_by).and_return(@communication_channel_no_transcripts)
      params_hash = @request_params.merge!(@note_params_hash)
      post(:create_communication_note, params: params_hash)
      assert_response 400
    end

    it 'Test private note with zero transcripts count in channels' do
      @communication_test_no_transcripts = create_test_communication
      @communication_channel_no_transcripts =
        FactoryBot.create(:communication_channel,
                          communication_id: @communication_test_no_transcripts.id,
                          channel_type: Communication::ZoomConstants::ZOOM_CHANNEL_TYPE,
                          meta_info: {
                            Communication::ZoomConstants::META_INFO_STATUS_KEY => Communication::ZoomConstants::ZOOM_MEETING_CREATED_STATUS,
                            Communication::ZoomConstants::TRANSCRIPT_COUNT_KEY_NAME => 0 },
                          created_at: Time.current,
                          updated_at: Time.current
        )
      allow(Communication::CommunicationChannel).to receive(:find_by).and_return(@communication_channel_no_transcripts)
      params_hash = @request_params.merge!(@note_params_hash)
      post(:create_communication_note, params: params_hash)
      assert_response 400
    end

    it 'Test private note without metainfo in channels' do
      @communication_test_no_transcripts = create_test_communication
      @communication_channel_no_transcripts =
        FactoryBot.create(:communication_channel,
                          communication_id: @communication_test_no_transcripts.id,
                          channel_type: Communication::ZoomConstants::ZOOM_CHANNEL_TYPE,
                          created_at: Time.current,
                          updated_at: Time.current
        )
      allow(Communication::CommunicationChannel).to receive(:find_by).and_return(@communication_channel_no_transcripts)
      params_hash = @request_params.merge!(@note_params_hash)
      post(:create_communication_note, params: params_hash)
      assert_response 400
    end

    it 'Test custom error in controller' do
      allow(controller).to receive(:create_note).and_return(false)
      allow(controller).to receive(:render_custom_errors)
      params_hash = @request_params.merge!(@note_params_hash)
      post(:create_communication_note, params: params_hash)
      assert_response 400
    end
  end
end
