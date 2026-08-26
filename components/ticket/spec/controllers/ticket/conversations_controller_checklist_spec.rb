# frozen_string_literal: true
require_relative '../../spec_helper'

RSpec.describe Ticket::ConversationsController, 'checklist validation', type: :controller, v2_controller: true do
  routes { Ticket::Engine.routes }
  include ConversationsTestHelper
  include ControllerTestHelper
  include TicketHelper
  include Ticket::TicketsTestHelper
  include AttachmentHelper
  include WorkspacesHelper
  include WorkspaceHelper
  include Catalog::ItemHelper
  include EmailConfigsHelper

  before { setup }

  before_all do
    @ticket_agent = add_test_agent(@account, role: Role.find_by(name: 'IT Agent').id)
  end

  let(:ticket) { create_ticket(ticket_params_hash) }

  def wrap_cname(params)
    { conversation: params }
  end

  def reply_note_params_hash
    body = Faker::Lorem.paragraph
    email = [Faker::Internet.email, Faker::Internet.email]
    bcc_emails = [Faker::Internet.email, Faker::Internet.email]
    email_config = @account.email_configs.where(active: true).first || create_email_config
    { body: body, cc_emails: email, bcc_emails: bcc_emails, from_email: email_config.reply_email }
  end

  context 'Ticket Conversations private API' do
    before(:example) do
      login_as(@ticket_agent)
    end

    it 'reply_document returns 400 when checklist is incomplete' do
      build_request_item
      Catalog::RequestedDocument.new({template_id: @document.id, user_id: User.first.id, note_id: nil, active: true, requested_item_id: @catalog_requested_item.id}).save(validate: false)
      @attachment = create_attachment('attachments', @doc_fixture_path)
      @attachment.update(attachable_id: Catalog::RequestedDocument.last.id, attachable_type: 'Catalog::RequestedDocument')
      stub_private_api
      set_authorization_nil
      allow_any_instance_of(Catalog::RequestedItem).to receive(:checklist_completed?).and_return(false)
      params_hash = reply_note_params_hash
      post :reply_document, construct_params({ id: ticket.display_id }, params_hash.merge(requested_document_attributes: { requested_item_id: @catalog_requested_item.id, template_id: @document.id }))
      assert_response 400
      errors = JSON.parse(response.body)['errors'].first
      expect(errors['field']).to eql('stage')
      stub_public_api
    end

    it 'reply_document succeeds when checklist is completed' do
      build_request_item
      Catalog::RequestedDocument.new({template_id: @document.id, user_id: User.first.id, note_id: nil, active: true, requested_item_id: @catalog_requested_item.id}).save(validate: false)
      @attachment = create_attachment('attachments', @doc_fixture_path)
      @attachment.update(attachable_id: Catalog::RequestedDocument.last.id, attachable_type: 'Catalog::RequestedDocument')
      stub_private_api
      set_authorization_nil
      allow_any_instance_of(Catalog::RequestedItem).to receive(:checklist_completed?).and_return(true)
      params_hash = reply_note_params_hash
      post :reply_document, construct_params({ id: ticket.display_id }, params_hash.merge(requested_document_attributes: { requested_item_id: @catalog_requested_item.id, template_id: @document.id }))
      assert_response 200
      stub_public_api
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
    Account.current.catalog_categories.first
  end
end
