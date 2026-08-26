# frozen_string_literal: true
require 'spec_helper'
require_relative '../../shared_examples/cache_behavior'

RSpec.describe Itam::Cache::ConfigItem, type: :unit do
  context 'cache behavior' do
    let(:itam_api_response) do
      {
        assets: [{ asset_id: 1, name: 'Asset 1', user_id: 1 }],
        devices: [{ device_id: 2, name: 'Device 1', user_id: 2 }],
        resources: [{ id: 3, resource_name: 'Resource 1', user_id: 3 }],
        business_services: [{ businessapp_id: 4, name: 'Business App 1', user_id: 4 }],
        errors: []
      }.with_indifferent_access
    end

    let(:query_params) do
      {
        assets: [1],
        devices: [2],
        resources: [3],
        business_services: [4]
      }.with_indifferent_access
    end

    let(:expected_result) do
      {
        assets: { 1 => { name: 'Asset 1', user_id: 1 } },
        devices: { 2 => { name: 'Device 1', user_id: 2 } },
        resources: { 3 => { name: 'Resource 1', user_id: 3 } },
        business_services: { 4 => { name: 'Business App 1', user_id: 4 } }
      }.with_indifferent_access
    end

    let(:fields) { [:name, :user_id] }

    it_behaves_like 'cache behavior'
  end
end
