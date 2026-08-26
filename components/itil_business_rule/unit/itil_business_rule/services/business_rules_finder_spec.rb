# frozen_string_literal: true

module ItilBusinessRule
  module Utils
    module FormFlagsHelper
      def apply_form_flags(result, _filter, _module_type)
        result
      end

      def compute_form_flags_for_validation_rules(params, flags)
        return flags unless params[:module_type].in?(ItilBusinessRule::Constants::MOVE_FORM_ACTION_SUPPORTED_MODULES)
        flags |= ItilBusinessRule::Constants::FLAGS[:has_default_form_action]
        flags |= ItilBusinessRule::Constants::FLAGS[:has_move_form_action] if params[:workspace_id] == ::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID && params[:form_type] != ItilBusinessRule::Constants::FORM_TYPE[:new_form]
        flags
      end
    end
  end
  module Constants
    MODULE_TYPE = { ticket: 1, problem: 3, change: 4, ticket_task: 6 }.freeze
    FORM_TYPE = { new_form: 1, edit_form: 2, both: 3 }.freeze
    USER_TYPE = { agent: 1, requester: 2, both: 3 }.freeze
    RULE_FILTER = { client_side: [1, 3], server_side: [2, 3], both: [3] }.freeze
    STATE = { draft: 1, inactive: 2, active: 3, deleted: 4 }.freeze
  end
end

require "#{ROOT}/components/itil_business_rule/lib/itil_business_rule/services/business_rules_finder"

RSpec.describe ItilBusinessRule::Services::BusinessRulesFinder, type: :unit do
  let(:account) { instance_double('Account') }
  let(:business_rules_relation) { instance_double('ActiveRecord::Relation') }
  let(:where_relation) { instance_double('ActiveRecord::Relation') }

  before do
    stub_const('Account', Class.new) unless defined?(Account)

    stub_const('ItilBusinessRule::Constants::MODULE_TYPE', {
      ticket: 1,
      problem: 3,
      change: 4,
      ticket_task: 6
    })

    stub_const('ItilBusinessRule::Constants::FORM_TYPE', {
      new_form: 1,
      edit_form: 2,
      both: 3
    })

    stub_const('ItilBusinessRule::Constants::USER_TYPE', {
      agent: 1,
      requester: 2,
      both: 3
    })

    stub_const('ItilBusinessRule::Constants::RULE_TYPE', {
      client_side: 1,
      server_side: 2,
      both: 3
    })

    stub_const('ItilBusinessRule::Constants::RULE_FILTER', {
      client_side: [1, 3],
      server_side: [2, 3],
      both: [3]
    })

    stub_const('ItilBusinessRule::Constants::STATE', {
      draft: 1,
      inactive: 2,
      active: 3,
      deleted: 4
    })

    stub_const('ItilBusinessRule::Constants::NONE', 0)
    stub_const('ItilBusinessRule::Constants::FLAGS', {
      has_default_form_action: 4,
      has_move_form_action: 8
    })
    stub_const('ItilBusinessRule::Constants::MOVE_FORM_ACTION_SUPPORTED_MODULES', [1, 3, 4])

    stub_const('Workspace', Class.new) unless defined?(Workspace)
    stub_const('Workspace::GLOBAL_WORKSPACE_DISPLAY_ID', 0) unless defined?(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)

    allow(Account).to receive(:current).and_return(account)
    allow(account).to receive(:business_rules).and_return(business_rules_relation)
    allow(business_rules_relation).to receive(:where).and_return(where_relation)
  end

  describe 'initialization' do
    context 'when account is provided' do
      it 'sets the account' do
        finder = described_class.new(account: account)
        expect(finder.account).to eq(account)
      end
    end

    context 'when account is not provided' do
      it 'uses Account.current as default' do
        finder = described_class.new
        expect(finder.account).to eq(account)
        expect(Account).to have_received(:current)
      end
    end

    it 'provides attr_reader for account' do
      finder = described_class.new(account: account)
      expect(finder).to respond_to(:account)
      expect(finder).not_to respond_to(:account=)
    end
  end

  describe '#rules_exist?' do
    let(:rule_filter) do
      {
        module_type: :problem,
        form_type: :new_form,
        user_type: :agent,
        rule_type: :client_side
      }
    end

    context 'when rule_filter is blank' do
      it 'returns false for empty hash' do
        finder = described_class.new(account: account)
        expect(finder.rules_exist?({})).to be false
      end
    end

    context 'when rule_filter is present' do
      before do
        allow(where_relation).to receive(:exists?).and_return(true)
      end

      it 'calls build_rules_query with rule_filter' do
        finder = described_class.new(account: account)
        finder.rules_exist?(rule_filter)

        expect(account).to have_received(:business_rules)
        expect(business_rules_relation).to have_received(:where)
        expect(where_relation).to have_received(:exists?)
      end

      it 'returns true when rules exist' do
        allow(where_relation).to receive(:exists?).and_return(true)
        finder = described_class.new(account: account)

        expect(finder.rules_exist?(rule_filter)).to be true
      end

      it 'returns false when rules do not exist' do
        allow(where_relation).to receive(:exists?).and_return(false)
        finder = described_class.new(account: account)

        expect(finder.rules_exist?(rule_filter)).to be false
      end
    end
  end

  describe '#fetch_rules' do
    let(:rule_filter) do
      {
        module_type: :problem,
        form_type: :new_form,
        user_type: :agent,
        rule_type: :client_side
      }
    end

    context 'when rule_filter is blank' do
      it 'returns empty array for empty hash' do
        finder = described_class.new(account: account)
        expect(finder.fetch_rules({})).to eq([])
      end
    end

    context 'when rule_filter is present' do
      it 'calls build_rules_query with rule_filter' do
        finder = described_class.new(account: account)
        finder.fetch_rules(rule_filter)

        expect(account).to have_received(:business_rules)
        expect(business_rules_relation).to have_received(:where)
      end

      it 'returns the relation from where query' do
        finder = described_class.new(account: account)
        result = finder.fetch_rules(rule_filter)

        expect(result).to eq(where_relation)
      end
    end
  end

  describe '#build_rules_query' do
    let(:rule_filter) do
      {
        module_type: :problem,
        form_type: :new_form,
        user_type: :agent,
        rule_type: :client_side
      }
    end

    it 'builds query with all required parameters' do
      finder = described_class.new(account: account)
      finder.fetch_rules(rule_filter)

      expect(business_rules_relation).to have_received(:where) do |query_array|
        query_string = query_array.first
        expect(query_string).to include('module_type = ?')
        expect(query_string).to include('form_type = ?')
        expect(query_string).to include('user_type = ?')
        expect(query_string).to include('rule_type in (?)')
        expect(query_string).to include('state = ?')
      end
    end

    context 'with workspace_id' do
      it 'includes workspace_id clause when workspace_id array is provided' do
        filter = rule_filter.merge(workspace_id: [1, 2, 3])
        finder = described_class.new(account: account)
        finder.fetch_rules(filter)

        expect(business_rules_relation).to have_received(:where) do |query_array|
          query_string = query_array.first
          expect(query_string).to include('workspace_id in (?)')
        end
      end

      it 'includes workspace_id clause when single workspace_id is provided' do
        filter = rule_filter.merge(workspace_id: 1)
        finder = described_class.new(account: account)
        finder.fetch_rules(filter)

        expect(business_rules_relation).to have_received(:where) do |query_array|
          query_string = query_array.first
          expect(query_string).to include('workspace_id in (?)')
        end
      end
    end

    it 'does not include workspace_id clause when workspace_id is not provided' do
      finder = described_class.new(account: account)
      finder.fetch_rules(rule_filter)

      expect(business_rules_relation).to have_received(:where) do |query_array|
        query_string = query_array.first
        expect(query_string).not_to include('workspace_id')
      end
    end
  end

  describe '#compute_form_flags_for_validation_rules' do
    it 'returns flags unchanged when module_type is not in MOVE_FORM_ACTION_SUPPORTED_MODULES' do
      finder = described_class.new(account: account)
      params = { module_type: 99, workspace_id: 0, form_type: ItilBusinessRule::Constants::FORM_TYPE[:edit_form] }
      result = finder.compute_form_flags_for_validation_rules(params, 0)
      expect(result).to eq(0)
    end

    it 'sets only has_default_form_action when supported module but non-global workspace' do
      finder = described_class.new(account: account)
      params = {
        module_type: ItilBusinessRule::Constants::MODULE_TYPE[:problem],
        workspace_id: 42,
        form_type: ItilBusinessRule::Constants::FORM_TYPE[:edit_form]
      }
      result = finder.compute_form_flags_for_validation_rules(params, ItilBusinessRule::Constants::NONE)
      expect(result).to eq(ItilBusinessRule::Constants::FLAGS[:has_default_form_action])
      expect(result & ItilBusinessRule::Constants::FLAGS[:has_move_form_action]).to eq(0)
    end

    it 'sets has_move_form_action when global workspace and form_type is not new_form' do
      finder = described_class.new(account: account)
      params = {
        module_type: ItilBusinessRule::Constants::MODULE_TYPE[:problem],
        workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
        form_type: ItilBusinessRule::Constants::FORM_TYPE[:edit_form]
      }
      result = finder.compute_form_flags_for_validation_rules(params, ItilBusinessRule::Constants::NONE)
      expect(result & ItilBusinessRule::Constants::FLAGS[:has_default_form_action]).to eq(ItilBusinessRule::Constants::FLAGS[:has_default_form_action])
      expect(result & ItilBusinessRule::Constants::FLAGS[:has_move_form_action]).to eq(ItilBusinessRule::Constants::FLAGS[:has_move_form_action])
    end

    it 'sets has_move_form_action when global workspace and form_type both' do
      finder = described_class.new(account: account)
      params = {
        module_type: ItilBusinessRule::Constants::MODULE_TYPE[:change],
        workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
        form_type: ItilBusinessRule::Constants::FORM_TYPE[:both]
      }
      result = finder.compute_form_flags_for_validation_rules(params, ItilBusinessRule::Constants::NONE)
      expect(result).to eq(ItilBusinessRule::Constants::FLAGS[:has_default_form_action] | ItilBusinessRule::Constants::FLAGS[:has_move_form_action])
    end

    it 'does not set has_move_form_action for new_form even on global workspace' do
      finder = described_class.new(account: account)
      params = {
        module_type: ItilBusinessRule::Constants::MODULE_TYPE[:problem],
        workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
        form_type: ItilBusinessRule::Constants::FORM_TYPE[:new_form]
      }
      result = finder.compute_form_flags_for_validation_rules(params, ItilBusinessRule::Constants::NONE)
      expect(result & ItilBusinessRule::Constants::FLAGS[:has_move_form_action]).to eq(0)
    end
  end
end
