# frozen_string_literal: true
require_relative '../../../support/sla_policy_helper'
RSpec.shared_examples 'EscalationNotify' do |mod|
  include SlaPolicyHelper
  let(:public_sla_service) { mod.capitalize.constantize.const_get('Public::SlaService').new }

  context '#initialize' do
    it 'should initialize with escalation details' do
      notification_template = public_sla_service.escalation_types_info[:resolution_time][:notification_template]
      escalation = { 'time' => 900, 'ag_list' => @account.groups_from_cache.sample(5).map(&:id), 'agents_id' => @account.agents_details_from_cache.sample(5).map(&:id) }
      notify = Sla::Escalation::Notify.new(escalatable: send("create_#{mod}"), escalation: escalation, notification_template: notification_template, escalation_attribute: :due_by)
      expect(notify.escalatable).to be_a(Itil::const_get(mod.capitalize))
      expect(notify.escalation).to eq(escalation)
      expect(notify.notification_template).to eq(notification_template)
      expect(notify.escalation_attribute).to eq(:due_by)
    end
  end

  context '#perform' do
    it 'should send_email if entity_breach? is true' do
      notification_template = public_sla_service.escalation_types_info[:resolution_time][:notification_template]
      escalation = { 'time' => 900, 'ag_list' => @account.groups_from_cache.sample(5).map(&:id), 'agents_id' => @account.agents_details_from_cache.sample(5).map(&:id) }
      notify = Sla::Escalation::Notify.new(escalatable: send("create_#{mod}"), escalation: escalation, notification_template: notification_template, escalation_attribute: :due_by)
      allow(notify).to receive(:entity_breach?).and_return(true)
      expect(notify).to receive(:send_email).and_return(true)
      expect(notify.perform).to eq(true)
    end

    it 'should not send_email and return false if entity_breach? is false' do
      notification_template = public_sla_service.escalation_types_info[:resolution_time][:notification_template]
      escalation = { 'time' => 900, 'ag_list' => @account.groups_from_cache.sample(5).map(&:id), 'agents_id' => @account.agents_details_from_cache.sample(5).map(&:id) }
      notify = Sla::Escalation::Notify.new(escalatable: send("create_#{mod}"), escalation: escalation, notification_template: notification_template, escalation_attribute: :due_by)
      allow(notify).to receive(:entity_breach?).and_return(false)
      expect(notify.perform).to eq(false)
    end
  end

  context '#send_email' do
    it 'should send email to agents' do
      notification_template = public_sla_service.escalation_types_info[:resolution_time][:notification_template]
      escalation = { 'time' => 0, 'ag_list' => [], 'agents_id' => @account.agents_details_from_cache.sample(5).map(&:id) }.with_indifferent_access
      notify = Sla::Escalation::Notify.new(escalatable: send("create_#{mod}"), escalation: escalation, notification_template: notification_template, escalation_attribute: :due_by)
      allow(notify).to receive(:entity_breach?).and_return(true)
      expect(Sla::ItilNotifier).to receive(:process_notification).exactly(notify.send(:agents_to_be_notified).size).times.and_return(true)
      expect(notify.perform).to eq(true)
    end

    it 'should reset the time zone' do
      Time.use_zone('America/Chicago') do
        notification_template = public_sla_service.escalation_types_info[:resolution_time][:notification_template]
        escalation = { 'time' => 0, 'ag_list' => [], 'agents_id' => @account.agents_details_from_cache.sample(5).map(&:id) }.with_indifferent_access
        notify = Sla::Escalation::Notify.new(escalatable: send("create_#{mod}"), escalation: escalation, notification_template: notification_template, escalation_attribute: :due_by)
        allow(notify).to receive(:entity_breach?).and_return(true)
        expect(Sla::ItilNotifier).to receive(:process_notification).exactly(notify.send(:agents_to_be_notified).size).times.and_return(true)
        expect(notify.perform).to eq(true)
        expect(Time.zone.name).to eq('America/Chicago')
      end
    end

    it 'should log error if any exception occurs while sending email' do
      notification_template = public_sla_service.escalation_types_info[:resolution_time][:notification_template]
      escalation = { 'time' => 0, 'ag_list' => [], 'agents_id' => @account.agents_details_from_cache.sample(5).map(&:id) }.with_indifferent_access
      notify = Sla::Escalation::Notify.new(escalatable: send("create_#{mod}"), escalation: escalation, notification_template: notification_template, escalation_attribute: :due_by)
      allow(notify).to receive(:entity_breach?).and_return(true)
      allow(notify).to receive(:parse_email_content).and_raise('Error')
      allow(Rails.logger).to receive(:info).and_call_original
      expect(Rails.logger).to receive(:tagged).with(/SLA-NOTIFICATION-ERROR Account:#{Account.current.id}/).at_least(1).times.and_yield
      expect(Rails.logger).to receive(:info).at_least(1).times.with(/Error=>Error/)
      expect(Rails.logger).to receive(:info).at_least(1).times.with(/Backtrace=>/)
      expect(notify.perform).to eq(true)
    end

    it 'should log error if process_notification throws exception' do
      notification_template = public_sla_service.escalation_types_info[:resolution_time][:notification_template]
      escalation = { 'time' => 0, 'ag_list' => [], 'agents_id' => @account.agents_details_from_cache.sample(5).map(&:id) }.with_indifferent_access
      notify = Sla::Escalation::Notify.new(escalatable: send("create_#{mod}"), escalation: escalation, notification_template: notification_template, escalation_attribute: :due_by)
      allow(notify).to receive(:entity_breach?).and_return(true)
      allow(Sla::ItilNotifier).to receive(:process_notification).and_raise(Net::SMTPFatalError.new('Quota Exceeded'))
      allow(Rails.logger).to receive(:info).and_call_original
      expect(Rails.logger).to receive(:tagged).with(/NOTIFICATION-ERROR on notifier Account:#{current_account.id}/).at_least(1).times.and_yield
      expect(Rails.logger).to receive(:info).at_least(1).times.with(/Error=>Quota Exceeded : Backtrace=>/)
      expect(notify.perform).to eq(true)
    end

    it 'should send email to the agents with the correct email subject' do
      @mock_smtp = MockSMTP.new
      allow_any_instance_of(Mail::Message).to receive(:delivery_method).and_return(@mock_smtp)
      allow(SlaNotifier).to receive(:deliver_mail) do |arg|
        @mock_smtp.deliver!(arg)
      end
      change = send("create_#{mod}")
      allow(Mail).to receive(:delivery_method).and_return(@mock_smtp)
      notification_template = public_sla_service.escalation_types_info[:resolution_time][:notification_template]
      escalation = { 'time' => 0, 'ag_list' => [], 'agents_id' => @account.agents_details_from_cache.sample(5).map(&:id) }.with_indifferent_access
      notify = Sla::Escalation::Notify.new(escalatable: change, escalation: escalation, notification_template: notification_template, escalation_attribute: :due_by)
      allow(notify).to receive(:entity_breach?).and_return(true)
      expect(Sla::ItilNotifier).to receive(:process_notification).exactly(notify.send(:agents_to_be_notified).size).times.and_call_original
      expect(SlaNotifier).to receive(:escalation).exactly(notify.send(:agents_to_be_notified).size).times.and_call_original
      expect(notify.perform).to eq(true)
      expect(@mock_smtp.delivered_mails.size).to eq(notify.send(:agents_to_be_notified).size)
      @mock_smtp.delivered_mails.each do |mail|
        expect(mail.subject).to eq("Completion SLA notification - #{mod.capitalize}[##{change.human_display_id}] due just expired")
      end
    end
  end

  context '#set_time_zone' do
    it 'should set the time zone' do
      notify = Sla::Escalation::Notify.new(escalatable: send("create_#{mod}"), escalation: {}, notification_template: {}, escalation_attribute: :due_by)
      notify.send(:set_time_zone, 'America/Chicago')
      expect(Time.zone.name).to eq('America/Chicago')
    end
  end

  context '#parse_email_content' do
    it 'should parse the email content' do
      change = send("create_#{mod}")
      notify = Sla::Escalation::Notify.new(escalatable: change, escalation: { time: 0 }, notification_template: {}, escalation_attribute: :due_by)
      expect(notify.send(:parse_email_content, input: "test {{#{mod}.subject}}")).to eq('test ' + change.subject)
    end
  end

  context '#email_parser_params' do
    it 'should return the email parser params' do
      change = send("create_#{mod}")
      notify = Sla::Escalation::Notify.new(escalatable: change, escalation: { time: 0 }, notification_template: {}, escalation_attribute: :due_by)
      expect(notify.send(:email_parser_params, nil)).to eq({ mod => change, 'service_desk_name' => change.account.portal_name, 'escalation_time' => 'just expired' })
    end
  end

  context '#agents_to_be_notified' do
    it 'should return the agents to be notified' do
      notification_template = public_sla_service.escalation_types_info[:resolution_time][:notification_template]
      escalation = { 'time' => 0, 'ag_list' => [], 'agents_id' => @account.agents_details_from_cache.sample(5).map(&:id) }.with_indifferent_access
      notify = Sla::Escalation::Notify.new(escalatable: send("create_#{mod}"), escalation: escalation, notification_template: notification_template, escalation_attribute: :due_by)
      expect(notify.send(:agents_to_be_notified).size).to eq(escalation[:agents_id].size)
      expect(notify.send(:agents_to_be_notified).first).to be_a(User)
    end

    it 'should memoize the agents to be notified' do
      notification_template = public_sla_service.escalation_types_info[:resolution_time][:notification_template]
      escalation = { 'time' => 0, 'ag_list' => [], 'agents_id' => @account.agents_details_from_cache.sample(5).map(&:id) }.with_indifferent_access
      notify = Sla::Escalation::Notify.new(escalatable: send("create_#{mod}"), escalation: escalation, notification_template: notification_template, escalation_attribute: :due_by)
      expect(notify.send(:agents_to_be_notified).size).to eq(escalation[:agents_id].size)
      expect(notify.instance_variable_get(:@agents_to_be_notified).size).to eq(escalation[:agents_id].size)
    end
  end

  context '#current_account' do
    it 'should return the current account' do
      notify = Sla::Escalation::Notify.new(escalatable: send("create_#{mod}"), escalation: {}, notification_template: {}, escalation_attribute: :due_by)
      expect(notify.send(:current_account)).to eq(Account.current)
    end

    it 'should memoize the current account' do
      notify = Sla::Escalation::Notify.new(escalatable: send("create_#{mod}"), escalation: {}, notification_template: {}, escalation_attribute: :due_by)
      expect(notify.send(:current_account)).to eq(Account.current)
      expect(notify.instance_variable_get(:@current_account)).to eq(Account.current)
    end
  end

  context '#agent_ids' do
    it 'should return the agent ids' do
      notification_template = public_sla_service.escalation_types_info[:resolution_time][:notification_template]
      escalation = { 'time' => 0, 'ag_list' => [], 'agents_id' => @account.agents_details_from_cache.sample(5).map(&:id) }.with_indifferent_access
      notify = Sla::Escalation::Notify.new(escalatable: send("create_#{mod}"), escalation: escalation, notification_template: notification_template, escalation_attribute: :due_by)
      expect(notify.send(:agent_ids)).to eq(escalation[:agents_id])
    end

    it 'should memoize the agent ids' do
      notification_template = public_sla_service.escalation_types_info[:resolution_time][:notification_template]
      escalation = { 'time' => 0, 'ag_list' => [], 'agents_id' => @account.agents_details_from_cache.sample(5).map(&:id) }.with_indifferent_access
      notify = Sla::Escalation::Notify.new(escalatable: send("create_#{mod}"), escalation: escalation, notification_template: notification_template, escalation_attribute: :due_by)
      expect(notify.send(:agent_ids)).to eq(escalation[:agents_id])
      expect(notify.instance_variable_get(:@agent_ids)).to eq(escalation[:agents_id])
    end
  end

  context '#entity_breach' do
    it 'should return true if entity breach' do
      change = send("create_#{mod}")
      change.update(due_by: 1.day.ago)
      notify = Sla::Escalation::Notify.new(escalatable: change, escalation: { time: 0 }, notification_template: {}, escalation_attribute: :due_by)
      expect(notify.send(:entity_breach?)).to eq(true)
    end

    it 'should return false if entity not breach' do
      change = send("create_#{mod}")
      change.due_by = 1.day.from_now
      notify = Sla::Escalation::Notify.new(escalatable: change, escalation: { time: 900 }, notification_template: {}, escalation_attribute: :due_by)
      expect(notify.send(:entity_breach?)).to eq(false)
    end
  end
end

RSpec.describe 'ChangeEscalationNotify' do
  include Itil::ChangeHelper
  it_behaves_like 'EscalationNotify', 'change'
end

RSpec.describe 'ProblemEscalationNotify' do
  include Itil::ProblemHelper
  it_behaves_like 'EscalationNotify', 'problem'
end
