# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Offboarding::RequestFilterValidation do

  before { @agent.make_current }
  before_all do
    Account.first.make_current
    User.first.make_current
  end

  it 'is valid' do
    params = {'filter' => 'all', 'order_by' => 'created_at', 'order_type' => 'desc', 'page' => '1', 'per_page' => '30', 'query_hash' => '', 'version' => 'private'}
    filter = Offboarding::RequestFilterValidation.new(params, nil)
    expect(filter.valid?).to be(true)
  end

  it 'is valid with valid email' do
    params = {'filter' => 'all', 'order_by' => 'created_at', 'email' => User.current.email, 'order_type' => 'desc', 'page' => '1', 'per_page' => '30', 'query_hash' => '', 'version' => 'private'}
    filter = Offboarding::RequestFilterValidation.new(params, nil)
    # expect(filter.errors.length).to eq(0)
    expect(filter.valid?).to be(true)
  end

  it 'is invalid with invalid email' do
    params = {'filter' => 'all', 'order_by' => 'created_at', 'email' => 'noemail@email.com', 'order_type' => 'desc', 'page' => '1', 'per_page' => '30', 'query_hash' => '', 'version' => 'private'}
    filter = Offboarding::RequestFilterValidation.new(params, nil)
    expect(filter.valid?).to be(false)
    expect(filter.errors.first.attribute).to be(:email)
  end

  it 'is invalid with invalid requester id' do
    params = {'filter' => 'all', 'requester_id' => 8, 'order_by' => 'created_at', 'order_type' => 'desc', 'page' => '1', 'per_page' => '30', 'query_hash' => '', 'version' => 'private'}
    filter = Offboarding::RequestFilterValidation.new(params, nil)
    expect(filter.valid?).to be(false)
    expect(filter.errors.first.attribute).to be(:requester_id)
  end

  it 'is invalid with invalid filter' do
    params = {'filter' => 'not_all', 'order_by' => 'created_at', 'order_type' => 'desc', 'page' => '1', 'per_page' => '30', 'query_hash' => '', 'version' => 'private', 'status' => 3}
    filter = Offboarding::RequestFilterValidation.new(params, nil)
    expect(filter.valid?).to be(false)
    expect(filter.errors.first.attribute).to be(:filter)
  end

  it 'is valid with custom onboarding filter' do
    params = {'filter' => 'not_all', 'order_by' => 'created_at', 'order_type' => 'desc', 'page' => '1', 'per_page' => '30', 'query_hash' => '', 'version' => 'private', 'status' => 3}
    filter = Offboarding::RequestFilterValidation.new(params, nil)
    allow(Account.current).to receive(:custom_offboarding_request_filters).and_return([OpenStruct.new(id: 0)])
    expect(filter.valid?).to be(true)
  end

  it 'is valid when filter not present' do
    params = {'order_by' => 'created_at', 'order_type' => 'desc', 'page' => '1', 'per_page' => '30', 'query_hash' => '', 'version' => 'private'}
    filter = Offboarding::RequestFilterValidation.new(params, nil)
    expect(filter.valid?).to be(true)
  end

  it 'is valid with include' do
    params = {'filter' => 'all', 'order_by' => 'created_at', 'order_type' => 'desc', 'page' => '1', 'per_page' => '30', 'query_hash' => '', 'version' => 'private', 'status' => 3, 'include' => 'status'}
    filter = Offboarding::RequestFilterValidation.new(params, nil)
    expect(filter.valid?).to be(true)
  end

  it 'is invalid with include' do
    params = {'filter' => 'all', 'order_by' => 'created_at', 'order_type' => 'desc', 'page' => '1', 'per_page' => '30', 'query_hash' => '', 'version' => 'private', 'status' => 3, 'include' => 'all'}
    filter = Offboarding::RequestFilterValidation.new(params, nil)
    expect(filter.valid?).to be(false)
    expect(filter.errors.first.attribute).to be(:include)
  end

  it 'is valid with empty include' do
    params = {'filter' => 'all', 'order_by' => 'created_at', 'order_type' => 'desc', 'page' => '1', 'per_page' => '30', 'query_hash' => '', 'version' => 'private', 'status' => 3, 'include' => ''}
    filter = Offboarding::RequestFilterValidation.new(params, nil)
    expect(filter.valid?).to be(true)
  end
end
