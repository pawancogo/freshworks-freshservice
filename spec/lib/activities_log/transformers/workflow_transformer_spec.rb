# frozen_string_literal: true
require 'spec_helper'

RSpec.describe ActivitiesLog::Transformers::WorkflowTransformer do
  let(:user) { double('User', time_zone: 'UTC') }
  let(:transformer) { described_class.allocate }

  before do
    allow(User).to receive(:current).and_return(user)
    allow(transformer).to receive(:formated_date).and_return('formatted_date')
    allow(transformer).to receive(:extract_start_token).and_return('start_token')
    allow(Time).to receive(:at).and_return(Time.utc(2023, 1, 1))
  end

  def build_activity(actor_type: 'User', actor_name: 'Alice', action: 'foo', content: { actor_name: 'Alice' }, system: false, blank_content: false)
    {
      actor: { id: 1, type: actor_type, name: system ? 'System' : 'Alice' },
      content: content.merge(actor_name: actor_name),
      action: action,
      object: { id: 42 },
      timestamp: 1_677_788_800_000,
      **(blank_content ? { content: { actor_name: actor_name }, action: action, object: { id: 42 }, timestamp: 1_677_788_800_000 } : {})
    }
  end

  it 'transforms user and system activities' do
    allow(transformer).to receive(:send).and_return({ content: 'foo', sub_contents: 'bar', parser: true })
    transformer.instance_variable_set(:@response, { 'data' => [build_activity, build_activity(system: true)] })
    transformer.instance_variable_set(:@params_obj, { before: 'before_val' })
    result = transformer.transform
    expect(result.size).to eq(2)
    expect(result[0][:actor][:name]).to eq('Alice')
    expect(result[1][:system_executed]).to eq(true)
    expect(result[0][:timestamp]).to be_a(Time)
    expect(result[0][:created_at]).to eq('formatted_date')
    expect(result[1][:created_at]).to eq('formatted_date')
    expect(result[1][:before_time]).to eq('before_val')
    expect(result[1][:start_token]).to eq('')
  end

  it 'skips activities with blank content' do
    allow(transformer).to receive(:send).and_return({ content: nil })
    transformer.instance_variable_set(:@response, { 'data' => [build_activity] })
    transformer.instance_variable_set(:@params_obj, { before: 'before_val' })
    result = transformer.transform
    expect(result).to eq([])
  end

  it 'handles empty @response gracefully' do
    transformer.instance_variable_set(:@response, { 'data' => [] })
    transformer.instance_variable_set(:@params_obj, { before: 'before_val' })
    result = transformer.transform
    expect(result).to eq([])
  end

  it 'mixes in ReaderNodeTransformer' do
    mod = ActivitiesLog::Transformers::Modules::ReaderNodeTransformer
    expect(described_class.included_modules).to include(mod)
    expect(described_class.ancestors).to include(mod)
    expect(described_class.allocate).to respond_to(:workflow_reader_update)
  end

  it 'dispatches workflow_reader_update through the ReaderNodeTransformer mixin' do
    acc = double('Account', er_wf_reader_audit_log?: false, er_subflow_list?: false, features_included?: false)
    allow(Account).to receive(:current).and_return(acc)
    allow(transformer).to receive(:send).and_call_original
    allow(transformer).to receive(:newrelic_begin_rescue).and_yield

    act = {
      action: 'workflow_reader_update',
      content: {
        changes: {},
        properties: { node_name: 'R1', name: 'R1', module_type: 'ticket', node_type: 'reader' }
      },
      actor: { id: 1, type: 0, name: 'Alice' },
      object: { id: 42 },
      timestamp: 1_677_788_800_000
    }
    transformer.instance_variable_set(:@response, { 'data' => [act] })
    transformer.instance_variable_set(:@params_obj, {})
    expect(transformer.transform).to eq([])
  end
end
