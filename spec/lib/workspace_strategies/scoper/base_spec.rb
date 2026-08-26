# frozen_string_literal: true

require 'spec_helper'
require_relative 'data_helper'

Dir[Rails.root.join('spec/lib/workspace_strategies/shared_examples/scopes/*.rb')].each { |file| require file }

describe WorkspaceStrategies::Scoper::Base do
  include WorkspaceStrategies::Scoper::DataHelper
  include WorkspaceTestHelper

  let(:test_workspace) { create_workspace(state: Workspace::WORKSPACE_STATE[:active], primary: false) }
  let(:another_workspace) { create_workspace(state: Workspace::WORKSPACE_STATE[:active], primary: false) }

  describe '#call' do
    context 'for ITSM mode' do
      context 'scope: local' do
        let(:count) { 1 }

        it_behaves_like 'local_scope', :groups
      end

      context 'scope: global' do
        let(:count) { 2 }

        it_behaves_like 'global_scope', :departments
      end

      context 'scope: global_and_local' do
        let(:count) { 3 }

        it_behaves_like 'global_and_local_scope', :sla_policies
        it_behaves_like 'global_and_local_scope', :workflows
      end

      # context 'scope: shared' do
      #   let(:count) { 2 }
      #   before { allow_any_instance_of(Account).to receive(:mode).and_return(:msp) }

      #   it_behaves_like 'shared_scope', :sla_policies
      # end

      context 'with any runtime_scope in params' do
        let(:count) { 1 }
        before { setup_groups }

        it 'overrides the configured scope and invokes the runtime_scope passed' do
          # in ITSM, agent_groups is local. However, when runtime_scope is passed, the runtime_scope is honored
          obj = described_class.new(mod: :groups, workspace: test_workspace, runtime_scope: :account)
          expect(obj.call.count).to eql(Account.current.groups.count)
        end
      end

      it 'returns strategy_name' do
        obj = described_class.new(mod: :departments, workspace: test_workspace)
        expect(obj.send(:strategy_name)).to be(:itsm_strategy)
      end
    end

    context 'for MSP mode', account_mode: :msp do
      context 'scope: local' do
        let(:count) { 1 }

        # it_behaves_like 'local_scope', :departments # TODO: add department spec, when workspace_id is added to departments
      end

      context 'scope: global' do
        let(:count) { 1 }

        it_behaves_like 'global_scope', :groups
      end

      context 'scope: global_and_local' do
        let(:count) { 3 }

        it_behaves_like 'global_and_local_scope', :workflows
      end

      # context 'scope: shared' do
      #   let(:count) { 2 }

      #   it_behaves_like 'shared_scope', :sla_policies
      # end

      it 'returns strategy_name' do
        obj = described_class.new(mod: :departments, workspace: test_workspace)
        expect(obj.send(:strategy_name)).to be(:msp_strategy)
      end
    end
  end

  describe 'private methods' do
    context 'with itsm_strategy', account_mode: :itsm do
      let(:dept_scope) { { global: true, local: false, shared: false } }

      it 'returns itsm strategy scope for given module' do
        obj = described_class.new(mod: :departments, workspace: nil)
        expect(obj.send(:global?)).to be_truthy
        expect(obj.send(:strictly_global?)).to be_truthy
        expect(obj.send(:strictly_local?)).to be_falsey
        expect(obj.send(:local?)).to be_falsey
        expect(obj.send(:shared?)).to be_falsey
        expect(obj.send(:module_config)).to eql(dept_scope)
        expect(obj.send(:module_list)[:departments]).to eql(dept_scope)
      end
    end
  end

  describe 'negative cases' do
    context 'with invalid module name' do
      it 'returns error' do
        obj = described_class.new(mod: :invalid, workspace: test_workspace)
        expect { obj.call }.to raise_error(NoMethodError, /undefined method 'invalid' for/)
      end
    end
  end
end
