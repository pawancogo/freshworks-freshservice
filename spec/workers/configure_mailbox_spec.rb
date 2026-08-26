# frozen_string_literal: true
require 'spec_helper'

describe ConfigureMailbox do
  include EmailConfigsHelper
  setup :activate_authlogic

  it { is_expected.to be_retryable 3 }

  it { is_expected.to be_processed_in :custom_mailbox_status_poller }

  describe 'Configure Custom Mailbox' do

    before(:each) do
      @account.make_current
      @email_config = create_custom_mailbox
    end

    it 'should configure the custom mailbox to email platform' do
      params = { email_config_id: @email_config.id, action: 'post', imap_id: @email_config.imap_mailbox.id, smtp_id: @email_config.smtp_mailbox.id }
      res = Struct.new(:code, :body).new(200, {Status: 'Success'}.to_json)
      stub_make_request_and_decrypt_password(res)
      Sidekiq::Testing.inline! do
        SidekiqWorker.enqueue(ConfigureMailbox, params)
      end
    end

    it 'should not configure the custom mailbox to email platform if request is invalid' do
      params = { email_config_id: @email_config.id, action: 'post', imap_id: @email_config.imap_mailbox.id, smtp_id: @email_config.smtp_mailbox.id }
      body_hash = {
        body: {
          Status: 'Failure',
          Message: 'Bad Request',
          RequestId: '181f37bd-9b53-4a5e-a53d-aa280b281a0c'
        }
      }
      res = Struct.new(:code, :body).new(400, body_hash.to_json)
      stub_make_request_and_decrypt_password(res)
      Sidekiq::Testing.inline! do
        SidekiqWorker.enqueue(ConfigureMailbox, params)
      end
    end

    it 'should not configure the custom mailbox to email platform if service raise the exception' do
      params = { email_config_id: @email_config.id, action: 'post', imap_id: @email_config.imap_mailbox.id, smtp_id: @email_config.smtp_mailbox.id }
      allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_raise(Circuitbox::OpenCircuitError.new(:test_handler))
      allow_any_instance_of(SmtpMailbox).to receive(:decrypt_password).and_return('test1234')
      allow_any_instance_of(ImapMailbox).to receive(:decrypt_password).and_return('test1234')
      Sidekiq::Testing.inline! do
        SidekiqWorker.enqueue(ConfigureMailbox, params)
      end
      rescue => e
        e.message.should eql I18n.t('mailbox.custom_smtp.service_unavailable')
    end

    it 'should configure the gmail oauth custom mailbox to email platform' do
      imap_mailbox = @email_config.imap_mailbox
      smtp_mailbox = @email_config.smtp_mailbox
      # making the gmail oauth mailbox
      imap_mailbox.authentication = smtp_mailbox.authentication = MailboxConstants::GOOGLE_AUTHENTICATION_TYPE
      imap_mailbox.save(validate: false)
      smtp_mailbox.save(validate: false)
      params = { email_config_id: @email_config.id, action: 'post', imap_id: imap_mailbox.id, smtp_id: smtp_mailbox.id }
      res = Struct.new(:code, :body).new(200, {Status: 'Success'}.to_json)
      stub_make_request_and_decrypt_password(res)
      Sidekiq::Testing.inline! do
        SidekiqWorker.enqueue(ConfigureMailbox, params)
      end
    end

    it 'should configure the microsoft oauth custom mailbox to email platform' do
      imap_mailbox = @email_config.imap_mailbox
      smtp_mailbox = @email_config.smtp_mailbox
      # making the gmail oauth mailbox
      imap_mailbox.authentication = smtp_mailbox.authentication = MailboxConstants::MICROSOFT_AUTHENTICATION_TYPE
      imap_mailbox.save(validate: false)
      smtp_mailbox.save(validate: false)
      params = { email_config_id: @email_config.id, action: 'post', imap_id: imap_mailbox.id, smtp_id: smtp_mailbox.id }
      res = Struct.new(:code, :body).new(200, {Status: 'Success'}.to_json)
      stub_make_request_and_decrypt_password(res)
      Sidekiq::Testing.inline! do
        SidekiqWorker.enqueue(ConfigureMailbox, params)
      end
    end

    # Happy path
    it 'should configure microsoft oauth custom mailbox for ms graph' do
      imap_mailbox = @email_config.imap_mailbox
      smtp_mailbox = @email_config.smtp_mailbox
      # making the gmail oauth mailbox
      imap_mailbox.authentication = smtp_mailbox.authentication = MailboxConstants::MICROSOFT_AUTHENTICATION_TYPE
      imap_mailbox.server_name = MailboxConstants::MS_GRAPH_URL
      smtp_mailbox.server_name = MailboxConstants::MS_GRAPH_URL
      imap_mailbox.save(validate: false)
      smtp_mailbox.save(validate: false)
      params = { email_config_id: @email_config.id, action: 'post', imap_id: imap_mailbox.id, smtp_id: smtp_mailbox.id }
      res = Struct.new(:code, :body).new(200, {Status: 'Success'}.to_json)
      allow(Account.current.all_email_configs).to receive(:find_by).with(id: @email_config.id).and_return(@email_config)
      allow(imap_mailbox).to receive(:decrypt_password).and_return('test1234')
      allow(smtp_mailbox).to receive(:decrypt_password).and_return('test1234')
      service_client = instance_double(ServiceHelpers::ServiceClient, make_request: res)
      allow(ServiceHelpers::ServiceClient).to receive(:new).and_return(service_client)
      Sidekiq::Testing.inline! do
        SidekiqWorker.enqueue(ConfigureMailbox, params)
      end
    end

    it 'should configure microsoft oauth custom mailbox for ms graph shared' do
      imap_mailbox = @email_config.imap_mailbox
      smtp_mailbox = @email_config.smtp_mailbox
      # making the gmail oauth mailbox
      imap_mailbox.authentication = smtp_mailbox.authentication = MailboxConstants::MICROSOFT_AUTHENTICATION_TYPE
      imap_mailbox.server_name = MailboxConstants::MS_GRAPH_URL
      smtp_mailbox.server_name = MailboxConstants::MS_GRAPH_URL
      imap_mailbox.save(validate: false)
      smtp_mailbox.save(validate: false)
      params = { email_config_id: @email_config.id, action: 'post', imap_id: imap_mailbox.id, smtp_id: smtp_mailbox.id, is_shared_mailbox: true }
      res = Struct.new(:code, :body).new(200, {Status: 'Success'}.to_json)
      stub_make_request_and_decrypt_password(res)
      Sidekiq::Testing.inline! do
        SidekiqWorker.enqueue(ConfigureMailbox, params)
      end
    end

    it 'should delete the custom mailbox to email platform' do
      params = { email_config_id: @email_config.id, action: 'delete', imap_id: @email_config.imap_mailbox.id, smtp_id: @email_config.smtp_mailbox.id }
      res = Struct.new(:code, :body).new(200, {Status: 'Success'}.to_json)
      allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(res)
      Sidekiq::Testing.inline! do
        SidekiqWorker.enqueue(ConfigureMailbox, params)
      end
    end

    it 'should delete the custom mailbox for ms graph' do
      params = { email_config_id: @email_config.id, action: 'delete', imap_id: @email_config.imap_mailbox.id, smtp_id: @email_config.smtp_mailbox.id, ms_graph: true }
      res = Struct.new(:code, :body).new(200, {Status: 'Success'}.to_json)
      allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(res)
      Sidekiq::Testing.inline! do
        SidekiqWorker.enqueue(ConfigureMailbox, params)
      end
    end
  end

  private

  def stub_make_request_and_decrypt_password(res)
    allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(res)
    allow_any_instance_of(SmtpMailbox).to receive(:decrypt_password).and_return('test1234')
    allow_any_instance_of(ImapMailbox).to receive(:decrypt_password).and_return('test1234')
  end
end
