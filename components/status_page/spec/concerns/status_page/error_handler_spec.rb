# frozen_string_literal: true

require_relative '../../spec_helper'

class TestController < ApplicationController
  include StatusPage::ErrorHandler

  def render_data(data, options)
    # Mock rendering for testing purposes
  end
end

RSpec.describe StatusPage::ErrorHandler, type: :controller do
  let(:test_controller) { TestController.new }

  describe '#handle_errors' do
    context 'when response has a valid serialized error body' do
      let(:rest_client_exception) { RestClient::UnprocessableEntity.new(build_exception(422, {'errors' => { 'message' => 'Validation error' }}.to_json) ) }

      it 'parses it and returns the errors' do
        expect(test_controller.send(:handle_errors, rest_client_exception)).to eq({ 'message' => 'Validation error' })
      end
    end

    context 'when response has an empty error body' do
      let(:rest_client_exception) { RestClient::InternalServerError.new(build_exception(500, '')) }

      it 'parses it and returns empty hash' do
        expect(test_controller.send(:handle_errors, rest_client_exception)).to eq({})
      end
    end

    context 'when response does not have `errors` in body' do
      let(:rest_client_exception) { RestClient::UnprocessableEntity.new(build_exception(422, { 'message' => 'Validation error' }.to_json) ) }

      it 'parses it and returns the body' do
        expect(test_controller.send(:handle_errors, rest_client_exception)).to eq({ 'message' => 'Validation error' })
      end
    end

    context 'when response does not have a valid serialized error body' do
      let(:rest_client_exception) { RestClient::InternalServerError.new(build_exception(500, 'Invalid JSON')) }

      it 'returns the original http_body as a fallback' do
        expect(test_controller.send(:handle_errors, rest_client_exception)).to eq('Invalid JSON')
      end
    end
  end
end
