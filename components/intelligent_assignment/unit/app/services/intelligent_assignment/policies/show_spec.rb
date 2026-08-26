# frozen_string_literal: true
module IntelligentAssignment
  module Policies
    class Base
    end
  end
end

module BusinessRules
  module FilterComponentHelper
    def load_meta_data
    end
  end
end

require "#{ROOT}/components/intelligent_assignment/app/services/intelligent_assignment/policies/show.rb"

RSpec.describe IntelligentAssignment::Policies::Show, type: :unit do
  let(:item) {  double('Policy') }
  let(:validator) {  double('validator') }
  let(:delegator) {  double('delegator') }
  let(:options) { {validator: validator, delegator: delegator} }
  let(:response_obj) { {valid: true} }

  context 'Success' do
    before do
      allow_any_instance_of(IntelligentAssignment::Policies::Base).to receive(:initialize).and_return(true)
      allow_any_instance_of(IntelligentAssignment::Policies::Show).to receive(:load_meta_data).and_return(response_obj)
    end
    it 'populate response' do
      obj = described_class.new(item: item, params: nil, options: options)
      expect(obj.call).to eq(response_obj)
    end
  end

  describe '#get_requesters' do
    let(:users_relation) { double('UsersRelation') }
    let(:where_relation) { double('WhereRelation') }
    let(:service) { described_class.new(item: nil, params: nil, options: {}) }
    let(:account) { double('Account', service_catalog_enabled?: true) }

    before do
      allow_any_instance_of(IntelligentAssignment::Policies::Base).to receive(:initialize).and_return(true)
      allow(service).to receive(:current_account).and_return(account)
      allow(account).to receive(:users).and_return(users_relation)
    end

    it 'returns id => "first last" for each requester with last_name present' do
      field_value_hash = { 'requester_id' => [10, 20] }
      user1 = double('User', id: 10, name_with_suffix: 'Alice Smith')
      user2 = double('User', id: 20, name_with_suffix: 'Bob Jones')

      expect(users_relation).to receive(:where).with(id: [10, 20]).and_return(where_relation)
      allow(where_relation).to receive(:map).and_yield(user1).and_yield(user2).and_return([[10, 'Alice Smith'], [20, 'Bob Jones']])

      result = service.send(:get_requesters, field_value_hash)
      expect(result).to eq({ 10 => 'Alice Smith', 20 => 'Bob Jones' })
    end

    it 'compacts nil last_name and returns only first name when last_name missing' do
     field_value_hash = { 'requester_id' => [30] }
     user = double('User', id: 30, name_with_suffix: 'Charlie')

     expect(users_relation).to receive(:where).with(id: [30]).and_return(where_relation)
     allow(where_relation).to receive(:map).and_yield(user).and_return([[30, 'Charlie']])

     result = service.send(:get_requesters, field_value_hash)
     expect(result).to eq({ 30 => 'Charlie' })
   end
  end
end
