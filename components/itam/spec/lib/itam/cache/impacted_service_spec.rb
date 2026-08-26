# frozen_string_literal: true
require 'spec_helper'
require_relative '../../shared_examples/cache_behavior'

RSpec.describe Itam::Cache::ImpactedService, type: :unit do
  context 'cache behavior' do
    let(:itam_api_response) do
      {
        meta: {},
        associations: [{ id: 1, name: "Business App 1", type: 'businessapp' }]
      }.with_indifferent_access
    end

    let(:query_params) do
      {
        business_services: [1]
      }.with_indifferent_access
    end

    let(:expected_result) do
      {
        business_services: { 1 => { name: "Business App 1" } }
      }.with_indifferent_access
    end

    let(:fields) { [:name] }

    it_behaves_like 'cache behavior'
  end
end
