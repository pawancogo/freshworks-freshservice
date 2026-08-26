# frozen_string_literal: true
require_relative '../../spec_helper'

RSpec.describe Ticket::ConversationsController, type: :controller, v2_controller: true do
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
  include EmailConfigsHelper
  include ClientHelper

  before { setup }
  
  before_all do
    @ticket_agent = add_test_agent(@account, role: Role.find_by(name: 'IT Agent').id)
  end  

  def wrap_cname(params)
    { conversation: params }
  end
  
  let(:ticket) { create_ticket(ticket_params_hash) }

  def note
    Helpdesk::Note.where(source: Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['note'], deleted: false).first || create_note(user_id: @agent.id, ticket_id: ticket.id, source: 2)
  end

  def conversation_response(conversation_obj)
    res = ::Ticket::NoteBlueprint.render_as_hash(conversation_obj, view: :public_api_view, select_fields: [], root: :conversations)
    res.to_json
  end

  describe '#conditional_preload_options' do
    let(:controller_instance) { described_class.new }
    let(:conv_filter_validator) { double('ConversationFilterValidation', include_array: []) }

    before do
      allow(controller_instance).to receive(:private_api?).and_return(true)
      controller_instance.instance_variable_set(:@conv_filter_validator, conv_filter_validator)
    end

    it 'uses correct preload options based on feature flag' do
      allow(Account.current).to receive(:esm_doc_list_view_m1?).and_return(true)
      options = controller_instance.send(:conditional_preload_options)
      expect(options).to include({ requested_document: [:draft_attachments, :attachment, { requested_item: :item }] })

      allow(Account.current).to receive(:esm_doc_list_view_m1?).and_return(false)
      options = controller_instance.send(:conditional_preload_options)
      # When flag is off, requested_document preload is not added
      expect(options).not_to include(a_hash_including(requested_document: anything))
    end
  end

  def create_closure_rules
    @closure_rules = FactoryBot.build(:config,
      account_id: @account.id,
      config: {
        ticket: {
          incident: { closed: ['check_child_tickets_closed_or_resolved'], resolved: [] },
          service_request: { closed: [], resolved: [] }
        }
      },
      config_type: ::Config::TYPES[:closure_rules_ticket],
      created_at: Time.zone.now.to_f,
      updated_at: Time.zone.now.to_f)
    @closure_rules.save
  end

  def destroy_closure_rules
    @closure_rules.destroy if @closure_rules
  end

  def agent_email
    @agent.email
  end

  def create_note_params_hash
    body = Faker::Lorem.paragraph
    email = [agent_email, Account.current.users.technicians.first.email]
    params_hash = { body: body, notify_emails: email, private: true }
    params_hash
  end

  def reply_note_params_hash
    body = Faker::Lorem.paragraph
    email = [Faker::Internet.email, Faker::Internet.email]
    bcc_emails = [Faker::Internet.email, Faker::Internet.email]
    email_config = @account.email_configs.where(active: true).first || create_email_config
    params_hash = { body: body, cc_emails: email, bcc_emails: bcc_emails, from_email: email_config.reply_email }
    params_hash
  end

  def update_note_params_hash
    body = Faker::Lorem.paragraph
    params_hash = { body: body }
    params_hash
  end

  def quoted_text_message
    '<div class="freshdesk_quote"><blockquote class="freshdesk_quote"><div>Test</div></blockquote></div>'
  end

  context 'Ticket Conversations private API' do
    before(:example) do
      login_as(@ticket_agent)
    end

    it 'Test note create' do
      stub_private_api
      set_authorization_nil
      params_hash = create_note_params_hash
      post :create, construct_params({ id: ticket.display_id }, params_hash)
      assert_response 201
      stub_public_api
    end

    it 'Test note create with no permission' do
      stub_private_api
      set_authorization_nil
      params_hash = create_note_params_hash
      allow_any_instance_of(Ticket::ConversationsController).to receive(:verify_ticket_permission).and_return(false)
      post :create, construct_params({ id: ticket.display_id }, params_hash)
      assert_response 403
      stub_public_api
    end

    it 'Test note create error' do
      stub_private_api
      set_authorization_nil
      params_hash = create_note_params_hash
      allow_any_instance_of(ConversationDelegator).to(receive(:valid?).and_return(false))
      post :create, construct_params({ id: ticket.display_id }, params_hash)
      assert_response 500
      stub_public_api
    end

    it 'Test note create channel as ms_team' do
      stub_private_api
      set_authorization_nil
      params_hash = create_note_params_hash.merge({ channel: 'msteams' })
      @controller.instance_variable_set(:@channel_param, 'msteams')
      post :create, construct_params({ id: ticket.display_id }, params_hash)
      assert_response 201
      stub_public_api
    end

    it 'Test ticket reply for send_and_set_status_closed' do
      stub_private_api
      set_authorization_nil
      params_hash = create_note_params_hash.merge({helpdesk_ticket: { status: 5 }})
      allow_any_instance_of(Helpdesk::Ticket).to receive(:update_ticket_attributes).and_return(false)
      post :create, construct_params({ id: ticket.display_id }, params_hash)
      assert_response 500
      stub_public_api
    end

    it 'Test ticket reply for send_and_set_status_closed without ticket attributes sanitization ' do
      stub_private_api
      set_authorization_nil
      params_hash = create_note_params_hash.merge({helpdesk_ticket: { status: 5 }})
      allow_any_instance_of(Helpdesk::Ticket).to(receive(:archive_ticket?).and_return(true))
      allow_any_instance_of(ActionController::Parameters).to receive(:key?).and_return(false)
      post :create, construct_params({ id: ticket.display_id }, params_hash)
      assert_response 400
      stub_public_api
    end

    it 'Test ticket reply without ticket' do
      stub_private_api
      set_authorization_nil
      params_hash = reply_note_params_hash
      post :reply, construct_params({ id: 121 }, params_hash)
      assert_response 404
      stub_public_api
    end

    it 'Test ticket reply with sanitizing params' do
      stub_private_api
      set_authorization_nil
      params_hash = reply_note_params_hash.merge(private_note_reply: true)
      post :reply, construct_params({ id: ticket.display_id }, params_hash)
      assert_response 201
      stub_public_api
    end

    it 'Test ticket conversation' do
      stub_private_api
      set_authorization_nil
      params_hash = reply_note_params_hash
      post :reply, construct_params({ id: ticket.display_id }, params_hash)
      assert_response 201
      stub_public_api
    end

    it 'Get Reply draft ticket' do
      stub_private_api
      set_authorization_nil
      params_hash = reply_note_params_hash
      get :get_reply_draft, construct_params({ id: ticket.display_id }, params_hash)
      assert_response 200
      stub_public_api
    end

    it 'Save Reply draft ticket' do
      stub_private_api
      set_authorization_nil
      params_hash = reply_note_params_hash
      post :save_reply_draft, construct_params({ id: ticket.display_id }, params_hash)
      assert_response 204
      stub_public_api
    end

    it 'Retry Exception while Reply draft ticket' do
      stub_private_api
      set_authorization_nil
      allow_any_instance_of(Ticket::ConversationsController).to receive(:set_tickets_redis_key).and_raise(StandardError.new('Instance method error'))
      params_hash = reply_note_params_hash
      post :save_reply_draft, construct_params({ id: ticket.display_id }, params_hash)
      assert_response 204
      stub_public_api
    end

    it 'Test ticket conversation with quoted text validation failed' do
      stub_private_api
      set_authorization_nil
      params_hash = reply_note_params_hash.merge({ full_text: 1 })
      post :reply, construct_params({ id: ticket.display_id }, params_hash)
      assert_response 400
      stub_public_api
    end

    it 'Test ticket conversation with quoted text' do
      stub_private_api
      set_authorization_nil
      params_hash = reply_note_params_hash
      full_text = params_hash[:body] + Faker::Lorem.paragraph
      params_hash[:full_text] = full_text
      post :reply, construct_params({ id: ticket.display_id }, params_hash)
      assert_response 201
      assert_equal full_text, ticket.notes.last.full_text
      stub_public_api
    end

    it 'Test ticket conversation with double space (&nbsp;)' do
      stub_private_api
      set_authorization_nil
      params_hash = reply_note_params_hash
      params_hash[:body] = 'test &nbsp;body'
      params_hash[:full_text] = 'test &nbsp;body' + ' test &nbsp;full'
      post :reply, construct_params({ id: ticket.display_id }, params_hash)
      assert_response 201
      assert_equal ticket.notes.last.note_body.body, 'test  body'
      assert_equal ticket.notes.last.note_body.full_text, 'test  body test  full'
      stub_public_api
    end

    it 'Test ticket reply private with send_and_set' do
      stub_private_api
      set_authorization_nil
      params_hash = reply_note_params_hash.merge({helpdesk_ticket: { priority: 4 }})
      post :reply, construct_params({ id: ticket.display_id }, params_hash)
      assert_response 201
      stub_public_api
    end

    it 'Test ticket reply private with send_and_set with wlm attribute' do
      stub_private_api
      set_authorization_nil
      allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(true)
      params_hash = reply_note_params_hash.merge({helpdesk_ticket: { planned_effort: 4 }})
      post :reply, construct_params({ id: ticket.display_id }, params_hash)
      assert_response 201
      stub_public_api
    end

    it 'Test ticket reply private_note' do
      stub_private_api
      set_authorization_nil
      params_hash = reply_note_params_hash
      post :reply, construct_params({ id: ticket.display_id, private_note_reply: true }, params_hash)
      assert_response 201
      stub_public_api
    end

    it 'Test note forward' do
      stub_private_api
      set_authorization_nil
      params_hash = reply_note_params_hash
      post :forward, construct_params({ id: ticket.display_id, private_note_forward: true }, params_hash)
      assert_response 201
      stub_public_api
    end

    it 'Test note forward error while note creation' do
      stub_private_api
      set_authorization_nil
      allow_any_instance_of(Ticket::ConversationsController).to receive(:create_note).and_return(false)
      params_hash = reply_note_params_hash
      post :forward, construct_params({ id: ticket.display_id, private_note_forward: true }, params_hash)
      assert_response 500
      stub_public_api
    end

    it 'Test note forward with cc_emails' do
      stub_private_api
      set_authorization_nil
      article_count = Solution::Article.count
      parent_ticket = ticket
      parent_ticket.update(subject: 'More than 3 letters')
      params_hash = reply_note_params_hash.merge(cc_emails: [@account.kbase_email])
      post :forward, construct_params({ id: parent_ticket.display_id }, params_hash)
      assert_response 201
      assert (article_count + 1) == Solution::Article.count
      assert Solution::Article.last.title == parent_ticket.subject
      assert Solution::Article.last.description == Helpdesk::Note.last.body_html
      refute Helpdesk::Note.last.cc_emails.include?(@account.kbase_email)
      stub_public_api
    end

    it 'Test note reply with adding notes related to it' do
      stub_private_api
      set_authorization_nil
      ticket = create_related_ticket({}, true)
      current_job_count = Sidekiq::Queue.new('lightweight_high').size
      params_hash = reply_note_params_hash.merge({add_to_related: true})
      Sidekiq::Testing.disable! do
        stub_private_api
        post :reply, construct_params({ id: ticket.display_id }, params_hash)
        stub_public_api
      end
      assert_response 201
      now_job_count = Sidekiq::Queue.new('lightweight_high').size
      assert_equal 1, (now_job_count - current_job_count)
      stub_public_api
    end

    it 'Test note update with private_api' do
      stub_private_api
      set_authorization_nil
      params = update_note_params_hash
      n = note
      put :update, construct_params({ id: n.id }, params)
      assert_response 200
      stub_public_api
    end

    it 'Test note update with private_api if action is archived supported' do
      stub_private_api
      set_authorization_nil
      allow_any_instance_of(Ticket::ConversationsController).to(receive(:load_archive_supported_actions).and_return([:update]))
      allow_any_instance_of(Helpdesk::Ticket).to(receive(:archive_ticket?).and_return(true))
      params = update_note_params_hash
      n = note
      put :update, construct_params({ id: n.id }, params)
      assert_response 200
      stub_public_api
    end

    it 'Test note update with private_api if ticket is archived and action is not archive supported' do
      stub_private_api
      set_authorization_nil
      allow_any_instance_of(Ticket::ConversationsController).to(receive(:load_archive_supported_actions).and_return([:edit]))
      allow_any_instance_of(Helpdesk::Ticket).to(receive(:archive_ticket?).and_return(true))
      params = update_note_params_hash
      n = note
      put :update, construct_params({ id: n.id }, params)
      assert_response 403
      stub_public_api
    end

    it 'Test note_body_attributes' do
      stub_private_api
      set_authorization_nil
      params = update_note_params_hash
      n = note
      put :update, construct_params({ id: n.id, note_body_attributes: Faker::Lorem.paragraph }, params)
      assert_response 200
      stub_public_api
    end

    it 'Test ticket conversations via private api' do
      stub_private_api
      set_authorization_nil
      parent_ticket = ticket
      create_note(user_id: @agent.id, ticket_id: parent_ticket.id, source: 2)
      allow_any_instance_of(Account).to receive(:agent_ticket_sharing?).and_return(true)
      allow_any_instance_of(Ticket::ConversationsController).to receive(:shared_ticket_access?).and_return(true)
      allow_any_instance_of(Ticket::ConversationsController).to receive(:verify_ticket_permission).and_return(false)
      note = parent_ticket.notes.last
      # For quoted_text in response
      note.schema_less_note.update(quoted_text_flag: true)
      note.note_body.update(full_text_html: note.full_text_html + quoted_text_message)
      render_options = {
        render_blueprint: {
          blueprint_class: ::Ticket::NoteBlueprint,
          blueprint_options:{
            view: :api_index,
            select_fields: [],
            ticket_id: ticket.display_id,
            root: :conversations
          }
        }
      }
      @controller.instance_variable_set(:@render_options, render_options)
      get :ticket_conversations, controller_params(id: parent_ticket.display_id)
      assert_response 200
      stub_public_api
    end

    it 'Test ticket reply with send_and_set_status as closed' do
      stub_private_api
      set_authorization_nil
      ticket = create_related_ticket({}, true)
      Config.destroy_closure_rules_ticket!
      create_closure_rules
      params_hash = reply_note_params_hash.merge({helpdesk_ticket: { status: 5 }})
      post :reply, construct_params({ id: ticket.display_id }, params_hash)
      assert_response 400
      response_data = JSON.parse(response.body)['errors'][0]
      assert_equal 'Closure rules violated', response_data['message']
      assert_equal 'All child tickets should be Closed / Resolved', response_data['description']['check_child_tickets_closed_or_resolved']
      assert_equal 'violated_closure_rules', response_data['code']
      stub_public_api
    ensure
      destroy_closure_rules
    end

    it 'Test ticket reply with send_and_set_status as closed with ticket attachment should not raise error' do
      stub_private_api
      set_authorization_nil
      attachment = build_attachment
      attachment.attachable = @account
      attachment.shared_attachments.standalone.build(attachment: attachment)
      attachment.save
      params_hash = reply_note_params_hash.merge({helpdesk_ticket: { status: 5, attachments: [ attachment.id ] }})
      post :reply, construct_params({ id: ticket.display_id }, params_hash)
      assert_response 201
      stub_public_api
    end

    it 'Test ticket reply with with send_and_set_status as closed and ticket custom dependent field properties' do
      stub_private_api
      set_authorization_nil
      Account.current.clear_ticket_fields_from_cache
      primary_ws = Workspace.primary_workspace
      primary_ws.clear_ticket_fields_from_cache
      options = {}
      options[:field_choices] = [
        { 'label' => 'choice 1', 'position' => '0', 'nested_options' => [
          { 'label' => 'sub choice 1',
            'position' => '0',
            'nested_options' => [{ 'label' => 'item choice 1', 'position' => '0' }] },
          ]
        },
        { 'label' => 'choice 2', 'position' => '0', 'nested_options' => [
          { 'label' => 'sub choice 1',
            'position' => '0',
            'nested_options' => [{ 'label' => 'item choice 1', 'position' => '0' }]
          }
        ] }
      ]
      allow(::Ticket::TicketsValidationHelper).to receive(:custom_checkbox_names).and_return(nil)
      dependent_tkt_field = create_dependent_custom_field(%w(category_1 sub_category_1 item_category_1), options, primary_ws.id)
      custom_field_params = { 'category_1' => 'choice 1', 'sub_category_1' => 'sub choice 1', 'item_category_1' => 'item choice 1' }
      params_hash = reply_note_params_hash.merge({helpdesk_ticket: { status: 5, custom_fields: custom_field_params }})
      post :reply, construct_params({ id: ticket.display_id }, params_hash)
      tkt = account.tickets.find(ticket.id)
      assert_response 201
      expect(tkt.custom_field[dependent_tkt_field.name]).to eql(custom_field_params['category_1'])
      expect(tkt.custom_field[dependent_tkt_field.nested_fields.first.name]).to eql(custom_field_params['sub_category_1'])
      expect(tkt.custom_field[dependent_tkt_field.nested_fields.last.name]).to eql(custom_field_params['item_category_1'])
      stub_public_api
    ensure
      dependent_tkt_field.destroy!
    end

    it 'Fetch ticket conversations via private API' do
      stub_private_api
      set_authorization_nil
      parent_ticket = ticket
      create_note(user_id: @agent.id, ticket_id: parent_ticket.id, source: 2)
      note = parent_ticket.notes.last
      # For quoted_text in response
      note.schema_less_note.update(quoted_text_flag: true)
      note.note_body.update(full_text_html: note.full_text_html + quoted_text_message)
      get :ticket_conversations, controller_params(id: parent_ticket.display_id)
      assert_response 200
      stub_public_api
    end

    it 'Fetch ticket conversations with invalid include_params' do
      stub_private_api
      set_authorization_nil
      parent_ticket = ticket
      allow_any_instance_of(Account).to receive(:freshcaller_linked?).and_return(true)
      create_note(user_id: @agent.id, ticket_id: parent_ticket.id, source: 2)
      get :ticket_conversations, controller_params(id: parent_ticket.display_id, include: 'survey')
      assert_response 400
      stub_public_api
    end

    it 'Fetch ticket conversations with feedback as source' do
      stub_private_api
      parent_ticket = ticket
      create_note(user_id: @agent.id, ticket_id: parent_ticket.id, source: 5)
      get :ticket_conversations, controller_params(id: parent_ticket.display_id, include: 'feedback')
      assert_response 200
      assert JSON.parse(response.body)['conversations'].any? { |note| note['source'] == Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['feedback'] }
    end

    it 'Fetch ticket conversations with csat feedback as source with survey result' do
      stub_private_api
      note = create_note(user_id: @agent.id, ticket_id: ticket.id, source: Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['feedback'])
      survey_result = create_csat_survey_result(note.notable)
      survey_result.remark_note_id = note.id
      survey_result.save
      get :ticket_conversations, controller_params(id: ticket.display_id, include: 'feedback')
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(parsed_response['conversations'].first['survey_result'].keys).to eql(%w(id score))
    ensure
      stub_public_api
    end

    it 'Fetch ticket conversations with feedback as source with survey result' do
      stub_private_api
      submit_ticket_survey(ticket)
      get :ticket_conversations, controller_params(id: ticket.display_id, include: 'feedback')
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(parsed_response['conversations'].first['survey_result'].keys).to eql(%w(id score feedback_text rating))
    ensure
      stub_public_api
    end

    it 'Fetch ticket conversations with feedback as source without necessary privileges' do
      stub_private_api
      parent_ticket = ticket
      allow_any_instance_of(User).to(receive(:privilege?).and_return(true))
      allow_any_instance_of(User).to(receive(:privilege?).with(:csat_response_view, parent_ticket).and_return(false))
      create_note(user_id: @agent.id, ticket_id: parent_ticket.id, source: 5)
      get :ticket_conversations, controller_params(id: parent_ticket.display_id, include: 'feedback')
      assert_response 200
      refute JSON.parse(response.body)['conversations'].any? { |note| note['source'] == Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['feedback'] }
    end

    it 'Test ticket reply_document' do
      build_request_item
      Catalog::RequestedDocument.new({template_id: @document.id, user_id: User.first.id, note_id: nil, active: true, requested_item_id: @catalog_requested_item.id}).save(validate: false)
      @attachment = create_attachment('attachments', @doc_fixture_path)
      @attachment.update(attachable_id: Catalog::RequestedDocument.last.id, attachable_type: 'Catalog::RequestedDocument')
      stub_private_api
      set_authorization_nil
      params_hash = reply_note_params_hash
      post :reply_document, construct_params({ id: ticket.display_id }, params_hash.merge(requested_document_attributes: { requested_item_id: @catalog_requested_item.id, template_id: @document.id }))
      assert_response 200
      stub_public_api
    end

    it 'Test ticket reply_document with user in note' do
      build_request_item
      Catalog::RequestedDocument.new({template_id: @document.id, user_id: User.first.id, note_id: nil, active: true, requested_item_id: @catalog_requested_item.id}).save(validate: false)
      @attachment = create_attachment('attachments', @doc_fixture_path)
      @attachment.update(attachable_id: Catalog::RequestedDocument.last.id, attachable_type: 'Catalog::RequestedDocument')
      stub_private_api
      set_authorization_nil
      params_hash = reply_note_params_hash
      params_hash[:user_id] = @agent.id
      controller.instance_variable_set(:@user, @agent)
      post :reply_document, construct_params({ id: ticket.display_id }, params_hash.merge(requested_document_attributes: { requested_item_id: @catalog_requested_item.id, template_id: @document.id }))
      assert_response 200
      stub_public_api
    end

    it 'Test ticket reply_document' do
      build_request_item
      Catalog::RequestedDocument.new({template_id: @document.id, user_id: User.first.id, note_id: nil, active: true, requested_item_id: @catalog_requested_item.id}).save(validate: false)
      @attachment = create_attachment('attachments', @doc_fixture_path)
      @attachment.update(attachable_id: Catalog::RequestedDocument.last.id, attachable_type: 'Catalog::RequestedDocument')
      stub_private_api
      set_authorization_nil
      params_hash = reply_note_params_hash
      post :reply_document, construct_params({ id: ticket.display_id }, params_hash.merge(requested_document_attributes: { requested_item_id: @catalog_requested_item.id, template_id: @document.id }))
      assert_response 200
      stub_public_api
    end

    it 'Test ticket reply_document with create node error' do
      build_request_item
      Catalog::RequestedDocument.new({template_id: @document.id, user_id: User.first.id, note_id: nil, active: true, requested_item_id: @catalog_requested_item.id}).save(validate: false)
      @attachment = create_attachment('attachments', @doc_fixture_path)
      @attachment.update(attachable_id: Catalog::RequestedDocument.last.id, attachable_type: 'Catalog::RequestedDocument')
      stub_private_api
      set_authorization_nil
      allow_any_instance_of(Ticket::ConversationsController).to receive(:create_note).and_return(false)
      params_hash = reply_note_params_hash
      post :reply_document, construct_params({ id: ticket.display_id }, params_hash.merge(requested_document_attributes: { requested_item_id: @catalog_requested_item.id, template_id: @document.id }))
      assert_response 500
      stub_public_api
    end

    it 'Test reply document with user_id' do
      build_request_item
      Catalog::RequestedDocument.new({template_id: @document.id, user_id: User.first.id, note_id: nil, active: true, requested_item_id: @catalog_requested_item.id}).save(validate: false)
      @attachment = create_attachment('attachments', @doc_fixture_path)
      @attachment.update(attachable_id: Catalog::RequestedDocument.last.id, attachable_type: 'Catalog::RequestedDocument')
      stub_private_api
      set_authorization_nil
      params_hash = reply_note_params_hash
      post :reply_document, construct_params({ id: ticket.display_id }, params_hash.merge(requested_document_attributes: { requested_item_id: @catalog_requested_item.id, template_id: @document.id }))
      assert_response 200
      stub_public_api
    end

    it 'Test reply creation with and send survey and sm_link' do
      stub_private_api
      set_authorization_nil
      parent_ticket = create_ticket(ticket_params_hash)
      note_params_hash = reply_note_params_hash.merge(id: parent_ticket.display_id, send_survey: true, send_sm_link: true)
      post :reply, construct_params(note_params_hash)
      assert_response 201
      stub_public_api
    end

    it 'Ticket reply with shared_attachment' do
      stub_private_api
      set_authorization_nil
      attachment = build_attachment
      attachment.attachable = @account
      attachment.shared_attachments.standalone.build(attachment: attachment)
      attachment.save
      params_hash = reply_note_params_hash.merge({shared_attachments: [attachment.id]})
      Sidekiq::Testing.disable! do
        stub_private_api
        post :reply, construct_params({ id: ticket.display_id }, params_hash)
        stub_public_api
      end
      assert_response 201
      assert ticket.notes.last.shared_attachments.count == 1
      stub_public_api
    end

    it 'Ticket reply with shared_attachment and cloud attachment' do
      stub_private_api
      set_authorization_nil
      attachment = build_attachment
      attachment.attachable = @account
      attachment.shared_attachments.standalone.build(attachment: attachment)
      attachment.save
      params_hash = reply_note_params_hash.merge({shared_attachments: [attachment.id]})
      params_hash[:cloud_attachments] = [{ id: attachment.id }]
      Sidekiq::Testing.disable! do
        stub_private_api
        post :reply, construct_params({ id: ticket.display_id }, params_hash)
        stub_public_api
      end
      assert_response 201
      assert ticket.notes.last.shared_attachments.count == 1
      stub_public_api
    end

    it 'Note forward with parent_attachments' do
      stub_private_api
      set_authorization_nil
      file1 = fixture_file_upload('image33kb.jpg', 'image/jpg')
      ticket = create_ticket({ attachments: [{resource: file1, description: Faker::Lorem.characters(number: 10)}] })
      file2 = fixture_file_upload('attachment.txt', 'plain/text', :binary)
      attachment = @account.attachments.standalone.build({content: file2})
      attachment.save
      params_hash = reply_note_params_hash.merge({attachments: [ticket.attachment_ids.first, attachment.id]})
      allow_any_instance_of(Helpdesk::Attachment).to receive(:resource).and_return(file1)
      post :forward, construct_params({ id: ticket.display_id }, params_hash)
      assert_response 201
      note_id = JSON.parse(response.body).dig('conversation', 'id')
      note = @account.notes.find(note_id)
      assert note.attachments.count == 2
      stub_public_api
    end

    it 'Note forward without parent_attachments' do
      stub_private_api
      set_authorization_nil
      # file1 = fixture_file_upload('image33kb.jpg', 'image/jpg')
      ticket = create_ticket
      file2 = fixture_file_upload('attachment.txt', 'plain/text', :binary)
      attachment = @account.attachments.standalone.build({content: file2})
      attachment.save
      params_hash = reply_note_params_hash.merge({attachments: [attachment.id]})
      # allow_any_instance_of(Helpdesk::Attachment).to receive(:resource).and_return(file1)
      post :forward, construct_params({ id: ticket.display_id }, params_hash)
      assert_response 201
      note_id = JSON.parse(response.body).dig('conversation', 'id')
      note = @account.notes.find(note_id)
      assert note.attachments.count == 1
      stub_public_api
    end

    it 'Note forward with attachment inside note' do
      stub_private_api
      set_authorization_nil
      file1 = fixture_file_upload('image33kb.jpg', 'image/jpg')
      ticket = create_ticket({ attachments: [{resource: file1, description: Faker::Lorem.characters(number: 10)}] })
      ticket.notes = @account.notes
      file2 = fixture_file_upload('attachment.txt', 'plain/text', :binary)
      attachment = @account.attachments.standalone.build({content: file2})
      attachment.save
      params_hash = reply_note_params_hash.merge({attachments: [ticket.attachment_ids.first, attachment.id]})
      params_hash[:conversation_id] = ticket.notes.first[:id]
      # params_hash[:conversation]={conversation_id: 42, subject: "Need help with my ticket"}
      allow_any_instance_of(Helpdesk::Attachment).to receive(:resource).and_return(file1)
      post :forward, construct_params({ id: ticket.display_id }, params_hash)
      assert_response 201
      note_id = JSON.parse(response.body).dig('conversation', 'id')
      note = @account.notes.find(note_id)
      assert note.attachments.count == 2
      stub_public_api
    end

    it 'Note forward with attachment with empty conversation id' do
      stub_private_api
      set_authorization_nil
      file1 = fixture_file_upload('image33kb.jpg', 'image/jpg')
      ticket = create_ticket({ attachments: [{resource: file1, description: Faker::Lorem.characters(number: 10)}] })
      ticket.notes = @account.notes
      file2 = fixture_file_upload('attachment.txt', 'plain/text', :binary)
      attachment = @account.attachments.standalone.build({content: file2})
      attachment.save
      params_hash = reply_note_params_hash.merge({attachments: [ticket.attachment_ids.first, attachment.id]})
      params_hash[:conversation_id] = nil
      # params_hash[:conversation]={conversation_id: 42, subject: "Need help with my ticket"}
      allow_any_instance_of(Helpdesk::Attachment).to receive(:resource).and_return(file1)
      post :forward, construct_params({ id: ticket.display_id }, params_hash)
      assert_response 201
      note_id = JSON.parse(response.body).dig('conversation', 'id')
      note = @account.notes.find(note_id)
      assert note.attachments.count == 2
      stub_public_api
    end

    it 'Note forward without proper authorization' do
      stub_private_api
      set_authorization_nil
      file1 = fixture_file_upload('image33kb.jpg', 'image/jpg')
      ticket = create_ticket({ attachments: [{resource: file1, description: Faker::Lorem.characters(number: 10)}] })
      ticket.notes = @account.notes
      file2 = fixture_file_upload('attachment.txt', 'plain/text', :binary)
      attachment = @account.attachments.standalone.build({content: file2})
      attachment.save
      params_hash = reply_note_params_hash.merge({attachments: [ticket.attachment_ids.first, attachment.id]})
      params_hash[:conversation_id] = nil
      # params_hash[:conversation]={conversation_id: 42, subject: "Need help with my ticket"}
      allow_any_instance_of(Helpdesk::Attachment).to receive(:resource).and_return(file1)
      allow_any_instance_of(Ticket::ConversationsController).to receive(:verify_ticket_permission).and_return(false)
      post :forward, construct_params({ id: ticket.display_id }, params_hash)
      assert_response 403
      stub_public_api
    end

    it 'Test ticket reply with multi_select_fields' do
      stub_private_api
      set_authorization_nil
      ms_tkt_field = create_multiselect_dropdown_field
      multiselect_field_choices = ms_tkt_field.picklist_values.pluck(:value)
      params_hash = reply_note_params_hash
      params_hash[:helpdesk_ticket] = { custom_fields: { ms_tkt_field.field_display_name => multiselect_field_choices } }
      post :reply, construct_params({ id: ticket.display_id }, params_hash)
      assert_response 201
      response_hash = JSON.parse(response.body)
      assert_equal multiselect_field_choices, response_hash['conversation']['ticket']['custom_fields']["#{ms_tkt_field.field_display_name}"]
      stub_public_api
    ensure
      ms_tkt_field.destroy
    end

    it 'Fetch conversations for archived tickets' do
      stub_private_api
      set_authorization_nil
      allow(Config).to receive(:archival).and_return(Config.new({config: {archive_ticket_after: 0}}))
      allow_any_instance_of(Account).to receive(:ticket_archival?).and_return(true)
      allow_any_instance_of(Account).to receive(:old_tickets_archived?).and_return(true)
      parent_ticket = create_ticket(ticket_params_hash)
      4.times do
        create_note(user_id: @agent.id, ticket_id: parent_ticket.id, source: 2)
      end
      parent_ticket.status = 5
      parent_ticket.save!
      tkt_id = parent_ticket.id
      tkt_display_id = parent_ticket.display_id
      Archive::TicketWorker.new.perform(tkt_id)
      arch_ticket = Account.current.archived_tickets.find_by(ticket_id: tkt_id)
      expect(arch_ticket).should_not be_nil
      test_tkt = Account.current.tickets.where(id: tkt_id)
      assert_empty(test_tkt)
      get :ticket_conversations, controller_params(id: tkt_display_id)
      assert_response 200
      stub_public_api

    end

    it 'Test reply creation with response_suggested parameter as true' do
      stub_private_api
      set_authorization_nil
      parent_ticket = create_ticket(ticket_params_hash)
      note_params_hash = reply_note_params_hash.merge(id: parent_ticket.display_id, response_suggested: true)
      post :reply, construct_params(note_params_hash)
      assert_response 201
      expect(parent_ticket.reload.response_suggestion_info[:generated]).to eq(true)
      stub_public_api
    end

    it 'Test reply creation with response_suggested parameter not present' do
      stub_private_api
      set_authorization_nil
      parent_ticket = create_ticket(ticket_params_hash)
      note_params_hash = reply_note_params_hash.merge(id: parent_ticket.display_id)
      post :reply, construct_params(note_params_hash)
      assert_response 201
      expect(parent_ticket.reload.response_suggestion_info).to be_empty
      stub_public_api
    end

    context '#create_collab_note' do
      before_all do
        dummy_ticket = create_ticket
        @note_params_hash = { id: dummy_ticket.display_id, body: '<div>This is a conversation_note</div>', private:true, conversation_from_summary:false, conversation_thread_info: { thread_id: 12345, thread_url: 'http://dummy_conversation.com/123', channel_name: 'new_channel', context_id: dummy_ticket.display_id, context: 'tickets', tool: 'ms_teams', note_action_type: 'CONVERSATION_NOTE', group_id: '123456' } }
      end

      before(:each) do
        @collab_mock = instance_double('Itil::Collab', present?: true, group_id: 123456, created_by: @agent.id)
        allow_any_instance_of(Helpdesk::Ticket).to receive(:collabs).and_return([@collab_mock])
      end

      it 'should give error if channel returns empty response' do
        set_private_api
        allow_any_instance_of(ServiceBot::Collaboration::ConversationNoteHtml).to receive(:call).and_return('')
        @agent.make_current
        post :create_collab_note, construct_params(@note_params_hash)
        response_body = JSON.parse(response.body)
        assert_response 400
        expect(response_body['errors'][0]['code']).to eq('no_content')
        set_public_api
      end

      it 'should render error if save note action fails' do
        set_private_api
        allow_any_instance_of(ServiceBot::Collaboration::ConversationNoteHtml).to receive(:call).and_return('<p>note_conversation_body</p>')
        allow_any_instance_of(Helpdesk::Note).to receive(:save_note).and_return(false)
        allow_any_instance_of(Helpdesk::Note).to receive(:errors).and_return({ errors: { message: 'Failure' } })
        @agent.make_current
        post :create_collab_note, construct_params(@note_params_hash)
        response_body = JSON.parse(response.body)
        assert_response 400
        expect(response_body['errors'][0]['message']).to eq('Failure')
        set_public_api
      end

      it 'should save the conversation note if body is received empty from the UI' do
        set_private_api
        allow_any_instance_of(ServiceBot::Collaboration::ConversationNoteHtml).to receive(:call).and_return('<p>note_conversation_body</p>')
        @agent.make_current
        @note_params_hash[:body] = ''
        post :create_collab_note, construct_params(@note_params_hash)
        response_body = JSON.parse(response.body)
        assert_response 201
        expect(response_body['conversation']['source']).to eq(8)
        @note_params_hash[:body] = '<div>This is a conversation_note</div>'
        set_public_api
      end

      it 'should save the conversation note if body is not present in the payload' do
        set_private_api
        allow_any_instance_of(ServiceBot::Collaboration::ConversationNoteHtml).to receive(:call).and_return('<p>note_conversation_body</p>')
        @agent.make_current
        post :create_collab_note, construct_params(@note_params_hash.except(:body))
        response_body = JSON.parse(response.body)
        assert_response 201
        expect(response_body['conversation']['source']).to eq(8)
        set_public_api
      end

      it 'should import 200 conversations and save as a note' do
        set_private_api
        allow_any_instance_of(ServiceBot::Collaboration::ConversationNoteHtml).to receive(:call).and_return('<p>note_conversation_body</p>')
        @agent.make_current
        post :create_collab_note, construct_params(@note_params_hash)
        response_body = JSON.parse(response.body)
        assert_response 201
        expect(response_body['conversation']['source']).to eq(8)
        set_public_api
      end

      it 'should send editable div tag if body is present' do
        set_private_api
        allow_any_instance_of(ServiceBot::Collaboration::ConversationNoteHtml).to receive(:call).and_return('<div>note_conversation_body</div>')
        @agent.make_current
        post :create_collab_note, construct_params(@note_params_hash)
        response_body = JSON.parse(response.body)
        assert_response 201
        expect(response_body['conversation']['source']).to eq(8)
        expect(response_body['conversation']['body']).to include("<div class=\"editable-collab-note-content\">#{@note_params_hash[:body]}</div>\n<div>note_conversation_body</div>")
        set_public_api
      end

      it 'should send editable div tag if body is absent' do
        set_private_api
        allow_any_instance_of(ServiceBot::Collaboration::ConversationNoteHtml).to receive(:call).and_return('<p>note_conversation_body</p>')
        @agent.make_current
        post :create_collab_note, construct_params(@note_params_hash.except(:body))
        response_body = JSON.parse(response.body)
        assert_response 201
        expect(response_body['conversation']['source']).to eq(8)
        expect(response_body['conversation']['body']).to include("<div class=\"editable-collab-note-content\"></div>\n<div>note_conversation_body</div>")
        set_public_api
      end

      context 'summary_note' do
        it 'should build summary note body if note_action_type is SUMMARY_NOTE' do
          set_private_api
          allow_any_instance_of(ServiceBot::Collaboration::ConversationSummaryNoteView).to receive(:call).and_return('<div>note_summary_body</div>')
          @agent.make_current
          @note_params_hash[:conversation_thread_info][:note_action_type] = 'SUMMARY_NOTE'
          @note_params_hash[:conversation_thread_info][:summary_text] = 'summary text'
          post :create_collab_note, construct_params(@note_params_hash)
          response_body = JSON.parse(response.body)
          assert_response 201
          expect(response_body['conversation']['source']).to eq(8)
          expect(response_body['conversation']['body']).to include('<div>note_summary_body</div>')
          @note_params_hash[:conversation_thread_info][:note_action_type] = 'CONVERSATION_NOTE'
          @note_params_hash[:conversation_thread_info].delete(:summary_text)
          set_public_api
        end

        it 'should send it to collab thread if post_to_collab_thread is true' do
          set_private_api
          allow_any_instance_of(ServiceBot::Collaboration::ConversationSummaryNoteView).to receive(:call).and_return('<div>note_summary_body</div>')
          @agent.make_current
          @note_params_hash[:conversation_thread_info][:note_action_type] = 'SUMMARY_NOTE'
          @note_params_hash[:post_to_collab_thread] = true
          @note_params_hash[:conversation_thread_info][:summary_text] = 'summary text'
          Sidekiq::Worker.clear_all
          Sidekiq::Testing.fake! do
            post :create_collab_note, construct_params(@note_params_hash)
            expect(ServiceBot::Msteams::CollaborationThreadMessageWorker.jobs.size).to eq(1)
          end
          @note_params_hash[:conversation_thread_info][:note_action_type] = 'CONVERSATION_NOTE'
          @note_params_hash[:conversation_thread_info].delete(:summary_text)
          @note_params_hash.delete(:post_to_collab_thread)
          Sidekiq::Worker.clear_all
          set_public_api
        end
      end

      it 'should give error if collab entry is missing' do
        set_private_api
        @agent.make_current
        @note_params_hash[:conversation_thread_info][:group_id] = '12'
        post :create_collab_note, construct_params(@note_params_hash)
        response_body = JSON.parse(response.body)
        assert_response 400
        expect(response_body['errors'][0]['code']).to eq('item_not_found')
        @note_params_hash[:conversation_thread_info][:group_id] = '123456'
        set_public_api
      end
    end

    context 'when updating collab note from private API' do
      it 'should update the note' do
        set_private_api
        set_authorization_nil
        params = update_note_params_hash
        n = create_note(user_id: @agent.id, ticket_id: ticket.id, source: 8)
        put :update, construct_params({ id: n.id }, params)
        assert_response 200
        set_public_api
      end
    end

    context 'when deleting collab note from private API' do
      it 'should delete the note' do
        set_private_api
        set_authorization_nil
        params = update_note_params_hash
        n = create_note(user_id: @agent.id, ticket_id: ticket.id, source: 8)
        delete :destroy, construct_params({ id: n.id }, params)
        expect(Helpdesk::Note.where(id: n.id).first.deleted).to be_truthy
        assert_response 204
        set_public_api
      end
    end

    describe '#reply_ai_options' do
      it 'returns correct response structure with all required fields' do
        stub_private_api
        set_authorization_nil
        get :reply_ai_options, construct_params({ id: ticket.display_id }, {})
        assert_response 200
        resp = JSON.parse(response.body)
        expect(resp.keys).to contain_exactly('follow_up', 'response_suggested', 'first_response')
        expect(resp['follow_up']).to be_in([true, false])
        expect(resp['first_response']).to be_in([true, false])
        stub_public_api
      end

      it 'sets follow_up to true when agent has responded' do
        stub_private_api
        set_authorization_nil
        create_note(user_id: @agent.id, ticket_id: ticket.id, source: Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['email'])
        ticket.reload
        get :reply_ai_options, construct_params({ id: ticket.display_id }, {})
        assert_response 200
        resp = JSON.parse(response.body)
        expect(resp['follow_up']).to be true
        expect(resp['first_response']).to be false
        stub_public_api
      end

      it 'sets response_suggested when AI suggestion is available' do
        stub_private_api
        set_authorization_nil
        allow_any_instance_of(Helpdesk::Ticket).to receive(:response_suggestion_info).and_return({ generated: true })
        get :reply_ai_options, construct_params({ id: ticket.display_id }, {})
        assert_response 200
        resp = JSON.parse(response.body)
        expect(resp['response_suggested']).to be true
        stub_public_api
      end

      it 'returns access denied when user lacks privileges' do
        stub_private_api
        set_authorization_nil
        allow_any_instance_of(Ticket::ConversationsController).to receive(:verify_ticket_permission).and_return(false)
        get :reply_ai_options, construct_params({ id: ticket.display_id }, {})
        assert_response 403
        stub_public_api
      end
    end
  end

  context 'Ticket Conversations public API' do
    before(:example) do
      login_as(@ticket_agent)
    end

    it 'Test public note create' do
      params_hash = create_note_params_hash.merge(private: false)
      post :create, construct_params({ id: ticket.display_id }, params_hash)
      assert_response 201
    end

    it 'Create public note without proper privilege in single ws' do
      new_agent = add_test_agent(@account, role: Role.find_by(name: 'Problem Manager').id)
      login_as(new_agent)
      params_hash = { body: Faker::Lorem.paragraph }
      post :create, construct_params({ id: ticket.display_id, private: false }, params_hash)
      assert_response 403
    end

    it 'Create public note without proper privilege' do
      create_workspace
      new_agent = add_test_agent(@account, role: Role.find_by(name: 'Problem Manager').id)
      login_as(new_agent)
      params_hash = { body: Faker::Lorem.paragraph }
      post :create, construct_params({ id: ticket.display_id, private: false }, params_hash)
      assert_response 403
    end

    it 'Test error while note creation' do
      params_hash = create_note_params_hash
      allow_any_instance_of(Helpdesk::Note).to receive(:save_note).and_return(false)
      post :create, construct_params({ id: ticket.display_id }, params_hash)
      assert_response 500
    end

    it 'Test ticket reply with error while note creation' do
      params_hash = reply_note_params_hash
      allow_any_instance_of(Helpdesk::Note).to receive(:save_note).and_return(false)
      post :reply, construct_params({ id: ticket.display_id }, params_hash)
      assert_response 500
    end

    it 'Test reply template for ember_pages' do
      allow_any_instance_of(Ticket::ConversationsController).to receive(:ember_source?).and_return(true)
      allow_any_instance_of(Agent).to receive(:signature_value).and_return("<p>Thanks.</p>\n")
      get :reply_template, controller_params(id: ticket.display_id)
      assert_response 200
      resp = JSON.parse(response.body)
      assert_equal JSON.parse(response.body).nil?, false
      assert_equal resp['meta']['signature'], "<p>Thanks.</p>\n"
    end

    it 'Test reply template with generated_freddy_response value' do
      allow_any_instance_of(Ticket::ConversationsController).to receive(:ember_source?).and_return(true)
      allow_any_instance_of(Agent).to receive(:signature_value).and_return("<p>Thanks.</p>\n")
      allow(User).to receive(:current).and_return(@agent)
      key = Ticket::FreddyTicketConstants::REDIS_KEYS[:response_suggester] % {account_id: Account.current.id, ticket_display_id: ticket.display_id, user_id: @agent.id}
      user_key = Ticket::FreddyTicketConstants::REDIS_KEYS[:response_suggester_user_ids] % {account_id: Account.current.id, ticket_display_id: ticket.display_id}
      article = Account.current.solution_articles.first
      response_value = { generated_text: 'This is a response from ChatGPT', message_id: 'd34567', articles_used: [{'id': article.id.to_s}] }
      BaseRedis.add_to_hash(key, 'en', response_value.to_json)
      BaseRedis.sadd(user_key, @agent.id)
      get :reply_template, controller_params(id: ticket.display_id)
      assert_response 200
      result = JSON.parse(response.body)
      assert_equal result.nil?, false
      expect(result['reply_template']['generated_freddy_response']).not_to be_nil
    end

    it 'Test reply template with generated_freddy_response value and article delete' do
      allow_any_instance_of(Ticket::ConversationsController).to receive(:ember_source?).and_return(true)
      allow_any_instance_of(Agent).to receive(:signature_value).and_return("<p>Thanks.</p>\n")
      allow(User).to receive(:current).and_return(@agent)
      key = Ticket::FreddyTicketConstants::REDIS_KEYS[:response_suggester] % {account_id: Account.current.id, ticket_display_id: ticket.display_id, user_id: @agent.id}
      user_key = Ticket::FreddyTicketConstants::REDIS_KEYS[:response_suggester_user_ids] % {account_id: Account.current.id, ticket_display_id: ticket.display_id}
      article = Account.current.solution_articles.first
      response_value = { generated_text: 'This is a response from ChatGPT', message_id: 'd34567', articles_used: [{'id': article.id.to_s}] }
      BaseRedis.add_to_hash(key, 'en', response_value.to_json)
      article.destroy
      BaseRedis.sadd(user_key, @agent.id)
      get :reply_template, controller_params(id: ticket.display_id)
      assert_response 200
      result = JSON.parse(response.body)
      assert_equal result.nil?, false
      expect(result['reply_template']['generated_freddy_response']).to be_nil
    end

    it 'Test reply template without generated_freddy_response value' do
      allow_any_instance_of(Ticket::ConversationsController).to receive(:ember_source?).and_return(true)
      allow_any_instance_of(Agent).to receive(:signature_value).and_return("<p>Thanks.</p>\n")
      allow(User).to receive(:current).and_return(@agent)
      key = Ticket::FreddyTicketConstants::REDIS_KEYS[:response_suggester] % {account_id: Account.current.id, ticket_display_id: ticket.display_id, user_id: @agent.id}
      user_key = Ticket::FreddyTicketConstants::REDIS_KEYS[:response_suggester_user_ids] % {account_id: Account.current.id, ticket_display_id: ticket.display_id}
      # response_value = 'This is a response from ChatGPT'
      # BaseRedis.add_to_hash(key, 'en', response_value.to_json)
      BaseRedis.sadd(user_key, @agent.id)
      get :reply_template, controller_params(id: ticket.display_id)
      assert_response 200
      result = JSON.parse(response.body)
      assert_equal result.nil?, false
      expect(result['reply_template']['generated_freddy_response']).to be_nil
    end

    it 'Test reply template without cache response value' do
      allow_any_instance_of(Ticket::ConversationsController).to receive(:ember_source?).and_return(true)
      allow_any_instance_of(Agent).to receive(:signature_value).and_return("<p>Thanks.</p>\n")
      allow(User).to receive(:current).and_return(@agent)
      get :reply_template, controller_params(id: ticket.display_id)
      assert_response 200
      result = JSON.parse(response.body)
      assert_equal result.nil?, false
      expect(result['reply_template']['generated_freddy_response']).to be_nil
    end

    it 'should clear resolution notes cache when note is created' do
      resolution_notes_key = Ticket::FreddyTicketConstants::REDIS_KEYS[:ticket_resolution_notes] % {
        account_id: Account.current.id,
        ticket_display_id: ticket.display_id
      }
      BaseRedis.add_to_hash(resolution_notes_key, 'en', '{"generated_text":"test resolution"}')
      expect(BaseRedis.get_full_hash(resolution_notes_key)['en']).to be_present
      create_note({ ticket_id: ticket.id, user_id: @agent.id, source: 2, body: 'test note' })
      expect(BaseRedis.get_full_hash(resolution_notes_key)['en']).to be_nil
    end

    it 'should clear resolution notes cache for all languages when note is created' do
      resolution_notes_key = Ticket::FreddyTicketConstants::REDIS_KEYS[:ticket_resolution_notes] % {
        account_id: Account.current.id,
        ticket_display_id: ticket.display_id
      }
      BaseRedis.add_to_hash(resolution_notes_key, 'en', '{"generated_text":"test resolution in english"}')
      BaseRedis.add_to_hash(resolution_notes_key, 'fr', '{"generated_text":"test resolution in french"}')
      expect(BaseRedis.get_full_hash(resolution_notes_key)['en']).to be_present
      expect(BaseRedis.get_full_hash(resolution_notes_key)['fr']).to be_present
      create_note({ ticket_id: ticket.id, user_id: @agent.id, source: 2, body: 'test note' })
      expect(BaseRedis.get_full_hash(resolution_notes_key)['en']).to be_nil
      expect(BaseRedis.get_full_hash(resolution_notes_key)['fr']).to be_nil
    end

    it 'should clear resolution notes cache when note is updated' do
      note = create_note({ ticket_id: ticket.id, user_id: @agent.id, source: 2, body: 'test note' })
      resolution_notes_key = Ticket::FreddyTicketConstants::REDIS_KEYS[:ticket_resolution_notes] % {
        account_id: Account.current.id,
        ticket_display_id: ticket.display_id
      }
      BaseRedis.add_to_hash(resolution_notes_key, 'en', '{"generated_text":"test resolution"}')
      expect(BaseRedis.get_full_hash(resolution_notes_key)['en']).to be_present
      note.update!(body: 'updated note')
      expect(BaseRedis.get_full_hash(resolution_notes_key)['en']).to be_nil
    end

    it 'should clear resolution notes cache when note is deleted' do
      note = create_note({ ticket_id: ticket.id, user_id: @agent.id, source: 2, body: 'test note' })
      resolution_notes_key = Ticket::FreddyTicketConstants::REDIS_KEYS[:ticket_resolution_notes] % {
        account_id: Account.current.id,
        ticket_display_id: ticket.display_id
      }
      BaseRedis.add_to_hash(resolution_notes_key, 'en', '{"generated_text":"test resolution"}')
      expect(BaseRedis.get_full_hash(resolution_notes_key)['en']).to be_present
      note.destroy
      expect(BaseRedis.get_full_hash(resolution_notes_key)['en']).to be_nil
    end

    it 'Test forward template for ember_pages' do
      allow_any_instance_of(Ticket::ConversationsController).to receive(:ember_source?).and_return(true)
      allow_any_instance_of(Agent).to receive(:signature_value).and_return("<p>Thanks.</p>\n")
      get :forward_template, controller_params(id: ticket.display_id)
      assert_response 200
      resp = JSON.parse(response.body)
      assert_equal JSON.parse(response.body).nil?, false
      assert_equal resp['meta']['signature'], "<p>Thanks.</p>\n"
    end

    it 'Test forward template for ember_pages with service request having attachments at request item level', testId: %w[61719573 61719570] do
      allow_any_instance_of(Account).to receive(:itsm_sr_item_attachment?).and_return(true)
      allow_any_instance_of(DataTypeValidator).to receive(:valid_type?).and_return(true)
      build_request_item_with_attachments
      allow_any_instance_of(Ticket::ConversationsController).to receive(:ember_source?).and_return(true)
      allow_any_instance_of(Agent).to receive(:signature_value).and_return("<p>Thanks.</p>\n")
      get :forward_template, controller_params(id: @service_request.display_id)
      assert_response 200
      resp = JSON.parse(response.body)
      assert_equal JSON.parse(response.body).nil?, false
      assert_equal resp['forward_template']['attachments'].size, 1
      assert_equal resp['forward_template']['attachments'].first['id'], @catalog_requested_item.default_attachments.first.id
      stub_private_api
      set_authorization_nil
      allow_any_instance_of(Helpdesk::Attachment).to receive(:resource).and_return(@attachment_file)
      params_hash = reply_note_params_hash.merge({attachments: [@catalog_requested_item.default_attachments.first.id]})
      post :forward, construct_params({ id: @service_request.display_id }, params_hash)
      assert_response 201
      note_id = JSON.parse(response.body).dig('conversation', 'id')
      note = @account.notes.find(note_id)
      assert note.attachments.count == 1
      stub_public_api
    end

    it 'signature in reply template should be empty if it has empty <br> without new line' do
      allow_any_instance_of(Ticket::ConversationsController).to receive(:ember_source?).and_return(true)
      allow_any_instance_of(Agent).to receive(:signature_value).and_return('<p><br></p>')
      get :reply_template, controller_params(id: ticket.display_id)
      assert_response 200
      resp = JSON.parse(response.body)
      assert_equal resp.nil?, false
      assert_equal resp['meta']['signature'], nil
    end

    it 'signature in reply template should be empty if it has empty <br> with new line' do
      allow_any_instance_of(Ticket::ConversationsController).to receive(:ember_source?).and_return(true)
      allow_any_instance_of(Agent).to receive(:signature_value).and_return("<p><br></p>\n")
      get :reply_template, controller_params(id: ticket.display_id)
      assert_response 200
      resp = JSON.parse(response.body)
      assert_equal resp.nil?, false
      assert_equal resp['meta']['signature'], nil
    end

    it 'follow in reply template should verify csat survey is false when ticket requester is agent' do
      allow_any_instance_of(Account).to receive(:csat_survey_serv?).and_return(true)
      allow_any_instance_of(Ticket::ConversationsController).to receive(:ember_source?).and_return(true)
      create_note({source: 1, ticket_id: ticket.id, user_id:  @agent.id})
      create_note({source: 1, ticket_id: ticket.id, user_id: ticket.requester.id})
      ticket.requester_id = @agent.id
      ticket.save
      ticket.reload
      get :reply_template, controller_params(id: ticket.display_id)
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(parsed_response['reply_template'].key?('csat_survey')).to be_falsey
    end

    it 'follow in reply template should verify csat survey is nil when agent survey is enabled' do
      allow_any_instance_of(Account).to receive(:csat_survey_serv?).and_return(true)
      allow_any_instance_of(Account).to receive(:agent_survey?).and_return(true)
      allow_any_instance_of(Ticket::ConversationsController).to receive(:ember_source?).and_return(true)
      create_note({source: 1, ticket_id: ticket.id, user_id:  @agent.id})
      create_note({source: 1, ticket_id: ticket.id, user_id: ticket.requester.id})
      ticket.requester_id = @agent.id
      ticket.save
      ticket.reload
      get :reply_template, controller_params(id: ticket.display_id)
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(parsed_response['reply_template']['csat_survey']).to be_nil
    end

    it 'follow in reply template should be return follow up key false' do
      allow_any_instance_of(Ticket::ConversationsController).to receive(:ember_source?).and_return(true)
      allow_any_instance_of(Agent).to receive(:signature_value).and_return("<p>Thanks.</p>\n")
      create_note({source: 1, ticket_id: ticket.id, user_id:  @agent.id})
      create_note({source: 1, ticket_id: ticket.id, user_id: ticket.requester.id})
      ticket.reload
      get :reply_template, controller_params(id: ticket.display_id)
      assert_response 200
      resp = JSON.parse(response.body)
      assert_equal JSON.parse(response.body).nil?, false
      assert_equal resp['meta']['signature'], "<p>Thanks.</p>\n"
      expect(resp['meta']['follow_up']).to eq(false)
    end

    it 'follow in reply template should be return follow up key true' do
      allow_any_instance_of(Ticket::ConversationsController).to receive(:ember_source?).and_return(true)
      allow_any_instance_of(Agent).to receive(:signature_value).and_return("<p>Thanks.</p>\n")
      create_note({source: 1, ticket_id: ticket.id, user_id: @agent.id})
      ticket.reload
      get :reply_template, controller_params(id: ticket.display_id)
      assert_response 200
      resp = JSON.parse(response.body)
      assert_equal JSON.parse(response.body).nil?, false
      assert_equal resp['meta']['signature'], "<p>Thanks.</p>\n"
      expect(resp['meta']['follow_up']).to eq(true)
    end

    it 'Test note forward template' do
      get :note_forward_template, controller_params(id: note.id)
      assert_response 200
    end

    it 'Test private note forward template' do
      file1 = fixture_file_upload('image33kb.jpg', 'image/jpg')
      note = create_note(user_id: @agent.id, ticket_id: ticket.id, source: 2, private: true, attachments: [{resource: file1, description: Faker::Lorem.characters(number: 10)}])
      allow_any_instance_of(Helpdesk::Attachment).to receive(:resource).and_return(file1)
      get :private_note_forward, controller_params({id: note.id})
      assert_response 200
      assert_equal note.attachments.first.content_file_name, JSON.parse(response.body)['private_note_forward']['attachments'].first['name']
    end

    it 'Test private note reply template' do
      note = create_note(user_id: @ticket_agent.id, ticket_id: ticket.id, private: true, source: 2, to_emails: [Faker::Internet.email, Faker::Internet.email], cc_emails: [Faker::Internet.email, Faker::Internet.email], bcc_emails: [Faker::Internet.email, Faker::Internet.email])
      get :private_note_reply, controller_params({id: note.id})
      assert_response 200
      assert_equal note.to_emails, JSON.parse(response.body)['private_note_reply']['notify_emails']
      assert_equal note.cc_emails, JSON.parse(response.body)['private_note_reply']['cc_emails']
    end

    it 'Test note update' do
      params = update_note_params_hash
      n = note
      put :update, construct_params({ id: n.id }, params)
      assert_response 200
    end

    it 'Test note update on archive ticket' do
      params = update_note_params_hash
      n = note
      allow_any_instance_of(Helpdesk::Ticket).to receive(:archive_ticket?).and_return(true)
      put :update, construct_params({ id: n.id }, params)
      assert_response 403
    end

    it 'Test error occured while note update' do
      params = update_note_params_hash
      n = note
      allow_any_instance_of(Helpdesk::Note).to receive(:update_note_attributes).and_return(false)
      put :update, construct_params({ id: n.id }, params)
      assert_response 500
    end

    it 'Test create note for archived_ticket' do
      allow(Config).to receive(:archival).and_return(Config.new({config: {archive_ticket_after: 0}}))
      allow_any_instance_of(Account).to receive(:ticket_archival?).and_return(true)
      allow_any_instance_of(Account).to receive(:old_tickets_archived?).and_return(true)
      parent_ticket = create_ticket(ticket_params_hash.merge(status: 5))
      tkt_id = parent_ticket.id
      Archive::TicketWorker.new.perform(tkt_id)
      params_hash = create_note_params_hash
      post :create, construct_params({id: parent_ticket.display_id}, params_hash)
      assert_response 403
      assert_equal JSON.parse(response.body)['message'], ErrorConstants::ERROR_MESSAGES[:cant_perform_action_on_archived_ticket]
    end

    it 'Test note update without ticket_privilege' do
      allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(false)
      params = update_note_params_hash
      n = note
      put :update, construct_params({ id: n.id }, params)
      assert_response 403
      match_json(request_error_pattern(:access_denied))
    end

    it 'Test note update with multiple workspace scenario' do
      params = update_note_params_hash
      n = note
      new_workspace = create_workspace
      Workspace.primary_workspace.make_current
      put :update, construct_params({ id: n.id }, params)
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    ensure
      new_workspace.destroy
    end

    it 'Test note update without edit note privilege' do
      allow_any_instance_of(User).to(receive(:privilege?).and_return(true))
      allow_any_instance_of(User).to(receive(:privilege?).with(:edit_note).and_return(false))
      allow_any_instance_of(User).to(receive(:privilege?).with(:edit_note_own).and_return(false))
      params = update_note_params_hash
      n = note
      put :update, construct_params({ id: n.id }, params)
      expect(response).to have_http_status(403)
      match_json(request_error_pattern(:access_denied))
    end

    it 'Test note update without edit note privilege' do
      allow_any_instance_of(User).to(receive(:privilege?).and_return(true))
      allow_any_instance_of(User).to(receive(:privilege?).with(:edit_note).and_return(false))
      allow_any_instance_of(User).to(receive(:privilege?).with(:edit_note_own).and_return(true))
      allow_any_instance_of(User).to(receive(:privilege?).with(:owns_object?).and_return(false))
      params = update_note_params_hash
      n = note
      put :update, construct_params({ id: n.id }, params)
      expect(response).to have_http_status(403)
      match_json(request_error_pattern(:access_denied))
    end

    it 'Test note create' do
      params_hash = create_note_params_hash
      render_options = {
        render_blueprint: {
          blueprint_class: ::Ticket::NoteBlueprint,
          blueprint_options:{
            view: :api_index,
            select_fields: [],
            ticket_id: ticket.display_id,
            root: :conversations
          }
        }
      }
      @controller.instance_variable_set(:@render_options, render_options)
      post :create, construct_params({ id: ticket.display_id }, params_hash)
      assert_response 200
    end

    it 'Test fetch ticket conversations with valid parameters' do
      3.times do
        create_note(user_id: @agent.id, ticket_id: ticket.id, source: 2)
      end
      get :fetch_conversations, controller_params(id: ticket.display_id, per_page: 3)
      assert_response 200
      response_hash = JSON.parse(response.body)
      assert response_hash['conversations'].count == 3
      assert_equal response_hash.to_json, conversation_response(ticket.notes.visible.exclude_source('meta').reverse[0..2])
    end

    it 'Test ticket reply template' do
      get :reply_template, controller_params(id: ticket.display_id)
      assert_response 200
    end

    it 'Fetch ticket conversations' do
      3.times do
        create_note(user_id: @agent.id, ticket_id: ticket.id, source: 2)
      end
      get :fetch_conversations, controller_params(id: ticket.display_id, per_page: 3)
      assert_response 200
      response_hash = JSON.parse(response.body)
      assert response_hash['conversations'].count == 3
      assert_equal response_hash.to_json, conversation_response(ticket.notes.visible.exclude_source('meta').reverse[0..2])
    end

    it 'Fetch ticket conversations based on page_token' do
      3.times do
        create_note(user_id: @agent.id, ticket_id: ticket.id, source: 2)
      end
      get :ticket_conversations, controller_params(id: ticket.display_id, per_page: 3, page_token: ticket.notes.last.id)
      assert_response 200
      response_hash = JSON.parse(response.body)
      expect(response_hash['conversations'].size).to be_eql(1)
    end

    it 'Fetch ticket conversations based on page_token and asc order with has_more' do
      5.times do
        create_note(user_id: @agent.id, ticket_id: ticket.id, source: 2)
      end
      get :ticket_conversations, controller_params(id: ticket.display_id, per_page: 3, page_token: ticket.notes.last.id, order_type: 'desc')
      assert_response 200
      response_hash = JSON.parse(response.body)
      expect(response_hash['conversations'].size).to be_eql(3)
      expect(response_hash['meta']['has_more']).to be_truthy
    end

    it 'Fetch ticket conversations with items as array' do
      3.times do
        create_note(user_id: @agent.id, ticket_id: ticket.id, source: 2)
      end
      allow_any_instance_of(described_class).to receive(:load_conversations).and_return(ticket.notes.to_a)
      @controller.instance_variable_set(:@ticket_notes, ticket.notes)
      get :ticket_conversations, controller_params(id: ticket.display_id, per_page: 3)
      assert_response 200
      response_hash = JSON.parse(response.body)
      expect(response_hash['conversations'].size).to be_eql(3)
    end

    it 'Fetch ticket conversations for shared user' do
      old_group_id = ticket.group_id
      restricted_group = create_group(@account, {restricted: true})
      ticket.update(group_id: restricted_group.id)
      ticket.sharer_subscriptions.create(user_id: @ticket_agent.id)
      get :ticket_conversations, controller_params(id: ticket.display_id, per_page: 3)
      assert_response 200
      ticket.update(group_id: old_group_id)
    end

    it 'Fetch_conversations with invalid order_by' do
      get :fetch_conversations, controller_params(id: ticket.display_id, per_page: 3, order_by: 'name')
      assert_response 400
      match_json([bad_request_error_pattern('order_by', "It should be one of these values: 'created_at,updated_at'", code: :invalid_value)])
    end

    it 'Fetch ticket conversations with public_api' do
      parent_ticket = ticket
      create_note(user_id: @agent.id, ticket_id: parent_ticket.id, source: 2)
      get :ticket_conversations, controller_params(id: parent_ticket.display_id, include: 'survey')
      assert_response 200
    end

    it 'Test ticket reply_document with user in note' do
      build_request_item
      Catalog::RequestedDocument.new({template_id: @document.id, user_id: User.first.id, note_id: nil, active: true, requested_item_id: @catalog_requested_item.id}).save(validate: false)
      @attachment = create_attachment('attachments', @doc_fixture_path)
      @attachment.update(attachable_id: Catalog::RequestedDocument.last.id, attachable_type: 'Catalog::RequestedDocument')
      stub_private_api
      set_authorization_nil
      params_hash = reply_note_params_hash
      params_hash[:user_id] = @agent.id
      controller.instance_variable_set(:@user, @agent)
      post :reply_document, construct_params({ id: ticket.display_id }, params_hash.merge(requested_document_attributes: { requested_item_id: @catalog_requested_item.id, template_id: @document.id }))
      assert_response 200
      stub_public_api
    end

    it 'should restore note along with linked_attachments' do
      test_ticket = create_ticket({ ticket_type: 'Service Request' })
      note = create_note(user_id: @agent.id, ticket_id: test_ticket.id, source: 2, deleted: true)
      helpdesk_attachment = build_fixture_attachment('spec/fixtures/files/tables.docx', :attachments, { attachable_id: note.id, attachable_type: 'Helpdesk::Note' })
      put :restore, construct_params(id: note.id)
      assert_response 200
      expect(test_ticket.linked_attachments.ids.include?(helpdesk_attachment.id)).to be_truthy
    end

    it 'should delete note along with linked_attachments' do
      test_ticket = create_ticket({ ticket_type: 'Service Request' })
      note = create_note(user_id: @agent.id, ticket_id: test_ticket.id, source: 2)
      helpdesk_attachment = build_fixture_attachment('spec/fixtures/files/tables.docx', :attachments, { attachable_id: note.id, attachable_type: 'Helpdesk::Note' })
      put :destroy, construct_params(id: note.id)
      expect(test_ticket.linked_attachments.ids.include?(helpdesk_attachment.id)).to be_falsey
    end

    it 'Test note restore' do
      n = create_note(user_id: @agent.id, ticket_id: ticket.id, source: 2, deleted: true)
      put :restore, construct_params(id: n.id)
      assert_response 200
      assert Helpdesk::Note.find(n.id).deleted == false
    end

    it 'Test ticket reply with kbase cc_mails' do
      article_count = Solution::Article.count
      parent_ticket = ticket
      parent_ticket.update(subject: 'More than 3 letters')
      params_hash = reply_note_params_hash.merge(cc_emails: [@account.kbase_email])
      post :reply, construct_params({ id: parent_ticket.display_id }, params_hash)
      assert_response 201
      match_json(reply_note_pattern(params_hash.merge(cc_emails: nil), Helpdesk::Note.last))
      match_json(reply_note_pattern({}, Helpdesk::Note.last))
      assert (article_count + 1) == Solution::Article.count
      assert Solution::Article.last.title == parent_ticket.subject
      assert Solution::Article.last.description == Helpdesk::Note.last.body_html
      refute Helpdesk::Note.last.cc_emails.include?(@account.kbase_email)
    end

    it 'Test ticket reply with kbase cc_mails with less than 3 characters' do
      Solution::Article.count
      parent_ticket = ticket
      parent_ticket.update(subject: 'AB')
      params_hash = reply_note_params_hash.merge(cc_emails: [@account.kbase_email])
      post :reply, construct_params({ id: parent_ticket.display_id }, params_hash)
      assert_response 201
    end

    it 'Test ticket with only note body' do
      params_hash = { body: Faker::Lorem.paragraph }
      post :reply, construct_params({ id: ticket.display_id }, params_hash)
      assert_response 201
      note = Helpdesk::Note.last
      match_json(reply_note_pattern(params_hash, note))
      match_json(reply_note_pattern({}, note))
    end

    it 'Save reply draft for Test ticket' do
      params_hash = { body: Faker::Lorem.paragraph }
      post :save_reply_draft, construct_params({ id: ticket.display_id }, params_hash)
      assert_response 204
    end

    it 'Clear reply draft for Test ticket' do
      params_hash = { body: Faker::Lorem.paragraph }
      post :clear_reply_draft, construct_params({ id: ticket.display_id }, params_hash)
      assert_response 204
    end

    it 'should call log_copilot_metrics with correct parameters' do
      login_as(@ticket_agent)
      ticket = create_ticket
      @controller.instance_variable_set(:@ticket, ticket)
      expect(@controller).to receive(:log_copilot_metrics).with(
        event_type: 'cancelled_response',
       context_type: 'response_suggester',
       ticket_ids: ticket.display_id
       )
      post :clear_reply_draft, construct_params({ id: ticket.display_id })
      assert_response 204
    end

    context '#create_collab_note' do
      before_all do
        dummy_ticket = create_ticket
        @note_params_hash = { id: dummy_ticket.display_id, body: '<p>This is a conversation_note</p>', private:true, conversation_from_summary:false, conversation_thread_info: { thread_id: 12345, thread_url: 'http://dummy_conversation.com/123', channel_name: 'new_channel', context_id: dummy_ticket.display_id, context: 'tickets', tool: 'ms_teams', note_action_type: 'CONVERSATION_NOTE' } }
      end

      it 'should give access denied if it is not private API' do
        allow_any_instance_of(ServiceBot::Collaboration::ConversationNoteHtml).to receive(:call).and_return('<p>note_conversation_body</p>')
        set_public_api
        @agent.make_current
        post :create_collab_note, construct_params(@note_params_hash)
        response_body = JSON.parse(response.body)
        assert_response 403
        expect(response_body['code']).to eq('access_denied')
      end
    end

    context 'when updating collab note from private API' do
      it 'should update the note' do
        params = update_note_params_hash
        n = create_note(user_id: @agent.id, ticket_id: ticket.id, source: 8)
        put :update, construct_params({ id: n.id }, params)
        assert_response 405
      end
    end

    context 'when deleting collab note from private API' do
      it 'should delete the note' do
        params = update_note_params_hash
        n = create_note(user_id: @agent.id, ticket_id: ticket.id, source: 8)
        delete :destroy, construct_params({ id: n.id }, params)
        expect(Helpdesk::Note.where(id: n.id).first.deleted).to be_truthy
        assert_response 204
      end
    end
  end

  describe 'test actions without relevant privileges on workspaces' do
    before(:each) do
      workspace2 = create_workspace(name: 'IT 2', template_type: :it)
      workspace3 = create_workspace(name: 'IT 3', template_type: :it)
      Workspace.primary_workspace.make_current
      add_agent_to_workspace(@agent, privilege_list: %w[manage_tickets], workspace_display_id: workspace2.display_id)
      add_agent_to_workspace(@agent, privilege_list: %w[manage_tickets reply_ticket], workspace_display_id: workspace3.display_id)

      @workspace_1_ticket = create_ticket(workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, requester_id: @agent.id)
      @workspace_2_ticket = create_ticket(workspace_id: workspace2.display_id, requester_id: @agent.id)
      @workspace_3_ticket = create_ticket(workspace_id: workspace3.display_id, requester_id: @agent.id)
    end

    context 'when user without edit_ticket_properties privilege on a workspace tries to create a note and set ticket status' do
      it 'should return 500 and not allow the user to update the ticket status' do
        stub_private_api
        set_authorization_nil
        allow_any_instance_of(Ticket::ConversationsController).to receive(:ember_source?).and_return(true)
        test_role = create_role(privilege_list: %w[manage_tickets reply_ticket])
        ws_info = {
          workspace_info: [
            { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, observer_of: [], member_of: [], roles: [{ role_id: test_role.id }] }
          ]
        }
        user = add_test_esm_agent(@account, ws_info)
        params_hash = create_note_params_hash.merge({ helpdesk_ticket: { status: 5 } })
        login_as(user)

        post :create, construct_params({ id: @workspace_1_ticket.display_id }, params_hash)

        assert_response 500
        stub_public_api
      end
    end

    context 'when user without reply_ticket privilege on a workspace tries to reply to a ticket' do
      it 'should return 403 and not allow the user to reply' do
        post :reply, construct_params({ id: @workspace_2_ticket.display_id }, reply_note_params_hash)

        assert_response 403
      end
    end

    context 'when user without forward_ticket privilege on a workspace tries to forward a ticket' do
      it 'should return 403 and not allow the user to forward' do
        stub_private_api
        set_authorization_nil

        post :forward, construct_params({ id: @workspace_2_ticket.display_id, private_note_forward: true }, reply_note_params_hash)

        assert_response 403
        stub_public_api
      end
    end

    context 'when user without edit_conversation privilege on a workspace tries to delete a conversation' do
      it 'should return 403 and not allow the user to delete' do
        n = create_note(user_id: @agent.id, ticket_id: @workspace_2_ticket.id, source: 8)

        delete :destroy, construct_params({ id: n.id }, update_note_params_hash)

        assert_response 403
      end
    end
  end

  it 'should get ticket conversations and verify outgoing email failure field in response' do
    stub_private_api
    ticket = create_ticket
    note = create_note(user_id: @agent.id, ticket_id: ticket.id, source: 0)
    note.schema_less_note.header_info ||= {}
    note.schema_less_note.header_info[:email_conversation_failure] = true
    note.schema_less_note.save(validate: false)
    get :ticket_conversations, controller_params(id: ticket.display_id)
    response.status.should eql 200
    record = parse_response(response.body)['conversations'].first
    assert_equal note.id, record['id']
    assert_equal true, record['email_conversation_failure']
  ensure
    stub_public_api
  end

  it 'test reply creation with response_suggested parameter as true' do
    stub_private_api
    parent_ticket = create_ticket(ticket_params_hash)
    note_params_hash = reply_note_params_hash.merge(id: parent_ticket.display_id, response_suggested: true)
    post :reply, construct_params(note_params_hash)
    assert_response 201
    expect(parent_ticket.reload.response_suggestion_info[:generated]).to eq(true)
  ensure
    stub_public_api
  end

  it 'test reply creation with freddy_message_id parameter as not to be nil' do
    stub_private_api
    parent_ticket = create_ticket(ticket_params_hash)
    message_id = Faker::Lorem.characters(number: 10)
    note_params_hash = reply_note_params_hash.merge(id: parent_ticket.display_id, freddy_message_id: message_id)
    post :reply, construct_params(note_params_hash)
    assert_response 201
    expect(parent_ticket.reload.notes.last.freddy_message_id).to eq(message_id)
  end

  it 'test reply creation with acknowledgement_generated parameter as true' do
    stub_private_api
    parent_ticket = create_ticket(ticket_params_hash)
    note_params_hash = reply_note_params_hash.merge(id: parent_ticket.display_id, acknowledgement_generated: true)
    post :reply, construct_params(note_params_hash)
    assert_response 201
    expect(parent_ticket.reload.notes.last.intent_response_info[:acknowledgement_generated]).to eq(true)
  ensure
    stub_public_api
  end

  it 'test reply creation with followup_generated parameter as true' do
    stub_private_api
    parent_ticket = create_ticket(ticket_params_hash)
    note_params_hash = reply_note_params_hash.merge(id: parent_ticket.display_id, followup_generated: true)
    post :reply, construct_params(note_params_hash)
    assert_response 201
    expect(parent_ticket.reload.notes.last.intent_response_info[:followup_generated]).to eq(true)
  ensure
    stub_public_api
  end

  it 'test reply creation with confirm_resolution_generated parameter as true' do
    stub_private_api
    parent_ticket = create_ticket(ticket_params_hash)
    note_params_hash = reply_note_params_hash.merge(id: parent_ticket.display_id, confirm_resolution_generated: true)
    post :reply, construct_params(note_params_hash)
    assert_response 201
    expect(parent_ticket.reload.notes.last.intent_response_info[:confirm_resolution_generated]).to eq(true)
  ensure
    stub_public_api
  end

  it 'test reply creation with more_info_generated parameter as true' do
    stub_private_api
    parent_ticket = create_ticket(ticket_params_hash)
    note_params_hash = reply_note_params_hash.merge(id: parent_ticket.display_id, more_info_generated: true)
    post :reply, construct_params(note_params_hash)
    assert_response 201
    expect(parent_ticket.reload.notes.last.intent_response_info[:more_info_generated]).to eq(true)
  ensure
    stub_public_api
  end

  it 'should not throw an error if from_email is present in the current workspace' do
    stub_private_api
    Workspace.primary_workspace.make_current
    ticket = create_ticket
    params_hash = reply_note_params_hash.merge({ from_email: Workspace.current.email_configs.first.reply_email })
    post :reply, construct_params({ id: ticket.display_id }, params_hash)
    assert 201
  end

  it 'should throw an error if from_email is not present in the current workspace' do
    stub_private_api
    new_workspace = create_workspace
    Workspace.primary_workspace.make_current
    ticket = create_ticket
    params_hash = reply_note_params_hash.merge({ from_email: new_workspace.email_configs.first.reply_email })
    post :reply, construct_params({ id: ticket.display_id }, params_hash)
    assert 400
  end

  context '#reply from_email set' do
    it 'should auto-populate from_email from ticket reply_email_config when blank during reply' do
      stub_public_api
      ticket = create_ticket

      reply_email_config = ticket.reply_email_config
      expect(reply_email_config).to be_present
      expect(reply_email_config.reply_email).to be_present

      params_hash = reply_note_params_hash.except(:from_email)
      expect(params_hash[:from_email]).to be_blank

      post :reply, construct_params({ id: ticket.display_id }, params_hash)
      assert_response 201

      created_note = ticket.reload.notes.last
      expect(created_note).to be_present
      expect(created_note.from_email).to eq(ticket.reply_email_config.reply_email)
    end

    it 'should not override existing from_email when present during reply' do
      stub_public_api
      ticket = create_ticket

      custom_email_config = create_email_config({ workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
      params_hash = reply_note_params_hash.merge({ from_email: custom_email_config.reply_email })

      post :reply, construct_params({ id: ticket.display_id }, params_hash)
      assert_response 201

      created_note = ticket.reload.notes.last
      expect(created_note).to be_present
      expect(created_note.from_email).to eq(custom_email_config.reply_email)
    end

    it 'should not auto-populate from_email for create action even when blank' do
      stub_public_api
      ticket = create_ticket

      post :create, construct_params({ id: ticket.display_id }, create_note_params_hash)
      assert_response 201

      created_note = ticket.reload.notes.last
      expect(created_note).to be_present
      expect(created_note.from_email).to be_nil
    end
  end

  context 'email config id for conversations' do
    it 'set email config if for private note reply' do
      stub_private_api
      parent_ticket = create_ticket(ticket_params_hash)
      post :reply, construct_params(reply_note_params_hash.merge(id: parent_ticket.display_id, private_note_reply: true))
      assert_response 201
      expect(parent_ticket.reload.notes.last.email_config_id).not_to be_nil
    ensure
      parent_ticket.destroy
      stub_public_api
    end

    it 'email config should be nil for notes' do
      stub_private_api
      parent_ticket = create_ticket(ticket_params_hash)
      post :create, construct_params({ id: parent_ticket.display_id, body: Faker::Lorem.paragraph, private: true })
      assert_response 201
      expect(parent_ticket.reload.notes.last.email_config_id).to be_nil
    ensure
      parent_ticket.destroy
      stub_public_api
    end
  end

  context 'Ticket Response Suggester' do
    it 'test reply creation with response_suggested parameter as true' do
      stub_private_api
      set_authorization_nil
      parent_ticket = create_ticket(ticket_params_hash)
      note_params_hash = reply_note_params_hash.merge(id: parent_ticket.display_id, response_suggested: true)
      post :reply, construct_params(note_params_hash)
      assert_response 201
      expect(parent_ticket.reload.response_suggestion_info[:generated]).to eq(true)
    ensure
      stub_public_api
    end

    it 'test reply creation with cache response and response_suggested parameter as true ' do
      stub_private_api
      set_authorization_nil
      parent_ticket = create_ticket(ticket_params_hash)
      note_params_hash = reply_note_params_hash.merge(id: parent_ticket.display_id, response_suggested: true)
      key = Ticket::FreddyTicketConstants::REDIS_KEYS[:response_suggester] % {account_id: Account.current.id, ticket_display_id: parent_ticket.display_id, user_id: @agent.id}
      user_key = Ticket::FreddyTicketConstants::REDIS_KEYS[:response_suggester_user_ids] % {account_id: Account.current.id, ticket_display_id: parent_ticket.display_id}
      response_value = { generated_text: 'This is a response from ChatGPT', message_id: 'd34567', articles_used: [{'id': '123'}] }
      BaseRedis.add_to_hash(key, 'en', response_value.to_json)
      BaseRedis.sadd(user_key, @agent.id)
      post :reply, construct_params(note_params_hash)
      assert_response 201
      cache_response = BaseRedis.get_full_hash(key)['en']
      expect(cache_response).to be_nil
      expect(parent_ticket.reload.response_suggestion_info[:generated]).to eq(true)
    end

    it 'test reply creation with cache response and not response_suggested parameter as true' do
      stub_private_api
      set_authorization_nil
      parent_ticket = create_ticket(ticket_params_hash)
      note_params_hash = reply_note_params_hash.merge(id: parent_ticket.display_id)
      key = Ticket::FreddyTicketConstants::REDIS_KEYS[:response_suggester] % {account_id: Account.current.id, ticket_display_id: parent_ticket.display_id, user_id: @agent.id}
      user_key = Ticket::FreddyTicketConstants::REDIS_KEYS[:response_suggester_user_ids] % {account_id: Account.current.id, ticket_display_id: parent_ticket.display_id}
      response_value = { generated_text: 'This is a response from ChatGPT', message_id: 'd34567', articles_used: [{'id': '123'}] }
      BaseRedis.add_to_hash(key, 'en', response_value.to_json)
      BaseRedis.sadd(user_key, @agent.id)
      post :reply, construct_params(note_params_hash)
      assert_response 201
      cache_response = BaseRedis.get_full_hash(key)['en']
      expect(cache_response).not_to be_nil
    end

    it 'test reply creation with response_suggested parameter not present' do
      stub_private_api
      set_authorization_nil
      parent_ticket = create_ticket(ticket_params_hash)
      note_params_hash = reply_note_params_hash.merge(id: parent_ticket.display_id)
      post :reply, construct_params(note_params_hash)
      assert_response 201
      expect(parent_ticket.reload.response_suggestion_info).to be_empty
    ensure
      stub_public_api
    end
  end

  context 'Ticket Summary Suggester' do
    it 'test reply creation with conversation_from_summary parameter as true' do
      stub_private_api
      set_authorization_nil
      allow_any_instance_of(Account).to receive(:ticket_summary_enabled?).and_return(true)
      allow_any_instance_of(Helpdesk::Note).to receive(:non_system_user_note?).and_return(true)
      @agent.make_current
      parent_ticket = create_ticket(ticket_params_hash)
      parent_ticket.update_ticket_attributes({summary: 'Test Summary'})
      note_params_hash = reply_note_params_hash.merge(id: parent_ticket.display_id, conversation_from_summary: true)
      post :reply, construct_params(note_params_hash)
      assert_response 201
      expect(parent_ticket.reload.summary_info[:outdated]).to eq(false)
    ensure
      stub_public_api
    end

    it 'test reply creation with conversation_from_summary parameter not present' do
      stub_private_api
      set_authorization_nil
      allow_any_instance_of(Account).to receive(:ticket_summary_enabled?).and_return(true)
      allow_any_instance_of(Helpdesk::Note).to receive(:non_system_user_note?).and_return(true)
      @agent.make_current
      parent_ticket = create_ticket(ticket_params_hash)
      parent_ticket.update_ticket_attributes({summary: 'Test Summary'})
      note_params_hash = reply_note_params_hash.merge(id: parent_ticket.display_id)
      post :reply, construct_params(note_params_hash)
      assert_response 201
      expect(parent_ticket.reload.summary_info[:outdated]).to eq(true)
    ensure
      stub_public_api
    end

    it 'test reply creation with conversation_from_summary parameter as false' do
      stub_private_api
      set_authorization_nil
      allow_any_instance_of(Account).to receive(:ticket_summary_enabled?).and_return(true)
      allow_any_instance_of(Helpdesk::Note).to receive(:non_system_user_note?).and_return(true)
      @agent.make_current
      parent_ticket = create_ticket(ticket_params_hash)
      parent_ticket.update_ticket_attributes({summary: 'Test Summary'})
      note_params_hash = reply_note_params_hash.merge(id: parent_ticket.display_id, conversation_from_summary: false)
      post :reply, construct_params(note_params_hash)
      assert_response 201
      expect(parent_ticket.reload.summary_info[:outdated]).to eq(true)
    ensure
      stub_public_api
    end

    it 'Test public note create with conversation_from_summary parameter as true' do
      stub_private_api
      set_authorization_nil
      allow_any_instance_of(Account).to receive(:ticket_summary_enabled?).and_return(true)
      allow_any_instance_of(Helpdesk::Note).to receive(:non_system_user_note?).and_return(true)
      @agent.make_current
      parent_ticket = create_ticket(ticket_params_hash)
      parent_ticket.update_ticket_attributes({summary: 'Test Summary'})
      note_params_hash = create_note_params_hash.merge(id: parent_ticket.display_id, conversation_from_summary: true)
      post :create, construct_params(note_params_hash)
      assert_response 201
    end
  end

  context '#Ticket reply translation' do

    before do
      stub_private_api
      @agent.make_current
      @ticket_language = 'ar'
      @parent_ticket = create_ticket(ticket_params_hash)
      @parent_ticket.update_ticket_lang(@ticket_language)
    end

    context '#should save translated_language' do
      it 'when reply is not in ticket language' do
        note_params_hash = reply_note_params_hash.merge(id: @parent_ticket.display_id, detected_lang: 'fr', translate_reply: true)
        post :reply, construct_params(note_params_hash)
        assert_response 201
        expect(@parent_ticket.reload.notes.last.translated_lang).to be_eql(@ticket_language)
      end
    end

    context '#should not save translated_language' do
      it 'when reply is in unsupported lanugae and not in tkt language' do
        note_params_hash = reply_note_params_hash.merge(id: @parent_ticket.display_id, detected_lang: Language::UNSUPPORTED, translate_reply: true)
        post :reply, construct_params(note_params_hash)
        assert_response 201
        expect(@parent_ticket.reload.notes.last.translated_lang).to be_nil
      end

      it 'when reply is in tkt language' do
        note_params_hash = reply_note_params_hash.merge(id: @parent_ticket.display_id, detected_lang: 'ar', translate_reply: true)
        post :reply, construct_params(note_params_hash)
        assert_response 201
        expect(@parent_ticket.reload.notes.last.translated_lang).to be_nil
      end

      it 'when tkt is in unsupported lanugae' do
        parent_ticket = create_ticket(ticket_params_hash)
        parent_ticket.update_ticket_lang(Language::UNSUPPORTED)
        note_params_hash = reply_note_params_hash.merge(id: parent_ticket.display_id, detected_lang: 'ar', translate_reply: true)
        post :reply, construct_params(note_params_hash)
        assert_response 201
        expect(parent_ticket.reload.notes.last.translated_lang).to be_nil
      end

      it 'when translation is not required' do
        note_params_hash = reply_note_params_hash.merge(id: @parent_ticket.display_id, translate_reply: false)
        post :reply, construct_params(note_params_hash)
        assert_response 201
        expect(@parent_ticket.reload.notes.last.translated_lang).to be_nil
      end
    end

    it 'should throw error when reply translation related params are passed in public API' do
      stub_public_api
      note_params_hash = reply_note_params_hash.merge(id: @parent_ticket.display_id, detected_lang: 'fr', translate_reply: true)
      post :reply, construct_params(note_params_hash)
      response_body = JSON.parse(response.body)
      assert_response 400
      expect(response_body['errors'][0]['code']).to eq('invalid_field')
      expect(response_body['errors'][0]['message']).to eq(ErrorConstants::ERROR_MESSAGES[:invalid_field])
      expect(response_body['errors'][0]['field']).to eq('detected_lang')
      expect(response_body['errors'][1]['field']).to eq('translate_reply')
      stub_private_api
    end
  end

  context 'when account is MSP', account_mode: :msp do
    let(:role) { create_role(privilege_list: %w[manage_tickets csat_response_view]) }
    let(:global_workspace_id) { Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }
    let(:client) { create_client }
    let(:group) { create_group(@account, { workspace_id: global_workspace_id }) }
    let!(:user) { add_agent(@account, { role: role.id, user_roles_attributes: user_role_attributes, group_id: group_id, workspace_info: workspace_info }) }
    let(:ticket) { create_ticket({workspace_id: client.display_id}) }
    let!(:email_note) { create_note(user_id: user.id, ticket_id: ticket.id, source: Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['email']) }
    let!(:feedback_note) { create_note(user_id: user.id, ticket_id: ticket.id, source: Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['feedback']) }
    let(:expected_conversations_length_with_feedback) { 2 }
    let(:expected_conversations_length_without_feedback) { 1 }
    let!(:survey_result) { create_csat_survey_result(feedback_note.notable) }
    let(:group_id) { nil }
    let(:workspace_info) { [] }

    before do
      login_as(user)
    end

    describe '#ticket_conversations' do
      context 'when msp_client_acl is enabled' do
        before do
          @account.enable_msp_client_acl!
          # Stubbing the check_privilege and after_load_object methods to return true since the scope of these tests are to assert privileges for survey responses
          allow_any_instance_of(described_class).to receive(:check_privilege).and_return(true)
          allow_any_instance_of(described_class).to receive(:after_load_object).and_return(true)
          allow_any_instance_of(described_class).to receive(:verify_ticket_permission).and_return(true)
          allow_any_instance_of(Account).to(receive(:csat_survey_serv?).and_return(true))
          allow_any_instance_of(Csat::Proxy).to receive(:call).and_return(fd_response_builder(status: 200, body: { survey: {}, response: {} }))
        end

        after do
          @account.clear_msp_client_acl!
        end

        context 'when user has access to all clients' do
          let(:user_role_attributes) do
            [
              { role_id: role.id, workspace_id: global_workspace_id, assignment_scope: scope },
            ]
          end

          context 'when scope is entire_helpdesk' do
            let(:scope) { User::TOKEN_MAPPING_BY_KEY[:gl] }

            it 'returns all conversations of the ticket' do
              get :ticket_conversations, params: controller_params(id: ticket.display_id, include: 'feedback')[:params]
              expect(response).to have_http_status(:ok)
              expect(parsed_response['conversations'].length).to eq(expected_conversations_length_with_feedback)
            end
          end

          context 'when scope is specified_groups' do
            let(:scope) { User::TOKEN_MAPPING_BY_KEY[:spec_g] }
            let(:ticket) { create_ticket({workspace_id: client.display_id}, group) }
            let(:group_id) { group.id }

            it 'returns all conversations of the ticket' do
              get :ticket_conversations, params: controller_params(id: ticket.display_id, include: 'feedback')[:params]
              expect(response).to have_http_status(:ok)
              expect(parsed_response['conversations'].length).to eq(expected_conversations_length_with_feedback)
            end

            context 'when group is not assigned to the ticket' do
              let(:ticket) { create_ticket({workspace_id: client.display_id}) }

              it 'returns conversations without feedback' do
                get :ticket_conversations, params: controller_params(id: ticket.display_id, include: 'feedback')[:params]
                expect(response).to have_http_status(:ok)
                expect(parsed_response['conversations'].length).to eq(expected_conversations_length_without_feedback)
              end
            end
          end

          context 'when scope is member_groups' do
            let(:scope) { User::TOKEN_MAPPING_BY_KEY[:spec_g] }
            let(:ticket) { create_ticket({workspace_id: client.display_id}, group) }
            let(:group_id) { group.id }

            it 'returns all conversations of the ticket' do
              get :ticket_conversations, params: controller_params(id: ticket.display_id, include: 'feedback')[:params]
              expect(response).to have_http_status(:ok)
              expect(parsed_response['conversations'].length).to eq(expected_conversations_length_with_feedback)
            end

            context 'when group is not assigned to the ticket' do
              let(:ticket) { create_ticket({workspace_id: client.display_id}) }

              it 'returns conversations without feedback' do
                get :ticket_conversations, params: controller_params(id: ticket.display_id, include: 'feedback')[:params]
                expect(response).to have_http_status(:ok)
                expect(parsed_response['conversations'].length).to eq(expected_conversations_length_without_feedback)
              end
            end
          end

          context 'when scope is assigned_items' do
            let(:scope) { User::TOKEN_MAPPING_BY_KEY[:res] }
            let(:ticket) { create_ticket({workspace_id: client.display_id, responder_id: user.id}) }

            it 'returns all conversations of the ticket' do
              get :ticket_conversations, params: controller_params(id: ticket.display_id, include: 'feedback')[:params]
              expect(response).to have_http_status(:ok)
              expect(parsed_response['conversations'].length).to eq(expected_conversations_length_with_feedback)
            end

            context 'when responder is not assigned to the ticket' do
              let(:ticket) { create_ticket({workspace_id: client.display_id, responder_id: nil}) }

              it 'returns conversations without feedback' do
                get :ticket_conversations, params: controller_params(id: ticket.display_id, include: 'feedback')[:params]
                expect(response).to have_http_status(:ok)
                expect(parsed_response['conversations'].length).to eq(expected_conversations_length_without_feedback)
              end
            end
          end
        end

        context 'when user has access to both specific client and all clients' do
          let(:user_role_attributes) do
            [
              { role_id: role.id, workspace_id: client.display_id, assignment_scope: scope },
              { role_id: role.id, workspace_id: global_workspace_id, assignment_scope: scope },
            ]
          end

          context 'when scope is entire_helpdesk' do
            let(:scope) { User::TOKEN_MAPPING_BY_KEY[:gl] }

            it 'returns all conversations of the ticket' do
              get :ticket_conversations, params: controller_params(id: ticket.display_id, include: 'feedback')[:params]
              expect(response).to have_http_status(:ok)
              expect(parsed_response['conversations'].length).to eq(expected_conversations_length_with_feedback)
            end
          end

          context 'when scope is specified_groups' do
            let(:scope) { User::TOKEN_MAPPING_BY_KEY[:spec_g] }
            let(:ticket) { create_ticket({workspace_id: client.display_id}, group) }
            let(:group_id) { group.id }

            it 'returns all conversations of the ticket' do
              get :ticket_conversations, params: controller_params(id: ticket.display_id, include: 'feedback')[:params]
              expect(response).to have_http_status(:ok)
              expect(parsed_response['conversations'].length).to eq(expected_conversations_length_with_feedback)
            end

            context 'when group is not assigned to the ticket' do
              let(:ticket) { create_ticket({workspace_id: client.display_id}) }

              it 'returns conversations without feedback' do
                get :ticket_conversations, params: controller_params(id: ticket.display_id, include: 'feedback')[:params]
                expect(response).to have_http_status(:ok)
                expect(parsed_response['conversations'].length).to eq(expected_conversations_length_without_feedback)
              end
            end
          end

          context 'when scope is member_groups' do
            let(:scope) { User::TOKEN_MAPPING_BY_KEY[:spec_g] }
            let(:ticket) { create_ticket({workspace_id: client.display_id}, group) }
            let(:group_id) { group.id }

            it 'returns all conversations of the ticket' do
              get :ticket_conversations, params: controller_params(id: ticket.display_id, include: 'feedback')[:params]
              expect(response).to have_http_status(:ok)
              expect(parsed_response['conversations'].length).to eq(expected_conversations_length_with_feedback)
            end

            context 'when group is not assigned to the ticket' do
              let(:ticket) { create_ticket({workspace_id: client.display_id}) }

              it 'returns conversations without feedback' do
                get :ticket_conversations, params: controller_params(id: ticket.display_id, include: 'feedback')[:params]
                expect(response).to have_http_status(:ok)
                expect(parsed_response['conversations'].length).to eq(expected_conversations_length_without_feedback)
              end
            end
          end

          context 'when scope is assigned_items' do
            let(:scope) { User::TOKEN_MAPPING_BY_KEY[:res] }
            let(:ticket) { create_ticket({workspace_id: client.display_id, responder_id: user.id}) }

            it 'returns all conversations of the ticket' do
              get :ticket_conversations, params: controller_params(id: ticket.display_id, include: 'feedback')[:params]
              expect(response).to have_http_status(:ok)
              expect(parsed_response['conversations'].length).to eq(expected_conversations_length_with_feedback)
            end

            context 'when responder is not assigned to the ticket' do
              let(:ticket) { create_ticket({workspace_id: client.display_id, responder_id: nil}) }

              it 'returns conversations without feedback' do
                get :ticket_conversations, params: controller_params(id: ticket.display_id, include: 'feedback')[:params]
                expect(response).to have_http_status(:ok)
                expect(parsed_response['conversations'].length).to eq(expected_conversations_length_without_feedback)
              end
            end
          end
        end

        context "when user has access only to the ticket's client" do
          let(:user_role_attributes) do
            [
              { role_id: role.id, workspace_id: client.display_id, assignment_scope: scope },
            ]
          end

          context 'when scope is entire_helpdesk' do
            let(:scope) { User::TOKEN_MAPPING_BY_KEY[:gl] }

            it 'returns all conversations of the ticket' do
              get :ticket_conversations, params: controller_params(id: ticket.display_id, include: 'feedback')[:params]
              expect(response).to have_http_status(:ok)
              expect(parsed_response['conversations'].length).to eq(expected_conversations_length_with_feedback)
            end
          end

          context 'when scope is specified_groups' do
            let(:scope) { User::TOKEN_MAPPING_BY_KEY[:spec_g] }
            let(:ticket) { create_ticket({workspace_id: client.display_id}, group) }
            let(:group_id) { group.id }

            it 'returns all conversations of the ticket' do
              get :ticket_conversations, params: controller_params(id: ticket.display_id, include: 'feedback')[:params]
              expect(response).to have_http_status(:ok)
              expect(parsed_response['conversations'].length).to eq(expected_conversations_length_with_feedback)
            end

            context 'when group is not assigned to the ticket' do
              let(:ticket) { create_ticket({workspace_id: client.display_id}) }

              it 'returns conversations without feedback' do
                get :ticket_conversations, params: controller_params(id: ticket.display_id, include: 'feedback')[:params]
                expect(response).to have_http_status(:ok)
                expect(parsed_response['conversations'].length).to eq(expected_conversations_length_without_feedback)
              end
            end
          end

          context 'when scope is member_groups' do
            let(:scope) { User::TOKEN_MAPPING_BY_KEY[:spec_g] }
            let(:ticket) { create_ticket({workspace_id: client.display_id}, group) }
            let(:group_id) { group.id }

            it 'returns all conversations of the ticket' do
              get :ticket_conversations, params: controller_params(id: ticket.display_id, include: 'feedback')[:params]
              expect(response).to have_http_status(:ok)
              expect(parsed_response['conversations'].length).to eq(expected_conversations_length_with_feedback)
            end

            context 'when group is not assigned to the ticket' do
              let(:ticket) { create_ticket({workspace_id: client.display_id}) }

              it 'returns conversations without feedback' do
                get :ticket_conversations, params: controller_params(id: ticket.display_id, include: 'feedback')[:params]
                expect(response).to have_http_status(:ok)
                expect(parsed_response['conversations'].length).to eq(expected_conversations_length_without_feedback)
              end
            end
          end

          context 'when scope is assigned_items' do
            let(:scope) { User::TOKEN_MAPPING_BY_KEY[:res] }
            let(:ticket) { create_ticket({workspace_id: client.display_id, responder_id: user.id}) }

            it 'returns all conversations of the ticket' do
              get :ticket_conversations, params: controller_params(id: ticket.display_id, include: 'feedback')[:params]
              expect(response).to have_http_status(:ok)
              expect(parsed_response['conversations'].length).to eq(expected_conversations_length_with_feedback)
            end

            context 'when responder is not assigned to the ticket' do
              let(:ticket) { create_ticket({workspace_id: client.display_id, responder_id: nil}) }

              it 'returns conversations without feedback' do
                get :ticket_conversations, params: controller_params(id: ticket.display_id, include: 'feedback')[:params]
                expect(response).to have_http_status(:ok)
                expect(parsed_response['conversations'].length).to eq(expected_conversations_length_without_feedback)
              end
            end
          end
        end

        context 'when user has access to a different client' do
          let(:new_client) { create_client }
          let(:user_role_attributes) do
            [
              { role_id: role.id, workspace_id: new_client.display_id, assignment_scope: scope },
            ]
          end

          context 'when scope is entire_helpdesk' do
            let(:scope) { User::TOKEN_MAPPING_BY_KEY[:gl] }

            it 'returns conversations without feedback' do
              get :ticket_conversations, params: controller_params(id: ticket.display_id, include: 'feedback')[:params]
              expect(response).to have_http_status(:ok)
              expect(parsed_response['conversations'].length).to eq(expected_conversations_length_without_feedback)
            end
          end

          context 'when scope is specified_groups' do
            let(:scope) { User::TOKEN_MAPPING_BY_KEY[:spec_g] }
            let(:ticket) { create_ticket({workspace_id: client.display_id}, group) }
            let(:group_id) { group.id }

            it 'returns conversations without feedback' do
              get :ticket_conversations, params: controller_params(id: ticket.display_id, include: 'feedback')[:params]
              expect(response).to have_http_status(:ok)
              expect(parsed_response['conversations'].length).to eq(expected_conversations_length_without_feedback)
            end
          end

          context 'when scope is member_groups' do
            let(:scope) { User::TOKEN_MAPPING_BY_KEY[:spec_g] }
            let(:ticket) { create_ticket({workspace_id: client.display_id}, group) }
            let(:group_id) { group.id }

            it 'returns conversations without feedback' do
              get :ticket_conversations, params: controller_params(id: ticket.display_id, include: 'feedback')[:params]
              expect(response).to have_http_status(:ok)
              expect(parsed_response['conversations'].length).to eq(expected_conversations_length_without_feedback)
            end
          end
        end
      end
    end
  end

  context 'when account is MSP - Conversation operations', account_mode: :msp do
    context 'when msp_client_acl is enabled' do
      before do
        @account.enable_msp_client_acl!
      end

      after do
        @account.clear_msp_client_acl!
      end

      let(:role) { create_role(privilege_list: %w[manage_tickets reply_ticket forward_ticket edit_conversation]) }
      let(:global_workspace_id) { Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }
      let(:client) { create_client }
      let(:group) { create_group(@account, { workspace_id: global_workspace_id }) }
      let!(:user) { add_agent(@account, { role: role.id, user_roles_attributes: user_role_attributes, group_id: group.id, workspace_info: workspace_info }) }
      let(:sample_ticket) { create_ticket({workspace_id: client.display_id}) }
      let(:group_id) { nil }
      let(:workspace_info) { [] }

      before do
        login_as(user)
      end

      # Shared examples for conversation operations
      shared_examples 'successful reply conversation' do
        let(:reply_content) { Faker::Lorem.paragraph }

        before(:each) do
          stub_private_api
        end

        it 'successfully replies to conversation for accessible ticket' do
          post :create, construct_params(
            { id: sample_ticket.display_id },
            {
              body: reply_content,
              private: false
            }
          )
          expect(response).to have_http_status(:created)
          expect(parsed_response['conversation']).to be_present
          expect(parsed_response['conversation']['body']).to include(reply_content)
        end
      end

      shared_examples 'access denied for reply conversation' do
        let(:reply_content) { Faker::Lorem.paragraph }

        before(:each) do
          stub_private_api
        end

        it 'renders access denied for reply conversation on inaccessible ticket' do
          post :create, construct_params(
            { id: sample_ticket.display_id },
            {
              body: reply_content,
              private: false
            }
          )
          expect(response).to have_http_status(:forbidden)
          expect(parsed_response['code']).to eq('access_denied')
          expect(parsed_response['message']).to eq('You are not authorized to perform this action.')
        end
      end

      shared_examples 'successful forward conversation' do
        let(:forward_content) { Faker::Lorem.paragraph }
        let(:forward_email) { Faker::Internet.email }

        before(:each) do
          stub_private_api
        end

        it 'successfully forwards conversation for accessible ticket' do
          post :forward, construct_params(
            { id: sample_ticket.display_id },
            {
              body: forward_content,
              notify_emails: [forward_email]
            }
          )
          expect(response).to have_http_status(:created)
          expect(parsed_response['conversation']).to be_present
          expect(parsed_response['conversation']['body']).to include(forward_content)
        end
      end

      shared_examples 'access denied for forward conversation' do
        let(:forward_content) { Faker::Lorem.paragraph }
        let(:forward_email) { Faker::Internet.email }

        before(:each) do
          stub_private_api
        end

        it 'renders access denied for forward conversation on inaccessible ticket' do
          post :forward, construct_params(
            { id: sample_ticket.display_id },
            {
              body: forward_content,
              notify_emails: [forward_email]
            }
          )
          expect(response).to have_http_status(:forbidden)
          expect(parsed_response['code']).to eq('access_denied')
          expect(parsed_response['message']).to eq('You are not authorized to perform this action.')
        end
      end

      shared_examples 'successful delete conversation' do
        let(:conversation) { create_note(user_id: user.id, ticket_id: sample_ticket.id, source: Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['form']) }

        before(:each) do
          stub_private_api
        end

        it 'successfully deletes conversation for accessible ticket' do
          delete :destroy, construct_params(id: conversation.id)
          expect(response).to have_http_status(:no_content)
        end
      end

      shared_examples 'access denied for delete conversation' do
        let(:conversation) { create_note(user_id: user.id, ticket_id: sample_ticket.id, source: Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['form']) }

        before(:each) do
          stub_private_api
        end

        it 'renders access denied for delete conversation on inaccessible ticket' do
          delete :destroy, construct_params(id: conversation.id)
          expect(response).to have_http_status(:forbidden)
          expect(parsed_response['code']).to eq('access_denied')
          expect(parsed_response['message']).to eq('You are not authorized to perform this action.')
        end
      end

      # Shared examples for conversation scope behaviors
      shared_examples 'conversation scope behaviors' do
        context 'when scope is entire_helpdesk' do
          let(:scope) { User::TOKEN_MAPPING_BY_KEY[:gl] }

          include_examples 'successful reply conversation'
          include_examples 'successful forward conversation'
          include_examples 'successful delete conversation'
        end

        context 'when scope is specified_groups' do
          let(:scope) { User::TOKEN_MAPPING_BY_KEY[:spec_g] }
          let(:sample_ticket) { create_ticket({ workspace_id: client.display_id}, group) }
          let(:group_id) { group.id }

          include_examples 'successful reply conversation'
          include_examples 'successful forward conversation'
          include_examples 'successful delete conversation'

          context 'when group is not assigned to the tickets' do
            let(:sample_ticket) { create_ticket({workspace_id: client.display_id}) }

            let(:workspace_info) do
              [
                {
                  workspace_id: global_workspace_id,
                  observer_of: [],
                  member_of: [group_id],
                  roles: [{ role_id: role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['specified_groups'], group_id: group_id }]
                }
              ]
            end

            include_examples 'access denied for reply conversation'
            include_examples 'access denied for forward conversation'
            include_examples 'access denied for delete conversation'
          end
        end

        context 'when scope is assigned_items' do
          let(:scope) { User::TOKEN_MAPPING_BY_KEY[:res] }
          let(:sample_ticket) { create_ticket({workspace_id: client.display_id, responder_id: user.id}) }

          include_examples 'successful reply conversation'
          include_examples 'successful forward conversation'
          include_examples 'successful delete conversation'

          context 'when responder is not assigned to the tickets' do
            let(:sample_ticket) { create_ticket({workspace_id: client.display_id, responder_id: nil}) }

            include_examples 'access denied for reply conversation'
            include_examples 'access denied for forward conversation'
            include_examples 'access denied for delete conversation'
          end
        end

        context 'when scope is member_groups' do
          let(:scope) { User::TOKEN_MAPPING_BY_KEY[:all_g] }
          let(:sample_ticket) { create_ticket({workspace_id: client.display_id}, group) }
          let(:group_id) { group.id }

          include_examples 'successful reply conversation'
          include_examples 'successful forward conversation'
          include_examples 'successful delete conversation'

          context 'when group is not assigned to the tickets' do
            let(:sample_ticket) { create_ticket({workspace_id: client.display_id}) }

            include_examples 'access denied for reply conversation'
            include_examples 'access denied for forward conversation'
            include_examples 'access denied for delete conversation'
          end
        end
      end

      shared_examples 'conversation scope behaviors when user does not have access to client' do
        context 'when scope is entire_helpdesk' do
          let(:scope) { User::TOKEN_MAPPING_BY_KEY[:gl] }

          include_examples 'access denied for reply conversation'
          include_examples 'access denied for forward conversation'
          include_examples 'access denied for delete conversation'
        end

        context 'when scope is specified_groups' do
          let(:scope) { User::TOKEN_MAPPING_BY_KEY[:spec_g] }
          let(:sample_ticket) { create_ticket({workspace_id: client.display_id}, group) }
          let(:group_id) { group.id }

          include_examples 'access denied for reply conversation'
          include_examples 'access denied for forward conversation'
          include_examples 'access denied for delete conversation'
        end

        context 'when scope is assigned_items' do
          let(:scope) { User::TOKEN_MAPPING_BY_KEY[:res] }
          let(:sample_ticket) { create_ticket({workspace_id: client.display_id, responder_id: user.id}) }

          include_examples 'access denied for reply conversation'
          include_examples 'access denied for forward conversation'
          include_examples 'access denied for delete conversation'
        end

        context 'when scope is member_groups' do
          let(:scope) { User::TOKEN_MAPPING_BY_KEY[:all_g] }
          let(:sample_ticket) { create_ticket({workspace_id: client.display_id}, group) }
          let(:group_id) { group.id }

          include_examples 'access denied for reply conversation'
          include_examples 'access denied for forward conversation'
          include_examples 'access denied for delete conversation'
        end
      end

      describe 'Conversation Operations' do
        context 'when user has access to all clients' do
          let(:user_role_attributes) do
            [
              { role_id: role.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, assignment_scope: scope }
            ]
          end

          include_examples 'conversation scope behaviors'
        end

        context 'when user has access to both specific client and all clients' do
          let(:user_role_attributes) do
            [
              { role_id: role.id, workspace_id: client.display_id, assignment_scope: scope },
              { role_id: role.id, workspace_id: global_workspace_id, assignment_scope: scope }
            ]
          end

          include_examples 'conversation scope behaviors'
        end

        context "when user has access only to the ticket's client" do
          let(:user_role_attributes) do
            [
              { role_id: role.id, workspace_id: client.display_id, assignment_scope: scope }
            ]
          end

          include_examples 'conversation scope behaviors'
        end

        context 'when user has access to a different client' do
          let(:new_client) { create_client }
          let(:user_role_attributes) do
            [
              { role_id: role.id, workspace_id: new_client.display_id, assignment_scope: scope }
            ]
          end

          include_examples 'conversation scope behaviors when user does not have access to client'
        end
      end
    end
  end

  private
      def create_new_service_request(options = {})
        service_request = create_ticket({subject: 'Test ticket for collab Service Request', status: Ticket::TicketField::TicketStatus::OPEN, ticket_type: 'Service Request'})
        service_request.ticket_type = 'Service Request'
        service_request.requester_id = options[:requester_id] || User.first.id
        service_request.display_id = nil
        service_request.status = options[:status] if options[:status]
        service_request.workspace_id = options[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
        service_request.save!
        service_request
      end

      def build_request_item(status = Ticket::TicketField::TicketStatus::OPEN)
        service_category = create_service_category(workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
        @service_request = create_new_service_request({workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID , status: status})
        @doc_fixture_path = 'spec/fixtures/files/tables.docx'
        @attachment = create_attachment('itil_attachments', @doc_fixture_path)
        @document = create_doc_template(Workspace.primary_workspace, @attachment)
        catalog_item = create_service_item(service_category.id, {workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, template_id: @document.id, configs: {"attachment_mandatory":false}})
        @catalog_requested_item = create_catalog_requested_item(@service_request.id, catalog_item.id, 0, Catalog::ItemConstants::ITEM_TYPE[:document])
      end

      def create_attachment(attachment_type, fixture_path)
        file = fixture_file_upload(fixture_path, 'text/plain', :binary)
        attachment = Account.current.safe_send(attachment_type).build({content: file})
        attachment.content_file_size = Faker::Number.number(digits: 3)
        attachment.skip_virus_detection = true
        attachment.save
        attachment
      end

      def create_doc_template(workspace, attachment = nil)
        doc_template = workspace.document_templates.new(name: Faker::Lorem.words(number: 10).join(' '), description: Faker::Lorem.paragraph(sentence_count: 3), state: :active, account_id: Account.current.id)
        doc_template.attachment = attachment if attachment.present?
        doc_template.save
        doc_template
      end

      def create_service_category(ref_id = nil, **opts)
        category = Account.current.catalog_categories.first
        category
      end
end
