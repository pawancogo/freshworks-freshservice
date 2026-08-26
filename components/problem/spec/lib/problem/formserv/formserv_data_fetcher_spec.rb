# frozen_string_literal: true

require 'spec_helper'

# Classification: High Importance
# Type: Unit
# Scenario: FormservDataFetcher retrieves current FormServ state
# Impact: Provides the actual state for comparison
RSpec.describe Problem::Formserv::FormservDataFetcher, type: :feature do
  let(:account) { double('Account', id: 1) }
  let(:workspace) { double('Workspace') }
  let(:workspace_map) { { 5 => workspace } }
  let(:global_form) { double('GlobalProblemForm') }
  let(:workspace_form) { double('WorkspaceProblemForm') }
  let(:fields) { [double('Field', id: '1')] }

  subject(:fetcher) { described_class.new }

  before do
    allow(Account).to receive(:current).and_return(account)
    allow(account).to receive(:workspaces_from_cache_by_display_ids).and_return(workspace_map)
  end

  describe '#fetch' do
    # Classification: High Importance
    # Type: Happy Path
    # Scenario: Fetch global form fields
    # Impact: Returns fields from FormServ via acts_as_form
    context 'with global form scope' do
      before do
        allow(account).to receive(:global_problem_form).and_return(global_form)
        allow(global_form).to receive(:fields).and_return(fields)
      end

      it 'returns fields from global problem form' do
        result = fetcher.fetch(form_scope: "global")
        expect(result).to eq(fields)
      end
    end

    # Classification: High Importance
    # Type: Happy Path
    # Scenario: Fetch workspace form fields
    # Impact: Returns fields from workspace FormServ form
    context 'with workspace form scope' do
      before do
        allow(workspace).to receive(:workspace_problem_form).and_return(workspace_form)
        allow(workspace_form).to receive(:fields).and_return(fields)
      end

      it 'returns fields from workspace problem form' do
        result = fetcher.fetch(form_scope: "workspace", workspace_id: 5)
        expect(result).to eq(fields)
      end
    end

    # Classification: Medium Importance
    # Type: Edge Case
    # Scenario: Global form not found
    # Impact: Returns nil without crashing
    context 'when global form is nil' do
      before do
        allow(account).to receive(:global_problem_form).and_return(nil)
      end

      it 'returns nil' do
        result = fetcher.fetch(form_scope: "global")
        expect(result).to be_nil
      end
    end

    # Classification: Medium Importance
    # Type: Edge Case
    # Scenario: Workspace not found in cache
    # Impact: Returns nil without crashing
    context 'when workspace is not in cache' do
      let(:workspace_map) { {} }

      it 'returns nil' do
        result = fetcher.fetch(form_scope: "workspace", workspace_id: 99)
        expect(result).to be_nil
      end
    end
  end
end
