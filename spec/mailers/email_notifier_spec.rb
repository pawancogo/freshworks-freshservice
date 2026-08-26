# frozen_string_literal: true

require 'spec_helper'
RSpec.describe EmailNotifier, type: :mailer do
  context 'raw email' do
    let(:raw_email_params) do
      {
        to: [Faker::Internet.email],
        from: Faker::Internet.email,
        subject: Faker::Lorem.sentence(word_count: 300),
        body: Faker::Lorem.paragraph,
        reply_to: [Faker::Internet.email]
      }
    end
    let(:raw_email) { described_class.trigger(raw_email_params) }

    it 'renders raw email message params correctly' do
      expect(raw_email.to).to eq(raw_email_params[:to])
      expect(raw_email.from.first).to eq(raw_email_params[:from])
      expect(raw_email.subject).to eq(raw_email_params[:subject])
      expect(raw_email.body.raw_source).to eq(raw_email_params[:body])
      expect(raw_email.reply_to).to eq(raw_email_params[:reply_to])
    end

    context 'with attachments' do
      let(:params) do
        raw_email_params.tap do |hash|
          hash[:attachments] = [{name: "#{Faker::Lorem.word}.txt", content_type: 'text/plain', content: Faker::Lorem.sentence}]
        end
      end
      let(:raw_email) { described_class.trigger(params) }

      it 'renders raw email message params correctly' do
        expect(raw_email.attachments.first).to be_a(Mail::Part)
        expect(raw_email.attachments.first.filename).to eq(params[:attachments].first[:name])
        expect(raw_email.attachments.first.content_type).to eq(params[:attachments].first[:content_type])
        expect(raw_email.attachments.first.body.raw_source).to eq(params[:attachments].first[:content])
      end
    end
  end

  context 'templated based email' do
    let(:test_user) { add_test_agent(@account) }
    let(:test_notification_type) { Itil::EmailNotificationConstants::OCS_INCIDENT_ACK_NOTIFICATION }
    let(:notification_obj) { create_email_notification }
    let(:template_params) do {
      to: [test_user.email, Faker::Internet.email, Faker::Internet.email],
      from: Faker::Internet.email,
      reply_to: [Faker::Internet.email],
      agent_notification: true
    }
    end

    let(:test_placeholders) do {
      'placeholder_1' => 'Reg',
      'placeholder_2' => 'Hi there',
      'placeholder_3' => 'Thanks'
    }
    end

    it 'renders template based message params and mail correctly' do
      begin
        @account.features.dynamic_content.create unless @account.features_included?(:dynamic_content)
        mock_smtp = MockSMTP.new
        allow_any_instance_of(Mail::Message).to receive(:delivery_method).and_return(mock_smtp)
        described_class.trigger_template(template_params, test_notification_type)
        delivered_mails = mock_smtp.delivered_mails
        expect(delivered_mails.first.to.first).to eq(test_user.email)
        expect(delivered_mails.first.subject).to eq(parsed_text(notification_obj.agent_subject_template))
        expect( delivered_mails.first.reply_to).to eq(template_params[:reply_to])
      ensure
        @account.features.dynamic_content.destroy if @account.features_included?(:dynamic_content)
        mock_smtp.clear_mails
      end
    end

    it 'renders template based message params for esm accounts and send mail correctly' do
      begin

        @account.features.dynamic_content.create unless @account.features_included?(:dynamic_content)
        mock_smtp = MockSMTP.new
        test_workspace = Account.current.workspaces.present? ? Account.current.workspaces.primary_workspace : create_workspace
        allow_any_instance_of(Mail::Message).to receive(:delivery_method).and_return(mock_smtp)
        described_class.trigger_template(template_params, test_notification_type, test_workspace.display_id)
        delivered_mails = mock_smtp.delivered_mails
        expect(delivered_mails.first.to.first).to eq(test_user.email)
        expect(delivered_mails.first.subject).to eq(parsed_text(notification_obj.agent_subject_template))
        expect( delivered_mails.first.reply_to).to eq(template_params[:reply_to])
      ensure

        @account.features.dynamic_content.destroy if @account.features_included?(:dynamic_content)
        mock_smtp.clear_mails
      end
    end

  end

  describe '#send_email' do
    let(:base_options) do
      {
        to: [Faker::Internet.email],
        from: Faker::Internet.email,
        subject: Faker::Lorem.sentence,
        body: Faker::Lorem.paragraph,
        reply_to: [Faker::Internet.email]
      }
    end

    context 'when options[:attachments] is present (line 50)' do
      it 'calls add_attachments and adds inline attachments to the mail' do
        opts = base_options.merge(
          attachments: [{ name: 'doc.txt', content_type: 'text/plain', content: 'attachment body' }]
        )
        mail = described_class.new.send_email(opts)
        expect(mail.attachments).to be_one
        expect(mail.attachments.first.filename).to eq('doc.txt')
        expect(mail.attachments.first.body.raw_source).to eq('attachment body')
      end
    end

    context 'when options[:attachment_ids] is present (lines 57, 59, 63, 64, 66, 67)' do
      it 'calls add_attachments_from_ids when Account.current.esm_journey_attachments? and attachment_ids are present' do
        allow(Account.current).to receive(:esm_journey_attachments?).and_return(true)
        attachment_id = 1002
        attachment_double = instance_double(
          Itil::Attachment,
          content_file_name: 'journey_doc.pdf',
          content_content_type: 'application/pdf',
          content: 'stub_content_ref'
        )
        allow(Itil::Attachment).to receive(:where).with(id: [attachment_id]).and_return([attachment_double])
        allow(Paperclip.io_adapters).to receive(:for).with('stub_content_ref').and_return(double(read: 'pdf content'))

        opts = base_options.merge(attachment_ids: [attachment_id])
        mail = described_class.new.send_email(opts)

        expect(Account.current).to have_received(:esm_journey_attachments?)
        expect(Itil::Attachment).to have_received(:where).with(id: [attachment_id])
        expect(mail.attachments).to be_one
        expect(mail.attachments.first.filename).to eq('journey_doc.pdf')
      end

      it 'loads attachments by id and adds them to the mail via add_attachments_from_ids' do
        allow(Account.current).to receive(:esm_journey_attachments?).and_return(true)
        attachment_id = 1001
        attachment_double = instance_double(
          Itil::Attachment,
          content_file_name: 'report.pdf',
          content_content_type: 'application/pdf',
          content: 'stub_content_ref'
        )
        relation_double = [attachment_double]
        allow(Itil::Attachment).to receive(:where).with(id: [attachment_id]).and_return(relation_double)
        allow(Paperclip.io_adapters).to receive(:for).with('stub_content_ref').and_return(double(read: 'pdf bytes'))

        opts = base_options.merge(attachment_ids: [attachment_id])
        mail = described_class.new.send_email(opts)

        expect(Itil::Attachment).to have_received(:where).with(id: [attachment_id])
        expect(mail.attachments).to be_one
        expect(mail.attachments.first.filename).to eq('report.pdf')
        expect(mail.attachments.first.content_type).to include('application/pdf')
        expect(mail.attachments.first.body.raw_source).to eq('pdf bytes')
      end

      it 'attachment_by_ids returns nil when attachment_ids is blank (covers line 57)' do
        mailer = described_class.new
        expect(mailer.attachment_by_ids(nil)).to be_nil
        expect(mailer.attachment_by_ids([])).to be_nil
      end

      it 'add_attachments_from_ids returns early when no attachments found (covers line 64)' do
        allow(Account.current).to receive(:esm_journey_attachments?).and_return(true)
        allow(Itil::Attachment).to receive(:where).with(id: [999999]).and_return([])

        opts = base_options.merge(attachment_ids: [999999])
        mail = described_class.new.send_email(opts)

        expect(mail.attachments).to be_empty
      end
    end
  end

  describe 'trigger_file_template' do
    context 'when trigger_file_template is called with s3_file_path' do
      it 'should send email to the given user' do
        params = { s3_file_path: 'data/file.zip', template: '1', error_message: '', app_name: 'azure_devops', user_id: 1 }
        allow_any_instance_of(ActionMailer::MessageDelivery).to receive(:deliver_custom).and_return(true)
        result = EmailNotifier.trigger_file_template(params)
        expect(result).to be_nil
      end
    end

    context 'when trigger_file_template is called without s3_file_path' do
      it 'should send email to the given user' do
        params = { template: '2', error_message: 'Error', app_name: 'azure_devops', user_id: 1 }
        allow_any_instance_of(ActionMailer::MessageDelivery).to receive(:deliver_custom).and_return(true)
        result = EmailNotifier.trigger_file_template(params)
        expect(result).to be_nil
      end
    end

    context 'when trigger is called from import process' do
      before do
        @curr_user = instance_double(User)
        allow(@curr_user).to receive(:email).and_return('somebody@email.com')
        allow(@curr_user).to receive(:id).and_return(1)
        allow_any_instance_of(User).to receive(:find_by).and_return(@curr_user)
        attachment_dummy = instance_double(Helpdesk::Attachment)
        allow(Account.current.attachments).to receive(:find_by).and_return(attachment_dummy)
        allow(attachment_dummy).to receive(:destroy).and_return(true)
        allow_any_instance_of(ActionMailer::MessageDelivery).to receive(:deliver_custom).and_return(true)
      end

      it 'should send email to the given user when import is success' do
        params = { template: '3', attachment_id: 10, installed_application_id: 4, app_name: 'azure_devops', user_id: @curr_user.id }
        result = EmailNotifier.trigger_file_template(params)
        expect(result).to be_nil
      end

      it 'should send email to the given user when import is partially success' do
        allow(CloudWrapper::Storage).to receive(:download_object_to_disk).and_return(true)
        params = { template: '4', attachment_id: 10, installed_application_id: 4, app_name: 'azure_devops',
                   user_id: @curr_user.id, s3_file_path: 'data/file.csv', import_metrics: { success: 10, failure: 5 } }
        result = EmailNotifier.trigger_file_template(params)
        expect(result).to be_nil
      end

      it 'should send email to the given user when import is failure' do
        params = { template: '5', attachment_id: 10, installed_application_id: 4, app_name: 'azure_devops', user_id: @curr_user.id }
        result = EmailNotifier.trigger_file_template(params)
        expect(result).to be_nil
      end

      context 'negative case' do
        it 'should still work if attachment id is not presnt after import success' do
          allow(Account.current.attachments).to receive(:find_by).and_return(nil)
          params = { template: '3', attachment_id: 10, installed_application_id: 4, app_name: 'azure_devops', user_id: @curr_user.id }
          result = EmailNotifier.trigger_file_template(params)
          expect(result).to be_nil
        end
      end
    end
  end

  def create_email_notification
    notification = Account.current.email_notifications.find_by(notification_type: test_notification_type)
    return notification if notification
    Account.current.email_notifications.create!(
      notification_type: test_notification_type,
      requester_notification: true,
      requester_subject_template: Faker::Lorem.sentence,
      requester_template: Faker::Lorem.paragraph,
      agent_notification: true,
      agent_subject_template: Faker::Lorem.sentence,
      agent_template: Faker::Lorem.paragraph
    )
  end

  def parsed_text(target_string)
    Liquid::Template.parse(target_string).render(test_placeholders).html_safe
  end

  def create_workspace(primary = false, name = Faker::Name.name)
    Account.current.workspaces.create({name: name, state: 1, template_type: Workspace::TEMPLATE_TYPE[:hr], primary: primary})
  end
end
