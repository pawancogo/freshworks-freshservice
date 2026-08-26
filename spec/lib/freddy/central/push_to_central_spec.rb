# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Freddy::Central::PushToCentral, type: :unit do
  let(:account) do
    instance_double(
      Account,
      id: 831_280_789,
      freshid_account_id: 42_000_001,
      full_domain: double(to_s: 'eadinfocity12011854.freshregression.com'),
      domain: double(to_s: 'eadinfocity12011854'),
      organisation: double(org_uid: 'org-1'),
      freddy_copilot_addon?: true,
      freddy_migration_enterprise_addon?: false
    )
  end
  let(:user) do
    instance_double(User, id: 16_742_770, name: 'FSAgent1 Automation', present?: true)
  end

  subject(:push) { described_class.new(account: account, user: user) }
  let(:push_without_user) { described_class.new(account: account, user: nil) }

  let(:account_without_organisation) do
    instance_double(
      Account,
      id: 831_280_789,
      freshid_account_id: 42_000_001,
      full_domain: double(to_s: 'eadinfocity12011854.freshregression.com'),
      domain: double(to_s: 'eadinfocity12011854'),
      organisation: nil
    )
  end

  before do
    allow(PodConfig).to receive(:[]).with('CURRENT_POD').and_return('poduseast1')
    allow(PodConfig).to receive(:[]).with('CURRENT_REGION').and_return('us-east-1')
    allow(LoadBalancedSidekiqWorker).to receive(:enqueue)
  end

  describe '#initialize' do
    it 'falls back to Account.current when account is not provided' do
      allow(Account).to receive(:current).and_return(account)
      allow(User).to receive(:current).and_return(user)

      push_default = described_class.new

      push_default.send(
        :enqueue_payload,
        payload_type: 'feature_create',
        inner_payload: {},
        payload_version: '1.0.0'
      )

      expect(LoadBalancedSidekiqWorker).to have_received(:enqueue) do |_worker, args|
        expect(args[:params][:account_id]).to eq('831280789')
      end
    end
  end

  describe '#enqueue_payload' do
    it 'includes organisation_id from account.organisation and enqueues FreshPipe with skip_payload_building' do
      push.send(
        :enqueue_payload,
        payload_type: 'feature_create',
        inner_payload: { model: Freddy::CopilotConstants::FEATURE_MODEL },
        payload_version: '1.0.0'
      )

      expect(LoadBalancedSidekiqWorker).to have_received(:enqueue).with(
        FreshPipe,
        hash_including(
          version: 2,
          params: hash_including(
            account_id: '831280789',
            freshid_account_id: '42000001',
            organisation_id: 'org-1',
            sub_domain: 'eadinfocity12011854',
            payload: hash_including(model: Freddy::CopilotConstants::FEATURE_MODEL),
            payload_type: 'feature_create',
            payload_version: '1.0.0',
            pod: 'poduseast1',
            region: 'us-east-1',
            service: Freddy::CopilotConstants::FRESHSERVICE,
            skip_payload_building: true
          )
        )
      )
    end

    it 'sets organisation_id to empty string when organisation is nil' do
      described_class.new(account: account_without_organisation, user: user).send(
        :enqueue_payload,
        payload_type: 'feature_create',
        inner_payload: {},
        payload_version: '1.0.0'
      )

      expect(LoadBalancedSidekiqWorker).to have_received(:enqueue) do |_worker, args|
        expect(args[:params][:organisation_id]).to eq('')
      end
    end
  end

  describe '#dispatch_feature_event' do
    it 'accepts string action matching FEATURE_PAYLOAD_TYPES' do
      push.dispatch_feature_event(action: 'create', feature_name: 'sample_feature', enabled: true)

      expect(LoadBalancedSidekiqWorker).to have_received(:enqueue) do |_worker, args|
        expect(args[:params][:payload_type]).to eq('feature_create')
      end
    end

    it 'builds generic inner payload for Central' do
      push.dispatch_feature_event(
        action: :create,
        feature_name: 'sample_feature',
        enabled: true,
        meta: {
          model_properties: {
            id: 101_288_959,
            created_at: '2024-01-18T10:15:27+05:30',
            updated_at: '2024-01-18T10:15:27+05:30'
          },
          event_info: {
            sample_flag: true
          }
        }
      )

      expect(LoadBalancedSidekiqWorker).to have_received(:enqueue) do |_worker, args|
        outer = args[:params]
        p = outer[:payload].with_indifferent_access
        model_properties = p[:model_properties].with_indifferent_access
        event_info = p[:event_info].with_indifferent_access
        expect(model_properties[:name]).to eq('sample_feature')
        expect(model_properties[:id]).to eq(101_288_959)
        expect(p[:model]).to eq(Freddy::CopilotConstants::FEATURE_MODEL)
        expect(event_info[:sample_flag]).to eq(true)
        expect(outer[:payload_type]).to eq('feature_create')
        expect(outer[:payload_version]).to eq('1.0.0')
        expect(outer[:account_id]).to eq('831280789')
        expect(outer[:freshid_account_id]).to eq('42000001')
        expect(outer[:organisation_id]).to eq('org-1')
        expect(outer[:pod]).to eq('poduseast1')
        expect(outer[:region]).to eq('us-east-1')
        expect(outer[:skip_payload_building]).to eq(true)
      end
    end

    it 'enqueues update payload with feature_update type' do
      push.dispatch_feature_event(
        action: :update,
        feature_name: 'sample_feature',
        enabled: false,
        meta: {
          model_properties: { id: 101_288_959 }
        }
      )

      expect(LoadBalancedSidekiqWorker).to have_received(:enqueue) do |_worker, args|
        outer = args[:params]
        p = outer[:payload].with_indifferent_access
        expect(outer[:payload_type]).to eq('feature_update')
        expect(outer[:payload_version]).to eq('1.0.0')
        expect(p[:model_properties][:name]).to eq('sample_feature')
      end
    end

    it 'enqueues destroy payload with feature_destroy type' do
      push.dispatch_feature_event(
        action: :destroy,
        feature_name: 'sample_feature',
        meta: {
          model_properties: { id: 101_288_959 }
        }
      )

      expect(LoadBalancedSidekiqWorker).to have_received(:enqueue) do |_worker, args|
        outer = args[:params]
        p = outer[:payload].with_indifferent_access
        expect(outer[:payload_type]).to eq('feature_destroy')
        expect(outer[:payload_version]).to eq('1.0.0')
        expect(p[:model_properties][:name]).to eq('sample_feature')
      end
    end

    it 'omits event_info when not provided' do
      push.dispatch_feature_event(
        action: :create,
        feature_name: 'sample_feature',
        enabled: true,
        meta: {
          model_properties: {
            id: 101_288_959,
            created_at: '2024-01-18T10:15:27+05:30',
            updated_at: '2024-01-18T10:15:27+05:30'
          }
        }
      )

      expect(LoadBalancedSidekiqWorker).to have_received(:enqueue) do |_worker, args|
        outer = args[:params]
        p = outer[:payload].with_indifferent_access
        model_properties = p[:model_properties].with_indifferent_access
        expect(p[:event_info]).to be_nil
        expect(model_properties[:name]).to eq('sample_feature')
        expect(model_properties[:id]).to eq(101_288_959)
        expect(outer[:payload_type]).to eq('feature_create')
        expect(outer[:payload_version]).to eq('1.0.0')
        expect(outer[:account_id]).to eq('831280789')
        expect(outer[:freshid_account_id]).to eq('42000001')
        expect(outer[:pod]).to eq('poduseast1')
        expect(outer[:region]).to eq('us-east-1')
      end
    end

    it 'adds optional top-level payload fields when present in meta' do
      push.dispatch_feature_event(
        action: :create,
        feature_name: 'sample_feature',
        enabled: true,
        meta: {
          associations: { parent: { id: 11 } },
          changes: { model_changes: { enabled: [false, true] } },
          accept: true,
          mkp_accept: false
        }
      )

      expect(LoadBalancedSidekiqWorker).to have_received(:enqueue) do |_worker, args|
        p = args[:params][:payload].with_indifferent_access
        expect(p[:associations]).to eq({ parent: { id: 11 } }.with_indifferent_access)
        expect(p[:changes]).to eq({ model_changes: { enabled: [false, true] } }.with_indifferent_access)
        expect(p[:accept]).to eq(true)
        expect(p[:mkp_accept]).to eq(false)
      end
    end

    it 'builds empty actor payload when user is nil' do
      allow(User).to receive(:current).and_return(nil)

      push_without_user.dispatch_feature_event(
        action: :create,
        feature_name: 'sample_feature',
        enabled: true,
        meta: {
          model_properties: { id: 101_288_959 }
        }
      )

      expect(LoadBalancedSidekiqWorker).to have_received(:enqueue) do |_worker, args|
        outer = args[:params]
        p = outer[:payload].with_indifferent_access
        expect(p[:actor]).to eq({})
        expect(outer[:payload_type]).to eq('feature_create')
      end
    end

    it 'builds actor payload when user is present' do
      push.dispatch_feature_event(
        action: :create,
        feature_name: 'sample_feature',
        enabled: true
      )

      expect(LoadBalancedSidekiqWorker).to have_received(:enqueue) do |_worker, args|
        p = args[:params][:payload].with_indifferent_access
        expect(p[:actor]).to eq({ 'id' => 16_742_770, 'name' => 'FSAgent1 Automation', 'type' => 'agent' })
      end
    end
  end

  describe '#actor_payload' do
    it 'returns agent payload when user is present' do
      expect(push.send(:actor_payload)).to eq({ id: 16_742_770, name: 'FSAgent1 Automation', type: 'agent' })
    end

    it 'returns empty hash when user is nil' do
      allow(User).to receive(:current).and_return(nil)

      expect(push_without_user.send(:actor_payload)).to eq({})
    end
  end

  describe '#dispatch_tfs_field_event' do
    it 'enqueues fs_tfs_field_create with TFS model and model_properties' do
      model_props = { id: 42, name: 'priority', field_type: 'default_priority', enabled: true }

      push_without_user.dispatch_tfs_field_event(action: :create, model_properties: model_props)

      expect(LoadBalancedSidekiqWorker).to have_received(:enqueue) do |_worker, args|
        outer = args[:params]
        p = outer[:payload].with_indifferent_access
        expect(outer[:payload_type]).to eq(Freddy::CopilotConstants::TFS_FIELD_PAYLOAD_TYPES[:create])
        expect(p[:model]).to eq(Freddy::CopilotConstants::TFS_MODEL)
        expect(p[:model_properties].with_indifferent_access[:id]).to eq(42)
        expect(p[:model_properties].with_indifferent_access[:name]).to eq('priority')
      end
    end
  end

  describe '#dispatch_tfs_field_event' do
    it 'enqueues fs_tfs_field_update' do
      push.dispatch_tfs_field_event(action: :update, model_properties: { id: 5, enabled: false })

      expect(LoadBalancedSidekiqWorker).to have_received(:enqueue) do |_worker, args|
        expect(args[:params][:payload_type]).to eq(Freddy::CopilotConstants::TFS_FIELD_PAYLOAD_TYPES[:update])
        p = args[:params][:payload].with_indifferent_access
        expect(p[:model]).to eq(Freddy::CopilotConstants::TFS_MODEL)
      end
    end
  end

  describe '#dispatch_tfs_field_event' do
    it 'enqueues fs_tfs_field_destroy' do
      push_without_user.dispatch_tfs_field_event(action: :destroy, model_properties: { id: 7 })

      expect(LoadBalancedSidekiqWorker).to have_received(:enqueue) do |_worker, args|
        expect(args[:params][:payload_type]).to eq(Freddy::CopilotConstants::TFS_FIELD_PAYLOAD_TYPES[:destroy])
        p = args[:params][:payload].with_indifferent_access
        expect(p[:model_properties].with_indifferent_access[:id]).to eq(7)
      end
    end
  end

  describe '#tfs_dispatch_allowed?' do
    it 'returns true when action is :destroy' do
      expect(push.send(:tfs_dispatch_allowed?, :destroy)).to be(true)
    end

    it 'returns true when freddy_copilot_addon? is true' do
      expect(push.send(:tfs_dispatch_allowed?, :create)).to be(true)
    end

    it 'returns false when freddy_copilot_addon? is false' do
      allow(account).to receive(:freddy_copilot_addon?).and_return(false)
      expect(push.send(:tfs_dispatch_allowed?, :create)).to be(false)
    end

    it 'returns true when freddy_migration_enterprise_addon? is true' do
      allow(account).to receive(:freddy_migration_enterprise_addon?).and_return(true)
      allow(account).to receive(:freddy_copilot_addon?).and_return(false)
      expect(push.send(:tfs_dispatch_allowed?, :update)).to be(true)
    end

    it 'returns true when freddy_migration_enterprise_addon? is true' do
      allow(account).to receive(:freddy_migration_enterprise_addon?).and_return(true)
      allow(account).to receive(:freddy_copilot_addon?).and_return(false)
      expect(push.send(:tfs_dispatch_allowed?, :update)).to be(true)
    end

    it 'does not enqueue when tfs dispatch is not allowed' do
      allow(account).to receive(:freddy_copilot_addon?).and_return(false)
      allow(account).to receive(:freddy_migration_enterprise_addon?).and_return(false)
      push.dispatch_tfs_field_event(action: :create, model_properties: { id: 5 })
      expect(LoadBalancedSidekiqWorker).not_to have_received(:enqueue)
    end
  end
end
