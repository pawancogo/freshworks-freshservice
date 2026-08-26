# frozen_string_literal: true

# Module-level specs: EscalationWorker (dequeue + processing claim before klass#call), PolicyConcerns::Xla enqueue gating,
# and TICKET_XLA_SCORE_BREACHED on the full worker→escalation path. (+GroupAgentResolution+ → +spec/lib/escalation/helpers/group_agent_resolution_spec.rb+.)
# Workspace seed payload for Itil::EmailNotification rows: spec/lib/seeds/workspace/itsm/email_notifications_spec.rb.
# Blueprint/API payload: spec/integration/ticket/xla_breach_email_notification_spec.rb.
require 'spec_helper'

RSpec.describe Escalation::EscalationWorker, type: :unit do
  include ActiveSupport::Testing::TimeHelpers

  # Sidekiq job args use symbol keys in production; EscalationWorker reads args[:module_type] etc.
  let(:base_args) do
    {
      entity_id: 5,
      module_type: Escalation::EscalationTriggerResolver::MODULE_TYPE_TICKET,
      policy_type: Escalation::EscalationTriggerResolver::POLICY_TYPE_XLA
    }
  end

  before do
    allow(Account).to receive(:current).and_return(instance_double(Account, id: 9))
  end

  # Key templates: +lib/redis/redis_keys.rb+ (+Redis::RedisKeys::ESCALATION_ENQUEUE+ / +ESCALATION_PROCESSING+), as used by +Escalation::Trigger+.
  let(:expected_enqueue_key) do
    Redis::RedisKeys::ESCALATION_ENQUEUE % {
      account_id: 9,
      module_type: Escalation::EscalationTriggerResolver::MODULE_TYPE_TICKET.to_s.downcase,
      policy_type: Escalation::EscalationTriggerResolver::POLICY_TYPE_XLA.to_s.downcase,
      entity_id: '5'
    }
  end

  let(:expected_processing_key) do
    Redis::RedisKeys::ESCALATION_PROCESSING % {
      account_id: 9,
      module_type: Escalation::EscalationTriggerResolver::MODULE_TYPE_TICKET.to_s.downcase,
      policy_type: Escalation::EscalationTriggerResolver::POLICY_TYPE_XLA.to_s.downcase,
      entity_id: '5'
    }
  end

  it 'enqueues on the dedicated escalation Sidekiq queue' do
    expect(described_class.sidekiq_options_hash['queue']).to eq(:escalation)
  end

  describe '#perform' do
    it 'delegates to Trigger when entity_id is nil (klass validates entity)' do
      expect(Escalation::Trigger).to receive(:acquire_processing_key!).and_return(nil)
      expect(Escalation::Xla::TicketXlaEscalation).not_to receive(:new)
      described_class.new.perform(base_args.merge(entity_id: nil))
    end

    it 'returns without invoking escalation when module_type / policy_type do not resolve' do
      expect(BaseRedis).not_to receive(:key_exists?)
      expect(Escalation::Xla::TicketXlaEscalation).not_to receive(:new)
      described_class.new.perform(base_args.merge(module_type: :unknown))
    end

    it 'claims processing (NX), removes enqueue marker, instantiates escalation class, runs #call, and clears processing' do
      allow(BaseRedis).to receive(:remove_key).with(expected_enqueue_key)
      allow(BaseRedis).to receive(:set_key_with_expiry).with(
        expected_processing_key,
        Escalation::Trigger::ESCALATION_KEY_TTL_SECONDS_IN_SECONDS,
        '1',
        true
      ).and_return(true)

      instance = instance_spy(Escalation::Xla::TicketXlaEscalation)
      expect(Escalation::Xla::TicketXlaEscalation).to receive(:new).with(entity_id: 5).and_return(instance)
      expect(instance).to receive(:call)
      expect(BaseRedis).to receive(:remove_key).with(expected_processing_key)

      described_class.new.perform(base_args)
    end

    it 'schedules a delayed retry when the processing slot cannot be claimed (NX lost)' do
      freeze_time do
        allow(BaseRedis).to receive(:set_key_with_expiry).with(
          expected_processing_key,
          Escalation::Trigger::ESCALATION_KEY_TTL_SECONDS_IN_SECONDS,
          '1',
          true
        ).and_return(false)
        expect(SidekiqWorker).to receive(:enqueue_at).with(
          Escalation::Trigger::WORKER_BUSY_REQUEUE_DELAY_SECONDS.seconds.from_now,
          Escalation::EscalationWorker,
          hash_including(attempt_count: 1)
        )
        expect(Escalation::Xla::TicketXlaEscalation).not_to receive(:new)
        described_class.new.perform(base_args)
      end
    end

    it 'schedules a delayed retry with incremented attempt_count when NX still fails' do
      freeze_time do
        allow(BaseRedis).to receive(:set_key_with_expiry).with(
          expected_processing_key,
          Escalation::Trigger::ESCALATION_KEY_TTL_SECONDS_IN_SECONDS,
          '1',
          true
        ).and_return(false)
        expect(SidekiqWorker).to receive(:enqueue_at).with(
          Escalation::Trigger::WORKER_BUSY_REQUEUE_DELAY_SECONDS.seconds.from_now,
          Escalation::EscalationWorker,
          hash_including(attempt_count: 2)
        )
        expect(Escalation::Xla::TicketXlaEscalation).not_to receive(:new)
        described_class.new.perform(base_args.merge(attempt_count: 1))
      end
    end

    it 'does not schedule when dequeue guard max attempts exceeded' do
      allow(BaseRedis).to receive(:set_key_with_expiry).with(
        expected_processing_key,
        Escalation::Trigger::ESCALATION_KEY_TTL_SECONDS_IN_SECONDS,
        '1',
        true
      ).and_return(false)
      expect(SidekiqWorker).not_to receive(:enqueue_at)
      expect(Rails.logger).to receive(:warn).with(/max attempts/)
      described_class.new.perform(
        base_args.merge(attempt_count: Escalation::Trigger::DEQUEUE_GUARD_MAX_ATTEMPTS)
      )
    end

    it 'does not schedule when attempt_count exceeds dequeue guard max' do
      allow(BaseRedis).to receive(:set_key_with_expiry).with(
        expected_processing_key,
        Escalation::Trigger::ESCALATION_KEY_TTL_SECONDS_IN_SECONDS,
        '1',
        true
      ).and_return(false)
      expect(SidekiqWorker).not_to receive(:enqueue_at)
      expect(Rails.logger).to receive(:warn).with(/max attempts/)
      described_class.new.perform(
        base_args.merge(attempt_count: Escalation::Trigger::DEQUEUE_GUARD_MAX_ATTEMPTS + 1)
      )
    end

    it 'returns early and logs when EscalationTriggerResolver.resolve returns nil (blank module_type)' do
      expect(BaseRedis).not_to receive(:key_exists?)
      expect(Rails.logger).to receive(:warn).with(/unknown or incomplete job args/)
      described_class.new.perform(
        base_args.merge(module_type: nil, policy_type: Escalation::EscalationTriggerResolver::POLICY_TYPE_XLA)
      )
    end

    it 'returns early and logs when job pair is unknown' do
      expect(BaseRedis).not_to receive(:key_exists?)
      expect(Rails.logger).to receive(:warn).with(/unknown or incomplete job args/)
      described_class.new.perform(
        base_args.merge(module_type: :ticket, policy_type: :unknown_type)
      )
    end

    it 'delegates to Trigger when entity_id is an empty string' do
      expect(Escalation::Trigger).to receive(:acquire_processing_key!).and_return(nil)
      expect(Escalation::Xla::TicketXlaEscalation).not_to receive(:new)
      described_class.new.perform(base_args.merge(entity_id: ''))
    end

    describe 'full XLA run after dequeue (notification type contract)' do
      let(:escalation_config) { { '1' => { 'score' => 80, 'agents_id' => [100], 'ag_list' => [] } } }

      it 'resolves klass, runs TicketXlaEscalation#call, and notifies with TICKET_XLA_SCORE_BREACHED' do
        allow(BaseRedis).to receive(:remove_key).with(expected_enqueue_key)
        allow(BaseRedis).to receive(:set_key_with_expiry).with(
          expected_processing_key,
          Escalation::Trigger::ESCALATION_KEY_TTL_SECONDS_IN_SECONDS,
          '1',
          true
        ).and_return(true)
        allow(BaseRedis).to receive(:remove_key).with(expected_processing_key)

        xla_detail = instance_double(
          XlaDetail,
          xla_policy_id: 1,
          xla_score: 70,
          xla_escalation_level: 0,
          present?: true
        )
        allow(xla_detail).to receive(:update_columns)

        recipient_user = instance_double(User, id: 100)
        cached_agent = instance_double(Agent, user_id: 100, user: recipient_user)

        account = instance_double(Account, id: 9)
        allow(account).to receive(:agents_from_cache).and_return([cached_agent])

        workspace = instance_double(Workspace, display_id: 10, groups_from_cache: [])

        ticket = instance_double(
          Helpdesk::Ticket,
          id: 5,
          workspace_id: 10,
          account_id: 9,
          account: account,
          xla_detail: xla_detail,
          workspace: workspace
        )
        allow(ticket).to receive(:try).with(:account_id).and_return(9)
        allow(ticket).to receive(:try).with(:id).and_return(5)
        allow(ticket).to receive(:responder).and_return(nil)

        allow(Helpdesk::Ticket).to receive(:find_by).with(id: 5, account_id: 9).and_return(ticket)

        fetcher = instance_double(Policy::Public::PolicyFetcherService)
        allow(fetcher).to receive(:call).and_return(id: 1, escalations: escalation_config)
        allow(Policy::Public::PolicyFetcherService).to receive(:new).and_return(fetcher)

        email_notification = instance_double(
          Itil::EmailNotification,
          agent_notification: true,
          notification_type: EmailNotification::TICKET_XLA_SCORE_BREACHED
        )
        allow(Itil::EmailNotification).to receive(:find_by).and_return(email_notification)

        expect(SlaNotifier).to receive(:send_email).with(
          ticket,
          [recipient_user],
          EmailNotification::TICKET_XLA_SCORE_BREACHED,
          ''
        )

        described_class.new.perform(base_args)
      end
    end

    it 'logs error and still clears processing key when escalation #call raises' do
      allow(BaseRedis).to receive(:remove_key).with(expected_enqueue_key)
      allow(BaseRedis).to receive(:set_key_with_expiry).with(
        expected_processing_key,
        Escalation::Trigger::ESCALATION_KEY_TTL_SECONDS_IN_SECONDS,
        '1',
        true
      ).and_return(true)

      instance = instance_double(Escalation::Xla::TicketXlaEscalation)
      allow(Escalation::Xla::TicketXlaEscalation).to receive(:new).with(entity_id: 5).and_return(instance)
      allow(instance).to receive(:call).and_raise(StandardError, 'escalation failed')

      expect(Rails.logger).to receive(:error).with(
        a_string_including('EscalationWorker#perform failed', 'escalation failed')
      )
      expect(BaseRedis).to receive(:remove_key).with(expected_processing_key)

      described_class.new.perform(base_args)
    end
  end
end

RSpec.describe PolicyConcerns::Xla do
  include ActiveSupport::Testing::TimeHelpers

  describe '#update_xla_score (escalation enqueue path)' do
    # +allocate+ skips +initialize+, leaving internal attribute/association state nil so stubbing
    # +account_id+ can raise (+fetch_value+ / +association_instance_get+). A normal +new+ record is enough.
    let(:ticket) do
      Helpdesk::Ticket.new.tap do |t|
        t.write_attribute(:account_id, 802)
        t.write_attribute(:id, 901)
      end
    end
    let(:xla_detail) { double('xla_detail', xla_policy_id: 1, present?: true) }
    let(:metrics_builder) { double('metrics_builder') }

    before do
      allow(ticket).to receive(:xla_detail).and_return(xla_detail)
      # Do not stub private xla_policy_config — use real Ticket::XlaPolicyConfig from register_policy_callbacks.
      allow(ticket).to receive(:is_resolved_or_closed?).and_return(false)
      allow(ticket).to receive(:resolved_now?).and_return(false)
      allow(Ticket::XlaEntityMetricsBuilder).to receive(:new).with(ticket).and_return(metrics_builder)
      # +invalid_policy?+ treats missing +:active+ as inactive — must mark policy active for compute to run.
      allow(ticket).to receive(:fetch_xla_policy_details).and_return(
        { active: true, action_data: { 'thresholds' => {} } }
      )
      allow(metrics_builder).to receive(:call).and_return({ reliability: { any: [] } })
      allow(Account).to receive(:current).and_return(instance_double(Account, id: 802))
      allow(xla_detail).to receive(:update_columns)
    end

    context 'when score computation succeeds' do
      before do
        allow(XlaScore::XlaScoreComputationService).to receive(:call).and_return(
          reliability_score: 1,
          quality_score: 1,
          effort_score: 1,
          xla_score: 80
        )
        allow(Ticket::XlaPolicyConfig).to receive(:should_compute_score?).with(ticket).and_return(true)
      end

      it 'invokes escalation enqueue with entity_id and policy job tags' do
        expect(Escalation::Trigger).to receive(:send_to_sidekiq!).with(
          hash_including(
            entity_id: 901,
            module_type: Ticket::XlaPolicyConfig.module_type,
            policy_type: Ticket::XlaPolicyConfig.policy_type
          )
        )
        ticket.send(:update_xla_score)
      end
    end

    context 'when score computation raises' do
      before do
        allow(Ticket::XlaPolicyConfig).to receive(:should_compute_score?).with(ticket).and_return(true)
        allow(XlaScore::XlaScoreComputationService).to receive(:call).and_raise(StandardError, 'boom')
      end

      it 'does not persist scores or enqueue escalation' do
        expect(ticket).not_to receive(:persist_xla_scores)
        expect(SidekiqWorker).not_to receive(:enqueue)
        expect { ticket.send(:compute_xla_score) }.not_to raise_error
      end
    end
  end

  describe '#trigger_xla_escalation' do
    let(:policy_config) do
      double(
        'policy_config',
        module_type: Ticket::XlaPolicyConfig.module_type,
        policy_type: Ticket::XlaPolicyConfig.policy_type
      )
    end
    let(:expected_enqueue_key) do
      Redis::RedisKeys::ESCALATION_ENQUEUE % {
        account_id: 66,
        module_type: Ticket::XlaPolicyConfig.module_type.to_s.downcase,
        policy_type: Ticket::XlaPolicyConfig.policy_type.to_s.downcase,
        entity_id: '55'
      }
    end
    let(:expected_processing_key) do
      Redis::RedisKeys::ESCALATION_PROCESSING % {
        account_id: 66,
        module_type: Ticket::XlaPolicyConfig.module_type.to_s.downcase,
        policy_type: Ticket::XlaPolicyConfig.policy_type.to_s.downcase,
        entity_id: '55'
      }
    end

    it 'sets enqueue NX and enqueues worker when idle' do
      ticket = Helpdesk::Ticket.allocate
      allow(ticket).to receive_messages(id: 55, xla_policy_config: policy_config)
      allow(Account).to receive(:current).and_return(instance_double(Account, id: 66))
      allow(BaseRedis).to receive(:key_exists?).with(expected_enqueue_key).and_return(false)
      allow(BaseRedis).to receive(:key_exists?).with(expected_processing_key).and_return(false)
      allow(BaseRedis).to receive(:set_key_with_expiry).with(
        expected_enqueue_key,
        Escalation::Trigger::ESCALATION_KEY_TTL_SECONDS_IN_SECONDS,
        '1',
        true
      ).and_return(true)

      expect(SidekiqWorker).to receive(:enqueue).with(
        Escalation::EscalationWorker,
        hash_including(
          entity_id: 55,
          module_type: policy_config.module_type,
          policy_type: policy_config.policy_type
        )
      )

      ticket.send(:trigger_xla_escalation)
    end

    it 'does not enqueue when enqueue key already exists' do
      ticket = Helpdesk::Ticket.allocate
      allow(ticket).to receive_messages(id: 55, xla_policy_config: policy_config)
      allow(Account).to receive(:current).and_return(instance_double(Account, id: 66))
      allow(BaseRedis).to receive(:key_exists?).with(expected_enqueue_key).and_return(true)

      expect(SidekiqWorker).not_to receive(:enqueue)
      expect(SidekiqWorker).not_to receive(:enqueue_at)
      ticket.send(:trigger_xla_escalation)
    end

    it 'sets enqueue and schedules delayed worker when processing key exists' do
      freeze_time do
        # +Escalation::Trigger+ uses +WORKER_BUSY_REQUEUE_DELAY_SECONDS.seconds.from_now+ (integer × Duration).
        stub_const('Escalation::Trigger::WORKER_BUSY_REQUEUE_DELAY_SECONDS', 60)
        ticket = Helpdesk::Ticket.allocate
        allow(ticket).to receive_messages(id: 55, xla_policy_config: policy_config)
        allow(Account).to receive(:current).and_return(instance_double(Account, id: 66))
        allow(BaseRedis).to receive(:key_exists?).with(expected_enqueue_key).and_return(false)
        allow(BaseRedis).to receive(:key_exists?).with(expected_processing_key).and_return(true)
        expect(BaseRedis).to receive(:set_key_with_expiry).with(
          expected_enqueue_key,
          Escalation::Trigger::ESCALATION_KEY_TTL_SECONDS_IN_SECONDS,
          '1',
          true
        )
        expect(SidekiqWorker).to receive(:enqueue_at).with(
          60.seconds.from_now,
          Escalation::EscalationWorker,
          hash_including(
            entity_id: 55,
            module_type: policy_config.module_type,
            policy_type: policy_config.policy_type
          )
        )

        ticket.send(:trigger_xla_escalation)
      end
    end

    it 'does not enqueue when idle but enqueue NX loses the race' do
      ticket = Helpdesk::Ticket.allocate
      allow(ticket).to receive_messages(id: 55, xla_policy_config: policy_config)
      allow(Account).to receive(:current).and_return(instance_double(Account, id: 66))
      allow(BaseRedis).to receive(:key_exists?).with(expected_enqueue_key).and_return(false)
      allow(BaseRedis).to receive(:key_exists?).with(expected_processing_key).and_return(false)
      allow(BaseRedis).to receive(:set_key_with_expiry).with(
        expected_enqueue_key,
        Escalation::Trigger::ESCALATION_KEY_TTL_SECONDS_IN_SECONDS,
        '1',
        true
      ).and_return(false)

      expect(SidekiqWorker).not_to receive(:enqueue)
      expect(SidekiqWorker).not_to receive(:enqueue_at)
      ticket.send(:trigger_xla_escalation)
    end
  end
end
