# frozen_string_literal: true

require 'rspec'
require 'spec_helper'
RSpec.describe Freddy::GenerativeAi::PostIncidentReportHandler do
  include ChatbotSettingsHelper
  include Ticket::TicketsTestHelper
  include EmailConfigsHelper

  let(:template) { FactoryBot.create(:post_incident_report_template, account_id: @account.id, state: :active) }

  let(:default_params) do
    {
      generated_text: [
        { 'Observed symptoms' => Faker::Lorem.sentence },
        { 'Root Cause' => Faker::Lorem.sentence }
      ],
      context: {
        channel_name: 'test_channel',
        user_id: Faker::Number.number(digits: 3).to_i,
        ticket_id: Faker::Number.number(digits: 3).to_i,
        context_type: 'freddy_pir',
        lang: 'en',
        post_incident_report_template_id: template.id,
        is_related_incident_enabled: true
      }
    }
  end

  before { @agent.make_current }
  before_all do
    create_chatbot_setting unless @account.chatbot_setting
    @agent.make_current
  end

  context 'PostIncidentReportHandler Cases' do
    before do
      $redis_others.set(redis_key, true)
      allow_any_instance_of(RtsProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: {success: true}))
    end

    context 'when error/empty response is returned by ChatGPT' do
      let(:redis_key) { Ticket::FreddyTicketConstants::REDIS_KEYS[:post_incident_report] % { account_id: @account.id, ticket_display_id: default_params[:context][:ticket_id] } }

      it 'should push the error message to RTS and remove the redis key' do
        described_class.new(params: default_params.merge(generated_text: [{}], error: {code: 400, message: 'ChatGPT unable to generate response'})).call
        expect($redis_others.get(redis_key)).to be_nil
      end

      it 'should push message to RTS and remove the redis key' do
        described_class.new(params: default_params.merge(generated_text: [{}])).call
        expect($redis_others.get(redis_key)).to be_nil
      end

      it 'should push empty message to RTS and remove the redis key if summary_fields is not present' do
        default_params.delete(:generated_text)
        described_class.new(params: default_params.merge(generated_text: nil)).call
        expect($redis_others.get(redis_key)).to be_nil
      end

      it 'should push empty message to RTS and remove the redis key if ticket_id is not present' do
        default_params[:context].delete(:ticket_id)
        obj = described_class.new(params: default_params)
        expect(obj).not_to receive(:save_pir)
        obj.call
      end

      it 'should push to RTS and not remove the redis key if redis_key is not set' do
        $redis_others.del(redis_key)
        described_class.new(params: default_params.merge(generated_text: [{}])).call
        expect(BaseRedis).not_to receive(:remove_key)
      end
    end

    context 'when success response is returned by ChatGPT' do
      before do
        @account.clear_account_features_cache
        unless @account.features.major_incident?
          Sidekiq::Testing.inline! do
            allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
            @account.features.major_incident.create
          end
        end
        allow(CloudAdapter::Storage).to receive(:store)
        allow(CloudAdapter::Storage).to receive(:read).and_call_original
        default_params[:context][:user_id] = @agent.id
        default_params[:context][:ticket_id] = ticket.display_id
      end

      let(:redis_key) { Ticket::FreddyTicketConstants::REDIS_KEYS[:post_incident_report] % { account_id: @account.id, ticket_display_id: ticket.display_id } }

      let(:ticket) do
        Current::MajorIncident.mim_event!
        create_ticket(ticket_type: TicketConstants::MAJOR_INCIDENT, status: ::Ticket::TicketField::TicketStatus::RESOLVED)
      end

      it 'should replace the matching summary fields content, save the report to DB and send email to the user' do
        pir_handler = described_class.new(params: default_params)
        allow(pir_handler).to receive(:set_retention_period).and_call_original
        expect(PostIncidentReportNotifier).to receive(:send_with_sidekiq).with(:freddy_generated_pir, instance_of(Hash), ticket).once
        pir_handler.call
        expect(pir_handler).to have_received(:set_retention_period)
        expect(ticket.reload.post_incident_report.subject).to eq(ticket.subject)
        expect(ticket.reload.post_incident_report.post_incident_report_template_id).to eq(template.id)
        expect(ticket.reload.post_incident_report.is_related_incident_enabled).to be_truthy
        expect($redis_others.get(redis_key)).to be_nil
      end

      it 'should save the report to DB even if there are no matching summary fields content and send email to the user' do
        expect(PostIncidentReportNotifier).to receive(:send_with_sidekiq).with(:freddy_generated_pir, instance_of(Hash), ticket).once
        described_class.new(params: default_params.merge(generated_text: [{ 'test' => Faker::Lorem.sentence }])).call
        expect(ticket.reload.post_incident_report.subject).to eq(ticket.subject)
        expect(ticket.reload.post_incident_report.post_incident_report_template_id).to eq(template.id)
        expect(ticket.reload.post_incident_report.is_related_incident_enabled).to be_truthy
        expect($redis_others.get(redis_key)).to be_nil
      end

      it 'should save the report to DB and send email with custom portal URL' do
        portal = Portal.new({ name: Faker::Company.name, account_id: @account.id, portal_url: "#{Faker::Internet.domain_name}.com" })
        portal.save(validate: false)
        portal.make_current
        expect(PostIncidentReportNotifier).to receive(:send_with_sidekiq).with(:freddy_generated_pir, instance_of(Hash), ticket).once
        described_class.new(params: default_params).call
        expect(ticket.reload.post_incident_report.subject).to eq(ticket.subject)
        expect($redis_others.get(redis_key)).to be_nil
      end

      it 'should check for mail box setting in ticket custom config and add mail header save the report to DB and send email to the user' do
        test_email_config = create_email_config
        smtp_mailbox = FactoryBot.build(:smtp_mailbox, email_config_id: test_email_config.id, account_id: @account.id)
        test_email_config.smtp_mailbox = smtp_mailbox
        test_email_config.save
        allow(@account).to receive(:primary_email_config).and_return(test_email_config)
        allow(Workspace).to receive(:primary_email_config).and_return(test_email_config)
        allow(ticket).to receive(:reply_email_config).and_return(test_email_config)
        pir_handler = described_class.new(params: default_params)
        allow(pir_handler).to receive(:set_retention_period).and_call_original
        expect(PostIncidentReportNotifier).to receive(:send_with_sidekiq).with(:freddy_generated_pir, instance_of(Hash), ticket).once
        pir_handler.call
        expect(pir_handler).to have_received(:set_retention_period)
        expect(ticket.reload.post_incident_report.subject).to eq(ticket.subject)
        expect(ticket.reload.post_incident_report.post_incident_report_template_id).to eq(template.id)
        expect(ticket.reload.post_incident_report.is_related_incident_enabled).to be_truthy
        expect($redis_others.get(redis_key)).to be_nil
      end

      it 'should check for custom mail box with smtp setting in ticket config and add mail header save the report to DB and send email to the user' do
        test_email_config = create_custom_mailbox
        smtp_mailbox = FactoryBot.build(:smtp_mailbox, email_config_id: test_email_config.id, account_id: @account.id)
        test_email_config.smtp_mailbox = smtp_mailbox
        test_email_config.save
        allow(@account).to receive(:primary_email_config).and_return(test_email_config)
        allow(Workspace).to receive(:primary_email_config).and_return(test_email_config)
        allow(ticket).to receive(:reply_email_config).and_return(test_email_config)
        pir_handler = described_class.new(params: default_params)
        allow(pir_handler).to receive(:set_retention_period).and_call_original
        expect(PostIncidentReportNotifier).to receive(:send_with_sidekiq).with(:freddy_generated_pir, instance_of(Hash), ticket).once
        pir_handler.call
        expect(pir_handler).to have_received(:set_retention_period)
        expect(ticket.reload.post_incident_report.subject).to eq(ticket.subject)
        expect(ticket.reload.post_incident_report.post_incident_report_template_id).to eq(template.id)
        expect(ticket.reload.post_incident_report.is_related_incident_enabled).to be_truthy
        expect($redis_others.get(redis_key)).to be_nil
      end

      it 'should check for custom mail box without smtp setting in ticket config and add mail header save the report to DB and send email to the user' do
        test_email_config = create_custom_mailbox
        test_email_config.save
        allow(@account).to receive(:primary_email_config).and_return(test_email_config)
        allow(Workspace).to receive(:primary_email_config).and_return(test_email_config)
        allow(ticket).to receive(:reply_email_config).and_return(test_email_config)
        pir_handler = described_class.new(params: default_params)
        allow(pir_handler).to receive(:set_retention_period).and_call_original
        expect(PostIncidentReportNotifier).to receive(:send_with_sidekiq).with(:freddy_generated_pir, instance_of(Hash), ticket).once
        pir_handler.call
        expect(pir_handler).to have_received(:set_retention_period)
        expect(ticket.reload.post_incident_report.subject).to eq(ticket.subject)
        expect(ticket.reload.post_incident_report.post_incident_report_template_id).to eq(template.id)
        expect(ticket.reload.post_incident_report.is_related_incident_enabled).to be_truthy
        expect($redis_others.get(redis_key)).to be_nil
      end

      it 'should check for mail box setting in ticket custom config without smtp and add mail header save the report to DB and send email to the user' do
        test_email_config = create_email_config
        test_email_config.save
        allow(@account).to receive(:primary_email_config).and_return(test_email_config)
        allow(Workspace).to receive(:primary_email_config).and_return(test_email_config)
        allow(ticket).to receive(:reply_email_config).and_return(test_email_config)
        pir_handler = described_class.new(params: default_params)
        allow(pir_handler).to receive(:set_retention_period).and_call_original
        expect(PostIncidentReportNotifier).to receive(:send_with_sidekiq).with(:freddy_generated_pir, instance_of(Hash), ticket).once
        pir_handler.call
        expect(pir_handler).to have_received(:set_retention_period)
        expect(ticket.reload.post_incident_report.subject).to eq(ticket.subject)
        expect(ticket.reload.post_incident_report.post_incident_report_template_id).to eq(template.id)
        expect(ticket.reload.post_incident_report.is_related_incident_enabled).to be_truthy
        expect($redis_others.get(redis_key)).to be_nil
      end

    end
  end
end
