# frozen_string_literal: true
require 'spec_helper'

describe Itil::BusinessObject::QueryParser do

  context 'test lego Query' do
    it 'lego query test for :<' do
      input_string = "category_dd1 : 'Hardware' AND category_dd3 : ['PC', 'Mac'] AND bo_created :< '2021-09-18T15:00:00Z'"

      response_hash = make_query_parser_object(input_string).lego_query

      expect(response_hash[:"bo_created[lt]"].present?).to eq(true)
      expect(response_hash[:"bo_created[lt]"]).to eq('2021-09-18T15:00:00Z')
    end

    it 'lego query test for :>' do
      input_string = 'agent_id :> 2'

      response_hash = make_query_parser_object(input_string).lego_query

      expect(response_hash[:"agent_id[gt]"].present?).to eq(true)
      expect(response_hash[:"agent_id[gt]"]).to eq(2)
    end

    it 'lego query test for :>=' do
      input_string = "bo_created :>= '2021-09-18T15:00:00Z'"

      response_hash = make_query_parser_object(input_string).lego_query

      expect(response_hash[:"bo_created[gte]"].present?).to eq(true)
      expect(response_hash[:"bo_created[gte]"]).to eq('2021-09-18T15:00:00Z')
    end

    it 'lego query test for :<=' do
      input_string = 'agent_id :<= 100'

      response_hash = make_query_parser_object(input_string).lego_query

      expect(response_hash[:"agent_id[lte]"].present?).to eq(true)
      expect(response_hash[:"agent_id[lte]"]).to eq(100)
    end

    it 'lego query test for error detection when operator is invalid' do
      input_string = "bo_created :=< '2021-09-18T15:00:00Z'"
      query_parser_object = make_query_parser_object(input_string)

      response_hash = query_parser_object.lego_query

      expect(response_hash).to eq(nil)
      expect(query_parser_object.errors[:errors][0][:name]).to eq("bo_created :=< '2021-09-18T15:00:00Z'")
    end

    it 'lego query test for error detection when query is invalid' do
      input_string = 'category_dd1 : Hardware AND'
      query_parser_object = make_query_parser_object(input_string)

      response_hash = query_parser_object.lego_query

      expect(response_hash).to eq(nil)
      expect(query_parser_object.errors[:errors][0][:value]).to eq('Hardware AND')
    end

    it 'lego query test for null and integer and empty string' do
      input_string = "agent_id : 3 AND category_dd1 : '' AND category_dd3 : null AND bo_created :<= '2021-09-18T15:00:00Z'"

      response_hash = make_query_parser_object(input_string).lego_query

      expect(response_hash[:category_dd3]).to eq(nil)
      expect(response_hash[:category_dd1].length).to eq(0)
      expect(response_hash[:agent_id]).to eq(3)
    end

    it 'lego query test when query is empty' do
      input_string = ''

      response_hash = make_query_parser_object(input_string).lego_query

      expect(response_hash.empty?).to eq(true)
    end

    it 'lego query test when query is nil' do
      input_string = nil

      response_hash = make_query_parser_object(input_string).lego_query

      expect(response_hash.empty?).to eq(true)
    end
  end

  def make_query_parser_object(input_string)
    Itil::BusinessObject::QueryParser.new(input_string)
  end
end
