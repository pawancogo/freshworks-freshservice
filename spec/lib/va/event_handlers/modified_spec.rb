# frozen_string_literal: true
require 'spec_helper'

describe Va::EventHandlers::Modified do
  let(:event) { RuleEngine::Event.new({name: "acknowledged_by_id"}, :ticket) }

  subject { event.event_handler }

  let(:evaluate_on) { Object.new }

  it { is_expected.to be_an_instance_of(described_class) }

  it 'should match event when the modified value is truthy' do
    expect subject.matches?({acknowledged_by_id: [nil, 1]}, evaluate_on)
    expect subject.matches?({acknowledged_by_id: [nil, true]}, evaluate_on)
    expect subject.matches?({acknowledged_by_id: %w(old_str new_str)}, evaluate_on)
  end

  it 'should not match event when the modified value is not truthy' do
    refute subject.matches?({acknowledged_by_id: [1, nil]}, evaluate_on)
    refute subject.matches?({acknowledged_by_id: [true, false]}, evaluate_on)
    refute subject.matches?({acknowledged_by_id: ['old_str', nil]}, evaluate_on)
    refute subject.matches?({acknowledged_by_id: [nil, nil]}, evaluate_on)
  end
end
