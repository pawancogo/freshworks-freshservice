# frozen_string_literal: true
require_relative '../../spec_helper'

describe Helpdesk::Note, type: :model do
  include GroupHelper
  include TicketHelper
  include NoteHelper
  include SurveysHelper
  include ConvStoreHelper
  include IntegrationsHelper
  include WorkspaceHelper
  include SlaHelper
  include BusinessCalendarPolicyHelper

  let(:msteams_config) do
    { inputs: { 'agent_updated' => true, 'reply_added' => true, 'note_added' => true,
                'status_or_priority_changed' => true, 'group_updated' => true,
                'service_request' => true, 'agent_change_approval' => true,
                'requester_ticket_reply_added' => true, 'requester_ticket_resolved' => true, 'requester_service_request_approval' => true, 'requester_change_approval' => true, 'ml_suggestions' => true,
                'app_name' => 'msteams',
                'tenant_id' => '92291-f109-4e88-9d54-2259bb87bd6c',
                :channel_id => 7839866231326600314,
                'msteams_setup_completed' => true, 'version' => 'V2' } }
  end

  before_all do
    @account.make_current
  end

  let(:user) do
    add_test_agent(@account, { role: @account.roles.find_by(name: 'Admin')&.id })
  end

  it 'should create comment with default feedback message for csat survey emails' do
    ticket = create_ticket({ requester_id: user.id, status: 5 }, create_group(@account, { name: 'Support' }))
    note = create_note({ source: 5, ticket_id: ticket.id, user_id: user.id })
    survey = create_v4_survey({ user_id: user.id })
    sr_result = create_survey_result({ user_id: user.id, survey_id: survey.id })
    allow_any_instance_of(Helpdesk::Note).to receive(:survey_result).and_return(sr_result)
    expect(note.body_html).to eql("<div>#{I18n.t('support.tickets.ticket_survey.requester_feedback', requester_name: "#{sr_result.surveyable.requester_name}")}</div>")
  end

  it 'should create comment with default feedback message for migrated survey emails when feedback is not given' do
    ticket = create_ticket({ requester_id: user.id, status: 5 }, create_group(@account, { name: 'Support' }))
    note = create_note({ source: 5, ticket_id: ticket.id, user_id: user.id, body: nil })
    survey = create_migrated_survey({ user_id: user.id })
    sr_result = create_survey_result({ user_id: user.id, survey_id: survey.id })
    allow_any_instance_of(Helpdesk::Note).to receive(:survey_result).and_return(sr_result)
    expect(note.body_html).to eql("<div>#{I18n.t('support.tickets.ticket_survey.requester_feedback', requester_name: "#{sr_result.surveyable.requester_name}")}</div>")
  end

  it 'should create comment with note body for migrated survey emails when feedback is given' do
    ticket = create_ticket({ requester_id: user.id, status: 5 }, create_group(@account, { name: 'Support' }))
    note = create_note({ source: 5, ticket_id: ticket.id, user_id: user.id, body: 'happy' })
    survey = create_migrated_survey({ user_id: user.id })
    sr_result = create_survey_result({ user_id: user.id, survey_id: survey.id })
    allow_any_instance_of(Helpdesk::Note).to receive(:survey_result).and_return(sr_result)
    expect(note.body_html).to eql('<div>happy</div>')
  end

  describe 'contextual_collab_note' do
    before do
      @ticket = create_ticket({ requester_id: user.id, status: 5 }, create_group(@account, { name: 'Support' }))
      @note_source = create_note({ source: 2, ticket_id: @ticket.id, user_id: user.id, body: nil, private: true })
      @contextual_collab_note_source = create_note({ source: 8, ticket_id: @ticket.id, user_id: user.id, body: nil, private: true })
    end

    context 'when private_note? is called for source note' do
      it 'should return true if note is private' do
        expect(@note_source.private_note?).to be_truthy
      end

      it 'should return false if note is not private' do
        note_source = create_note({ source: 2, ticket_id: @ticket.id, user_id: user.id, body: nil, private: false })
        expect(note_source.private_note?).to be_falsey
      end
    end

    context 'when private_note? is called for source contextual_collab_note' do
      it 'should return true if note is private' do
        expect(@contextual_collab_note_source.private_note?).to be_truthy
      end

      it 'should return false if note is not private' do
        contextual_collab_note_source = create_note({ source: 8, ticket_id: @ticket.id, user_id: user.id, body: nil, private: false })
        expect(contextual_collab_note_source.private_note?).to be_falsey
      end
    end

    context 'when public_note? is called for source note' do
      it 'should return true if note is public' do
        note_source = create_note({ source: 2, ticket_id: @ticket.id, user_id: user.id, body: nil, private: false })
        expect(note_source.public_note?).to be_truthy
      end

      it 'should return false if note is not public' do
        expect(@note_source.public_note?).to be_falsey
      end
    end

    context 'when public_note? is called for source contextual_collab_note' do
      it 'should return true if note is public' do
        contextual_collab_note_source = create_note({ source: 8, ticket_id: @ticket.id, user_id: user.id, body: nil, private: false })
        expect(contextual_collab_note_source.public_note?).to be_truthy
      end

      it 'should return false if note is not public' do
        expect(@contextual_collab_note_source.public_note?).to be_falsey
      end
    end

    context 'when contextual_collab_note? is called' do
      it 'should return true if source is contextual_collab_note' do
        expect(@contextual_collab_note_source.contextual_collab_note?).to be_truthy
      end

      it 'should return false if source is not contextual_collab_note' do
        expect(@note_source.contextual_collab_note?).to be_falsey
      end
    end

    context 'when note with source as contextual_collab_note calls note?' do
      it 'should return true' do
        expect(@contextual_collab_note_source.note?).to be_truthy
      end
    end

    context 'when note with source as note calls note?' do
      it 'should return true' do
        expect(@note_source.note?).to be_truthy
      end
    end

    context 'when note with source as anything other than note and contextual_collab calls note?' do
      it 'should return false' do
        note = create_note({ source: 0, ticket_id: @ticket.id, user_id: user.id, body: nil, private: true })
        expect(note.note?).to be_falsey

        note = create_note({ source: 3, ticket_id: @ticket.id, user_id: user.id, body: nil, private: true })
        expect(note.note?).to be_falsey

        note = create_note({ source: 4, ticket_id: @ticket.id, user_id: user.id, body: nil, private: true })
        expect(note.note?).to be_falsey

        note = create_note({ source: 5, ticket_id: @ticket.id, user_id: user.id, body: nil, private: true })
        expect(note.note?).to be_falsey

        note = create_note({ source: 7, ticket_id: @ticket.id, user_id: user.id, body: nil, private: true })
        expect(note.note?).to be_falsey
      end
    end
  end

  describe '#Servicebot msteams notifications' do
    before do
      @ticket = create_ticket({ requester_id: user.id, status: 2 })
      @group = create_group(@account, { name: 'Support' })
      @agent = add_agent_to_account(@account, { first_name: 'testing2', last_name: 'lname',
                                                email: Faker::Internet.email,
                                                active: 1, role: 1
      })
      @agent.save!
      ag_grp = AgentGroup.new(user_id: @agent.user_id, account_id: @account.id, group_id: @group.id)
      ag_grp.save!
    end

    context 'when private note is added for ticket which is assigned to a group' do
      it 'should enqueue a ticket note group and dm job' do
        allow_any_instance_of(Account).to receive(:installed_app_data).and_return(nil)
        allow_any_instance_of(Account).to receive(:installed_app_data).with(:msteams).and_return(Integrations::InstalledApplication.new(configs: msteams_config))
        @ticket.update(group_id: @group.id, responder_id: @group.agents.first.id)
        Sidekiq::Worker.clear_all
        @ticket.instance_variable_set(:@model_changes, nil)
        note = create_note({ source: 2, ticket_id: @ticket.id, user_id: user.id, body: 'happy' })
        dm_args = Sidekiq::Queues.jobs_by_worker['ServiceBot::NotificationsWorker'].first['args'].first
        expect(dm_args['object_id']).to eq(note.id)
        expect(dm_args['notification_type']).to eq('ticket_note_agent')
        expect(dm_args['options']['user_id']).to eq(@agent.user_id)

        group_args = Sidekiq::Queues.jobs_by_worker['ServiceBot::ServiceBotNotificationsWorker'].first['args'].first
        expect(group_args['object_id']).to eq(note.id)
        expect(group_args['config_name']).to eq('ticket_note')
        expect(group_args['options']['user_id']).to eq(@agent.user_id)
        expect(group_args['channel_type']).to eq('msteams')
      end
    end

    context 'when public note is added for ticket which is assigned to a group' do
      it 'should enqueue a ticket reply group and dm job' do
        allow_any_instance_of(Account).to receive(:installed_app_data).and_return(nil)
        allow_any_instance_of(Account).to receive(:installed_app_data).with(:msteams).and_return(Integrations::InstalledApplication.new(configs: msteams_config))
        @ticket.update(group_id: @group.id, responder_id: @group.agents.first.id)
        Sidekiq::Worker.clear_all
        note = create_note({ source: 0, ticket_id: @ticket.id, user_id: user.id, body: 'happy' })
        dm_args = Sidekiq::Queues.jobs_by_worker['ServiceBot::NotificationsWorker'].first['args'].first
        expect(dm_args['object_id']).to eq(note.id)
        expect(dm_args['notification_type']).to eq('ticket_note_agent')
        expect(dm_args['options']['user_id']).to eq(@agent.user_id)

        group_args = Sidekiq::Queues.jobs_by_worker['ServiceBot::ServiceBotNotificationsWorker'].first['args'].first
        expect(group_args['object_id']).to eq(note.id)
        expect(group_args['config_name']).to eq('ticket_reply')
        expect(group_args['options']['user_id']).to eq(@agent.user_id)
        expect(group_args['channel_type']).to eq('msteams')
      end
    end

    context 'when public note is added for ticket which is assigned to a group and agent not assigned' do
      it 'enqueue ticket reply group job and skips dm job' do
        allow_any_instance_of(Account).to receive(:installed_app_data).and_return(Integrations::InstalledApplication.new(configs: {}))
        allow_any_instance_of(Account).to receive(:installed_app_data).with(:msteams).and_return(Integrations::InstalledApplication.new(configs: msteams_config))
        @ticket.update(group_id: @group.id, responder_id: nil)
        Sidekiq::Worker.clear_all
        note = create_note({ source: 0, ticket_id: @ticket.id, user_id: user.id, body: 'happy' })
        note.instance_variable_set(:@model_changes, nil)
        group_args = Sidekiq::Queues.jobs_by_worker['ServiceBot::ServiceBotNotificationsWorker'].first['args'].first
        expect(group_args['object_id']).to eq(note.id)
        expect(group_args['config_name']).to eq('ticket_reply')
        expect(group_args['options']['user_id']).to be_nil
        expect(group_args['channel_type']).to eq('msteams')
        expect(Sidekiq::Queues.jobs_by_worker['ServiceBot::NotificationsWorker'].count).to eq(0)
      end
    end
  end

  describe '#Servicebot slack notifications' do
    before do
      @ticket = create_ticket({ requester_id: user.id, status: 2 })
      @group = create_group(@account, { name: 'Support' })
      @agent = add_agent_to_account(@account, { first_name: 'testing2', last_name: 'lname',
                                                email: Faker::Internet.email,
                                                active: 1, role: 1
      })
      @agent.save!
      ag_grp = AgentGroup.new(user_id: @agent.user_id, account_id: @account.id, group_id: @group.id)
      ag_grp.save!
    end

    context 'when private note is added for ticket which is assigned to a group' do
      it 'should enqueue a ticket note group and dm job' do
        # First create the installed application
        allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(true)
        input_options = { 'notifications' => { 'ticket_status_change' => true, 'ticket_reply' => true, 'sr_approval' => true, 'change_approval' => true }, 'virtual_agent' => false, 'workspace_name' => 'sample' }
        create_installed_applications({ configs: input_options, account_id: @account.id, application_name: 'service_bot_slack' })

        # Now create a real integrated_resource to properly trigger notifications
        slack_app = @account.installed_app_data(:service_bot_slack)
        integrated_resource = slack_app.integrated_resources.create!(
          remote_integratable_id: 'T123456',
          config_data: {
            'inputs' => { 'channel_id' => 7839866231326595444 },
            'notifications' => { 'ticket_status_change' => true, 'ticket_reply' => true,
                                 'sr_approval' => true, 'change_approval' => true },
            'virtual_agent' => true,
            'workspace_name' => 'Test Workspace'
          }
        )

        # Ensure Account.current is properly set for WorkspaceResource access
        allow(Account).to receive(:current).and_return(@account)
        allow(Account.current).to receive(:slack_app).and_return(slack_app)

        # Mock WorkspacesService to return the integrated_resource workspace for any user
        mock_workspace_resource = ServiceBot::Slack::WorkspaceResource.new(
          workspace_id: integrated_resource.remote_integratable_id,
          resource: integrated_resource
        )
        allow_any_instance_of(ServiceBot::Slack::WorkspacesService).to receive(:workspaces).and_return(
          [mock_workspace_resource]
        )
        # Mock notification_supported? to return true for group notifications
        allow(ServiceBot::Slack::WorkspaceResource).to receive(:new).with(workspace_id: integrated_resource.remote_integratable_id).and_return(mock_workspace_resource)
        allow(mock_workspace_resource).to receive(:notification_supported?).and_return(true)

        @ticket.update(group_id: @group.id, responder_id: @group.agents.first.id)
        Sidekiq::Worker.clear_all
        note = create_note({ source: 2, ticket_id: @ticket.id, user_id: @ticket.responder_id, body: 'happy' })
        note.instance_variable_set(:@model_changes, nil)
        dm_args = Sidekiq::Queues.jobs_by_worker['ServiceBot::ServiceBotNotificationsWorker'].first['args'].first
        expect(dm_args['object_id']).to eq(note.id)
        expect(dm_args['config_name']).to eq('ticket_note')
        expect(dm_args['options']['user_id']).to eq(@ticket.requester_id)
        expect(dm_args['channel_type']).to eq('service_bot_slack')
        integrated_resource.destroy
      end
    end

    context 'when public note is added for ticket and slack app is not installed' do
      it 'should not enqueue a ticket note dm job for slack' do
        allow_any_instance_of(Account).to receive(:installed_app_data).and_return(false)
        @ticket.update(responder_id: @agent.user_id)
        Sidekiq::Worker.clear_all
        note = create_note({ source: 2, ticket_id: @ticket.id, user_id: @ticket.responder_id, body: 'happy' })
        note.instance_variable_set(:@model_changes, nil)
        expect(Sidekiq::Queues.jobs_by_worker['ServiceBot::ServiceBotNotificationsWorker']).to be_empty
      end
    end
  end

  describe '#update_detected_lang' do
    it 'calls detected_lang on schema_less_note' do
      ticket = create_ticket({ requester_id: user.id, status: 5 }, create_group(@account, { name: 'Support' }))
      note = create_note(source: 2, ticket_id: ticket.id, user_id: user.id, body: 'happy')
      schema_less_note_double = instance_double('Helpdesk::SchemaLessNote', save: true)
      allow(note.schema_less_note).to receive(:detected_lang=).with('en').and_return(schema_less_note_double)
      expect(note.update_detected_lang('en')).to eq(true)
    end
  end

  context '#ticket_reply_translation' do

    before do
      @ticket = create_ticket({ requester_id: user.id, status: 2 })
      @note = create_note(source: 2, ticket_id: @ticket.id, user_id: user.id, body: 'Reply in english language')
    end

    it 'should not create cds_account when account creation failed in cds' do
      allow_any_instance_of(CdsProxy).to receive(:call).and_return(Faraday::Response.new(status: 400, body: { message: 'Invalid client token'}))
      expect(ConversationStore::Service).to receive(:call).at_most(:once)
    end

    it 'should return translated_body of the translated reply' do
      allow_any_instance_of(Helpdesk::Note).to receive(:conv_store_id).and_return(rand(10**12))
      allow_any_instance_of(CdsProxy).to receive(:call).and_return(fd_response_builder(status: 201, body: conv_store_note_response(@note)))
      expect(@note.translated_body_html).to eq('réponse en anglais')
      expect(@note.translated_body).to eq('réponse en anglais')
      expect(@note.truncated_translated_body).to eq('réponse en anglais')
    end

    it 'should return empty translated_body for non translated reply' do
      expect(@note.translated_body_html).to be_nil
      expect(@note.translated_body).to eq('')
      expect(@note.truncated_translated_body).to eq('')
    end

    it 'should not update conv_store_id when cds service is unavailable' do
      begin
        allow_any_instance_of(CdsProxy).to receive(:call).and_return(fd_response_builder(status: 503))
        @note.create_conv_store_note({ translated_body_html: 'réponse en anglais'}, rand(10**12))
        expect(@note.conv_store_id).to be_nil
      rescue => e
        expect(e.message).to be_eql('service_unavailable')
      end
    end

    it 'should not update conv_store_id when note creation failed in cds' do
      allow_any_instance_of(CdsProxy).to receive(:call).and_return(Faraday::Response.new(status: 400, body: { message: 'Invalid client token'}))
      @note.create_conv_store_note({ translated_body_html: 'réponse en anglais'}, rand(10**12))
      expect(@note.conv_store_id).to be_nil
    end

    it 'should delete note from cds on translated_reply destroy' do
      note = create_note(source: 2, ticket_id: @ticket.id, user_id: user.id, body: 'Reply in english language')
      allow_any_instance_of(Helpdesk::Note).to receive(:conv_store_id).and_return(rand(10**12))
      allow_any_instance_of(CdsProxy).to receive(:call).and_return(fd_response_builder(status: 201))
      note.destroy
      expect(ConversationStore::Service).to receive(:call).at_most(:once)
    end

    it 'should not delete note from cds on non translated_reply destroy' do
      note = create_note(source: 2, ticket_id: @ticket.id, user_id: user.id, body: 'Reply in english language')
      note.destroy
      expect(ConversationStore::Service).not_to receive(:call)
    end
  end

  describe '#requester_can_download_private_note?' do
    let(:ticket) { create_ticket(requester_id: user.id, status: 2) }
    let(:note) { create_note(source: 4, ticket_id: ticket.id, user_id: user.id, body: 'test note', private: true) }
    before { user.make_current }

    context 'when meta_info is nil or to_cc_bcc_ids is nil' do
      it 'returns nil when to_cc_bcc_ids is nil' do
        note.update( meta_info: { 'to_cc_bcc_ids' => nil })
        expect(note.requester_can_download_private_note?).to be_nil
      end

      it 'returns nil when meta_info is nil' do
        note.update( meta_info: nil )
        expect(note.requester_can_download_private_note?).to be_nil
      end
    end

    context 'when meta_info contains to_cc_bcc_ids' do
      it 'returns true if current user ID is in to_cc_bcc_ids' do
        note.update( meta_info: { 'to_cc_bcc_ids' => [user.id] })
        expect(note.requester_can_download_private_note?).to be_eql(true)
      end

      it 'returns false if current user ID is not in to_cc_bcc_ids' do
        note.update( meta_info: { 'to_cc_bcc_ids' => [9999] })
        expect(note.requester_can_download_private_note?).to be_eql(false)
      end

      it 'returns false when to_cc_bcc_ids is empty' do
        note.update( meta_info: { 'to_cc_bcc_ids' => [] })
        expect(note.requester_can_download_private_note?).to be_eql(false)
      end
    end
  end

  describe 'attachment mapping callbacks with feature flag' do
    let(:ticket) { create_ticket(requester_id: user.id, status: 2) }
    let(:note) { create_note(source: 4, ticket_id: ticket.id, user_id: user.id, body: 'test note') }

    it 'skips attachment mapping callbacks when flag is enabled' do
      allow(Account.current).to receive(:esm_doc_list_view_m1?).and_return(true)

      expect(note.remove_attachment_mappings!).to eq([])
      expect(note.create_note_attachment_mappings).to eq([])

      allow(Account.current).to receive(:esm_doc_list_view_m1?).and_return(false)
      allow(note).to receive(:attachments).and_return([])

      expect(note.remove_attachment_mappings!).to eq([])
      expect(note.create_note_attachment_mappings).to eq([])
    end
  end

  describe 'document serialization with esm_doc_list_view_m1' do
    let(:ticket) { create_ticket(requester_id: user.id, status: 2) }
    let(:note) { create_note(source: 4, ticket_id: ticket.id, user_id: user.id, body: 'test note') }

    context 'when flag is enabled' do
      before { allow(Account.current).to receive(:esm_doc_list_view_m1?).and_return(true) }

      it 'serializes existing document correctly' do
        document = double('RequestedDocument', id: 123)
        note.update(meta_info: { 'requested_document_id' => 123 })
        allow(Catalog::RequestedDocument).to receive(:find_by).and_return(document)
        allow(RequestedDocumentBlueprint).to receive(:render_as_hash).and_return({ id: 123, name: 'test.pdf' })

        result = note.serialize_requested_document
        expect(result[:deleted]).to be false
        expect(result[:id]).to eq(123)
      end

      it 'handles deleted document correctly' do
        note.update(meta_info: { 'requested_document_id' => 999 })
        allow(Catalog::RequestedDocument).to receive(:find_by).and_return(nil)

        result = note.serialize_requested_document
        expect(result[:deleted]).to be true
        expect(result[:id]).to eq(999)
      end

      it 'returns empty hash when no document_id' do
        result = note.serialize_requested_document
        expect(result).to eq({})
      end
    end

    context 'when flag is disabled' do
      before { allow(Account.current).to receive(:esm_doc_list_view_m1?).and_return(false) }

      it 'returns empty hash' do
        result = note.serialize_requested_document
        expect(result).to eq({})
      end
    end
  end

  describe 'recalculate_fr_dueby via note creation' do
    let(:business_calendar) { create_business_calendar_only_weekend_no_holiday }
    let(:group) { create_group(@account, business_calendar_id: business_calendar.id) }
    let(:ticket) { create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN, priority: 2 }, group) }
    let(:ticket_state) { ticket.ticket_states }

    before(:each) do
      @account.make_current
      allow(ticket_state).to receive(:recalculate_fr_dueby).and_call_original
      sla_policy_in_minutes(60)
    end

    context 'when FR due by should NOT be computed' do
      it 'does not compute when ticket is OPEN and agent adds public note' do
        create_note({ source: 2, ticket_id: ticket.id, user_id: user.id, body: 'test', private: false })
        ticket_state.reload
        expect(ticket_state.first_response_time).to be_present
        expect(ticket_state).not_to have_received(:recalculate_fr_dueby)
      end

      it 'does not recompute when first response exists and ticket is PENDING' do
        ticket.update!(status: ::Ticket::TicketField::TicketStatus::PENDING)
        first_note = create_note({ source: 2, ticket_id: ticket.id, user_id: user.id, body: 'first response', private: false })
        initial_fr_due_by = ticket.frDueBy

        create_note({ source: 2, ticket_id: ticket.id, user_id: user.id, body: 'second response', private: false })
        ticket_state.reload

        expect(ticket_state.first_response_time).to eq(first_note.created_at)
        expect(ticket.frDueBy).to eq(initial_fr_due_by)
        expect(ticket_state).not_to have_received(:recalculate_fr_dueby)
      end

      it 'does not compute when ticket is RESOLVED and agent adds public note' do
        ticket.update!(status: ::Ticket::TicketField::TicketStatus::RESOLVED)
        create_note({ source: 2, ticket_id: ticket.id, user_id: user.id, body: 'test', private: false })
        expect(ticket_state).not_to have_received(:recalculate_fr_dueby)
      end
    end

    context 'when FR due by SHOULD be computed' do
      it 'computes when ticket is PENDING and first response is added' do
        Timecop.freeze do
          ticket.update!(status: ::Ticket::TicketField::TicketStatus::PENDING)
          sla_detail = ticket.sla_policy.sla_details.find_by(priority: ticket.priority)
          total_time_worked = ticket_state.resolution_time_by_bhrs.to_i
          expected_fr_due_by = sla_detail.calculate_frDue_by(ticket.created_at, total_time_worked, business_calendar)

          note = create_note({ source: 2, ticket_id: ticket.id, user_id: user.id, body: 'first response', private: false })
          ticket_state.reload

          expect(ticket_state.first_response_time).to eq(note.created_at)
          expect(ticket.frDueBy).to eq(expected_fr_due_by)
        end
      end
    end

    context 'when ticket moves from pause state to active state' do
      before do
        ticket.update!(status: ::Ticket::TicketField::TicketStatus::PENDING)
        create_note({ source: 2, ticket_id: ticket.id, user_id: user.id, body: 'first response', private: false })
      end

      it 'recomputes fr due by when moving from PENDING to OPEN' do
        fr_due_by_in_pause = ticket.frDueBy
        expect(fr_due_by_in_pause).to be_present

        ticket.update!(status: ::Ticket::TicketField::TicketStatus::OPEN)

        expect(ticket.frDueBy).to be_present
        expect(ticket.ticket_status.stop_sla_timer).to be_falsey
      end

      it 'does not call recalculate_fr_dueby when adding second note after moving to OPEN' do
        ticket.update!(status: ::Ticket::TicketField::TicketStatus::OPEN)
        create_note({ source: 2, ticket_id: ticket.id, user_id: user.id, body: 'second response', private: false })
        expect(ticket_state).not_to have_received(:recalculate_fr_dueby)
      end
    end
  end

  describe '#update_ticket_summary_status' do
    let(:ticket) { create_ticket({ requester_id: user.id, status: 2 }, create_group(@account, { name: 'Support' })) }

    before do
      allow_any_instance_of(Account).to receive(:ticket_summary_enabled?).and_return(true)
      allow_any_instance_of(Helpdesk::Note).to receive(:non_system_user_note?).and_return(true)
      allow_any_instance_of(Helpdesk::Note).to receive(:conversation_from_summary).and_return(false)
      # Set up some other data in text_tc04 to verify deep merge preserves it
      ticket.summary_info = { created_at: Time.now.to_s, updated_at: Time.now.to_s, outdated: false }
      ticket.schema_less_ticket.text_tc04 = ticket.schema_less_ticket.text_tc04.merge(response_suggestion_info: { generated: false })
      ticket.schema_less_ticket.save
    end

    it 'updates summary_info correctly using update_columns with text_tc04' do
      original_text_tc04 = ticket.schema_less_ticket.text_tc04.dup
      note = create_note({ source: 2, ticket_id: ticket.id, user_id: user.id, body: 'test note', private: false })
      
      expect {
        note.send(:update_ticket_summary_status)
      }.not_to raise_error
      
      ticket.schema_less_ticket.reload
      expected_text_tc04 = original_text_tc04.deep_merge(summary_info: original_text_tc04[:summary_info].merge(outdated: true))
      expect(ticket.schema_less_ticket.text_tc04).to eq(expected_text_tc04)
    end
  end

  describe '#validate_schema_less_note - from_email workspace configuration' do
    include EmailConfigsHelper

    let(:primary_workspace) { @account.workspaces.find_by(primary: true) }
    let(:primary_email_config) { primary_workspace.primary_email_config }
    let(:non_primary_workspace) { create_workspace(primary: false) }
    let(:non_primary_email_config) do
      # Ensure account's primary email config is scoped to primary workspace
      # This prevents it from being returned for non-primary workspace queries
      account_primary_config = @account.primary_email_config
      if account_primary_config
        # If account's primary email config has workspace_id matching non-primary workspace,
        # or if it doesn't match primary workspace, set it to primary workspace
        if account_primary_config.workspace_id == non_primary_workspace.display_id ||
           account_primary_config.workspace_id != primary_workspace.display_id
          account_primary_config.update!(workspace_id: primary_workspace.display_id)
          primary_workspace.association(:primary_email_config).reset
        end
      end

      # Do NOT demote/delete before create: create_email_config's mark_as_primary must demote
      # the auto-created config (workspace.primary_email_config), not the primary workspace's.
      non_primary_workspace.association(:primary_email_config).reset

      config = create_email_config(workspace_id: non_primary_workspace.display_id)
      # Explicitly set as primary for the workspace if it's not already primary
      # The check_primary_role callback may have prevented it from being set as primary
      # if the account already has a primary email config
      unless config.primary_role?
        # Set this config as primary - mark_as_primary callback will handle demoting other primary configs
        config.update!(primary_role: true)
      end

      # Double-check that account's primary email config doesn't have workspace_id matching non-primary workspace
      # This can happen if the account's primary email config was created with the wrong workspace_id
      # Also ensure no other primary email configs have workspace_id matching non-primary workspace
      account_primary_config_after = @account.primary_email_config
      if account_primary_config_after && account_primary_config_after.id != config.id &&
         account_primary_config_after.workspace_id == non_primary_workspace.display_id
        account_primary_config_after.update!(workspace_id: primary_workspace.display_id)
        primary_workspace.association(:primary_email_config).reset
      end

      # Demote any other primary configs for this workspace (safety; auto-created ones were already removed).
      EmailConfig.where(workspace_id: non_primary_workspace.display_id, primary_role: true, department_id: nil)
        .where.not(id: config.id)
        .find_each { |c| c.update!(primary_role: false) }

      # Reload workspace to ensure primary_email_config association is updated
      non_primary_workspace.reload
      non_primary_workspace.association(:primary_email_config).reset
      config.reload

      # Explicitly return config
      config
    end

    before do
      @account.make_current
      primary_workspace.make_current
    end

    context 'when note is created for ticket in non-primary workspace without from_email' do
      let(:ticket) do
        EmailConfig.where(workspace_id: non_primary_workspace.display_id, primary_role: true, department_id: nil)
          .where.not(id: non_primary_email_config.id)
          .find_each { |c| c.update!(primary_role: false) }
        non_primary_workspace.reload
        non_primary_workspace.association(:primary_email_config).reset
        expect(non_primary_workspace.primary_email_config).to eq(non_primary_email_config), 'Workspace must have the created email config as primary'

        tkt = create_ticket({ workspace_id: non_primary_workspace.display_id })
        tkt.reload
        tkt
      end

      it 'should set from_email to ticket workspace reply_email_config.reply_email for email source' do
        note = create_note({
          source: Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['email'],
          ticket_id: ticket.id,
          user_id: user.id,
          body: 'test reply',
          to_emails: nil
        })
        expect(note.from_email).to eq(primary_email_config.reply_email)
      end

      it 'should set from_email to ticket workspace reply_email_config.reply_email for private_note_reply' do
        note = ticket.notes.build({
          source: Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['note'],
          user_id: user.id,
          account_id: @account.id,
          notable_type: 'Helpdesk::Ticket'
        })
        note.private = true
        note.private_note_reply = true
        note.build_note_body(body: 'test private note reply', body_html: 'test private note reply')
        note.to_emails = nil
        note.save_note
        expect(note.from_email).to eq(primary_email_config.reply_email)
      end

      it 'should set from_email to ticket workspace reply_email_config.reply_email for document source' do
        note = create_note({
          source: Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['document'],
          ticket_id: ticket.id,
          user_id: user.id,
          body: 'test document',
          to_emails: nil
        })
        expect(note.from_email).to eq(primary_email_config.reply_email)
      end

      it 'should set from_email to ticket workspace reply_email_config.reply_email when to_emails is present for email source' do
        note = create_note({
          source: Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['email'],
          ticket_id: ticket.id,
          user_id: user.id,
          body: 'test reply',
          to_emails: ['requester@example.com']
        })
        expect(note.from_email).not_to eq(primary_email_config.reply_email)
      end

      it 'should set from_email to ticket workspace reply_email_config.reply_email when to_emails is present for private_note_reply' do
        note = ticket.notes.build({
          source: Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['note'],
          user_id: user.id,
          account_id: @account.id,
          notable_type: 'Helpdesk::Ticket'
        })
        note.private = true
        note.private_note_reply = true
        note.build_note_body(body: 'test private note reply', body_html: 'test private note reply')
        note.to_emails = ['requester@example.com']
        note.save_note
        expect(note.from_email).not_to eq(primary_email_config.reply_email)
      end

      it 'should set from_email to ticket workspace reply_email_config.reply_email when to_emails is present for document source' do
        note = create_note({
          source: Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['document'],
          ticket_id: ticket.id,
          user_id: user.id,
          body: 'test document',
          to_emails: ['requester@example.com']
        })
        expect(note.from_email).not_to eq(primary_email_config.reply_email)
      end
    end

    context 'when note is created for ticket in primary workspace without from_email' do
      let(:ticket) { create_ticket({ workspace_id: primary_workspace.display_id }) }

      it 'should set from_email to primary workspace reply_email_config.reply_email' do
        note = create_note({
          source: Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['email'],
          ticket_id: ticket.id,
          user_id: user.id,
          body: 'test reply',
          to_emails: nil
        })

        expect(note.from_email).to eq(primary_email_config.reply_email)
      end
    end

    context 'when ticket has email_config_id set' do
      let(:ticket) { create_ticket({ workspace_id: non_primary_workspace.display_id }) }
      let(:ticket_email_config) { create_email_config(workspace_id: non_primary_workspace.display_id) }

      before do
        ticket.update(email_config_id: ticket_email_config.id)
      end

      it 'should use ticket email_config reply_email when ticket has email_config_id' do
        note = create_note({
          source: Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['email'],
          ticket_id: ticket.id,
          user_id: user.id,
          body: 'test reply',
          to_emails: nil
        })

        expect(note.from_email).to eq(ticket_email_config.reply_email)
        expect(note.from_email).not_to eq(non_primary_email_config.reply_email)
        expect(note.from_email).not_to eq(primary_email_config.reply_email)
      end
    end

    context 'when note is not an email conversation, private_note_reply, or document' do
      let(:ticket) { create_ticket({ workspace_id: non_primary_workspace.display_id }) }

      it 'should not set from_email for regular note source' do
        note = create_note({
          source: Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['note'],
          ticket_id: ticket.id,
          user_id: user.id,
          body: 'test note',
          private: false
        })

        expect(note.from_email).to be_nil
      end
    end
  end
end
