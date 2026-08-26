# frozen_string_literal: true

require 'spec_helper'
RSpec.describe Helpdesk::TicketNotifier, type: :mailer do
  include TicketHelper
  include NoteHelper
  include AttachmentHelper
  include S3Helper
  include Itil::ApprovalHelper
  include WorkspacesHelper
  include Itil::ApprovalsMicroserviceHelper

  let(:test_ticket) { create_ticket(cc_emails: ['andrea@freshservice.com']) }
  let(:test_approval_ticket) { create_ticket(ticket_type: 'Service Request', cc_emails: ['andrea@freshservice.com']) }
  let(:attachment) { create_private_sample_attachment }
  let(:test_user) { add_new_user(@account, { email: to_emails.first }) }
  let(:test_email) { Faker::Internet.email }
  let(:to_emails) { [Faker::Internet.email, Faker::Internet.email] }
  let(:to_emails_more) { [Faker::Internet.email, Faker::Internet.email, Faker::Internet.email, Faker::Internet.email, Faker::Internet.email, Faker::Internet.email, Faker::Internet.email, Faker::Internet.email, Faker::Internet.email, Faker::Internet.email, Faker::Internet.email, Faker::Internet.email, Faker::Internet.email] }
  let(:test_note_more_emails) { create_note({ source: test_ticket.source, ticket_id: test_ticket.id, body: Faker::Name.name, user_id: test_user.id, to_emails: to_emails, from_email: Faker::Internet.email, cc_emails: to_emails_more, bcc_emails: [Faker::Internet.email] }) }
  let(:test_note) { create_note({ source: test_ticket.source, ticket_id: test_ticket.id, body: Faker::Name.name, user_id: test_user.id, to_emails: to_emails, from_email: Faker::Internet.email, cc_emails: [Faker::Internet.email], bcc_emails: [Faker::Internet.email] }) }
  let(:test_note_with_inline) { create_note({ source: test_ticket.source, ticket_id: test_ticket.id, user_id: test_user.id, to_emails: to_emails, from_email: Faker::Internet.email, cc_emails: [Faker::Internet.email], bcc_emails: [Faker::Internet.email], body_html: "<img src=\"#{attachment.inline_url}\" alt=\"Inline image 1\" data-id=\"#{attachment.id}\">", body: "<img src=\"#{attachment.inline_url}\" alt=\"Inline image 1\" data-id=\"#{attachment.id}\">" }) }
  let(:test_note_with_inline_data_fileid) { create_note({ source: test_ticket.source, ticket_id: test_ticket.id, user_id: test_user.id, to_emails: to_emails, from_email: Faker::Internet.email, cc_emails: [Faker::Internet.email], bcc_emails: [Faker::Internet.email], body_html: "<img src=\"#{attachment.inline_url}\" alt=\"Inline image 1\" data-fileid=\"#{attachment.id}\">", body: "<img src=\"#{attachment.inline_url}\" alt=\"Inline image 1\" data-fileid=\"#{attachment.id}\">" }) }
  let(:test_note_with_inline_wrong_attachment_id) { create_note({ source: test_ticket.source, ticket_id: test_ticket.id, user_id: test_user.id, to_emails: to_emails, from_email: Faker::Internet.email, cc_emails: [Faker::Internet.email], bcc_emails: [Faker::Internet.email], body_html: "<div><img src=\"https://testurl.com\" alt=\"Inline image 2\" data-id=\"11222222\"><img src=\"#{attachment.inline_url}\" alt=\"Inline image 3\" data-id=\"11222222\"><img src=\"#{attachment.inline_url}\" alt=\"Inline image 1\" data-id=\"#{attachment.id}\"></div>", body: "<div><img src=\"https://testurl.com\" alt=\"Inline image 1\" data-id=\"11222222\"><img src=\"#{attachment.inline_url}\" alt=\"Inline image 3\" data-id=\"11222222\"><img src=\"#{attachment.inline_url}\" alt=\"Inline image 1\" data-id=\"#{attachment.id}\"><div>" }) }
  let(:test_note_with_inline_wrong_attachment_object) { create_note({ source: test_ticket.source, ticket_id: test_ticket.id, user_id: test_user.id, to_emails: to_emails, from_email: Faker::Internet.email, cc_emails: [Faker::Internet.email], bcc_emails: [Faker::Internet.email], body_html: "<div><img src=\"cid:122sder344\" alt=\"Inline image 2\" data-id=\"11222222\"><img src=\"#{attachment.inline_url}\" alt=\"Inline image 1\" data-id=\"#{attachment.id}\"></div>", body: "<div><img src=\"cid:122sder344\" alt=\"Inline image 2\" data-id=\"11222222\"><img src=\"#{attachment.inline_url}\" alt=\"Inline image 1\" data-id=\"#{attachment.id}\"><div>" }) }
  let(:test_note_with_inline_src_nil) { create_note({ source: test_ticket.source, ticket_id: test_ticket.id, user_id: test_user.id, to_emails: to_emails, from_email: Faker::Internet.email, cc_emails: [Faker::Internet.email], bcc_emails: [Faker::Internet.email], body_html: "<img alt=\"Inline image 1\" data-id=\"#{attachment.id}\">", body: "<img alt=\"Inline image 1\" data-id=\"#{attachment.id}\">" }) }
  let(:test_note_with_inline_token_nil) { create_note({ source: test_ticket.source, ticket_id: test_ticket.id, user_id: test_user.id, to_emails: to_emails, from_email: Faker::Internet.email, cc_emails: [Faker::Internet.email], bcc_emails: [Faker::Internet.email], body_html: "<img src=\"#{(attachment.inline_url.split("="))[0]}\" alt=\"Inline image 1\" data-id=\"#{attachment.id}\">", body: "<img src=\"#{(attachment.inline_url.split("="))[0]}\" alt=\"Inline image 1\" data-id=\"#{attachment.id}\">" }) }
  let(:email_to_requester) { described_class.email_to_requester(test_ticket, Faker::Name.name ) }
  let(:internal_email) { described_class.internal_email(test_ticket, to_emails, Faker::Name.name) }
  let(:forward_email) { described_class.forward(test_ticket, test_note) }
  let(:forward_email_more) { described_class.forward(test_ticket, test_note_more_emails) }
  let(:forward_email_with_inline_attachment) { described_class.forward(test_ticket, test_note_with_inline) }
  let(:forward_email_with_inline_attachment_data_fileid) { described_class.forward(test_ticket, test_note_with_inline_data_fileid) }
  let(:forward_email_with_inline_attachment_src_nil) { described_class.forward(test_ticket, test_note_with_inline_src_nil) }
  let(:forward_email_with_inline_attachment_token_nil) { described_class.forward(test_ticket, test_note_with_inline_token_nil) }
  let(:notify_comment) { described_class.notify_comment(test_ticket, test_note, test_email, { notify_emails: to_emails }) }
  let(:notify_by_email) { described_class.notify_by_email(EmailNotification::REPLIED_BY_REQUESTER, test_ticket, test_note) }
  let(:notify_sharers) { described_class.notify_sharers(EmailNotification::SERVICE_REQUEST_APPROVED_OR_REJECTED_CC, test_approval_ticket, create_service_request_approval(approvable: test_approval_ticket, status: 1), test_user.id ) }
  let(:notify_sharers_new) { described_class.notify_sharers(EmailNotification::NEW_TICKET, test_ticket ) }
  let(:notification) { double('EmailNotification', dynamic_notification_templates: dynamic_templates) }
  let(:dynamic_templates) { double('DynamicNotificationTemplates') }
  let(:deliver_requester_notification) { described_class.deliver_requester_notification(test_ticket.requester, [], notification, test_ticket, nil, to_emails.first ) }
  let(:send_sharer_email) { described_class.send_sharer_email( ticket_id: test_ticket.id, user_id: test_user.id, shared_user_ids: [test_user.id] ) }
  let(:notify_sender_for_invalid_domain) { described_class.notify_sender_for_invalid_domain(sender_email: to_emails.first, portal_email: to_emails.last,  ws_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }
  let(:notify_sender_for_invalid_domain_with_support_email) { described_class.notify_sender_for_invalid_domain(sender_email: @account.primary_email_config.reply_email, portal_email: to_emails.last,  ws_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }

  let(:contact_code_notification_without_ws) { described_class.contact_code_notification({ sender_email: 'sample@freshservice.com', portal_email: 'it@localhost.freshgenie.com', header_subject_key: 'mailer_notifier_subject.ticket_not_created', render_file: 'looping_issue_admin_notification.html', user_language: 'en'}, ['sample@freshservice.com']) }

  let(:reply) { described_class.reply(test_ticket, test_note) }

  def create_sr_approved_cc_notification(workspace_id)
    Account.current.email_notifications.create(
      notification_type: EmailNotification::SERVICE_REQUEST_APPROVED_OR_REJECTED_CC,
      requester_notification: true,
      agent_notification: true,
      requester_template: '<p>Hi<br /><br />The service request shared with you has been {{service_request_approval}} by {{approval.last_approver_name}}<br />Ticket: {{ticket.id}} - {{ticket.subject}} <br />Description: {{ticket.description}}<br />Requester: {{ticket.requester.name}}<br /><br />To view the status of the ticket or add comments, please visit<br />{{ticket.public_url}}<br /><br />Sincerely,{{service_desk_name}}</p>',
      requester_subject_template: 'Service Request Approved/Rejected - [{{ticket.id}}] {{ticket.subject}}',
      workspace_id: workspace_id
    )
  end

  it 'render email_to_requester - email template' do
    expect(email_to_requester.subject).to eq("Re: #{test_ticket.subject}")
    expect(email_to_requester.to.first).to eq(test_ticket.requester.email)
  end

  it 'render internal_email - email template' do
    expect(internal_email.subject).to eq("Re: #{test_ticket.subject}")
    expect(internal_email.to).to eq(to_emails)
  end

  it 'render forward - email template' do
    expect(forward_email.subject).to eq("Fwd: #{test_ticket.subject}")
    expect(forward_email.to).to eq(to_emails)
    expect(forward_email.body.encoded).to include(test_note.full_text)
  end

  it 'render reply with translated reply content' do
    allow_any_instance_of(Helpdesk::Note).to receive(:translated_body_html).and_return('Ce contenu est en anglais')
    allow_any_instance_of(Helpdesk::Note).to receive(:conv_store_id).and_return(rand(10**10))
    test_note.translated_lang = 'fr'
    test_note.detected_lang = 'en'
    test_note.save!
    expect(reply.subject).to eq("Re: #{test_ticket.subject}")
    expect(reply.body.encoded).to include(test_note.translated_body_html)
  end

  it 'render reply with attachment' do
    ticket = create_ticket(cc_emails: ['andrea@freshservice.com'])
    attachment = build_attachment({type: 'Helpdesk::Note'})
    note = create_note({ source: 7, ticket_id: ticket.id, body: Faker::Name.name, user_id: test_user.id, to_emails: to_emails, from_email: Faker::Internet.email, cc_emails: [Faker::Internet.email], bcc_emails: [Faker::Internet.email] })
    attachment.attachable_id = note.id
    attachment.save
    DocumentTemplate.upsert({ workspace_id: Workspace.primary_workspace.id, name: Faker::Lorem.words(number: 10).join(' '), description: Faker::Lorem.paragraph(sentence_count: 3), state: :active, account_id: @account.id, restricted: true })
    doc_template = DocumentTemplate.find_by(account_id: @account.id, state: :active, restricted: true, workspace_id: Workspace.primary_workspace.id)
    Catalog::RequestedDocument.upsert({ template_id: doc_template.id, user_id: test_user.id, note_id: note.id, active: true, requested_item_id: Catalog::RequestedItem.first.id, account_id: Account.current.id })
    response = described_class.new.reply(ticket, note)
    expect(response).not_to be_nil
  end

  it 'render reply with attachment and update reply_note_attachments_type' do
    ticket = create_ticket(cc_emails: ['andrea@freshservice.com'])
    attachment = build_attachment({type: 'Helpdesk::Note'})
    note = create_note({ source: 7, ticket_id: ticket.id, body: Faker::Name.name, user_id: test_user.id, to_emails: to_emails, from_email: Faker::Internet.email, cc_emails: [Faker::Internet.email], bcc_emails: [Faker::Internet.email] })
    attachment.attachable_id = note.id
    attachment.attachable_type = 'Helpdesk::Note'
    attachment.save
    DocumentTemplate.upsert({ workspace_id: Workspace.primary_workspace.id, name: Faker::Lorem.words(number: 10).join(' '), description: Faker::Lorem.paragraph(sentence_count: 3), state: :active, account_id: @account.id, restricted: false })
    doc_template = DocumentTemplate.find_by(account_id: @account.id, state: :active, restricted: false, workspace_id: Workspace.primary_workspace.id)
    Catalog::RequestedDocument.upsert({ template_id: doc_template.id, user_id: test_user.id, note_id: note.id, active: true, requested_item_id: Catalog::RequestedItem.first.id, account_id: Account.current.id })
    response = described_class.new.reply(ticket, note)
    expect(response).not_to be_nil
  end

  it 'render reply without translated reply content when conv_store_id is nil' do
    allow_any_instance_of(Helpdesk::Note).to receive(:translated_body_html).and_return('Ce contenu est en anglais')
    expect(reply.subject).to eq("Re: #{test_ticket.subject}")
    expect(reply.body.encoded).not_to include(test_note.translated_body_html)
  end

  it 'render forward - email template blocked by spam watcher due to high email count' do
    begin
      BaseRedis::SpamWatcher.srem(Redis::RedisKeys::SPAM_EMAIL_ACCOUNTS, @account.id)
      allow_any_instance_of(Account).to receive(:created_at).and_return(Time.zone.now)
      allow_any_instance_of(Subscription).to receive(:trial?).and_return(true)
      expect(forward_email_more.subject).to eq(nil)
    ensure
      BaseRedis::SpamWatcher.srem(Redis::RedisKeys::SPAM_EMAIL_ACCOUNTS, @account.id)
    end
  end

  it 'render forward - email template not blocked by spam watcher' do
    allow_any_instance_of(Account).to receive(:created_at).and_return(Time.zone.now)
    allow_any_instance_of(Subscription).to receive(:trial?).and_return(true)
    expect(forward_email.subject).to eq("Fwd: #{test_ticket.subject}")
    expect(forward_email.to).to eq(to_emails)
    expect(forward_email.body.encoded).to include(test_note.full_text)
  end

  it 'render forward - email template with inline src nil' do
    begin
      @account.add_feature(:private_inline)
      expect(forward_email_with_inline_attachment_src_nil.subject).to eq("Fwd: #{test_ticket.subject}")
      expect(forward_email_with_inline_attachment_src_nil.to).to eq(to_emails)
      expect(forward_email_with_inline_attachment_src_nil.body.encoded).to include(test_note_with_inline_src_nil.full_text)
    ensure
      @account.remove_feature(:private_inline)
    end
  end

  it 'render forward - email template with private inline attachment' do
    begin
      @account.add_feature(:private_inline)
      file = Tempfile.new('test_attachment')
      allow_any_instance_of(URI::HTTPS).to receive(:open).and_return(file)
      expect(forward_email_with_inline_attachment.subject).to eq("Fwd: #{test_ticket.subject}")
      expect(forward_email_with_inline_attachment.to).to eq(to_emails)
      expect(forward_email_with_inline_attachment.body.encoded).to include(test_note_with_inline.full_text)
    ensure
      @account.remove_feature(:private_inline)
    end
  end

  it 'render forward - email template with private inline attachment when data-fileid has attachment id' do
    begin
      @account.add_feature(:private_inline)
      file = Tempfile.new('test_attachment')
      allow_any_instance_of(URI::HTTPS).to receive(:open).and_return(file)
      expect(forward_email_with_inline_attachment_data_fileid.subject).to eq("Fwd: #{test_ticket.subject}")
      expect(forward_email_with_inline_attachment_data_fileid.to).to eq(to_emails)
      expect(forward_email_with_inline_attachment_data_fileid.body.encoded).to include(test_note_with_inline_data_fileid.full_text)
    ensure
      @account.remove_feature(:private_inline)
    end
  end

  it 'render forward - email template with private inline attachment with wrong attachment id' do
    begin
      @account.add_feature(:private_inline)
      file = Tempfile.new('test_attachment')
      allow_any_instance_of(URI::HTTPS).to receive(:open).and_return(file)
      allow_any_instance_of(ActionMailer::MessageDelivery).to receive(:deliver_now).and_raise(Net::SMTPFatalError.new('max message size exceeded'))
      formward_email = described_class.forward(test_ticket, test_note_with_inline_wrong_attachment_id)
      expect { formward_email.deliver_custom }.to raise_error Net::SMTPFatalError
    ensure
      @account.remove_feature(:private_inline)
    end
  end

  it 'render forward - email template with private inline attachment with wrong attachment and without attachment object id' do
    begin
      @account.add_feature(:private_inline)
      file = Tempfile.new('test_attachment')
      allow_any_instance_of(URI::HTTPS).to receive(:open).and_return(file)
      allow_any_instance_of(ActionMailer::MessageDelivery).to receive(:deliver_now).and_raise(Net::SMTPFatalError.new('max message size exceeded'))
      formward_email = described_class.forward(test_ticket, test_note_with_inline_wrong_attachment_object)
      expect { formward_email.deliver_custom }.to raise_error Net::SMTPFatalError
    ensure
      @account.remove_feature(:private_inline)
    end
  end

  it 'render forward - email template with private inline attachment with compress image' do
    begin
      @account.add_feature(:private_inline)
      file = Tempfile.new('test_attachment')
      attach = create_private_sample_attachment
      test_note = create_note({ source: test_ticket.source, ticket_id: test_ticket.id, user_id: test_user.id, to_emails: to_emails, from_email: Faker::Internet.email, cc_emails: [Faker::Internet.email], bcc_emails: [Faker::Internet.email], body_html: "<img src=\"#{attach.inline_url}\" alt=\"Inline image 1\" data-id=\"#{attach.id}\">", body: "<img src=\"#{attach.inline_url}\" alt=\"Inline image 1\" data-id=\"#{attach.id}\">" })
      allow_any_instance_of(ActionMailer::MessageDelivery).to receive(:deliver_now).and_raise(Net::SMTPFatalError.new('max message size exceeded'))
      allow_any_instance_of(URI::HTTPS).to receive(:open).and_return(file)
      forward_email_with_inline_attachment = described_class.forward(test_ticket, test_note)
      expect { forward_email_with_inline_attachment.deliver_custom }.to raise_error Net::SMTPFatalError
    ensure
      @account.remove_feature(:private_inline)
    end
  end

  it 'render forward - email template with private inline attachment with compress image with data fileid' do
    begin
      @account.add_feature(:private_inline)
      file = Tempfile.new('test_attachment')
      attach = create_private_sample_attachment
      test_note = create_note({ source: test_ticket.source, ticket_id: test_ticket.id, user_id: test_user.id, to_emails: to_emails, from_email: Faker::Internet.email, cc_emails: [Faker::Internet.email], bcc_emails: [Faker::Internet.email], body_html: "<img src=\"#{attach.inline_url}\" alt=\"Inline image 1\" data-id=\"#{attach.id}\">", body: "<img src=\"#{attach.inline_url}\" alt=\"Inline image 1\" data-id=\"#{attach.id}\">" })
      allow_any_instance_of(ActionMailer::MessageDelivery).to receive(:deliver_now).and_raise(Net::SMTPFatalError.new('max message size exceeded'))
      allow_any_instance_of(URI::HTTPS).to receive(:open).and_return(file)
      forward_email_with_inline_attachment_data_fileid = described_class.forward(test_ticket, test_note)
      expect { forward_email_with_inline_attachment_data_fileid.deliver_custom }.to raise_error Net::SMTPFatalError
    ensure
      @account.remove_feature(:private_inline)
    end
  end

  it 'render forward - email template with private inline attachment with compress image Timeout Error' do
    begin
      @account.add_feature(:private_inline)
      file = Tempfile.new('test_attachment')
      attach = create_private_sample_attachment
      test_note = create_note({ source: test_ticket.source, ticket_id: test_ticket.id, user_id: test_user.id, to_emails: to_emails, from_email: Faker::Internet.email, cc_emails: [Faker::Internet.email], bcc_emails: [Faker::Internet.email], body_html: "<img src=\"#{attach.inline_url}\" alt=\"Inline image 1\" data-id=\"#{attach.id}\">", body: "<img src=\"#{attach.inline_url}\" alt=\"Inline image 1\" data-id=\"#{attach.id}\">" })
      allow_any_instance_of(ActionMailer::MessageDelivery).to receive(:deliver_now).and_raise(Net::SMTPFatalError.new('max message size exceeded'))
      allow_any_instance_of(URI::HTTPS).to receive(:open).and_return(file)
      allow(CloudAdapter::Storage).to receive(:store).and_raise(Timeout::Error)
      formward_email = described_class.forward(test_ticket, test_note)
      expect { formward_email.deliver_custom }.to raise_error Net::SMTPFatalError
    ensure
      @account.remove_feature(:private_inline)
    end
  end

  it 'render forward - email template with private inline attachment with compress image Standard Error' do
    begin
      @account.add_feature(:private_inline)
      file = Tempfile.new('test_attachment')
      attach = create_private_sample_attachment
      test_note = create_note({ source: test_ticket.source, ticket_id: test_ticket.id, user_id: test_user.id, to_emails: to_emails, from_email: Faker::Internet.email, cc_emails: [Faker::Internet.email], bcc_emails: [Faker::Internet.email], body_html: "<img src=\"#{attach.inline_url}\" alt=\"Inline image 1\" data-id=\"#{attach.id}\">", body: "<img src=\"#{attach.inline_url}\" alt=\"Inline image 1\" data-id=\"#{attach.id}\">" })
      allow_any_instance_of(ActionMailer::MessageDelivery).to receive(:deliver_now).and_raise(Net::SMTPFatalError.new('max message size exceeded'))
      allow_any_instance_of(URI::HTTPS).to receive(:open).and_return(file)
      allow(CloudAdapter::Storage).to receive(:store).and_raise(StandardError)
      formward_email = described_class.forward(test_ticket, test_note)
      expect { formward_email.deliver_custom }.to raise_error Net::SMTPFatalError
    ensure
      @account.remove_feature(:private_inline)
    end
  end

  it 'render forward - email template with private inline attachment with compress file exists' do
    begin
      @account.add_feature(:private_inline)
      file = Tempfile.new('test_attachment')
      attach = create_private_sample_attachment
      test_note = create_note({ source: test_ticket.source, ticket_id: test_ticket.id, user_id: test_user.id, to_emails: to_emails, from_email: Faker::Internet.email, cc_emails: [Faker::Internet.email], bcc_emails: [Faker::Internet.email], body_html: "<img src=\"#{attach.inline_url}\" alt=\"Inline image 1\" data-id=\"#{attach.id}\">", body: "<img src=\"#{attach.inline_url}\" alt=\"Inline image 1\" data-id=\"#{attach.id}\">" })
      allow_any_instance_of(ActionMailer::MessageDelivery).to receive(:deliver_now).and_raise(Net::SMTPFatalError.new('max message size exceeded'))
      allow_any_instance_of(URI::HTTPS).to receive(:open).and_return(file)
      allow(CloudAdapter::Storage).to receive(:exists?).and_return(true)
      allow(CloudAdapter::Storage).to receive(:read).and_return(File.read('spec/fixtures/files/image33kb.jpg'))
      formward_email = described_class.forward(test_ticket, test_note)
      expect { formward_email.deliver_custom }.to raise_error Net::SMTPFatalError
    ensure
      @account.remove_feature(:private_inline)
    end
  end

  it 'render forward - email template with private inline attachment with Timeout error' do
    begin
      @account.add_feature(:private_inline)
      file = Tempfile.new('test_attachment')
      attach = create_private_sample_attachment
      test_note = create_note({ source: test_ticket.source, ticket_id: test_ticket.id, user_id: test_user.id, to_emails: to_emails, from_email: Faker::Internet.email, cc_emails: [Faker::Internet.email], bcc_emails: [Faker::Internet.email], body_html: "<img src=\"#{attach.inline_url}\" alt=\"Inline image 1\" data-id=\"#{attach.id}\">", body: "<img src=\"#{attach.inline_url}\" alt=\"Inline image 1\" data-id=\"#{attach.id}\">" })
      allow(Timeout).to receive(:timeout).and_raise(Timeout::Error)
      allow_any_instance_of(URI::HTTPS).to receive(:open).and_return(file)
      forward_email_with_inline_attachment = described_class.forward(test_ticket, test_note)
      expect(forward_email_with_inline_attachment.subject).to eq("Fwd: #{test_ticket.subject}")
      expect(forward_email_with_inline_attachment.to).to eq(to_emails)
      expect(forward_email_with_inline_attachment.body.encoded).to include(test_note.full_text)
    ensure
      @account.remove_feature(:private_inline)
    end
  end

  it 'render forward - email template with private inline attachment with Standard error' do
    begin
      @account.add_feature(:private_inline)
      file = Tempfile.new('test_attachment')
      attach = create_private_sample_attachment
      test_note = create_note({ source: test_ticket.source, ticket_id: test_ticket.id, user_id: test_user.id, to_emails: to_emails, from_email: Faker::Internet.email, cc_emails: [Faker::Internet.email], bcc_emails: [Faker::Internet.email], body_html: "<img src=\"#{attach.inline_url}\" alt=\"Inline image 1\" data-id=\"#{attach.id}\">", body: "<img src=\"#{attach.inline_url}\" alt=\"Inline image 1\" data-id=\"#{attach.id}\">" })
      allow(Timeout).to receive(:timeout).and_raise(StandardError)
      allow_any_instance_of(URI::HTTPS).to receive(:open).and_return(file)
      forward_email_with_inline_attachment = described_class.forward(test_ticket, test_note)
      expect(forward_email_with_inline_attachment.subject).to eq("Fwd: #{test_ticket.subject}")
      expect(forward_email_with_inline_attachment.to).to eq(to_emails)
      expect(forward_email_with_inline_attachment.body.encoded).to include(test_note.full_text)
    ensure
      @account.remove_feature(:private_inline)
    end
  end

  it 'render notify_by_email - email template' do
    begin
      test_ticket.update(responder: test_user)
      mock_smtp = MockSMTP.new
      allow_any_instance_of(Mail::Message).to receive(:delivery_method).and_return(mock_smtp)
      notify_by_email
      delivered_mails = mock_smtp.delivered_mails
      expect(delivered_mails.first.subject).to eq("New Reply Received - #{test_ticket.subject}")
      expect(delivered_mails.first.to.first).to eq(test_ticket.responder.email)
    ensure
      mock_smtp.clear_mails
    end
  end

  context 'MSP agent notification', account_mode: :msp do
    def msp_setup
      setup_account_features
      setup_user_context
      setup_portal_context
    end

    private

    def setup_account_features
      allow_any_instance_of(Account).to receive(:skip_portal_cname_chk?).and_return(false)
      allow_any_instance_of(Account).to receive(:features_included?).with(anything).and_call_original
      allow_any_instance_of(Account).to receive(:features_included?).with(:multiple_portals).and_return(true)
      allow(Rails.env).to receive(:staging?).and_return(true)
    end

    def setup_user_context
      test_user.make_current
      allow_any_instance_of(User).to receive(:member_workspaces).and_return([test_ticket.workspace])
    end

    def setup_portal_context
      allow_any_instance_of(Portal).to receive(:create_cert).and_return(true)
      allow_any_instance_of(Portal).to receive(:enqueue_ssl_status_poller).and_return(true)
    end

    before(:each) do
      msp_setup
      create_client_portal(@account, { workspace: test_ticket.workspace })
    end

    it 'render notify_by_email - email template with MSP accounts' do
      begin
        test_ticket.update(responder: test_user)
        allow(test_user).to receive(:member_workspaces).and_return([test_ticket.workspace])
        mock_smtp = MockSMTP.new
        allow_any_instance_of(Mail::Message).to receive(:delivery_method).and_return(mock_smtp)
        notify_by_email
        delivered_mails = mock_smtp.delivered_mails
        expect(delivered_mails.first.subject).to eq("New reply received: #{test_ticket.subject}")
      ensure
        mock_smtp.clear_mails
      end
    end
  end

  it 'render notify_sharers - email template service request' do
    begin
      @account.add_feature(:private_inline)
      test_ticket.update(responder: test_user)
      mock_smtp = MockSMTP.new
      allow_any_instance_of(Mail::Message).to receive(:delivery_method).and_return(mock_smtp)
      create_sr_approved_cc_notification(test_ticket.workspace_id)
      notification = @account.email_notifications.find_by(notification_type:  EmailNotification::SERVICE_REQUEST_APPROVED_OR_REJECTED_CC)
      notification.requester_subject_template = 'Service Request Approved/Rejected - [{{ticket.id}}] {{ticket.subject}}'
      notification.notification_type = EmailNotification::SERVICE_REQUEST_APPROVED_OR_REJECTED_CC
      notification.requester_notification = true
      notification.save!
      notify_sharers
      delivered_mails = mock_smtp.delivered_mails
      (delivered_mails.first.subject.include?'Service Request Approved/Rejected').should be true
      expect(delivered_mails.size).to eq(1)
      expect(delivered_mails.first.html_part.decoded).to include('The service request shared with you has been Not Requested by Support')
    ensure
      mock_smtp.clear_mails
    end
  end

  it 'should send mail with the approval_comments' do
    begin
      @account.add_feature(:private_inline)
      mock_smtp = MockSMTP.new
      allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true)
      allow_any_instance_of(Mail::Message).to receive(:delivery_method).and_return(mock_smtp)
      agent = add_new_user(@account)
      test_ticket.update(responder: agent)
      cc = Account.current.users.where(email: test_ticket.cc_emails).map(&:email)
      # test_ticket.update(responder: test_user)
      approval = create_service_request_approval(approvable: test_ticket, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved], level_id: 1)
      remark = [[Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], Faker::Lorem.paragraph, Time.now.to_i ]]
      scoped_approval = scoped_approvals_microservice_base_response(options: { approvable_id: test_ticket.id, approvable_type: test_ticket.class.name, user_id: agent.id, member_id: agent.id, remark: remark })
      mocked_response_hash = scoped_single_approval_response(response: scoped_approval)
      mocked_response_hash[:placeholders] = placeholder_response(approval, scoped_approval, agent.id)
      allow_any_instance_of(Approvals::V1::Private::Client).to receive(:approval_placeholder_data).and_return(mocked_response_hash)
      expect_any_instance_of(::Approval::ApprovalActionService).to receive(:call).and_call_original
      expect_any_instance_of(::Approval::Handlers::ApprovalPlaceholderDataHandler).to receive(:call).and_call_original
      notification = @account.email_notifications.find_by(notification_type:  EmailNotification::SERVICE_REQUEST_APPROVED_OR_REJECTED_CC)
      notification.requester_subject_template = 'Service Request Approved/Rejected - [{{ticket.id}}] {{ticket.subject}}'
      notification.notification_type = EmailNotification::SERVICE_REQUEST_APPROVED_OR_REJECTED_CC
      notification.requester_notification = true
      notification.requester_template += '{{approval.comments}}'
      notification.save!
      notification.dynamic_notification_templates.create( language: DynamicNotificationTemplate::LANGUAGE_MAP[:'es-LA'],
                                                          category: DynamicNotificationTemplate::CATEGORIES[:agent], active: 'true', email_notification_id: notification.id,
                                                          subject: 'new spanish latam subject', description: 'new spanish latam description')
      described_class.notify_approval_process(agent, notification, test_ticket, cc, approval)
      delivered_mail = mock_smtp.delivered_mails.first
      matching_approval_remark = mocked_response_hash[:placeholders][:matching_approvals][0][:remark][0][1]
      expect(delivered_mail.all_parts[0].body.raw_source).to include(matching_approval_remark)
    ensure
      mock_smtp.clear_mails
    end
  end

  it 'render notify_sharers_new - email template with solution article url' do
    begin
      @account.add_feature(:private_inline)
      test_ticket.update(responder: test_user)
      test_ticket.update(source: 1)
      mock_smtp = MockSMTP.new
      allow_any_instance_of(Mail::Message).to receive(:delivery_method).and_return(mock_smtp)
      allow(FetchSolutionFromMl).to receive(:append_solution_articles).and_return([])
      notification = @account.email_notifications.find_by(notification_type: EmailNotification::NEW_TICKET)
      notification.requester_template += ',<br>{{solution_url}}<br>'
      notification.save!
      notify_sharers_new
      delivered_mails = mock_smtp.delivered_mails
      (delivered_mails.first.subject.include?'Ticket Received').should be true
    ensure
      @account.remove_feature(:private_inline)
      mock_smtp.clear_mails
    end
  end

  it 'render notify_sharers_new - email template without solution article url' do
    begin
      @account.add_feature(:private_inline)
      test_ticket.update(responder: test_user)
      test_ticket.update(source: 1)
      mock_smtp = MockSMTP.new
      allow_any_instance_of(Mail::Message).to receive(:delivery_method).and_return(mock_smtp)
      allow(FetchSolutionFromMl).to receive(:append_solution_articles).and_return([])
      notify_sharers_new
      delivered_mails = mock_smtp.delivered_mails
      (delivered_mails.first.subject.include?'Ticket Received').should be true
    ensure
      @account.remove_feature(:private_inline)
      mock_smtp.clear_mails
    end
  end

  it 'render deliver_requester_notification - email notification is not configured as per requester language' do
    begin
      test_ticket.update(responder: test_user)
      mock_smtp = MockSMTP.new
      allow_any_instance_of(Mail::Message).to receive(:delivery_method).and_return(mock_smtp)
      allow(dynamic_templates).to receive(:requester_template).and_return(dynamic_templates)
      allow(dynamic_templates).to receive(:active).and_return(dynamic_templates)
      allow(dynamic_templates).to receive(:for_language).with(test_ticket.requester.language).and_return(true)
      allow(notification).to receive(:get_requester_template).and_return('')
      allow(notification).to receive(:get_requester_plain_template).and_return('')
      allow(notification).to receive(:notification_type).and_return(1)
      allow(notification).to receive(:cc_notification?).and_return(false)
      deliver_requester_notification
      delivered_mails = mock_smtp.delivered_mails
      expect(delivered_mails.first.subject).to eq(nil)
    ensure
      mock_smtp.clear_mails
    end
  end

  it 'render deliver_requester_notification - should not deliver notification when requester is nil' do
    begin
      test_ticket.update(responder: test_user, requester: nil)
      mock_smtp = MockSMTP.new
      allow_any_instance_of(Mail::Message).to receive(:delivery_method).and_return(mock_smtp)
      allow(dynamic_templates).to receive(:requester_template).and_return(dynamic_templates)
      allow(dynamic_templates).to receive(:active).and_return(dynamic_templates)
      allow(notification).to receive(:get_requester_template).and_return('')
      allow(notification).to receive(:get_requester_plain_template).and_return('')
      allow(notification).to receive(:notification_type).and_return(1)
      deliver_requester_notification
      delivered_mails = mock_smtp.delivered_mails
      expect(delivered_mails.first.subject).to eq(nil)
    ensure
      mock_smtp.clear_mails
    end
  end

  it 'render notify_sharers - email template' do
    begin
      test_ticket.update(responder: test_user)
      mock_smtp = MockSMTP.new
      allow_any_instance_of(Mail::Message).to receive(:delivery_method).and_return(mock_smtp)
      test_ticket.workspace.email_notifications.find_by(notification_type: EmailNotification::TICKET_SHARED_CC).update(requester_notification: true)
      test_ticket.workspace.email_notifications.find_by(notification_type: EmailNotification::SERVICE_REQUEST_APPROVED_OR_REJECTED_CC).update(requester_notification: true)
      notify_sharers
      delivered_mails = mock_smtp.delivered_mails
      expect(delivered_mails.first.subject).not_to eq(nil)
    ensure
      mock_smtp.clear_mails
    end
  end

  it 'should not invalide params render send_sharer_email - email template' do
    begin
      test_ticket.update(responder: test_user)
      mock_smtp = MockSMTP.new
      allow_any_instance_of(Mail::Message).to receive(:delivery_method).and_return(mock_smtp)
      send_sharer_email
      delivered_mails = mock_smtp.delivered_mails
      expect(delivered_mails).to be_empty
    ensure
      mock_smtp.clear_mails
    end
  end

  it 'should verify send_sharer_email - is not sent when invalid ticket is sent' do
    begin
      mock_smtp = MockSMTP.new
      allow_any_instance_of(Mail::Message).to receive(:delivery_method).and_return(mock_smtp)
      described_class.send_sharer_email( ticket_id: Time.now.to_i )
      delivered_mails = mock_smtp.delivered_mails
      expect(delivered_mails).to be_empty
    ensure
      mock_smtp.clear_mails
    end
  end

  it 'render send_sharer_email for agent_ticket_sharing - email template' do
    begin
      test_ticket.update(responder: test_user)
      mock_smtp = MockSMTP.new
      allow_any_instance_of(Mail::Message).to receive(:delivery_method).and_return(mock_smtp)
      test_ticket.workspace.email_notifications.find_by(notification_type: EmailNotification::TICKET_SHARED_CC).update(requester_notification: true)
      send_sharer_email
      delivered_mails = mock_smtp.delivered_mails
      (delivered_mails.first.subject.include?'Added to the ticket').should be true
    ensure
      mock_smtp.clear_mails
    end
  end

  it 'should not render send_sharer_email  - email template' do
    begin
      test_ticket.update(responder: nil)
      mock_smtp = MockSMTP.new
      allow_any_instance_of(Mail::Message).to receive(:delivery_method).and_return(mock_smtp)
      send_sharer_email
      delivered_mails = mock_smtp.delivered_mails
      expect(delivered_mails).to be_empty
    ensure
      mock_smtp.clear_mails
    end
  end

  it 'render notify_by_email - email template' do
    begin
      test_ticket.update(responder: nil)
      mock_smtp = MockSMTP.new
      allow_any_instance_of(Mail::Message).to receive(:delivery_method).and_return(mock_smtp)
      notify_by_email
      delivered_mails = mock_smtp.delivered_mails
      expect(delivered_mails).to be_empty
    ensure
      mock_smtp.clear_mails
    end
  end

  it 'render notify_admin_for_invalid_domain - email template' do
    begin
      mock_smtp = MockSMTP.new
      allow_any_instance_of(Mail::Message).to receive(:delivery_method).and_return(mock_smtp)
      support_email = @account.primary_email_config.reply_email
      user_roles_condition = { user_roles: {role_id: Account.current.get_role_ids(:manage_email_settings), workspace_id: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, Workspace::PRIMARY_WORKSPACE_DISPLAY_ID]} }
      admin_users = Account.current.get_admin_users(user_roles_condition).where(active: true, blocked: false).pluck(:email)
      options = { acc_id: Account.current.id, ws_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, sender_email: admin_users.first, portal_email: support_email }
      described_class.notify_admin_for_invalid_domain(options)
      delivered_mail = mock_smtp.delivered_mails.first
      expect(delivered_mail.subject).to eq('Email could not be converted to a ticket for freshservice domain')
      expect(delivered_mail.from).to eql [support_email]
      expect(delivered_mail.to).to eql admin_users
      expect(delivered_mail.message_id).to include("#{MailboxConstants::EMAIL_TICKET_CREATION_FAILURE_NOTIF_DOMAIN}")
    ensure
      mock_smtp.clear_mails
    end
  end

  it 'render notify_sender_for_invalid_domain - email template' do
    begin
      mock_smtp = MockSMTP.new
      allow_any_instance_of(Mail::Message).to receive(:delivery_method).and_return(mock_smtp)
      notify_sender_for_invalid_domain_with_support_email
      expect(notify_sender_for_invalid_domain_with_support_email.subject).to eq(nil)
    ensure
      mock_smtp.clear_mails
    end
  end

  it 'should skip processing notify_sender_for_invalid_domain if the senders email is a support email address' do
    begin
      mock_smtp = MockSMTP.new
      allow_any_instance_of(Mail::Message).to receive(:delivery_method).and_return(mock_smtp)
      notify_sender_for_invalid_domain
      expect(notify_sender_for_invalid_domain.subject).to eq('Your email to support team could not be processed')
      expect(notify_sender_for_invalid_domain.message_id).to include("#{MailboxConstants::EMAIL_TICKET_CREATION_FAILURE_NOTIF_DOMAIN}")
    ensure
      mock_smtp.clear_mails
    end
  end

  it 'render notify_admin_looping_issue - email template' do
    begin
      mock_smtp = MockSMTP.new
      allow_any_instance_of(Mail::Message).to receive(:delivery_method).and_return(mock_smtp)
      support_email = @account.primary_email_config.reply_email
      user_roles_condition = { user_roles: {role_id: Account.current.get_role_ids(:manage_email_settings), workspace_id: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, Workspace::PRIMARY_WORKSPACE_DISPLAY_ID]} }
      admin_users = Account.current.get_admin_users(user_roles_condition).where(active: true, blocked: false).pluck(:email)
      options = { acc_id: Account.current.id, ws_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, sender_email: admin_users.first, portal_email: support_email }
      described_class.notify_admin_looping_issue(options)
      delivered_mail = mock_smtp.delivered_mails.first
      expect(delivered_mail.subject).to eq('Email could not be converted to a ticket')
      expect(delivered_mail.from).to eql [support_email]
      expect(delivered_mail.to).to eql admin_users
      expect(delivered_mail.message_id).to include("#{MailboxConstants::EMAIL_TICKET_CREATION_FAILURE_NOTIF_DOMAIN}")
    ensure
      mock_smtp.clear_mails
    end
  end

  it 'render notify_admin_looping_issue - email template in case of restricted workspace' do
    begin
      mock_smtp = MockSMTP.new
      allow_any_instance_of(Mail::Message).to receive(:delivery_method).and_return(mock_smtp)
      restricted_workspace = create_workspace({name: Faker::Name.name})
      restricted_workspace.restricted = true
      restricted_workspace.save
      role = @account.roles.find_by(name: 'Account Admin')
      workspace_info = [{ workspace_id: restricted_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: role.id }] }]
      user = add_test_esm_agent(@account, { workspace_info: workspace_info })
      support_email = @account.primary_email_config.reply_email
      options = { acc_id: @account.id, ws_id: restricted_workspace.display_id, sender_email: user.email, portal_email: support_email }
      described_class.notify_admin_looping_issue(options)
      delivered_mail = mock_smtp.delivered_mails.first
      expect(delivered_mail.subject).to eq('Email could not be converted to a ticket')
      expect(delivered_mail.from).to eql [support_email]
      expect(delivered_mail.to).to eql [user.email]
      expect(delivered_mail.message_id).to include("#{MailboxConstants::EMAIL_TICKET_CREATION_FAILURE_NOTIF_DOMAIN}")
    ensure
      mock_smtp.clear_mails
    end
  end

  it 'render contact_code_notification - email template without workspace id' do
    begin
      mock_smtp = MockSMTP.new
      allow_any_instance_of(Mail::Message).to receive(:delivery_method).and_return(mock_smtp)
      contact_code_notification_without_ws
      expect(contact_code_notification_without_ws.subject).to eq('Email could not be converted to a ticket')
      expect(contact_code_notification_without_ws.body.encoded).to include("#{@account.host}/admin/email_configs")
      expect(contact_code_notification_without_ws.message_id).to include("#{MailboxConstants::EMAIL_TICKET_CREATION_FAILURE_NOTIF_DOMAIN}")
    ensure
      mock_smtp.clear_mails
    end
  end

  it 'verify set_user_locale' do
    begin
      described_class.set_user_locale(test_user)
      expect(I18n.locale).to eq(test_user.language.to_sym)
      @portal = @account.main_portal
      @portal.make_current
      described_class.set_user_locale(nil)
      expect(I18n.locale).to eq(@portal.language.to_sym)
      Portal.reset_current
      @account.make_current
      described_class.set_user_locale(nil)
      expect(I18n.locale).to eq(Account.current.language.to_sym)
      Account.reset_current_account
      described_class.set_user_locale(nil)
      expect(I18n.locale).to eq(I18n.default_locale)
    ensure
      @account.make_current
      @account.main_portal.make_current
    end
  end

  it 'verify notify_comment functionality' do
    begin
      test_user
      @account.features.dynamic_content.create unless @account.features_included?(:dynamic_content)
      mock_smtp = MockSMTP.new
      allow_any_instance_of(Mail::Message).to receive(:delivery_method).and_return(mock_smtp)
      notify_comment
      delivered_mails = mock_smtp.delivered_mails
      expect(delivered_mails.size).to eq(to_emails.size)
      expect(delivered_mails.first.to).to eq(to_emails)
      expect(delivered_mails.first.subject).to eq("New comment - [#INC-#{test_ticket.display_id}] #{test_ticket.subject}")
    ensure
      @account.features.dynamic_content.destroy if @account.features_included?(:dynamic_content)
      mock_smtp.clear_mails
    end
  end

  it 'verify notify_comment with commenter name functionality' do
    begin
      test_user
      @account.features.dynamic_content.create unless @account.features_included?(:dynamic_content)
      mock_smtp = MockSMTP.new
      allow_any_instance_of(Mail::Message).to receive(:delivery_method).and_return(mock_smtp)
      notification = @account.email_notifications.find_by(notification_type:  EmailNotification::PUBLIC_NOTE_CC)
      requester_subject = notification.requester_subject_template
      notification.requester_subject_template = 'New comment added by {{comment.commenter.name}}'
      notification.save!
      notify_comment
      delivered_mails = mock_smtp.delivered_mails
      expect(delivered_mails.size).to eq(to_emails.size)
      expect(delivered_mails.first.to).to eq(to_emails)
      expect(delivered_mails.first.subject).to eq("New comment added by #{test_note.user.name}")
    ensure
      @account.features.dynamic_content.destroy if @account.features_included?(:dynamic_content)
      notification.requester_subject_template = requester_subject
      notification.save!
      mock_smtp.clear_mails
    end
  end

  context 'when subject contains escaped HTML entities' do
    it 'should unescape HTML entities and send email' do
      mock_smtp = MockSMTP.new
      begin
        agent = @account.users.first
        allow_any_instance_of(Mail::Message).to receive(:delivery_method).and_return(mock_smtp)
        allow(dynamic_templates).to receive(:agent_template).and_return(dynamic_templates)
        allow(dynamic_templates).to receive(:active).and_return(dynamic_templates)
        allow(dynamic_templates).to receive(:for_language).with(agent.language).and_return(true)
        allow(notification).to receive(:get_agent_template).and_return(['<p>Email &amp; subject</p>', ''])
        allow(notification).to receive(:get_agent_plain_template).and_return('')
        allow(notification).to receive(:notification_type).and_return(1)
        described_class.deliver_agent_notification(agent, [agent.email], notification, test_ticket, nil, [agent.email])
        delivered_mails = mock_smtp.delivered_mails
        expect(delivered_mails.first.subject).to eq('<p>Email & subject</p>')
      ensure
        mock_smtp.clear_mails
      end
    end

    it 'should unescape HTML entities in subject' do
      mock_smtp = MockSMTP.new
      begin
        allow_any_instance_of(Mail::Message).to receive(:delivery_method).and_return(mock_smtp)
        allow(dynamic_templates).to receive(:requester_template).and_return(dynamic_templates)
        allow(dynamic_templates).to receive(:active).and_return(dynamic_templates)
        allow(dynamic_templates).to receive(:for_language).with(test_ticket.requester.language).and_return(true)
        allow(notification).to receive(:get_requester_template).and_return(['&lt;p&gt;Email &amp; subject&lt;/p&gt;', ''])
        allow(notification).to receive(:get_requester_plain_template).and_return('')
        allow(notification).to receive(:notification_type).and_return(1)
        allow(notification).to receive(:cc_notification?).and_return(false)
        deliver_requester_notification
        delivered_mails = mock_smtp.delivered_mails
        expect(delivered_mails.first.subject).to eq('<p>Email & subject</p>')
      ensure
        mock_smtp.clear_mails
      end
    end
  end

  context 'survey' do
    describe 'reply' do
      let(:default_embed_code) { '<div>Default Embed Code</div>' }

      context 'csat_survey_serv feature is enabled' do
        before(:each) do
          allow_any_instance_of(Account).to(receive(:csat_survey_serv?).and_return(true))
          allow(::Csat::SurveyMatcher).to receive(:survey_email_embed_code).and_return(default_embed_code)
        end

        it 'should notfy emails with survey for any email response' do
          reply = described_class.new.reply(test_ticket, test_note, { include_survey_for_reply: true })
          expect(reply.body.encoded).to include(default_embed_code)
        end

        it 'should notfy emails with survey for specific email response' do
          reply = described_class.new.reply(test_ticket, test_note, { include_survey_for_reply: true, send_survey: true })
          expect(reply.body.encoded).to include(default_embed_code)
        end

        it 'should notfy emails with survey placeholder' do
          survey_content = '<div class="freshdesk_satisfaction_survey csat_survey"><a href=\"/survey/fill_survey?\"></a></div>'
          allow(::Csat::SurveyMatcher).to receive(:survey_email_embed_code).and_return('<a href=\"/survey/fill_survey?\"></a>')
          test_note.note_body.update(full_text_html: test_note.full_text_html + survey_content)
          reply = described_class.new.reply(test_ticket, test_note, { include_survey_for_reply: true })
          expect(reply.body.encoded).to include('/survey/fill_survey?')
        end

        it 'should notfy emails with survey placeholder when trigger condition not matched' do
          allow(::Csat::SurveyMatcher).to receive(:survey_email_embed_code).and_return(nil)
          survey_content = '<div class="freshdesk_satisfaction_survey csat_survey">/survey/fill_survey?</div>'
          test_note.note_body.update(full_text_html: test_note.full_text_html + survey_content)
          reply = described_class.new.reply(test_ticket, test_note, { include_survey_for_reply: true })
          expect(reply.body.encoded).not_to include(test_note.full_text_html)
        end
      end

      context 'csat_survey_serv feature is not enabled' do
        it 'should notify emails with survey placeholder' do
          survey_result = SurveyResult.new
          token = survey_result.generate_survey_token(true)
          survey_content = "/support/surveys/#{token}/fill_survey?"
          test_note.note_body.update(full_text_html: test_note.full_text_html + survey_content)
          reply = described_class.new.reply(test_ticket, test_note, { include_survey_for_reply: true })
          expect(Survey.extract_token(reply.body.encoded)).to be_present
        end

        it 'should notify emails with survey placeholder' do
          allow_any_instance_of(Survey).to(receive(:can_send?).and_return(true))
          survey_result = SurveyResult.new
          token = survey_result.generate_survey_token(true)
          survey_content = "/support/surveys/#{token}/fill_survey?"
          test_note.note_body.update(full_text_html: test_note.full_text_html + survey_content)
          reply = described_class.new.reply(create_ticket({ requester_id: @agent.id }), test_note, { include_survey_for_reply: true })
          expect(Survey.extract_token(reply.body.encoded)).to be_present
        end

        it 'should notify emails with survey placeholder if survey match is not present' do
          allow(Survey).to receive(:matching_survey).and_return(nil)
          survey_result = SurveyResult.new
          token = survey_result.generate_survey_token(true)
          survey_content = "/support/surveys/#{token}/fill_survey?"
          test_note.note_body.update(full_text_html: test_note.full_text_html + survey_content)
          reply = described_class.new.reply(test_ticket, test_note, { include_survey_for_reply: true })
          expect(reply.body.encoded).to include(token)
        end

        it 'should notify emails if survey match is not present' do
          allow(Survey).to receive(:matching_survey).and_return(nil)
          test_note.note_body.update(full_text_html: test_note.full_text_html)
          reply = described_class.new.reply(test_ticket, test_note, { include_survey_for_reply: true })
          expect(reply.body.encoded).not_to include('/support/surveys')
        end

        it 'should notify emails with survey if match is present but not allowed to send survey' do
          reply = described_class.new.reply(test_ticket, test_note, { include_survey_for_reply: true })
          expect(reply.body.encoded).not_to include('/support/surveys')
        end

        it 'should notify emails with survey if match is present' do
          allow_any_instance_of(Survey).to(receive(:can_send?).and_return(true))
          reply = described_class.new.reply(test_ticket, test_note, { include_survey_for_reply: true, send_survey: true })
          expect(reply.body.encoded).not_to include('/support/surveys')
        end
      end
    end

    describe 'email_notification' do
      let(:default_embed_code) { '<div>Default Embed Code</div>' }

      context 'csat survey serv flag is enabled' do
        before(:each) do
          allow_any_instance_of(Account).to(receive(:csat_survey_serv?).and_return(true))
          allow(::Csat::SurveyMatcher).to receive(:survey_email_embed_code).and_return(default_embed_code)
        end

        it 'should notfy emails with survey placeholder' do
          survey_content = '<div class="freshdesk_satisfaction_survey csat_survey"><a href=\"/survey/fill_survey?\"></a></div>'
          allow(::Csat::SurveyMatcher).to receive(:survey_email_embed_code).and_return('<a href=\"/survey/fill_survey?\"></a>')
          test_note.note_body.update(full_text_html: test_note.full_text_html + survey_content)
          email_notification = described_class.new.email_notification({ ticket: test_ticket, to: Faker::Internet.email, email_body_plain: test_note.body, email_body_html: test_note.full_text_html, subject: Faker::Name.name })
          expect(email_notification.body.encoded).to include('/survey/fill_survey?')
        end

        it 'should notfy emails with survey placeholder not present' do
          survey_content = '<div class="freshdesk_satisfaction_survey csat_survey"><a href=\"/survey/fill_surve1y1?\"></a></div>'
          allow(::Csat::SurveyMatcher).to receive(:survey_email_embed_code).and_return('<a href=\"/survey/fill_survey?\"></a>')
          test_note.note_body.update(full_text_html: test_note.full_text_html + survey_content)
          email_notification = described_class.new.email_notification({ ticket: test_ticket, to: Faker::Internet.email, email_body_plain: test_note.body, email_body_html: test_note.full_text_html, subject: Faker::Name.name })
          expect(email_notification.body.encoded).not_to include('/survey/fill_survey?')
        end

        it 'should notfy emails if placeholder is not present' do
          email_notification = described_class.new.email_notification({ ticket: test_ticket, to: Faker::Internet.email, email_body_plain: test_note.body, email_body_html: test_note.full_text_html, subject: Faker::Name.name })
          expect(email_notification.body.encoded).not_to include(default_embed_code)
        end
      end

      context 'csat survey serv flag is disabled' do
        it 'should notify emails with survey placeholder' do
          survey_result = SurveyResult.new
          token = survey_result.generate_survey_token(true)
          survey_content = "/support/surveys/#{token}/fill_survey?"
          test_note.note_body.update(full_text_html: test_note.full_text_html + survey_content)
          email_notification = described_class.new.email_notification({ ticket: test_ticket, to: Faker::Internet.email, email_body_plain: test_note.body, email_body_html: test_note.full_text_html, subject: Faker::Name.name })
          expect(Survey.extract_token(email_notification.body.encoded)).to be_present
        end

        it 'should notify emails with survey placeholder' do
          survey_result = SurveyResult.new
          token = survey_result.generate_survey_token(true)
          survey_content = "/support/surveys/#{token}/fill_survey?"
          test_note.note_body.update(full_text_html: test_note.full_text_html + survey_content)
          email_notification = described_class.new.email_notification({ ticket: test_ticket, to: Faker::Internet.email, email_body_plain: test_note.body, email_body_html: test_note.full_text_html, subject: Faker::Name.name })
          expect(Survey.extract_token(email_notification.body.encoded)).to be_present
        end

        it 'should notify emails with survey placeholder if survey match is not present' do
          allow(Survey).to receive(:matching_survey).and_return(nil)
          survey_result = SurveyResult.new
          token = survey_result.generate_survey_token(true)
          survey_content = "/support/surveys/#{token}/fill_survey?"
          test_note.note_body.update(full_text_html: test_note.full_text_html + survey_content)
          email_notification = described_class.new.email_notification({ ticket: test_ticket, to: Faker::Internet.email, email_body_plain: test_note.body, email_body_html: test_note.full_text_html, subject: Faker::Name.name })
          expect(email_notification.body.encoded).to include(token)
        end

        it 'should notify emails if survey match is not present' do
          allow(Survey).to receive(:matching_survey).and_return(nil)
          test_note.note_body.update(full_text_html: test_note.full_text_html)
          reply = described_class.new.email_notification({ ticket: test_ticket, to: Faker::Internet.email, email_body_plain: test_note.body, email_body_html: test_note.full_text_html, subject: Faker::Name.name })
          expect(reply.body.encoded).not_to include('/support/surveys')
        end

        it 'should notify emails with survey if match is present but not allowed to send survey' do
          email_notification = described_class.new.email_notification({ ticket: test_ticket, to: Faker::Internet.email, email_body_plain: test_note.body, email_body_html: test_note.full_text_html, subject: Faker::Name.name })
          expect(email_notification.body.encoded).not_to include('/support/surveys')
        end

        it 'should notify emails with survey if match is present' do
          allow_any_instance_of(Survey).to(receive(:can_send?).and_return(true))
          email_notification = described_class.new.email_notification({ ticket: test_ticket, to: Faker::Internet.email, email_body_plain: test_note.body, email_body_html: test_note.full_text_html, subject: Faker::Name.name, notification_type: EmailNotification::TICKET_CLOSED })
          expect(email_notification.body.encoded).to include('/support/surveys')
        end
      end
    end

    describe '#from_email_config' do
      let(:ticket_notified_obj) { described_class.new }

      context '#esm case' do
        it '#should fetch email config' do
          ticket = build_ticket({ workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
          expect(ticket.email_config).to be_nil
          expect(ticket_notified_obj.send(:from_email_config, nil, ticket)).to eq(ticket.workspace.primary_email_config)
        end
      end

      context '#msp case', account_mode: :msp do
        it '#should fetch default account primary email config' do
          allow_any_instance_of(Workspace).to receive(:primary_email_config).and_return(nil)
          ticket = build_ticket({ workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
          expect(ticket.email_config).to be_nil
          expect(ticket_notified_obj.send(:from_email_config, nil, ticket)).to eq(@account.primary_email_config)
        end
      end
    end
  end
  def placeholder_response(approval, scoped_approval, member_id)
    hsh = { last_approver_id: member_id, final_approval: scoped_approval, nth_level_approval_status: approval.approval_status }
    remark = [[Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], Faker::Lorem.paragraph, Time.now.to_i ]]
    matching_approval_response = [scoped_approvals_microservice_base_response(options: { approvable_id: approval.approvable_id, approvable_type: approval.approvable_type, member_id: member_id, remark: remark, approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved] })]
    hsh[:matching_approvals] = matching_approval_response
    hsh[:cab_selected_members] = [member_id] if approval.approvable_type.eql?('Itil::Change')
    hsh
  end
end
