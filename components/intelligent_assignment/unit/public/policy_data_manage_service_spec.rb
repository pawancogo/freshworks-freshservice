# frozen_string_literal: true

require "#{ROOT}/components/intelligent_assignment/lib/intelligent_assignment/public/policy_data_manage_service"

RSpec.describe IntelligentAssignment::Public::PolicyDataManageService, type: :unit do
  describe '.execute' do
    let(:account) { instance_double('Account') }

    context 'when operation is unknown' do
      it 'raises ArgumentError' do
        expect do
          described_class.execute(operation: 'something_else', account: account)
        end.to raise_error(ArgumentError, /Unknown operation/)
      end
    end

    context "when operation is 'create'" do
      before do
        stub_const('Current', Module.new) unless defined?(Current)
      end

      context 'when workspace_creation_seeding is present' do
        it 'returns early without seeding' do
          allow(Current).to receive(:workspace_creation_seeding).and_return(true)
          expect(account).not_to receive(:workspaces_from_cache)

          described_class.execute(operation: 'create', account: account)
        end
      end

      context 'when workspace_creation_seeding is not present' do
        let(:global_ws) do
          double('Workspace',
                 global_workspace?: true,
                 display_id: 2)
        end

        let(:non_global_ws) do
          double('Workspace',
                 global_workspace?: false,
                 template_type: 1,
                 display_id: 2)
        end

        let(:seed_instance) { instance_double('Seeds::Workspace::Itsm::AssignmentPolicies') }

        before do
          allow(Current).to receive(:workspace_creation_seeding).and_return(nil)

          allow(account).to receive(:workspaces_from_cache).and_return([global_ws, non_global_ws])

          stub_const('Workspace', Module.new) unless defined?(Workspace)
          stub_const('Workspace::TEMPLATE_TYPE_BY_ID', { 1 => 'it' })

          stub_const('Seeds', Module.new) unless defined?(Seeds)
          stub_const('Seeds::Workspace', Module.new) unless defined?(Seeds::Workspace)
          stub_const('Seeds::Workspace::Itsm', Module.new) unless defined?(Seeds::Workspace::Itsm)
          stub_const('Seeds::Workspace::Itsm::AssignmentPolicies', Class.new)
          allow(Seeds::Workspace::Itsm::AssignmentPolicies).to receive(:new).and_return(seed_instance)
        end

        it 'skips global workspaces and seeds non-global ones' do
          expect(seed_instance).to receive(:safe_send).with('seed_it_workspace_assignment_policies', 'it').once

          described_class.execute(operation: 'create', account: account)
        end
      end
    end

    context "when operation is 'delete'" do
      it 'destroys all assignment_policies for the account' do
        policies_assoc = instance_double('ActiveRecord::Relation')
        allow(account).to receive(:assignment_policies).and_return(policies_assoc)
        expect(policies_assoc).to receive(:destroy_all).once

        described_class.execute(operation: 'delete', account: account)
      end
    end
  end
end
