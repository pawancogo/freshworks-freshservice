# frozen_string_literal: true
require 'spec_helper'

describe EmailConfig do
  include EmailConfigsHelper

  context 'central data push' do

    let_it_be(:test_email_config) { create_email_config }

    describe '#create' do
      it 'should enqueue email_config_create payload' do
        email_config = FactoryBot.build(:email_config, to_email: Faker::Internet.email, reply_email: Faker::Internet.email,
                                         primary_role: 'true',
                                         name: Faker::Name.name,
                                         account_id: @account.id,
                                         active: 'true',
                                         product_id: 1
        )
        Sidekiq::Testing.fake! do
          email_config.save
        end
        central_payload_param = get_central_payload
        expect(central_payload_param[:payload_type]).to eq('email_config_create')
      end
    end

    describe '#update' do
      it 'should not push to central if model_changes are empty' do
        expect(LoadBalancedSidekiqWorker).to_not receive(:enqueue).with(FreshPipe, any_args)
        test_email_config.save
      end

      it 'should enqueue email_config_update payload' do
        expect(LoadBalancedSidekiqWorker).to receive(:enqueue).with(FreshPipe, any_args)
        test_email_config.update(name: 'Test Email Config')
      end

      context '# survey trigger collection' do
        it 'should enqueue worker email_config_update payload with name' do
          allow_any_instance_of(Account).to(receive(:csat_survey_serv?).and_return(true))
          allow_any_instance_of(EmailConfig).to receive(:primary_role?).and_return(true)
          Sidekiq::Worker.clear_all
          Sidekiq::Testing.fake! do
            test_email_config.update(name: Faker::Name.name)
            job = Sidekiq::Queues.jobs_by_queue['realtime_medium'].detect { |job| job['class'].eql?('Csat::SurveyTriggerCollectorWorker') }
            expect(job).not_to be_nil
          end
        end

        it 'should not enqueue worker email_config_update payload with name' do
          allow_any_instance_of(Account).to(receive(:csat_survey_serv?).and_return(false))
          Sidekiq::Worker.clear_all
          Sidekiq::Testing.fake! do
            test_email_config.update(name: Faker::Name.name)
            job = Sidekiq::Queues.jobs_by_queue['realtime_medium'].detect { |job| job['class'].eql?('Csat::SurveyTriggerCollectorWorker') }
            expect(job).to be_nil
          end
        end

        it 'should not enqueue worker email_config_update payload with active' do
          allow_any_instance_of(Account).to(receive(:csat_survey_serv?).and_return(true))
          allow_any_instance_of(EmailConfig).to receive(:primary_role?).and_return(true)
          Sidekiq::Worker.clear_all
          Sidekiq::Testing.fake! do
            test_email_config.update(active: true)
            job = Sidekiq::Queues.jobs_by_queue['realtime_medium'].detect { |job| job['class'].eql?('Csat::SurveyTriggerCollectorWorker') }
            expect(job).to be_nil
          end
        end

        it 'should enqueue survey trigger collection worker email_config_update payload with reply email changed' do
          allow_any_instance_of(Account).to(receive(:csat_survey_serv?).and_return(true))
          allow_any_instance_of(EmailConfig).to receive(:primary_role?).and_return(true)
          Sidekiq::Worker.clear_all
          Sidekiq::Testing.fake! do
            test_email_config.update(reply_email: Faker::Internet.email)
            job = Sidekiq::Queues.jobs_by_queue['realtime_medium'].detect { |job| job['class'].eql?('Csat::SurveyTriggerCollectorWorker') }
            expect(job).not_to be_nil
          end
        end

        it 'enqueues SurveyTriggerCollectorWorker when default mailbox is converted to custom SMTP' do
          allow_any_instance_of(Account).to(receive(:csat_survey_serv?).and_return(true))
          allow_any_instance_of(EmailConfig).to receive(:primary_role?).and_return(true)
          smtp_attributes = {
            '_destroy' => '0',
            'server_name' => 'asdf.com',
            'port' => '23423',
            'use_ssl' => 'true',
            'authentication' => 'plain',
            'user_name' => 'smtp_user_name',
            'password' => '[FILTERED]',
            'domain' => 'sdfgdsfg'
          }
          Sidekiq::Worker.clear_all
          Sidekiq::Testing.fake! do
            test_email_config.update({ smtp_mailbox_attributes: smtp_attributes })
            job = Sidekiq::Queues.jobs_by_queue['realtime_medium'].detect { |job| job['class'].eql?('Csat::SurveyTriggerCollectorWorker') }
            expect(job).not_to be_nil
          end
        end

        it 'enqueues SurveyTriggerCollectorWorker when custom SMTP mailbox is converted to default' do
          allow_any_instance_of(Account).to(receive(:csat_survey_serv?).and_return(true))
          allow_any_instance_of(EmailConfig).to receive(:primary_role?).and_return(true)
          smtp_mailbox = FactoryBot.build(:smtp_mailbox, email_config_id: test_email_config.id, account_id: @account.id)
          test_email_config.smtp_mailbox = smtp_mailbox
          test_email_config.save
          Sidekiq::Worker.clear_all
          Sidekiq::Testing.fake! do
            email_config = Account.current.email_configs.find_by(id: test_email_config.id)
            email_config.update({ smtp_mailbox_attributes: { _destroy: '1', id: smtp_mailbox.id } })
            job = Sidekiq::Queues.jobs_by_queue['realtime_medium'].detect { |job| job['class'].eql?('Csat::SurveyTriggerCollectorWorker') }
            expect(job).not_to be_nil
          end
        end
      end

      it 'should not send activator_token in model_changes' do
        # reply_email change will reset activator token
        test_email_config.update(reply_email: Faker::Internet.email)
        central_payload_param = get_central_payload
        expect(central_payload_param[:payload_type]).to eq('email_config_update')
        model_changes = central_payload_param[:central_changes][:model_changes]
        expect(model_changes.key?(:activator_token)).to be_falsey
      end

      it 'should send is_custom_mailbox attribute in model_changed when moving from default to custom mailbox(outgoing)' do
        smpt_attributes = {
          "_destroy" => "0",
          "server_name" => "asdf.com",
          "port" => "23423",
          "use_ssl" => "true",
          "authentication" => "plain",
          "user_name" => "smtp_user_name",
          "password" => "[FILTERED]",
          "domain" => "sdfgdsfg"
        }
        test_email_config.update({smtp_mailbox_attributes: smpt_attributes})
        central_payload_param = get_central_payload
        expected_params = central_payload_param.dig(:central_changes, :model_changes, :is_custom_mailbox)
        expect(expected_params).to eq([false, true])
      end

      it 'should send is_custom_mailbox attribute in model_changed when moving from default to custom mailbox(outgoing)' do
        smtp_mailbox = FactoryBot.build(:smtp_mailbox, email_config_id: test_email_config.id, account_id: @account.id)
        test_email_config.smtp_mailbox = smtp_mailbox
        test_email_config.save
        FreshPipe.jobs.clear
        email_config = Account.current.email_configs.find_by(id: test_email_config.id)
        email_config.update({smtp_mailbox_attributes: {_destroy: '1', id: smtp_mailbox.id}})
        central_payload_param = get_central_payload
        expected_params = central_payload_param.dig(:central_changes, :model_changes, :is_custom_mailbox)
        expect(expected_params).to eq([true, false])
      end

      it 'should not send is_custom_mailbox attribute in model_changed when moving from custom(outgoing) to custom(outgoing & incoming)' do
        smtp_mailbox = FactoryBot.build(:smtp_mailbox, email_config_id: test_email_config.id, account_id: @account.id)
        imap_mailbox = FactoryBot.build(:imap_mailbox, email_config_id: test_email_config.id, account_id: @account.id)
        test_email_config.smtp_mailbox = smtp_mailbox
        test_email_config.imap_mailbox = imap_mailbox
        test_email_config.save
        FreshPipe.jobs.clear
        email_config = Account.current.email_configs.find_by(id: test_email_config.id)
        email_config.update({name: 'updated-name', imap_mailbox_attributes: {_destroy: '1', id: imap_mailbox.id}})
        central_payload_param = get_central_payload
        expect(central_payload_param.dig(:central_changes, :model_changes, :is_custom_mailbox)).to be_nil
      end
    end

    describe '#destroy' do
      it 'should enqueue email_config_destroy payload' do
        Sidekiq::Testing.fake! do
          test_email_config.destroy
        end
        central_payload_param = get_central_payload
        expect(central_payload_param[:payload_type]).to eq('email_config_destroy')
      end
    end

    def get_central_payload
      job_params = FreshPipe.jobs.select { |x| x['args'][0]['version'] == 2 }
      job_params.each { |x| x.deep_symbolize_keys! }
      job_params.select { |x| x[:args][0][:params][:class_name] == 'EmailConfig' }.first[:args][0][:params]
    end
  end

  context 'email config common methods' do

    before(:each) do
      @email = Faker::Internet.email
      @email_config = create_email_config({reply_email: @email})
    end

    it 'should invoke friendly email method with active email config' do
      @email_config.active = true
      @email_config.save(validate: false)
      expect(@email_config.friendly_email).to eql("\"#{@email_config.name}\" <#{@email}>")
    end

    it 'should invoke friendly email method without active email config' do
      expect(@email_config.friendly_email).to eql("support@#{@account.full_domain}")
    end

    it 'should invoke random noreply email method' do
      result = @email_config.random_noreply_email
      expect(result).to include(@account.name)
      expect(result).to include(Helpdesk::EMAIL[:activation_email_domain])
      expect(result).to include('noreply')
    end

    it 'should invoke friendly email personalize method with active email config' do
      @email_config.active = true
      @email_config.save(validate: false)
      user_name = Faker::Name.first_name
      expect(@email_config.friendly_email_personalize(user_name)).to include("#{user_name} <#{@email}>")
    end

    it 'should raise badrequest exception at model level when creating custom mailbox without mailbox feature' do
      allow_any_instance_of(Account).to receive(:features_included?).and_return(false)
      imap_mailbox = FactoryBot.build(:imap_mailbox, email_config_id: @email_config.id, account_id: @account.id)
      expect { imap_mailbox.save }.to raise_error(BadRequestException)
    end
  end

  describe '#imap_error_key and #smtp_error_key' do
    before { @account.make_current }

    it 'imap_error_key returns nil when imap_mailbox is blank' do
      email_config = create_email_config
      expect(email_config.imap_error_key).to be_nil
    end

    it 'imap_error_key returns nil when imap_mailbox is not in error_state' do
      email_config = create_custom_mailbox
      email_config.imap_mailbox.update_column(:error_type, MailboxConstants::RUNNING)
      expect(email_config.imap_error_key).to be_nil
    end

    it 'imap_error_key returns MS_GRAPH mapping when imap_mailbox has error_state and graph_connection?' do
      email_config = create_custom_mailbox
      email_config.imap_mailbox.update_columns(error_type: 5001, server_name: MailboxConstants::MS_GRAPH_URL)
      expect(email_config.imap_error_key).to eq('ms_graph_incoming_authentication_failure')
    end

    it 'imap_error_key returns IMAP mapping when imap_mailbox has error_state and not graph_connection?' do
      email_config = create_custom_mailbox
      email_config.imap_mailbox.update_columns(error_type: 5001, server_name: 'imap.gmail.com')
      expect(email_config.imap_error_key).to eq('imap_authentication_failure')
    end

    it 'smtp_error_key returns nil when smtp_mailbox is blank' do
      email_config = create_email_config
      expect(email_config.smtp_error_key).to be_nil
    end

    it 'smtp_error_key returns nil when smtp_mailbox is not in error_state' do
      email_config = create_custom_mailbox
      email_config.smtp_mailbox.update_column(:error_type, MailboxConstants::RUNNING)
      expect(email_config.smtp_error_key).to be_nil
    end

    it 'smtp_error_key returns MS_GRAPH mapping when smtp_mailbox has error_state and graph_connection?' do
      email_config = create_custom_mailbox
      email_config.smtp_mailbox.update_columns(error_type: 5001, server_name: MailboxConstants::MS_GRAPH_URL)
      expect(email_config.smtp_error_key).to eq('ms_graph_outgoing_authentication_failure')
    end

    it 'smtp_error_key returns SMTP mapping when smtp_mailbox has error_state and not graph_connection?' do
      email_config = create_custom_mailbox
      email_config.smtp_mailbox.update_columns(error_type: 5001, server_name: 'smtp.gmail.com')
      expect(email_config.smtp_error_key).to eq('smtp_authentication_failure')
    end
  end
end
