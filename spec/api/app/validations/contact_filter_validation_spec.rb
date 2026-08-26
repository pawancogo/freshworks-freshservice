# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ContactFilterValidation, type: :model do
  describe '#get_query' do
    let(:request_params) { {} }
    let(:item) { nil }
    let(:allow_string_param) { true }
    let(:contact_filter_validation) { described_class.new(request_params, item, allow_string_param) }

    context 'when include_agents is true and user has view_agents privilege' do
      before do
        allow(User).to receive(:current).and_return(double('User', privilege?: true))
        contact_filter_validation.include_agents = 'true'
      end

      it 'returns query with user_role:null' do
        query = 'some_query'
        result = contact_filter_validation.get_query(query)
        expect(result).to eq("#{query} AND user_role:null")
      end
    end

    context 'when include_agents is true and user does not have view_agents privilege' do
      before do
        allow(User).to receive(:current).and_return(double('User', privilege?: false))
        contact_filter_validation.include_agents = 'true'
      end

      it 'returns query with helpdesk_agent:false and user_role:null' do
        query = 'some_query'
        result = contact_filter_validation.get_query(query)
        expect(result).to eq("#{query} AND helpdesk_agent:false AND user_role:null")
      end
    end

    context 'when include_agents is false' do
      before do
        contact_filter_validation.include_agents = 'false'
      end

      it 'returns query with helpdesk_agent:false and user_role:null' do
        query = 'some_query'
        result = contact_filter_validation.get_query(query)
        expect(result).to eq("#{query} AND helpdesk_agent:false AND user_role:null")
      end
    end
  end
end
