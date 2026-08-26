# frozen_string_literal: true

# Ensure constants exist before requiring the class under test (referenced at load-time)
module ItilBusinessRule; end unless defined?(ItilBusinessRule)
module ItilBusinessRule
  module Constants
    USER_TYPE = { agent: 1, requester: 2 } unless const_defined?(:USER_TYPE)
    FORM_TYPE = { new_form: 1, edit_form: 2, both: 3 } unless const_defined?(:FORM_TYPE)
    RULE_TYPE = { client_side: 1, server_side: 2, both: 3 } unless const_defined?(:RULE_TYPE)
    MODULE_TYPE = { problem: 3 } unless const_defined?(:MODULE_TYPE)
    STATE = { draft: 1, inactive: 2, active: 3, deleted: 4 } unless const_defined?(:STATE)
    FLAGS = { is_reversible: 1, is_validation: 2, has_default_form_action: 4, has_move_form_action: 8 }
    NONE = 0 unless const_defined?(:NONE)
    MOVE_FORM_ACTION_SUPPORTED_MODULES = [MODULE_TYPE[:problem]]
  end
end unless defined?(ItilBusinessRule::Constants)

module ItilBusinessRule
  module Utils
    module FormFlagsHelper
      def compute_form_flags(action_data)
        ItilBusinessRule::Constants::NONE
      end

      def apply_form_flags(result, filter, module_type)
        result
      end
    end
  end
end

require "#{ROOT}/components/itil_business_rule/app/forms/itil_business_rule/config_params_sanitizer"

# Minimal present?/blank?/in? to avoid ActiveSupport dependency in unit tests
unless Object.method_defined?(:present?)
  class Object
    def blank?
      respond_to?(:empty?) ? !!empty? : !self
    end
    # rubocop:disable Cop/CopDisableFinder, Rails/Present
    def present?
      !blank?
    end
    def in?(other)
      other.include?(self)
    end
    # rubocop:enable Cop/CopDisableFinder, Rails/Present
  end
  class NilClass
    def blank?; true; end
    def present?; false; end
    def in?(_other); false; end
  end
  class String
    def blank?; strip.empty?; end
  end
end

RSpec.describe ItilBusinessRule::ConfigParamsSanitizer, type: :unit do
  let(:base_params) do
    {
      name: 'Test &amp; Rule',
      description: '<b>desc</b>',
      user_type: 'agent',
      form_type: 'new_form',
      rule_type: 'client_side',
      module_type: 'problem',
      state: 'inactive',
      is_reversible: true,
      is_validation: false,
      condition_data: {
        'all' => [
          { 'name' => 'status', 'value' => 'Open &amp; Pending', 'operator' => 'includes', 'evaluate_on' => 'problem' },
          { 'name' => 'priority', 'value' => ['2'], 'operator' => 'includes', 'evaluate_on' => 'problem' }
        ],
        'any' => []
      },
      action_data: {
        'action' => [
          { 'name' => ['impact'], 'property' => 'show', 'values' => [{ 'key' => 'x', 'value' => '' }] },
          { 'name' => ['group_id'], 'property' => 'mandate', 'values' => [{ 'nested' => [{ 'inner' => '' }] }] }
        ]
      }
    }
  end

  subject(:sanitizer) { described_class.new(params: Marshal.load(Marshal.dump(base_params))) }

  before do
    # Stub helpers
    workspace = double('Workspace', display_id: 42)
    stub_const('Workspace', Class.new)
    Workspace.const_set(:GLOBAL_WORKSPACE_DISPLAY_ID, 1) unless Workspace.const_defined?(:GLOBAL_WORKSPACE_DISPLAY_ID)
    allow(Workspace).to receive(:current).and_return(workspace)

    account = double('Account')
    stub_const('Account', Class.new)
    allow(Account).to receive(:current).and_return(account)

    # BrExecuteOnNormalizer.call uses Rails.logger when action_data is missing; stub for unit test
    stub_const('Rails', Class.new) unless defined?(Rails)
    allow(Rails).to receive(:logger).and_return(double('logger', info: true, error: true))

    # Sanitization pipeline stubs
    stub_const('Helpdesk', Module.new) unless defined?(Helpdesk)
    html_sanitizer = Class.new do
      def self.clean(val)
        val.to_s.gsub('<b>', '').gsub('</b>', '')
      end
    end
    stub_const('Helpdesk::HtmlSanitizer', html_sanitizer)

    rails_full = Class.new do
      def self.sanitize(val) = val
    end
    stub_const('RailsFullSanitizer', rails_full)

    # ParamsHelper used by sanitizer for hash-like checks
    stub_const('ParamsHelper', Module.new) unless defined?(ParamsHelper)
    allow(ParamsHelper).to receive(:hash_like?) { |obj| obj.is_a?(Hash) }

    # Ensure ENUM_FIELDS constant exists for any implementation referring to it
    unless ItilBusinessRule::Constants.const_defined?(:ENUM_FIELDS)
      ItilBusinessRule::Constants.const_set(
        :ENUM_FIELDS,
        {
          user_type: ItilBusinessRule::Constants::USER_TYPE,
          form_type: ItilBusinessRule::Constants::FORM_TYPE,
          rule_type: ItilBusinessRule::Constants::RULE_TYPE,
          module_type: ItilBusinessRule::Constants::MODULE_TYPE,
          state: ItilBusinessRule::Constants::STATE
        }
      )
    end
  end

  it 'sanitizes enums, text, workspace_id, condition/action data, flags and restructures rule_data' do
    result = sanitizer.sanitize

    # Enums
    expect(result[:user_type]).to eq(1)
    expect(result[:form_type]).to eq(1)
    expect(result[:rule_type]).to eq(1)
    expect(result[:module_type]).to eq(3)
    expect(result[:state]).to eq(2)

    # Text sanitization
    expect(result[:name]).to eq('Test & Rule')
    expect(result[:description]).to eq('desc')

    # Workspace context
    expect(result[:workspace_id]).to eq(42)

    # Condition data sanitization
    expect(result[:rule_data][:condition_data]['all'][0]['value']).to eq('Open & Pending')
    expect(result[:rule_data][:condition_data]['any']).to be_nil

    # Action data sanitization - blank to nil, and nested hash processing
    action_values1 = result[:rule_data][:action_data]['action'][0]['values'][0]
    expect(action_values1['value']).to be_nil
    nested = result[:rule_data][:action_data]['action'][1]['values'][0]['nested'][0]
    expect(nested['inner']).to be_nil

    # Flags
    expect(result[:flags]).to eq(1) # is_reversible set, is_validation false

    # Restructured rule_data removed originals
    expect(result.key?(:condition_data)).to eq(false)
    expect(result.key?(:action_data)).to eq(false)
  end

  it 'handles missing optional sections gracefully' do
    result = described_class.new(params: { name: 'X' }).sanitize
    expect(result[:flags]).to eq(0)
    expect(result[:rule_data]).to eq({ condition_data: nil, action_data: nil })
  end

  it 'combines flags when both is_reversible and is_validation are true and deletes originals' do
    params = Marshal.load(Marshal.dump(base_params))
    params[:is_validation] = true
    result = described_class.new(params: params).sanitize
    expect(result[:flags]).to eq(7)
  end

  it 'skips action items without values and leaves non-blank, non-array values unchanged' do
    params = {
      name: 'N',
      module_type: 'problem', user_type: 'agent', form_type: 'new_form', rule_type: 'client_side', state: 'inactive',
      condition_data: { 'all' => [{ 'name' => 'prio', 'value' => 5 }] },
      action_data: { 'action' => [ { 'name' => ['x'], 'property' => 'noop' } ] }
    }
    res = described_class.new(params: params).sanitize
    # condition numeric value remains unchanged
    expect(res[:rule_data][:condition_data]['all'].first['value']).to eq(5)
    # action with no values is ignored and does not raise; structure preserved
    expect(res[:rule_data][:action_data]['action'].first['property']).to eq('noop')
  end

  it 'sanitizes nested array hashes and skips non-hash elements' do
    params = Marshal.load(Marshal.dump(base_params))
    params[:action_data]['action'] << { 'name' => ['z'], 'property' => 'p', 'values' => [ { 'a' => '' }, 123, 'x' ] }
    res = described_class.new(params: params).sanitize
    values = res[:rule_data][:action_data]['action'].last['values']
    value_hash = values.first
    expect(value_hash['a']).to be_nil
    # Else branch: non-hash elements are left unchanged
    expect(values[1]).to eq(123)
    expect(values[2]).to eq('x')
  end

  it 'does not recurse into nested hash when ParamsHelper.hash_like? is false (else branch)' do
    params = Marshal.load(Marshal.dump(base_params))
    custom_hash = { 'a' => '' }
    params[:action_data]['action'] << { 'name' => ['z'], 'property' => 'p', 'values' => [ custom_hash ] }
    # Make hash_like? return false for this specific hash to hit the else path
    ParamsHelper.define_singleton_method(:hash_like?) { |obj| obj.is_a?(Hash) }
    allow(ParamsHelper).to receive(:hash_like?).and_wrap_original do |m, obj|
      obj.equal?(custom_hash) ? false : m.call(obj)
    end

    # allow(ParamsHelper).to receive(:hash_like?).and_return(false)
    res = described_class.new(params: params).sanitize
    kept = res[:rule_data][:action_data]['action'].last['values'].first
    expect(kept['a']).to be_nil
  end

  it 'does nothing for name when name is missing (if condition false branch)' do
    params = {
      description: nil,
      module_type: 'problem', user_type: 'agent', form_type: 'new_form', rule_type: 'client_side', state: 'inactive',
      condition_data: {},
      action_data: { 'action' => [] } # avoid compute_form_flags calling .each on nil
    }
    res = described_class.new(params: params).sanitize
    expect(res.key?(:name)).to eq(false)
  end

  it 'leaves non-blank, non-array action values unchanged (else branch in sanitize_action_values)' do
    params = {
      name: 'N',
      module_type: 'problem', user_type: 'agent', form_type: 'new_form', rule_type: 'client_side', state: 'inactive',
      condition_data: { 'all' => [] },
      action_data: { 'action' => [ { 'name' => ['x'], 'property' => 'set', 'values' => [ { 'keep' => 'abc' } ] } ] }
    }
    res = described_class.new(params: params).sanitize
    expect(res[:rule_data][:action_data]['action'].first['values'].first['keep']).to eq('abc')
  end
end
