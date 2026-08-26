# frozen_string_literal: true

require 'spec_helper'

describe WorkspaceStrategies::Identifier do
  include WorkspaceTestHelper

  let!(:new_workspace) { create_workspace({}) }

  describe '#allowed_workspace_ids' do
    context 'for ITSM mode' do
      let(:all_workspace_ids) { @account.workspaces_from_cache_by_display_ids.keys }
      let(:global_workspace_id) { @account.global_workspace_from_cache.display_id }
      let(:local_workspace_ids) { all_workspace_ids - [global_workspace_id] }

      context 'when module is global_and_local' do
        let(:identifier) { described_class.new(module_type: :sla_policies) }

        it 'returns all workspace ids' do
          expect(identifier.allowed_workspace_ids).to match_array(all_workspace_ids)
        end
      end

      context 'when module is global' do
        let(:identifier) { described_class.new(module_type: :departments) }

        it 'returns only global workspace id' do
          expect(identifier.allowed_workspace_ids).to eq([global_workspace_id])
        end
      end

      context 'when module is local' do
        let(:identifier) { described_class.new(module_type: :groups) }

        it 'returns only local workspace ids' do
          expect(identifier.allowed_workspace_ids).to match_array(local_workspace_ids)
        end
      end

      context 'when module is not configured' do
        let(:identifier) { described_class.new(module_type: :unknown_module) }

        it 'returns local workspace ids as default' do
          expect(identifier.allowed_workspace_ids).to match_array(local_workspace_ids)
        end
      end
    end

    context 'for MSP mode', account_mode: :msp do
      let(:all_workspace_ids) { @account.workspaces_from_cache_by_display_ids.keys }
      let(:global_workspace_id) { @account.global_workspace_from_cache.display_id }
      let(:local_workspace_ids) { all_workspace_ids - [global_workspace_id] }

      context 'when module is global_and_local' do
        let(:identifier) { described_class.new(module_type: :requester_groups) }

        it 'returns all workspace ids' do
          expect(identifier.allowed_workspace_ids).to match_array(all_workspace_ids)
        end
      end

      context 'when module is global' do
        let(:identifier) { described_class.new(module_type: :groups) }

        it 'returns only global workspace id' do
          expect(identifier.allowed_workspace_ids).to eq([global_workspace_id])
        end
      end

      context 'when module is local' do
        let(:identifier) { described_class.new(module_type: :departments) }

        it 'returns only local workspace ids' do
          expect(identifier.allowed_workspace_ids).to match_array(local_workspace_ids)
        end
      end
    end
  end
end
