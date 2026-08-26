# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Middleware::Shoryuken::Server::JobDetailsLogger do
  let(:msg) { {'args' => [{'key' => SecureRandom.hex(10)}], 'class' => 'UnblockUser', 'retry' => 0 } }
  let(:sqs_msg) { double Shoryuken::Message, queue_url: 'sidekiq_job_backup', body: 'test', receipt_handle: SecureRandom.uuid }
  let(:sqs_msg_attributes) { {'SentTimestamp' => Time.zone.now.to_i, 'ApproximateReceiveCount' => "1"} }

  before do
    allow(sqs_msg).to receive(:attributes).and_return(sqs_msg_attributes)
    allow(sqs_msg).to receive(:message_id).and_return(SecureRandom.uuid)
  end

  it 'should log and return 200 if no error' do
    payload = msg
    payload['sz'] = msg['args'].first.to_s.bytesize
    expect(described_class.new.call(::Shoryuken::TrialWorker.new, 'sidekiq_job_backup', sqs_msg, payload.to_json) { true }).to eq 200
  end

  it 'if payload type is array also it should return 200 ' do
    payload = [{"pod_info":"stag", "reason":"Suppressed User, Reason :  BOUNCE : 550-5.2.1 The user you are trying to contact is receiving mail at a rate that\n550-5.2.1 prevents additional messages from being delivered. For more\n550-5.2.1 information, go to\n550 5.2.1  https://support.google.com/mail/?p=ReceivingRatePerm d75a77b69052e-474dbad20bdsi51492351cf.45 - gsmtp\n", "emailserv_ip_name":"mail-us4", "from_email":"bugs@freshgenie.com", "emailserv_selector":"3_COMPLIANT_EMAIL_TRIAL_MONITORING_TRANSACTION_NO_SPAM", "emailserv_ip":"54.161.128.23", "spam_level":-1, "sc_email_type":"TRANSACTION", "msp":"UNKNOWN_OR_GENERIC", "compliance_level":1, "mail_provider":"FRESH_MAIL", "sc_account_type":"TRIAL", "failed_retry_count":0, "dmarc_reject_mail":false, "event":"dropped", "dkim_aligned":true, "timestamp":1741321448, "note_id":-1, "mail_type":"OUTGOING", "is_spam":0, "to_email":"fs.test12@gmail.com", "email_type":"Admin Alert Email", "ms":1609, "source_application_id":nil, "sg_event_id":"db06fa53-e5e3-4644-b736-2664cc4164fa", "mx":"google.com", "ticket_id":-1, "dmarc_configured":true, "smtp-id":"<67ca74e86be6b_233358882707a9@email-sidekiq-prestaging-bg-green-f4bbf747c-58dlz.mail>", "is_drop":0, "dkim_spf_verified":true, "emailserv_ip_pool":"FS_ALL", "account_id":102722320, "internal_code":"FW.SMTP.OUT.0.000", "spam_score":nil, "applicationId":3, "request_id":"Mail1741321448461-07060a0f-d0c8-4e51-af4c-ccaba521fbe778c97445-c88b-4086-8134-d6cf22863683", "sc_email_source":"MONITORING", "status":"5.6.0"}]
    expect(described_class.new.call(::Shoryuken::TrialWorker.new, 'sidekiq_job_backup', sqs_msg, payload.to_json) { true }).to eq 200
  end

  it 'should log 500 incase of no retry' do
    expect(described_class.new.call(::Shoryuken::TrialWorker.new, 'sidekiq_job_backup', msg, msg.to_json) { raise ::Shoryuken::GlobalWorker::ErrorWithNoRetry }).to eq 500
  end

  it 'should log and raise exception if error' do
    expect { described_class.new.call(::Shoryuken::TrialWorker.new, 'sidekiq_job_backup', msg, msg.to_json) { raise StandardError } }.to raise_error(StandardError)
  end

  it 'should calculate payload size if not present' do
    expect(described_class.new.call(::Shoryuken::TrialWorker.new, 'sidekiq_job_backup', sqs_msg, msg.to_json) { true }).to eq 200
  end

  it 'should rescue and finish execution if init logger fails' do
    described_class.class_variable_set(:@@shoryuken_bb, nil)
    allow(CustomLogger).to receive(:new).and_raise(StandardError)
    expect(described_class.new.call(::Shoryuken::TrialWorker.new, 'sidekiq_job_backup', sqs_msg, msg.to_json) { true }).to eq 200
  end
end
