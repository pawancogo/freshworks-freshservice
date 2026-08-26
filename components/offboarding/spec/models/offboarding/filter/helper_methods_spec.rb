# frozen_string_literal: false
require 'spec_helper'

RSpec.describe Offboarding::Filters::HelperMethods, type: :helper do
  include Ticket::TicketsTestHelper

  setup :activate_authlogic

  before(:each) do
    @account.reload
    @account.make_current
    login_admin
    @agent.make_current
  end

  it 'should return the joins' do
    allow(helper).to receive(:order).and_return('initiator')

    join_clauses = helper.send(:get_joins, nil)

    expect(join_clauses[0]).to eq(' INNER JOIN users ON users.id = offboarding_requests.requester_id  and  users.account_id = offboarding_requests.account_id  ')
  end

  it 'should return the order clause with order by initiator' do
    allow(helper).to receive(:order).and_return('initiator')
    allow(helper).to receive(:order_type).and_return('desc')

    order_clause = helper.send(:order_clause)

    expect(order_clause).to eq({ 'users.name' => 'desc', 'users.string_uc02' => 'desc' })
  end

  it 'should return the order clause with order by status' do
    allow(helper).to receive(:order).and_return('status')
    allow(helper).to receive(:order_type).and_return('desc')
    allow(helper).to receive(:model_class_name).and_return('Offboarding::OffboardingRequest')

    order_clause = helper.send(:order_clause)

    expect(order_clause).to eq({ 'FIELD(offboarding_requests.status, 1,3,4,2)' => 'desc' })
  end

  it 'should return the order clause with order by of column other than status,initiator' do
    allow(helper).to receive(:order).and_return('Offboarding::OffboardingRequest.created_at')
    allow(helper).to receive(:order_type).and_return('desc')

    order_clause = helper.send(:order_clause)

    expect(order_clause).to eq({ 'offboarding_requests.created_at' => 'desc' })
  end

  it 'should handle_special_values in condition' do
    ticket1 = create_ticket({ display_id: '100' })
    ticket2 = create_ticket({ display_id: '101' })
    condition = double(Wf::FilterCondition)
    container = Wf::Containers::Text.new('filter', condition, :is, ['SR-100,101'], nil)
    allow(condition).to receive(:container).and_return(container)
    allow(condition).to receive(:key).and_return('ticket_id')

    result = helper.send(:handle_special_values, condition)

    expect(result).to eq("#{ticket1.id},#{ticket2.id}")
  end

  it 'should return current user id when type is requester_id in convert_special_values' do
    result = helper.send(:convert_special_values, :requester_id)

    expect(result).to eq(User.current.id.to_s)
  end

  it 'should return current nil when type is not ticket_id in convert_special_values' do
    result = helper.send(:convert_special_values, :ticket_id)

    expect(result).to be_nil
  end

  it 'should raise error during process_conditions' do
    condition = double(Wf::FilterCondition)
    container = Wf::Containers::Text.new('filter', condition, :is, ['SR-100,101'], nil)
    allow(condition).to receive(:container).and_return(container)
    allow(condition).to receive(:key).and_return('test_field')
    allow(helper).to receive(:condition_at).and_return(condition)
    allow(helper).to receive(:size).and_return(1)

    expect { helper.send(:process_conditions, ['1 = 2']) }.to(raise_error(Wf::FilterException))
  end

  it 'should build_new_condition' do
    condition = double(Wf::FilterCondition)
    container = Wf::Containers::Nil.new('filter', condition, :is, ['-2'], nil)
    allow(condition).to receive(:container).and_return(container)
    allow(helper).to receive(:match).and_return('any')

    result = helper.send(:build_new_condition, condition)

    expect(result).to eq(' OR')
  end

  let(:dummy_class) do
    Class.new do
      include Offboarding::Filters::HelperMethods
      attr_accessor :id, :name
    end
  end

  let(:dummy_instance) { dummy_class.new }

  it 'should set the id when wf_id is present' do
    params = { wf_id: '123' }

    dummy_instance.send(:set_id, params)

    expect(dummy_instance.id).to eq(123)
  end

  it 'should not set name when filter_name is not present' do
    params = { wf_id: '123' }

    dummy_instance.send(:set_name, params)

    expect(dummy_instance.name).to be_nil
  end
end
