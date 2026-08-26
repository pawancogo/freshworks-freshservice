# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Freddy::CopilotLicenseUsageReportEmailWorker, type: :worker do
  setup :activate_authlogic

  it { is_expected.to be_processed_in :freddy_copilot_metrics }

  let(:worker) { described_class.new }
  let(:admin_email) { @agent.email }
  let(:current_month) { Time.current.strftime('%Y-%m') }
  let(:email_sent_key) { Redis::RedisKeys::COPILOT_LICENSE_USAGE_EMAIL_SENT % { account_id: @account.id, month: current_month } }

  describe '#perform' do
    before do
      @account.reload.make_current
      @mock_smtp = MockSMTP.new
      allow_any_instance_of(Mail::Message).to receive(:delivery_method).and_return(@mock_smtp)
      allow(Rails.logger).to receive(:info)
      allow(Rails.logger).to receive(:error)
      allow(BaseRedis).to receive(:get_key).with(email_sent_key).and_return(nil)
      allow(BaseRedis).to receive(:set_key_and_expiry)
    end

    after do
      @mock_smtp.clear_mails
      Account.reset_current_account
    end

    context 'with valid account_id' do
      let(:mock_mail) { double('Mail::Message', deliver_custom: true) }

      before do
        allow_any_instance_of(Account).to receive(:show_freddy_copilot_notifications?).and_return(true)
        # Mock the account_managers to return admin emails
        mock_relation = double('ActiveRecord::Relation')
        allow_any_instance_of(Account).to receive(:account_managers).and_return(mock_relation)
        allow(mock_relation).to receive(:where).with(active: true, blocked: false).and_return(mock_relation)
        allow(mock_relation).to receive(:empty?).and_return(false)
        allow(mock_relation).to receive(:ids).and_return([1, 2])
        allow(mock_relation).to receive(:pluck).with(:email).and_return(['admin@test.com'])

        # Mock the mailer
        allow(Freddy::CopilotLicenseUsageReportMailer).to receive(:send_report).and_return(mock_mail)
        allow(EmailHelper).to receive(:batch_emails).and_yield(['admin@test.com'])
        allow(MetricsService).to receive(:new).and_return(double(call: true))
        mailer_instance = double('Mailer')
        allow(Freddy::CopilotLicenseUsageReportMailer).to receive(:new).and_return(mailer_instance)
        allow(mailer_instance).to receive(:instance_variable_set).with(:@account, anything).and_return(mailer_instance)
        allow(mailer_instance).to receive(:low_metrics?).and_return(false)
      end

      it 'sends email to account administrators' do
        expect(Freddy::CopilotLicenseUsageReportMailer).to receive(:send_report)

        worker.perform({ current_account_id: @account.id })
      end

      it 'calls fetch_admin_emails' do
        expect(worker).to receive(:fetch_admin_emails).and_return(['admin@test.com'])
        worker.perform({ current_account_id: @account.id })
      end

      it 'logs processed message then success message after sending email' do
        expect(Rails.logger).to receive(:info).with(/processed.*account_id=#{@account.id}/)
        expect(Rails.logger).to receive(:info).with(/Email sent successfully.*account_id=#{@account.id}/)

        worker.perform({ current_account_id: @account.id })
      end

      it 'logs success message after sending email' do
        expect(Rails.logger).to receive(:info).with(/Email sent successfully.*account_id=#{@account.id}/)

        worker.perform({ current_account_id: @account.id })
      end
    end

    context 'when already sent this month' do
      it 'does not send email and logs skip reason' do
        allow(BaseRedis).to receive(:get_key).with(email_sent_key).and_return('1')
        expect(Rails.logger).to receive(:info).with(/Skipping: already sent this month.*account_id=#{@account.id}/)
        expect(Freddy::CopilotLicenseUsageReportMailer).not_to receive(:send_report)

        worker.perform({ current_account_id: @account.id })
      end
    end

    context 'when account_id is nil' do
      it 'returns early without processing' do
        expect(Sharding).not_to receive(:select_shard_of)

        worker.perform({})
      end

      it 'returns early when args are empty' do
        expect(Sharding).not_to receive(:select_shard_of)

        worker.perform({ current_account_id: nil })
      end
    end

    context 'when account is not eligible for email' do
      it 'does not send email when show_freddy_copilot_notifications? is false' do
        allow_any_instance_of(Account).to receive(:show_freddy_copilot_notifications?).and_return(false)
        expect(Rails.logger).to receive(:info).with(/Skipping: show_freddy_copilot_notifications\? is false.*account_id=#{@account.id}/)

        worker.perform({ current_account_id: @account.id })

        expect(@mock_smtp.delivered_mails).to be_empty
      end
    end

    context 'when no admin emails are found' do
      before do
        allow_any_instance_of(Account).to receive(:show_freddy_copilot_notifications?).and_return(true)
      end

      it 'does not send email when no active admin users exist' do
        allow_any_instance_of(Account).to receive_message_chain(:account_managers, :where, :empty?).and_return(true)
        allow_any_instance_of(Account).to receive_message_chain(:account_managers, :where, :pluck, :compact, :uniq).and_return([])

        worker.perform({ current_account_id: @account.id })

        expect(@mock_smtp.delivered_mails).to be_empty
      end
    end

    context 'when an error occurs' do
      before do
        allow_any_instance_of(Account).to receive(:show_freddy_copilot_notifications?).and_return(true)
        allow_any_instance_of(Account).to receive(:account_managers).and_raise(StandardError.new('Test error'))
        allow(BaseRedis).to receive(:remove_key)
      end

      it 'removes the sent key on error so retries can send' do
        expect(BaseRedis).to receive(:remove_key).with(email_sent_key)

        expect { worker.perform({ current_account_id: @account.id }) }.to raise_error(StandardError)
      end

      it 'logs the error' do
        expect(Rails.logger).to receive(:error).with(/Failed to send email.*account_id=#{@account.id}.*error=Test error/)

        expect { worker.perform({ current_account_id: @account.id }) }.to raise_error(StandardError)
      end

      it 'reports error to NewRelic' do
        expect(NewRelic::Agent).to receive(:notice_error).with(
          instance_of(StandardError),
          custom_params: { account_id: @account.id }
        )

        expect { worker.perform({ current_account_id: @account.id }) }.to raise_error(StandardError)
      end

      it 'resets current account even when error occurs' do
        expect(Account).to receive(:reset_current_account).at_least(:once)

        expect { worker.perform({ current_account_id: @account.id }) }.to raise_error(StandardError)
      end
    end
  end

  describe '#fetch_admin_emails' do
    before do
      @account.reload.make_current
      allow(MetricsService).to receive(:new).and_return(double(call: true))
      mailer_instance = double('Mailer')
      allow(Freddy::CopilotLicenseUsageReportMailer).to receive(:new).and_return(mailer_instance)
      allow(mailer_instance).to receive(:instance_variable_set).with(:@account, @account).and_return(mailer_instance)
      allow(mailer_instance).to receive(:low_metrics?).and_return(false)
    end

    it 'returns emails of active and unblocked admin users' do
      mock_relation = double('ActiveRecord::Relation')
      allow(@account).to receive(:account_managers).and_return(mock_relation)
      allow(mock_relation).to receive(:where).with(active: true, blocked: false).and_return(mock_relation)
      allow(mock_relation).to receive(:empty?).and_return(false)
      allow(mock_relation).to receive(:ids).and_return([1, 2])
      allow(mock_relation).to receive(:pluck).with(:email).and_return(['admin1@test.com', 'admin2@test.com'])

      admin_emails = worker.send(:fetch_admin_emails)

      expect(admin_emails).to include('admin1@test.com')
      expect(admin_emails).to be_an(Array)
    end

    it 'calls log_admin_email_metric with admin_ids and low_metrics from helper' do
      mock_relation = double('ActiveRecord::Relation')
      allow(@account).to receive(:account_managers).and_return(mock_relation)
      allow(mock_relation).to receive(:where).with(active: true, blocked: false).and_return(mock_relation)
      allow(mock_relation).to receive(:empty?).and_return(false)
      allow(mock_relation).to receive(:ids).and_return([1, 2, 3])
      allow(mock_relation).to receive(:pluck).with(:email).and_return(['admin1@test.com', 'admin2@test.com'])
      stats_key = Redis::RedisKeys::COPILOT_METRIC_CALCULATION_STATS % { account_id: @account.id }
      allow(BaseRedis).to receive(:get_full_hash).with(stats_key).and_return('total_assisted_tickets' => '100')
      allow(@account).to receive(:used_co_pilot_count).and_return(5)

      metrics_service_double = double('MetricsService')
      expect(MetricsService).to receive(:new).with(
        params: hash_including(
          feature_name: 'single_click_copilot_license_assignment',
          event_type: 'admin_email_sent',
          admin_ids: [1, 2, 3],
          low_metrics: false
        )
      ).and_return(metrics_service_double)
      expect(metrics_service_double).to receive(:call)

      worker.send(:fetch_admin_emails)
    end

    it 'calls Freddy::CopilotMetricHelper.low_metrics? with account and metrics from Redis' do
      mock_relation = double('ActiveRecord::Relation')
      allow(@account).to receive(:account_managers).and_return(mock_relation)
      allow(mock_relation).to receive(:where).with(active: true, blocked: false).and_return(mock_relation)
      allow(mock_relation).to receive(:empty?).and_return(false)
      allow(mock_relation).to receive(:ids).and_return([1, 2])
      allow(mock_relation).to receive(:pluck).with(:email).and_return(['admin@test.com'])
      stats_key = Redis::RedisKeys::COPILOT_METRIC_CALCULATION_STATS % { account_id: @account.id }
      allow(BaseRedis).to receive(:get_full_hash).with(stats_key).and_return('total_assisted_tickets' => '50')

      expect(Freddy::CopilotMetricHelper).to receive(:low_metrics?).with(
        account: @account,
        metrics: { total_assisted_tickets: 50 }
      ).and_return(true)
      allow(MetricsService).to receive(:new).and_return(double(call: true))

      worker.send(:fetch_admin_emails)
    end

    it 'calls account_managers and filters by active and unblocked' do
      mock_relation = double('ActiveRecord::Relation')
      filtered_relation = double('FilteredRelation')
      expect(@account).to receive(:account_managers).and_return(mock_relation)
      expect(mock_relation).to receive(:where).with(active: true, blocked: false).and_return(filtered_relation)
      allow(filtered_relation).to receive(:empty?).and_return(false)
      allow(filtered_relation).to receive(:ids).and_return([1, 2])
      allow(filtered_relation).to receive(:pluck).with(:email).and_return(['admin@test.com'])
      stats_key = Redis::RedisKeys::COPILOT_METRIC_CALCULATION_STATS % { account_id: @account.id }
      allow(BaseRedis).to receive(:get_full_hash).with(stats_key).and_return({})
      allow(MetricsService).to receive(:new).and_return(double(call: true))

      worker.send(:fetch_admin_emails)
    end

    it 'handles error in log_admin_email_metric gracefully' do
      mock_relation = double('ActiveRecord::Relation')
      allow(@account).to receive(:account_managers).and_return(mock_relation)
      allow(mock_relation).to receive(:where).with(active: true, blocked: false).and_return(mock_relation)
      allow(mock_relation).to receive(:empty?).and_return(false)
      allow(mock_relation).to receive(:ids).and_return([1, 2])
      allow(mock_relation).to receive(:pluck).with(:email).and_return(['admin1@test.com'])
      stats_key = Redis::RedisKeys::COPILOT_METRIC_CALCULATION_STATS % { account_id: @account.id }
      allow(BaseRedis).to receive(:get_full_hash).with(stats_key).and_return({})
      metrics_service_double = double('MetricsService')
      allow(MetricsService).to receive(:new).and_return(metrics_service_double)
      allow(metrics_service_double).to receive(:call).and_raise(StandardError.new('Metrics error'))
      allow(Rails.logger).to receive(:error)

      expect(Rails.logger).to receive(:error).with(/\[Freddy::CopilotLicenseUsageReportEmailWorker\] Error logging admin email metric.*account_id=#{@account.id}.*error=Metrics error/)

      admin_emails = worker.send(:fetch_admin_emails)
      expect(admin_emails).to eq(['admin1@test.com'])
    end

    it 'handles error when MetricsService.call fails' do
      mock_relation = double('ActiveRecord::Relation')
      allow(@account).to receive(:account_managers).and_return(mock_relation)
      allow(mock_relation).to receive(:where).with(active: true, blocked: false).and_return(mock_relation)
      allow(mock_relation).to receive(:empty?).and_return(false)
      allow(mock_relation).to receive(:ids).and_return([1, 2])
      allow(mock_relation).to receive(:pluck).with(:email).and_return(['admin1@test.com'])
      stats_key = Redis::RedisKeys::COPILOT_METRIC_CALCULATION_STATS % { account_id: @account.id }
      allow(BaseRedis).to receive(:get_full_hash).with(stats_key).and_return({})

      metrics_service_double = double('MetricsService')
      allow(MetricsService).to receive(:new).and_return(metrics_service_double)
      allow(metrics_service_double).to receive(:call).and_raise(StandardError.new('MetricsService error'))
      allow(Rails.logger).to receive(:error)

      expect(Rails.logger).to receive(:error).with(/\[Freddy::CopilotLicenseUsageReportEmailWorker\] Error logging admin email metric.*account_id=#{@account.id}.*error=MetricsService error/)

      admin_emails = worker.send(:fetch_admin_emails)
      expect(admin_emails).to eq(['admin1@test.com'])
    end

    it 'returns unique emails' do
      mock_relation = double('ActiveRecord::Relation')
      allow(@account).to receive(:account_managers).and_return(mock_relation)
      allow(mock_relation).to receive(:where).with(active: true, blocked: false).and_return(mock_relation)
      allow(mock_relation).to receive(:empty?).and_return(false)
      allow(mock_relation).to receive(:ids).and_return([1, 2])
      allow(mock_relation).to receive(:pluck).with(:email).and_return(['admin@test.com', 'admin@test.com', nil])

      admin_emails = worker.send(:fetch_admin_emails)

      expect(admin_emails).to eq(['admin@test.com'])
    end

    it 'returns empty array when no admin users exist' do
      mock_relation = double('ActiveRecord::Relation')
      allow(@account).to receive(:account_managers).and_return(mock_relation)
      allow(mock_relation).to receive(:where).with(active: true, blocked: false).and_return(mock_relation)
      allow(mock_relation).to receive(:empty?).and_return(true)

      admin_emails = worker.send(:fetch_admin_emails)

      expect(admin_emails).to eq([])
    end
  end

  describe '#log_admin_email_metric' do
    before do
      @account.reload.make_current
    end

    it 'logs error when MetricsService.call raises an error' do
      stats_key = Redis::RedisKeys::COPILOT_METRIC_CALCULATION_STATS % { account_id: @account.id }
      allow(BaseRedis).to receive(:get_full_hash).with(stats_key).and_return({})

      metrics_service_double = double('MetricsService')
      allow(MetricsService).to receive(:new).and_return(metrics_service_double)
      allow(metrics_service_double).to receive(:call).and_raise(StandardError.new('MetricsService call error'))
      allow(Rails.logger).to receive(:error)

      expect(Rails.logger).to receive(:error).with(/\[Freddy::CopilotLicenseUsageReportEmailWorker\] Error logging admin email metric.*account_id=#{@account.id}.*error=MetricsService call error/)

      worker.send(:log_admin_email_metric, [1, 2, 3])
    end

    it 'handles error when Account.current is nil' do
      allow(Account).to receive(:current).and_return(nil)
      allow(Rails.logger).to receive(:error)

      expect(Rails.logger).to receive(:error).with(/\[Freddy::CopilotLicenseUsageReportEmailWorker\] Error logging admin email metric \| account_id=, error=undefined method 'id' for nil/)

      worker.send(:log_admin_email_metric, [1, 2])
    end
  end

  describe '#log_message' do
    it 'formats log message with parameters' do
      result = worker.send(:log_message, 'Test message', account_id: 123, status: 'success')

      expect(result).to eq('[Freddy::CopilotLicenseUsageReportEmailWorker] Test message | account_id=123, status=success')
    end

    it 'formats log message without parameters' do
      result = worker.send(:log_message, 'Test message')

      expect(result).to eq('[Freddy::CopilotLicenseUsageReportEmailWorker] Test message')
    end
  end

  describe '#already_sent_this_month?' do
    before do
      @account.reload.make_current
    end

    it 'returns true when email was already sent this month' do
      allow(BaseRedis).to receive(:get_key).with(email_sent_key).and_return('1')

      result = worker.send(:already_sent_this_month?, @account.id)

      expect(result).to be true
    end

    it 'returns false when email was not sent this month' do
      allow(BaseRedis).to receive(:get_key).with(email_sent_key).and_return(nil)

      result = worker.send(:already_sent_this_month?, @account.id)

      expect(result).to be false
    end

    it 'returns false when Redis key is empty string' do
      allow(BaseRedis).to receive(:get_key).with(email_sent_key).and_return('')

      result = worker.send(:already_sent_this_month?, @account.id)

      expect(result).to be false
    end
  end

  describe '#mark_as_sent' do
    before do
      @account.reload.make_current
    end

    it 'sets Redis key with TTL' do
      expect(BaseRedis).to receive(:set_key_and_expiry).with(
        email_sent_key,
        '1',
        Freddy::CopilotConstants::EMAIL_SENT_TTL
      )

      worker.send(:mark_as_sent, @account.id)
    end
  end

  describe '#email_sent_key' do
    before do
      @account.reload.make_current
    end

    it 'returns correctly formatted Redis key' do
      result = worker.send(:email_sent_key, @account.id)

      expect(result).to eq(email_sent_key)
    end
  end

  describe 'idempotency' do
    let(:mock_mail) { double('Mail::Message', deliver_custom: true) }

    before do
      @account.reload.make_current
      allow_any_instance_of(Account).to receive(:show_freddy_copilot_notifications?).and_return(true)

      mock_relation = double('ActiveRecord::Relation')
      allow_any_instance_of(Account).to receive(:account_managers).and_return(mock_relation)
      allow(mock_relation).to receive(:where).with(active: true, blocked: false).and_return(mock_relation)
      allow(mock_relation).to receive(:empty?).and_return(false)
      allow(mock_relation).to receive(:ids).and_return([1, 2])
      allow(mock_relation).to receive(:pluck).with(:email).and_return(['admin@test.com'])

      allow(Freddy::CopilotLicenseUsageReportMailer).to receive(:send_report).and_return(mock_mail)
      allow(EmailHelper).to receive(:batch_emails).and_yield(['admin@test.com'])
      allow(MetricsService).to receive(:new).and_return(double(call: true))
      mailer_instance = double('Mailer')
      allow(Freddy::CopilotLicenseUsageReportMailer).to receive(:new).and_return(mailer_instance)
      allow(mailer_instance).to receive(:instance_variable_set).with(:@account, anything).and_return(mailer_instance)
      allow(mailer_instance).to receive(:low_metrics?).and_return(false)
    end

    it 'does not send email if already sent this month' do
      allow(BaseRedis).to receive(:get_key).with(email_sent_key).and_return('1')

      expect(Freddy::CopilotLicenseUsageReportMailer).not_to receive(:send_report)

      worker.perform({ current_account_id: @account.id })
    end

    it 'marks email as sent after successful delivery' do
      allow(BaseRedis).to receive(:get_key).with(email_sent_key).and_return(nil)
      expect(BaseRedis).to receive(:set_key_and_expiry).with(
        email_sent_key,
        '1',
        Freddy::CopilotConstants::EMAIL_SENT_TTL
      )

      worker.perform({ current_account_id: @account.id })
    end

    it 'removes sent key when email sending fails so retry can send' do
      allow(BaseRedis).to receive(:get_key).with(email_sent_key).and_return(nil)
      allow(BaseRedis).to receive(:set_key_and_expiry)
      allow(Freddy::CopilotLicenseUsageReportMailer).to receive(:send_report).and_raise(StandardError.new('SMTP error'))

      expect(BaseRedis).to receive(:remove_key).with(email_sent_key)

      expect { worker.perform({ current_account_id: @account.id }) }.to raise_error(StandardError)
    end
  end
end
