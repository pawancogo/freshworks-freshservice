# frozen_string_literal: true

require "#{ROOT}/components/skill_core/app/services/skill_core/skillsets/config_service"

RSpec.describe SkillCore::Skillsets::ConfigService, type: :unit do
  let(:account) { instance_double('Account', id: 1) }
  let(:service) { described_class.new(account: account) }

  before do
    stub_const('::Account', Class.new)
    stub_const('::Workspace', Class.new)
    stub_const('::Config', Class.new)
    stub_const('::Config::TYPES', { skillset: 33, ws_skillset: 34 }.freeze)
    stub_const('SkillCore::Skillsets::Constants::GLOBAL_SKILLSET_CONFIG', { enabled: false, trained: false }.freeze)
    stub_const('SkillCore::Skillsets::Constants::WS_SKILLSET_CONFIG', {
      published_exists: false,
      ticket: { migration_completed: false, computation_completed: false }
    }.freeze)
    tagged_log_writer = class_double('TaggedLogWriter', error: true).as_stubbed_const
    allow(tagged_log_writer).to receive(:error)
  end

  describe '#initialize' do
    it 'sets account from argument' do
      config_service = described_class.new(account: account)
      expect(config_service.account).to eq(account)
    end

    it 'defaults to Account.current when account not given' do
      allow(Account).to receive(:current).and_return(account)
      config_service = described_class.new
      expect(config_service.account).to eq(account)
    end
  end

  describe '#seed_configs' do
    context 'when account is nil' do
      let(:service) { described_class.new(account: nil) }

      it 'returns early without calling seed methods' do
        expect(service).not_to receive(:seed_account_level_config)
        service.seed_configs
      end
    end

    context 'when account is present' do
      let(:workspaces_relation) { double('WorkspacesRelation') }

      before do
        allow(::Config).to receive(:skillset=)
        allow(Workspace).to receive(:current).and_return(nil)
        allow(Workspace).to receive(:reset_current)
        allow(account).to receive(:workspaces_from_cache).and_return(workspaces_relation)
        allow(workspaces_relation).to receive(:visible).and_return(workspaces_relation)
        allow(workspaces_relation).to receive(:find_each)
      end

      it 'seeds account-level skillset config with GLOBAL_SKILLSET_CONFIG', testID: '61805853' do
        service.seed_configs
        expect(::Config).to have_received(:skillset=).with(SkillCore::Skillsets::Constants::GLOBAL_SKILLSET_CONFIG)
      end

      it 'restores actual workspace after seeding' do
        actual_workspace = double('Workspace', make_current: true)
        allow(Workspace).to receive(:current).and_return(actual_workspace)

        service.seed_configs

        expect(Workspace).to have_received(:reset_current)
        expect(actual_workspace).to have_received(:make_current)
      end

      context 'when account has no non-global workspaces' do
        before do
          allow(workspaces_relation).to receive(:find_each)
        end

        it 'does not call Config.ws_skillset=', testID: '61805857' do
          allow(::Config).to receive(:ws_skillset=)
          service.seed_configs
          expect(::Config).not_to have_received(:ws_skillset=)
        end
      end

      context 'when account has non-global workspaces' do
        let(:workspace1) { double('Workspace', id: 1, make_current: true) }
        let(:workspace2) { double('Workspace', id: 2, make_current: true) }

        before do
          allow(workspaces_relation).to receive(:find_each).and_yield(workspace1).and_yield(workspace2)
          allow(::Config).to receive(:ws_skillset=)
        end

        it 'iterates each workspace and seeds ws_skillset config', testID: '61805854, 61805858' do
          service.seed_configs

          expect(workspace1).to have_received(:make_current)
          expect(workspace2).to have_received(:make_current)
          expect(::Config).to have_received(:ws_skillset=).with(
            hash_including(workspace: workspace1, **SkillCore::Skillsets::Constants::WS_SKILLSET_CONFIG)
          )
          expect(::Config).to have_received(:ws_skillset=).with(
            hash_including(workspace: workspace2, **SkillCore::Skillsets::Constants::WS_SKILLSET_CONFIG)
          )
        end

        it 'overwrites existing configs if present', testID: '61805863' do
          service.seed_configs
          service.seed_configs # Second call simulates configs already existing

          expect(::Config).to have_received(:skillset=).with(SkillCore::Skillsets::Constants::GLOBAL_SKILLSET_CONFIG).twice
          expect(::Config).to have_received(:ws_skillset=).exactly(4).times
        end
      end

      context 'when an error is raised during workspace seeding' do
        let(:workspace1) { double('Workspace', id: 1, make_current: true) }
        let(:workspace2) { double('Workspace', id: 2, make_current: true) }

        it 'rescues per workspace, logs error, and continues to next workspace' do
          call_count = 0
          allow(workspaces_relation).to receive(:find_each).and_yield(workspace1).and_yield(workspace2)
          allow(::Config).to receive(:ws_skillset=) do
            call_count += 1
            raise StandardError.new('seed failed') if call_count == 1
          end

          expect { service.seed_configs }.not_to raise_error

          expect(TaggedLogWriter).to have_received(:error).with(
            hash_including(
              msg: a_string_matching(/Error while seeding skillset config for workspace 1.*seed failed/),
              tag: 'Skillset Feature Callbacks'
            )
          )
        end

        it 'restores actual workspace even when error occurs' do
          actual_workspace = double('Workspace', make_current: true)
          allow(Workspace).to receive(:current).and_return(actual_workspace)
          allow(workspaces_relation).to receive(:find_each).and_yield(workspace1)
          allow(::Config).to receive(:ws_skillset=).and_raise(StandardError.new('seed failed'))

          service.seed_configs

          expect(Workspace).to have_received(:reset_current)
          expect(actual_workspace).to have_received(:make_current)
        end
      end

      context 'when actual_workspace is nil' do
        before do
          allow(Workspace).to receive(:current).and_return(nil)
        end

        it 'does not raise when restoring workspace' do
          expect { service.seed_configs }.not_to raise_error
        end
      end
    end
  end

  describe '#delete_configs' do
    context 'when account is nil' do
      let(:service) { described_class.new(account: nil) }

      it 'returns early without raising' do
        expect { service.delete_configs }.not_to raise_error
      end
    end

    context 'when account is present' do
      let(:configs_relation) { double('ConfigsRelation') }
      let(:config_double) { double('Config', workspace: nil, workspace_id: nil, destroy!: true) }

      before do
        allow(Workspace).to receive(:current).and_return(nil)
        allow(Workspace).to receive(:reset_current)
        allow(account).to receive(:configs).and_return(configs_relation)
        allow(configs_relation).to receive(:where).and_return(configs_relation)
        allow(configs_relation).to receive(:includes).with(:workspace).and_return(configs_relation)
        allow(configs_relation).to receive(:find_each).and_yield(config_double)
      end

      it 'destroys account configs with skillset and ws_skillset types', testID: '61805855' do
        config_types = [Config::TYPES[:skillset], Config::TYPES[:ws_skillset]]

        service.delete_configs

        expect(configs_relation).to have_received(:where).with(config_type: config_types)
        expect(configs_relation).to have_received(:find_each)
        expect(config_double).to have_received(:destroy!)
      end

      it 'restores actual workspace after destroying configs' do
        actual_workspace = double('Workspace', make_current: true)
        allow(Workspace).to receive(:current).and_return(actual_workspace)

        service.delete_configs

        expect(Workspace).to have_received(:reset_current)
        expect(actual_workspace).to have_received(:make_current)
      end

      context 'when config has workspace' do
        let(:workspace) { double('Workspace', make_current: true) }
        let(:config_double) { double('Config', workspace: workspace, workspace_id: 5, destroy!: true) }

        it 'makes workspace current before destroying', testID: '61805856' do
          service.delete_configs

          expect(workspace).to have_received(:make_current)
          expect(config_double).to have_received(:destroy!)
        end
      end

      context 'when account has multiple configs across workspaces' do
        let(:workspace1) { double('Workspace', make_current: true) }
        let(:workspace2) { double('Workspace', make_current: true) }
        let(:config1) { double('Config', workspace: workspace1, workspace_id: 1, destroy!: true) }
        let(:config2) { double('Config', workspace: workspace2, workspace_id: 2, destroy!: true) }

        before do
          allow(configs_relation).to receive(:find_each).and_yield(config1).and_yield(config2)
        end

        it 'destroys all configs for each workspace', testID: '61805862' do
          service.delete_configs

          expect(workspace1).to have_received(:make_current)
          expect(workspace2).to have_received(:make_current)
          expect(config1).to have_received(:destroy!)
          expect(config2).to have_received(:destroy!)
        end
      end

      context 'when an error is raised during config destroy' do
        let(:config1) { double('Config', workspace: nil, workspace_id: nil, destroy!: true) }
        let(:config2) { double('Config', workspace: nil, workspace_id: 2, destroy!: true) }

        before do
          allow(configs_relation).to receive(:find_each).and_yield(config1).and_yield(config2)
          allow(config1).to receive(:destroy!).and_raise(StandardError.new('destroy failed'))
        end

        it 'rescues per config, logs error with workspace id, and continues' do
          expect { service.delete_configs }.not_to raise_error

          expect(TaggedLogWriter).to have_received(:error).with(
            hash_including(
              msg: a_string_matching(/Error while deleting skillset config for workspace.*destroy failed/),
              tag: 'Skillset Feature Callbacks'
            )
          )
          expect(config2).to have_received(:destroy!)
        end

        it 'restores actual workspace even when error occurs' do
          actual_workspace = double('Workspace', make_current: true)
          allow(Workspace).to receive(:current).and_return(actual_workspace)

          service.delete_configs

          expect(Workspace).to have_received(:reset_current)
          expect(actual_workspace).to have_received(:make_current)
        end
      end

      context 'when account has no configs' do
        before do
          allow(configs_relation).to receive(:find_each)
        end

        it 'does not raise and does not destroy any config', testID: '61805860' do
          expect { service.delete_configs }.not_to raise_error
          expect(configs_relation).to have_received(:find_each)
        end
      end

      context 'when actual_workspace is nil' do
        before do
          allow(Workspace).to receive(:current).and_return(nil)
        end

        it 'does not raise when restoring workspace' do
          expect { service.delete_configs }.not_to raise_error
        end
      end
    end
  end
end
