# frozen_string_literal: true

require "#{ROOT}/components/problem/lib/problem/services/public_interface.rb"

RSpec.describe Problem::Services::PublicInterface, type: :unit do
  subject(:public_interface) { described_class.new }

  # Mock the Account and Workspace classes to avoid spec_helper conflicts
  before do
    stub_const('Account', Class.new) unless defined?(Account)
    stub_const('Workspace', Class.new) unless defined?(Workspace)
    stub_const('ActiveRecord', Module.new) unless defined?(ActiveRecord)
    stub_const('ActiveRecord::RecordNotFound', Class.new(StandardError)) unless defined?(ActiveRecord::RecordNotFound)
    stub_const('::Itil::Problem', class_double('::Itil::Problem').as_stubbed_const)
    # Add current method to Account and Workspace classes
    allow(Account).to receive(:current)
    allow(Workspace).to receive(:current)
  end

  describe '#load_entity' do
    let(:current_account) { instance_double('Account') }
    let(:problems_relation) { instance_double('ActiveRecord::Relation') }
    let(:problem) { instance_double('Itil::Problem', display_id: 123, id: 1) }
    let(:display_id) { 123 }

    before do
      allow(current_account).to receive(:problems).and_return(problems_relation)
      allow(problems_relation).to receive(:find_by).and_return(problem)
    end

    context 'when current_account is provided' do
      it 'uses the provided account to find problems' do
        result = public_interface.load_entity(entity_id: display_id, current_account: current_account)

        expect(current_account).to have_received(:problems)
        expect(problems_relation).to have_received(:find_by).with(display_id: display_id)
        expect(result).to eq(problem)
      end
    end

    context 'when current_account is not provided' do
      before do
        # Mock Account.current properly for unit tests
        allow(Account).to receive(:current).and_return(current_account)
      end

      it 'uses Account.current as default' do
        result = public_interface.load_entity(entity_id: display_id)

        expect(Account).to have_received(:current)
        expect(current_account).to have_received(:problems)
        expect(problems_relation).to have_received(:find_by).with(display_id: display_id)
        expect(result).to eq(problem)
      end
    end

    context 'when problem is found' do
      it 'returns the problem instance' do
        result = public_interface.load_entity(entity_id: display_id, current_account: current_account)

        expect(result).to eq(problem)
        expect(result).to be_an_instance_of(RSpec::Mocks::InstanceVerifyingDouble)
      end
    end

    context 'when problem is not found' do
      before do
        allow(problems_relation).to receive(:find_by).and_return(nil)
      end

      it 'returns nil' do
        result = public_interface.load_entity(entity_id: display_id, current_account: current_account)

        expect(result).to be_nil
      end
    end

    context 'with different entity_id types' do
      context 'with string entity_id' do
        let(:string_display_id) { '123' }

        it 'passes string display_id to find_by' do
          public_interface.load_entity(entity_id: string_display_id, current_account: current_account)

          expect(problems_relation).to have_received(:find_by).with(display_id: string_display_id)
        end
      end

      context 'with integer entity_id' do
        let(:integer_display_id) { 123 }

        it 'passes integer entity_id to find_by' do
          public_interface.load_entity(entity_id: integer_display_id, current_account: current_account)

          expect(problems_relation).to have_received(:find_by).with(display_id: integer_display_id)
        end
      end

      context 'with nil entity_id' do
        let(:nil_display_id) { nil }

        it 'passes nil entity_id to find_by' do
          public_interface.load_entity(entity_id: nil_display_id, current_account: current_account)

          expect(problems_relation).to have_received(:find_by).with(display_id: nil_display_id)
        end
      end
    end

    context 'error handling' do
      context 'when account.problems raises an error' do
        before do
          allow(current_account).to receive(:problems).and_raise(StandardError, 'Database connection error')
        end

        it 'propagates the error' do
          expect do
            public_interface.load_entity(entity_id: display_id, current_account: current_account)
          end.to raise_error(StandardError, 'Database connection error')
        end
      end

      context 'when find_by raises an error' do
        before do
          allow(problems_relation).to receive(:find_by).and_raise(ActiveRecord::RecordNotFound, 'Problem not found')
        end

        it 'propagates the error' do
          expect do
            public_interface.load_entity(entity_id: display_id, current_account: current_account)
          end.to raise_error(ActiveRecord::RecordNotFound, 'Problem not found')
        end
      end

      context 'when Account.current is not available' do
        before do
          allow(Account).to receive(:current).and_raise(StandardError, 'No current account')
        end

        it 'propagates the error when no current_account is provided' do
          expect do
            public_interface.load_entity(entity_id: display_id)
          end.to raise_error(StandardError, 'No current account')
        end
      end
    end

    context 'method signature validation' do
      it 'requires entity_id parameter' do
        expect do
          public_interface.load_entity(current_account: current_account)
        end.to raise_error(ArgumentError, /missing keyword: :entity_id/)
      end

      it 'allows only entity_id parameter' do
        allow(Account).to receive(:current).and_return(current_account)
        allow(current_account).to receive(:problems).and_return(problems_relation)
        allow(problems_relation).to receive(:find_by).and_return(problem)

        expect do
          public_interface.load_entity(entity_id: display_id)
        end.not_to raise_error
      end

      it 'allows both entity_id and current_account parameters' do
        expect do
          public_interface.load_entity(entity_id: display_id, current_account: current_account)
        end.not_to raise_error
      end

      it 'raises error for unknown parameters' do
        expect do
          public_interface.load_entity(entity_id: display_id, unknown_param: 'value')
        end.to raise_error(ArgumentError, /unknown keyword.*unknown_param/)
      end
    end

    context 'integration scenarios' do
      let(:real_problem_attributes) do
        {
          display_id: 123,
          id: 1,
          subject: 'Test Problem',
          status: 'Open',
          priority: 'High'
        }
      end

      let(:realistic_problem) { double('Itil::Problem', real_problem_attributes) }

      before do
        allow(problems_relation).to receive(:find_by).and_return(realistic_problem)
      end

      it 'works with realistic problem attributes' do
        result = public_interface.load_entity(entity_id: display_id, current_account: current_account)

        expect(result.display_id).to eq(123)
        expect(result.subject).to eq('Test Problem')
        expect(result.status).to eq('Open')
        expect(result.priority).to eq('High')
      end
    end

    context 'performance considerations' do
      it 'makes only one database query through find_by' do
        public_interface.load_entity(entity_id: display_id, current_account: current_account)

        # Verify only one find_by call is made
        expect(problems_relation).to have_received(:find_by).once
      end

      it 'does not trigger additional queries on the account' do
        public_interface.load_entity(entity_id: display_id, current_account: current_account)

        # Only one method call on the account (problems)
        expect(current_account).to have_received(:problems).once
      end
    end

    context 'account scoping' do
      let(:account1) { instance_double('Account', id: 1) }
      let(:account2) { instance_double('Account', id: 2) }
      let(:problems_relation1) { instance_double('ActiveRecord::Relation') }
      let(:problems_relation2) { instance_double('ActiveRecord::Relation') }
      let(:problem1) { instance_double('Itil::Problem', id: 1, display_id: 123, account_id: 1) }
      let(:problem2) { instance_double('Itil::Problem', id: 2, display_id: 123, account_id: 2) }

      before do
        allow(account1).to receive(:problems).and_return(problems_relation1)
        allow(account2).to receive(:problems).and_return(problems_relation2)
        allow(problems_relation1).to receive(:find_by).and_return(problem1)
        allow(problems_relation2).to receive(:find_by).and_return(problem2)
      end

      it 'returns problem scoped to the correct account' do
        result1 = public_interface.load_entity(entity_id: display_id, current_account: account1)
        result2 = public_interface.load_entity(entity_id: display_id, current_account: account2)

        expect(result1).to eq(problem1)
        expect(result2).to eq(problem2)
        expect(result1.account_id).to eq(1)
        expect(result2.account_id).to eq(2)
      end
    end
  end

  describe 'class structure' do
    it 'is in the correct module namespace' do
      expect(described_class.name).to eq('Problem::Services::PublicInterface')
    end

    it 'responds to load_entity method' do
      expect(public_interface).to respond_to(:load_entity)
    end
  end

  describe 'initialization' do
    it 'creates instance without parameters' do
      expect { described_class.new }.not_to raise_error
    end

    it 'does not accept initialization parameters' do
      expect { described_class.new('unexpected_param') }.to raise_error(ArgumentError, /wrong number of arguments/)
    end
  end

  describe 'statelessness' do
    it 'does not maintain state between method calls' do
      account1 = instance_double('Account')
      account2 = instance_double('Account')
      problems_relation1 = instance_double('ActiveRecord::Relation')
      problems_relation2 = instance_double('ActiveRecord::Relation')

      allow(account1).to receive(:problems).and_return(problems_relation1)
      allow(account2).to receive(:problems).and_return(problems_relation2)
      allow(problems_relation1).to receive(:find_by).and_return(nil)
      allow(problems_relation2).to receive(:find_by).and_return(nil)

      # First call
      public_interface.load_entity(entity_id: 1, current_account: account1)

      # Second call with different account should not be affected by first call
      public_interface.load_entity(entity_id: 2, current_account: account2)

      expect(account1).to have_received(:problems).once
      expect(account2).to have_received(:problems).once
    end
  end

  describe '#problem_status_by_key' do
    let(:account) { instance_double('Account') }
    let(:problem_statuses_relation) { instance_double('ActiveRecord::Relation') }
    let(:problem_status) { instance_double('ProblemStatus', id: 1, name: 'Open', key: 'open') }

    before do
      allow(account).to receive(:problem_statuses).and_return(problem_statuses_relation)
      allow(problem_statuses_relation).to receive(:find_by).and_return(problem_status)
    end

    context 'when account is provided' do
      it 'uses the provided account to find problem status' do
        result = public_interface.problem_status_by_key(account: account, status_value: 'open')

        expect(account).to have_received(:problem_statuses)
        expect(problem_statuses_relation).to have_received(:find_by).with(id: 'open')
        expect(result).to eq(problem_status)
      end
    end

    context 'when account is not provided' do
      before do
        allow(Account).to receive(:current).and_return(account)
      end

      it 'uses Account.current as default' do
        result = public_interface.problem_status_by_key(status_value: 'open')

        expect(Account).to have_received(:current)
        expect(account).to have_received(:problem_statuses)
        expect(problem_statuses_relation).to have_received(:find_by).with(id: 'open')
        expect(result).to eq(problem_status)
      end
    end

    context 'with different find_by_key values' do
      context 'with :id key (default)' do
        it 'searches by id field' do
          public_interface.problem_status_by_key(account: account, status_value: '123')

          expect(problem_statuses_relation).to have_received(:find_by).with(id: '123')
        end
      end

      context 'with :name key' do
        it 'searches by name field' do
          public_interface.problem_status_by_key(account: account, find_by_key: :name, status_value: 'Open')

          expect(problem_statuses_relation).to have_received(:find_by).with(name: 'Open')
        end
      end

      context 'with :key key' do
        it 'searches by key field' do
          public_interface.problem_status_by_key(account: account, find_by_key: :key, status_value: 'open')

          expect(problem_statuses_relation).to have_received(:find_by).with(key: 'open')
        end
      end

      context 'with :display_id key' do
        it 'searches by display_id field' do
          public_interface.problem_status_by_key(account: account, find_by_key: :display_id, status_value: '456')

          expect(problem_statuses_relation).to have_received(:find_by).with(display_id: '456')
        end
      end
    end

    context 'with different status_value types' do
      context 'with string status_value' do
        it 'passes string value to find_by' do
          public_interface.problem_status_by_key(account: account, status_value: 'open')

          expect(problem_statuses_relation).to have_received(:find_by).with(id: 'open')
        end
      end

      context 'with integer status_value' do
        it 'passes integer value to find_by' do
          public_interface.problem_status_by_key(account: account, status_value: 123)

          expect(problem_statuses_relation).to have_received(:find_by).with(id: 123)
        end
      end

      context 'with symbol status_value' do
        it 'passes symbol value to find_by' do
          public_interface.problem_status_by_key(account: account, status_value: :open)

          expect(problem_statuses_relation).to have_received(:find_by).with(id: :open)
        end
      end

      context 'with nil status_value' do
        it 'passes nil value to find_by' do
          public_interface.problem_status_by_key(account: account, status_value: nil)

          expect(problem_statuses_relation).to have_received(:find_by).with(id: nil)
        end
      end
    end

    context 'when problem status is found' do
      it 'returns the problem status instance' do
        result = public_interface.problem_status_by_key(account: account, status_value: 'open')

        expect(result).to eq(problem_status)
        expect(result).to be_an_instance_of(RSpec::Mocks::InstanceVerifyingDouble)
      end
    end

    context 'when problem status is not found' do
      before do
        allow(problem_statuses_relation).to receive(:find_by).and_return(nil)
      end

      it 'returns nil' do
        result = public_interface.problem_status_by_key(account: account, status_value: 'nonexistent')

        expect(result).to be_nil
      end
    end

    context 'error handling' do
      context 'when account.problem_statuses raises an error' do
        before do
          allow(account).to receive(:problem_statuses).and_raise(StandardError, 'Database connection error')
        end

        it 'propagates the error' do
          expect do
            public_interface.problem_status_by_key(account: account, status_value: 'open')
          end.to raise_error(StandardError, 'Database connection error')
        end
      end

      context 'when find_by raises an error' do
        before do
          allow(problem_statuses_relation).to receive(:find_by).and_raise(ActiveRecord::RecordNotFound, 'Status not found')
        end

        it 'propagates the error' do
          expect do
            public_interface.problem_status_by_key(account: account, status_value: 'open')
          end.to raise_error(ActiveRecord::RecordNotFound, 'Status not found')
        end
      end

      context 'when Account.current is not available' do
        before do
          allow(Account).to receive(:current).and_raise(StandardError, 'No current account')
        end

        it 'propagates the error when no account is provided' do
          expect do
            public_interface.problem_status_by_key(status_value: 'open')
          end.to raise_error(StandardError, 'No current account')
        end
      end
    end

    context 'method signature validation' do
      it 'requires status_value parameter' do
        expect do
          public_interface.problem_status_by_key(account: account)
        end.to raise_error(ArgumentError, /missing keyword: :status_value/)
      end

      it 'allows only status_value parameter' do
        allow(Account).to receive(:current).and_return(account)
        allow(account).to receive(:problem_statuses).and_return(problem_statuses_relation)
        allow(problem_statuses_relation).to receive(:find_by).and_return(problem_status)

        expect do
          public_interface.problem_status_by_key(status_value: 'open')
        end.not_to raise_error
      end

      it 'allows all parameters' do
        expect do
          public_interface.problem_status_by_key(account: account, find_by_key: :name, status_value: 'Open')
        end.not_to raise_error
      end

      it 'raises error for unknown parameters' do
        expect do
          public_interface.problem_status_by_key(account: account, status_value: 'open', unknown_param: 'value')
        end.to raise_error(ArgumentError, /unknown keyword.*unknown_param/)
      end
    end

    context 'integration scenarios' do
      let(:real_status_attributes) do
        {
          id: 1,
          name: 'Open',
          key: 'open',
          display_id: 123,
          is_default: false
        }
      end

      let(:realistic_status) { double('ProblemStatus', real_status_attributes) }

      before do
        allow(problem_statuses_relation).to receive(:find_by).and_return(realistic_status)
      end

      it 'works with realistic status attributes' do
        result = public_interface.problem_status_by_key(account: account, status_value: 'open')

        expect(result.id).to eq(1)
        expect(result.name).to eq('Open')
        expect(result.key).to eq('open')
        expect(result.display_id).to eq(123)
        expect(result.is_default).to eq(false)
      end
    end

    context 'performance considerations' do
      it 'makes only one database query through find_by' do
        public_interface.problem_status_by_key(account: account, status_value: 'open')

        # Verify only one find_by call is made
        expect(problem_statuses_relation).to have_received(:find_by).once
      end

      it 'does not trigger additional queries on the account' do
        public_interface.problem_status_by_key(account: account, status_value: 'open')

        # Only one method call on the account (problem_statuses)
        expect(account).to have_received(:problem_statuses).once
      end
    end

    context 'account scoping' do
      let(:account1) { instance_double('Account', id: 1) }
      let(:account2) { instance_double('Account', id: 2) }
      let(:statuses_relation1) { instance_double('ActiveRecord::Relation') }
      let(:statuses_relation2) { instance_double('ActiveRecord::Relation') }
      let(:status1) { instance_double('ProblemStatus', id: 1, name: 'Open', account_id: 1) }
      let(:status2) { instance_double('ProblemStatus', id: 2, name: 'Open', account_id: 2) }

      before do
        allow(account1).to receive(:problem_statuses).and_return(statuses_relation1)
        allow(account2).to receive(:problem_statuses).and_return(statuses_relation2)
        allow(statuses_relation1).to receive(:find_by).and_return(status1)
        allow(statuses_relation2).to receive(:find_by).and_return(status2)
      end

      it 'returns status scoped to the correct account' do
        result1 = public_interface.problem_status_by_key(account: account1, status_value: 'open')
        result2 = public_interface.problem_status_by_key(account: account2, status_value: 'open')

        expect(result1).to eq(status1)
        expect(result2).to eq(status2)
        expect(result1.account_id).to eq(1)
        expect(result2.account_id).to eq(2)
      end
    end
  end

  describe '#all_problem_fields_from_cache' do
    let(:workspace) { double('Workspace') }
    let(:cached_fields) { [instance_double('TestField', id: 1, name: 'subject'), instance_double('TestField', id: 2, name: 'status')] }

    before do
      allow(workspace).to receive(:all_problem_fields_from_cache).and_return(cached_fields)
    end

    context 'when workspace is provided' do
      it 'uses the provided workspace to get cached fields' do
        result = public_interface.all_problem_fields_from_cache(workspace: workspace)

        expect(workspace).to have_received(:all_problem_fields_from_cache)
        expect(result).to eq(cached_fields)
      end
    end

    context 'when workspace is not provided' do
      before do
        allow(Workspace).to receive(:current).and_return(workspace)
      end

      it 'uses Workspace.current as default' do
        result = public_interface.all_problem_fields_from_cache

        expect(Workspace).to have_received(:current)
        expect(workspace).to have_received(:all_problem_fields_from_cache)
        expect(result).to eq(cached_fields)
      end
    end

    context 'when fields are found in cache' do
      it 'returns the cached fields array' do
        result = public_interface.all_problem_fields_from_cache(workspace: workspace)

        expect(result).to eq(cached_fields)
        expect(result).to be_an(Array)
        expect(result.length).to eq(2)
      end
    end

    context 'when no fields are cached' do
      before do
        allow(workspace).to receive(:all_problem_fields_from_cache).and_return([])
      end

      it 'returns empty array' do
        result = public_interface.all_problem_fields_from_cache(workspace: workspace)

        expect(result).to eq([])
        expect(result).to be_an(Array)
        expect(result).to be_empty
      end
    end

    context 'when cache returns nil' do
      before do
        allow(workspace).to receive(:all_problem_fields_from_cache).and_return(nil)
      end

      it 'returns nil' do
        result = public_interface.all_problem_fields_from_cache(workspace: workspace)

        expect(result).to be_nil
      end
    end

    context 'error handling' do
      context 'when workspace.all_problem_fields_from_cache raises an error' do
        before do
          allow(workspace).to receive(:all_problem_fields_from_cache).and_raise(StandardError, 'Cache error')
        end

        it 'propagates the error' do
          expect do
            public_interface.all_problem_fields_from_cache(workspace: workspace)
          end.to raise_error(StandardError, 'Cache error')
        end
      end

      context 'when Workspace.current is not available' do
        before do
          allow(Workspace).to receive(:current).and_raise(StandardError, 'No current workspace')
        end

        it 'propagates the error when no workspace is provided' do
          expect do
            public_interface.all_problem_fields_from_cache
          end.to raise_error(StandardError, 'No current workspace')
        end
      end
    end

    context 'method signature validation' do
      it 'allows no parameters' do
        allow(Workspace).to receive(:current).and_return(workspace)
        allow(workspace).to receive(:all_problem_fields_from_cache).and_return(cached_fields)

        expect do
          public_interface.all_problem_fields_from_cache
        end.not_to raise_error
      end

      it 'allows workspace parameter' do
        expect do
          public_interface.all_problem_fields_from_cache(workspace: workspace)
        end.not_to raise_error
      end

      it 'raises error for unknown parameters' do
        expect do
          public_interface.all_problem_fields_from_cache(workspace: workspace, unknown_param: 'value')
        end.to raise_error(ArgumentError, /unknown keyword.*unknown_param/)
      end
    end

    context 'integration scenarios' do
      let(:real_field_attributes) do
        [
          { id: 1, name: 'subject', field_type: 'text', required: true },
          { id: 2, name: 'status', field_type: 'dropdown', required: true },
          { id: 3, name: 'priority', field_type: 'dropdown', required: false },
          { id: 4, name: 'description', field_type: 'textarea', required: false }
        ]
      end

      let(:realistic_fields) do
        real_field_attributes.map do |attrs|
          double('Field', attrs)
        end
      end

      before do
        allow(workspace).to receive(:all_problem_fields_from_cache).and_return(realistic_fields)
      end

      it 'works with realistic field attributes' do
        result = public_interface.all_problem_fields_from_cache(workspace: workspace)

        expect(result.length).to eq(4)
        expect(result[0].name).to eq('subject')
        expect(result[0].field_type).to eq('text')
        expect(result[0].required).to eq(true)
        expect(result[1].name).to eq('status')
        expect(result[1].field_type).to eq('dropdown')
        expect(result[2].name).to eq('priority')
        expect(result[2].required).to eq(false)
        expect(result[3].name).to eq('description')
        expect(result[3].field_type).to eq('textarea')
      end
    end

    context 'performance considerations' do
      it 'makes only one cache call' do
        public_interface.all_problem_fields_from_cache(workspace: workspace)

        # Verify only one cache call is made
        expect(workspace).to have_received(:all_problem_fields_from_cache).once
      end

      it 'does not trigger additional queries on the workspace' do
        public_interface.all_problem_fields_from_cache(workspace: workspace)

        # Only one method call on the workspace
        expect(workspace).to have_received(:all_problem_fields_from_cache).once
      end
    end

    context 'workspace scoping' do
      let(:workspace1) { double('Workspace', id: 1) }
      let(:workspace2) { double('Workspace', id: 2) }
      let(:fields1) { [instance_double('TestField', id: 1, name: 'subject', workspace_id: 1)] }
      let(:fields2) { [instance_double('TestField', id: 2, name: 'status', workspace_id: 2)] }

      before do
        allow(workspace1).to receive(:all_problem_fields_from_cache).and_return(fields1)
        allow(workspace2).to receive(:all_problem_fields_from_cache).and_return(fields2)
      end

      it 'returns fields scoped to the correct workspace' do
        result1 = public_interface.all_problem_fields_from_cache(workspace: workspace1)
        result2 = public_interface.all_problem_fields_from_cache(workspace: workspace2)

        expect(result1).to eq(fields1)
        expect(result2).to eq(fields2)
        expect(result1[0].workspace_id).to eq(1)
        expect(result2[0].workspace_id).to eq(2)
      end
    end

    context 'caching behavior' do
      it 'calls the cache method each time (no memoization)' do
        public_interface.all_problem_fields_from_cache(workspace: workspace)
        public_interface.all_problem_fields_from_cache(workspace: workspace)

        # Should call cache method twice, not once
        expect(workspace).to have_received(:all_problem_fields_from_cache).twice
      end
    end
  end
end
