# frozen_string_literal: true
require 'spec_helper'

describe Itil::WorkflowActionCentralMethods, '#normalize_email_list', type: :unit do
  subject { Object.new.extend(Itil::WorkflowActionCentralMethods) }

  it 'returns empty array for nil' do
    expect(subject.normalize_email_list(nil)).to eq([])
  end

  it 'returns empty array for empty array' do
    expect(subject.normalize_email_list([])).to eq([])
  end

  it 'strips leading and trailing whitespace from strings' do
    expect(subject.normalize_email_list('  a@b.com  ')).to eq(['a@b.com'])
  end

  it 'removes trailing comma and surrounding spaces from strings' do
    expect(subject.normalize_email_list('a@b.com , ')).to eq(['a@b.com'])
  end

  it 'removes only trailing comma when no spaces' do
    expect(subject.normalize_email_list('a@b.com,')).to eq(['a@b.com'])
  end

  it 'flattens array and normalizes each string' do
    expect(subject.normalize_email_list(['  a@b.com , ', ' b@c.com  '])).to eq(['a@b.com', 'b@c.com'])
  end

  it 'rejects blank strings after normalization' do
    expect(subject.normalize_email_list(['a@b.com', '  ', '', '  ,  ', 'b@c.com'])).to eq(['a@b.com', 'b@c.com'])
  end

  it 'handles nested arrays by flattening' do
    expect(subject.normalize_email_list([[' a@b.com '], [' b@c.com , ']])).to eq(['a@b.com', 'b@c.com'])
  end

  it 'passes through non-string values unchanged and rejects only blank' do
    result = subject.normalize_email_list([1, 'a@b.com', nil, '', 2])
    expect(result).to eq([1, 'a@b.com', 2])
  end
end
