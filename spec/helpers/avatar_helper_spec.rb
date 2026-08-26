# frozen_string_literal: true
require 'spec_helper'

RSpec.describe AvatarHelper, type: :helper do
  it 'returns 0 for an empty string' do
    expect(helper.hash_code('')).to eq(0)
  end

  it 'returns the correct hash for a single character' do
    expect(helper.hash_code('a')).to eq(97)
  end

  it 'returns the correct hash for a string' do
    expect(helper.hash_code('example')).to eq(1322970774)
  end

  it 'handles large strings consistently' do
    large_string = 'a' * 1000
    expect(helper.hash_code(large_string)).to be_a(Integer)
  end

  it 'matches the behavior of the JavaScript implementation' do
    expect(helper.hash_code('test')).to eq(3556498)
    expect(helper.hash_code('hash')).to eq(3195150)
    expect(helper.hash_code('code')).to eq(3059181)
  end
end
