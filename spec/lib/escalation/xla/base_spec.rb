# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Escalation::Xla::Base, type: :unit do
  before do
    allow(Kernel).to receive(:debugger)
    allow(Account).to receive(:current).and_return(instance_double(Account, id: 1))
  end

  let(:dummy_class) do
    dummy_scoper = Class.new do
      def self.find_by(**)
        nil
      end
    end
    Class.new(described_class) do
      define_method(:scoper) { dummy_scoper }

      def self.name
        'Escalation::SpecDummyXlaBase'
      end

      def module_type
        :ticket
      end

      def policy_type
        :xla_policy
      end

      def escalation_notification_type
        EmailNotification::TICKET_XLA_SCORE_BREACHED
      end

      def initialize(entity_id:, **)
        super(entity_id: entity_id)
      end

      attr_accessor :spec_context

      def load_escalation_context!
        ctx = spec_context || {}
        @entity = ctx[:entity]
        return if @entity.blank?

        @escalation_config = ctx[:escalation_config]
        @xla_score = ctx[:xla_score]
        @current_escalation_level = ctx[:current_escalation_level]
        @email_notification = ctx[:email_notification]
        true
      end

      attr_reader :persisted_level

      def persist_escalation_state(level)
        @persisted_level = level
      end
    end
  end

  def instance_with_context(ctx, entity_id: 42, **kwargs)
    dummy_class.new(entity_id: entity_id, **kwargs).tap { |i| i.spec_context = ctx }
  end

  describe '#escalation_notification_type' do
    it 'raises NotImplementedError on the abstract base' do
      b = described_class.allocate
      expect { b.send(:escalation_notification_type) }.to raise_error(NotImplementedError, /must implement/)
    end
  end

  describe '#scoper' do
    it 'raises NotImplementedError' do
      b = described_class.allocate
      expect { b.send(:scoper) }.to raise_error(NotImplementedError, /must implement/)
    end
  end

  describe '#module_type' do
    it 'raises NotImplementedError' do
      b = described_class.allocate
      expect { b.send(:module_type) }.to raise_error(NotImplementedError, /must implement/)
    end
  end

  describe '#policy_type' do
    it 'raises NotImplementedError' do
      b = described_class.allocate
      expect { b.send(:policy_type) }.to raise_error(NotImplementedError, /must implement/)
    end
  end

  describe '#call' do
    let(:email_notification) do
      instance_double(Itil::EmailNotification, agent_notification: true, notification_type: EmailNotification::TICKET_XLA_SCORE_BREACHED)
    end
    let(:account) { instance_double(Account, id: 1) }
    let(:entity) do
      instance_double(
        Helpdesk::Ticket,
        account_id: 1,
        id: 42,
        workspace_id: 10,
        account: account,
        try: nil
      )
    end
    let(:escalation_config) do
      {
        '1' => { 'score' => 80, 'agents_id' => [100], 'ag_list' => [] },
        '2' => { 'score' => 50, 'agents_id' => [101], 'ag_list' => [] }
      }
    end

    before do
      allow(Account).to receive(:current).and_return(account)
      allow(entity).to receive(:try).with(:account_id).and_return(1)
      allow(entity).to receive(:try).with(:id).and_return(42)
    end

    it 'returns early when skip_escalation_run? (no entity)' do
      inst = instance_with_context(
        { entity: nil, escalation_config: escalation_config, xla_score: 40, current_escalation_level: 0, email_notification: email_notification }
      )
      expect(SlaNotifier).not_to receive(:send_email)
      inst.call
      expect(inst.persisted_level).to be_nil
    end

    it 'returns early when xla_score is nil' do
      inst = instance_with_context(
        { entity: entity, escalation_config: escalation_config, xla_score: nil, current_escalation_level: 0, email_notification: email_notification }
      )
      expect(SlaNotifier).not_to receive(:send_email)
      inst.call
    end

    it 'returns early when escalation_config is blank' do
      inst = instance_with_context(
        { entity: entity, escalation_config: nil, xla_score: 40, current_escalation_level: 0, email_notification: email_notification }
      )
      expect(SlaNotifier).not_to receive(:send_email)
      inst.call
    end

    it 'returns early when no thresholds are breached' do
      inst = instance_with_context(
        { entity: entity, escalation_config: escalation_config, xla_score: 90, current_escalation_level: 0, email_notification: email_notification }
      )
      expect(SlaNotifier).not_to receive(:send_email)
      inst.call
    end

    it 'returns early when breached levels are not above current escalation level' do
      inst = instance_with_context(
        { entity: entity, escalation_config: escalation_config, xla_score: 40, current_escalation_level: 2, email_notification: email_notification }
      )
      expect(SlaNotifier).not_to receive(:send_email)
      inst.call
    end

    it 'sends escalation mail for newly breached levels and persists max level' do
      recipient = instance_double(User, id: 100)
      cached_agent = double('cached_agent', user_id: 100, user: recipient)
      allow(account).to receive(:agents_from_cache).and_return([cached_agent])

      # Score breaches only level 1 (threshold 80); not below level 2 (threshold 50).
      inst = instance_with_context(
        { entity: entity, escalation_config: escalation_config, xla_score: 60, current_escalation_level: 0, email_notification: email_notification }
      )
      allow(inst).to receive(:calculate_agents_to_be_notified).with(
        { agents_id: [100], ag_list: [] },
        entity
      ).and_return([100])

      expect(SlaNotifier).to receive(:send_email).with(
        entity,
        [recipient],
        EmailNotification::TICKET_XLA_SCORE_BREACHED,
        ''
      )

      inst.call
      expect(inst.persisted_level).to eq(1)
    end

    it 'processes multiple new breach tiers and persists the highest' do
      recipient = instance_double(User, id: 100)
      cached_agent = double('cached_agent', user_id: 100, user: recipient)
      allow(account).to receive(:agents_from_cache).and_return([cached_agent])

      inst = instance_with_context(
        { entity: entity, escalation_config: escalation_config, xla_score: 40, current_escalation_level: 0, email_notification: email_notification }
      )
      allow(inst).to receive(:calculate_agents_to_be_notified).and_return([100])

      expect(SlaNotifier).to receive(:send_email).twice

      inst.call
      expect(inst.persisted_level).to eq(2)
    end

    it 'does not call BaseRedis (dequeue/processing handled in EscalationWorker)' do
      inst = instance_with_context(
        {
          entity: entity,
          escalation_config: escalation_config,
          xla_score: 90,
          current_escalation_level: 0,
          email_notification: email_notification
        }
      )
      expect(BaseRedis).not_to receive(:remove_key)
      expect(BaseRedis).not_to receive(:key_exists?)
      inst.call
    end
  end

  describe '#load_email_notification' do
    it 'loads workspace notification for current account and escalation_notification_type' do
      inst = instance_with_context({})
      entity = instance_double(Helpdesk::Ticket, workspace_id: 77)
      inst.instance_variable_set(:@entity, entity)
      notif = instance_double(Itil::EmailNotification)
      allow(Account).to receive(:current).and_return(instance_double(Account, id: 9))
      expect(Itil::EmailNotification).to receive(:find_by).with(
        account_id: 9,
        workspace_id: 77,
        notification_type: EmailNotification::TICKET_XLA_SCORE_BREACHED
      ).and_return(notif)
      expect(inst.send(:load_email_notification)).to eq(notif)
    end

    it 'returns nil when workspace_id is blank' do
      inst = instance_with_context({})
      entity = instance_double(Helpdesk::Ticket, workspace_id: nil)
      inst.instance_variable_set(:@entity, entity)
      expect(inst.send(:load_email_notification)).to be_nil
    end
  end

  describe '#escalation_rule_for_level' do
    it 'normalizes agents_id and ag_list' do
      inst = instance_with_context({})
      inst.instance_variable_set(:@escalation_config, { '3' => { 'agents_id' => ['1', 2], 'ag_list' => ['10'] } })
      expect(inst.send(:escalation_rule_for_level, 3)).to eq(agents_id: [1, 2], ag_list: [10])
    end

    it 'returns nil for missing or non-hash rule' do
      inst = instance_with_context({})
      inst.instance_variable_set(:@escalation_config, { '1' => 'broken' })
      expect(inst.send(:escalation_rule_for_level, 1)).to be_nil
    end
  end

  describe '#send_escalation_email' do
    let(:account) { instance_double(Account, id: 1) }
    let(:entity) do
      instance_double(
        Helpdesk::Ticket,
        account_id: 1,
        id: 42,
        workspace_id: 10,
        account: account,
        try: nil
      )
    end

    before do
      allow(Account).to receive(:current).and_return(account)
      allow(entity).to receive(:try).with(:account_id).and_return(1)
      allow(entity).to receive(:try).with(:id).and_return(42)
    end

    it 'returns without sending when agent_notification is false' do
      email_notification = instance_double(
        Itil::EmailNotification,
        agent_notification: false,
        notification_type: EmailNotification::TICKET_XLA_SCORE_BREACHED
      )
      inst = instance_with_context(
        { entity: entity, email_notification: email_notification, escalation_config: { '1' => { 'score' => 1 } } }
      )
      inst.send(:load_escalation_context!)
      expect(SlaNotifier).not_to receive(:send_email)
      inst.send(:send_escalation_email, escalation_level: 1)
    end

    it 'returns without sending when escalation rule is blank' do
      email_notification = instance_double(
        Itil::EmailNotification,
        agent_notification: true,
        notification_type: EmailNotification::TICKET_XLA_SCORE_BREACHED
      )
      inst = instance_with_context(
        { entity: entity, email_notification: email_notification, escalation_config: {} }
      )
      inst.send(:load_escalation_context!)
      allow(inst).to receive(:escalation_rule_for_level).with(2).and_return(nil)
      expect(SlaNotifier).not_to receive(:send_email)
      inst.send(:send_escalation_email, escalation_level: 2)
    end

    it 'returns without sending when no cached agents match resolved user ids' do
      email_notification = instance_double(
        Itil::EmailNotification,
        agent_notification: true,
        notification_type: EmailNotification::TICKET_XLA_SCORE_BREACHED
      )
      inst = instance_with_context(
        { entity: entity, email_notification: email_notification, escalation_config: { '1' => { 'score' => 1 } } }
      )
      inst.send(:load_escalation_context!)
      allow(inst).to receive(:escalation_rule_for_level).with(1).and_return({ agents_id: [999], ag_list: [] })
      allow(inst).to receive(:calculate_agents_to_be_notified).with({ agents_id: [999], ag_list: [] }, entity).and_return([999])
      allow(account).to receive(:agents_from_cache).and_return([])

      expect(SlaNotifier).not_to receive(:send_email)
      inst.send(:send_escalation_email, escalation_level: 1)
    end

    it 'maps cached agents to users and sends breach email when recipients exist' do
      recipient = instance_double(User, id: 100)
      cached_agent = double('cached_agent', user_id: 100, user: recipient)
      email_notification = instance_double(
        Itil::EmailNotification,
        agent_notification: true,
        notification_type: EmailNotification::TICKET_XLA_SCORE_BREACHED
      )
      inst = instance_with_context(
        { entity: entity, email_notification: email_notification, escalation_config: { '1' => { 'score' => 1 } } }
      )
      inst.send(:load_escalation_context!)
      allow(inst).to receive(:escalation_rule_for_level).with(1).and_return({ agents_id: [100], ag_list: [] })
      allow(inst).to receive(:calculate_agents_to_be_notified).and_return([100])
      allow(account).to receive(:agents_from_cache).and_return([cached_agent])

      expect(SlaNotifier).to receive(:send_email).with(
        entity,
        [recipient],
        EmailNotification::TICKET_XLA_SCORE_BREACHED,
        ''
      )
      expect(Rails.logger).to receive(:info).with(/Escalating for level-1/)
      inst.send(:send_escalation_email, escalation_level: 1)
    end

    it 'filter_map drops cached agents whose user_id is not in resolved agent_ids' do
      recipient = instance_double(User, id: 100)
      cached_match = double('cached_match', user_id: 100, user: recipient)
      cached_other = double('cached_other', user_id: 200, user: instance_double(User, id: 200))
      email_notification = instance_double(
        Itil::EmailNotification,
        agent_notification: true,
        notification_type: EmailNotification::TICKET_XLA_SCORE_BREACHED
      )
      inst = instance_with_context(
        { entity: entity, email_notification: email_notification, escalation_config: { '1' => { 'score' => 1 } } }
      )
      inst.send(:load_escalation_context!)
      allow(inst).to receive(:escalation_rule_for_level).with(1).and_return({ agents_id: [100], ag_list: [] })
      allow(inst).to receive(:calculate_agents_to_be_notified).and_return([100])
      allow(account).to receive(:agents_from_cache).and_return([cached_match, cached_other])

      expect(SlaNotifier).to receive(:send_email).with(
        entity,
        [recipient],
        EmailNotification::TICKET_XLA_SCORE_BREACHED,
        ''
      )
      inst.send(:send_escalation_email, escalation_level: 1)
    end

    it 'logs error and swallows failures from SlaNotifier.send_email' do
      recipient = instance_double(User, id: 100)
      cached_agent = double('cached_agent', user_id: 100, user: recipient)
      email_notification = instance_double(
        Itil::EmailNotification,
        agent_notification: true,
        notification_type: EmailNotification::TICKET_XLA_SCORE_BREACHED
      )
      inst = instance_with_context(
        { entity: entity, email_notification: email_notification, escalation_config: { '1' => { 'score' => 1 } } }
      )
      inst.send(:load_escalation_context!)
      allow(inst).to receive(:escalation_rule_for_level).with(1).and_return({ agents_id: [100], ag_list: [] })
      allow(inst).to receive(:calculate_agents_to_be_notified).and_return([100])
      allow(account).to receive(:agents_from_cache).and_return([cached_agent])

      allow(SlaNotifier).to receive(:send_email).and_raise(StandardError, 'mailer error')
      expect(Rails.logger).to receive(:error).with(
        a_string_including(
          '[Escalation] XLA send_escalation_email failed',
          'StandardError',
          'mailer error'
        )
      )

      expect { inst.send(:send_escalation_email, escalation_level: 1) }.not_to raise_error
    end

    it 'logs rescue when exception backtrace is nil (safe navigation on line 109)' do
      recipient = instance_double(User, id: 100)
      cached_agent = double('cached_agent', user_id: 100, user: recipient)
      email_notification = instance_double(
        Itil::EmailNotification,
        agent_notification: true,
        notification_type: EmailNotification::TICKET_XLA_SCORE_BREACHED
      )
      inst = instance_with_context(
        { entity: entity, email_notification: email_notification, escalation_config: { '1' => { 'score' => 1 } } }
      )
      inst.send(:load_escalation_context!)
      allow(inst).to receive(:escalation_rule_for_level).with(1).and_return({ agents_id: [100], ag_list: [] })
      allow(inst).to receive(:calculate_agents_to_be_notified).and_return([100])
      allow(account).to receive(:agents_from_cache).and_return([cached_agent])

      stub_const(
        'EscalationSpecNilBacktraceError',
        Class.new(StandardError) do
          def backtrace
            nil
          end
        end
      )
      allow(SlaNotifier).to receive(:send_email).and_raise(EscalationSpecNilBacktraceError, 'nil trace')

      expect(Rails.logger).to receive(:error).with(
        a_string_including(
          '[Escalation] XLA send_escalation_email failed',
          'EscalationSpecNilBacktraceError',
          'nil trace'
        )
      )

      expect { inst.send(:send_escalation_email, escalation_level: 1) }.not_to raise_error
    end
  end

end
