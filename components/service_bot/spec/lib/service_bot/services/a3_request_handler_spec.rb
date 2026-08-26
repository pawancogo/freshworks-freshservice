# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Services::A3RequestHandler, type: :unit do
  let(:params) do
    ActionController::Parameters.new(
      resource_scope: resource_scope,
      resource_name: resource_name
    )
  end
  let(:request) { instance_double(ActionDispatch::Request) }
  let(:response) { ActionDispatch::Response.new }

  def build_handler(scope:, name:)
    described_class.new(
      resource_scope: scope,
      resource_name: name,
      action: :index,
      params: params,
      request: request,
      response: response
    )
  end

  describe '#execute' do
    context 'when mapping exists for solutions/categories' do
      let(:resource_scope) { 'solutions' }
      let(:resource_name) { 'categories' }

      it 'calls forward_to_controller with Solution::CategoriesV2Controller and :index' do
        handler = build_handler(scope: resource_scope, name: resource_name)

        expect(handler).to receive(:forward_to_controller)
          .with(Solution::CategoriesV2Controller, :index)
        handler.execute
      end
    end

    context 'when mapping exists for service/categories' do
      let(:resource_scope) { 'service' }
      let(:resource_name) { 'categories' }

      it 'calls forward_to_controller with Catalog::ApiCategoriesController and :index' do
        handler = build_handler(scope: resource_scope, name: resource_name)

        expect(handler).to receive(:forward_to_controller)
          .with(Catalog::ApiCategoriesController, :index)
        handler.execute
      end
    end

    context 'when mapping does not exist' do
      let(:resource_scope) { 'unknown' }
      let(:resource_name) { 'categories' }

      it 'renders not found and sets response status to 404' do
        handler = build_handler(scope: resource_scope, name: resource_name)

        handler.execute

        expect(response.status).to eq(404)
        expect(response.content_type).to include('application/json')
        expect(JSON.parse(response.body)).to eq('error' => 'Resource not found')
      end

      it 'does not call forward_to_controller' do
        handler = build_handler(scope: resource_scope, name: resource_name)

        expect(handler).not_to receive(:forward_to_controller)
        handler.execute
      end
    end

    context 'when resource_name is not in mapping' do
      let(:resource_scope) { 'solutions' }
      let(:resource_name) { 'unknown_resource' }

      it 'renders not found' do
        handler = build_handler(scope: resource_scope, name: resource_name)

        handler.execute

        expect(response.status).to eq(404)
        expect(JSON.parse(response.body)).to eq('error' => 'Resource not found')
      end
    end
  end

  describe 'ROUTE_MAPPING' do
    it 'includes solutions/categories mapping' do
      mapping = described_class::ROUTE_MAPPING.dig('solutions', 'categories')
      expect(mapping).to be_present
      expect(mapping[:controller]).to eq(Solution::CategoriesV2Controller)
      expect(mapping[:action]).to eq(:index)
    end

    it 'includes service/categories mapping' do
      mapping = described_class::ROUTE_MAPPING.dig('service', 'categories')
      expect(mapping).to be_present
      expect(mapping[:controller]).to eq(Catalog::ApiCategoriesController)
      expect(mapping[:action]).to eq(:index)
    end
  end
end
