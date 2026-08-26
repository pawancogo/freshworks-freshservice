# frozen_string_literal: true

require_relative '../../../../spec_helper'

class TestChangePublishableServiceValidatorController < ApplicationController
  include StatusPage::ServiceComponents::ChangePublishableServiceValidator

  attr_accessor :change

  def render_data(data, options)
    @rendered_data = data
    @rendered_options = options
  end
end

RSpec.describe StatusPage::ServiceComponents::ChangePublishableServiceValidator, type: :controller do
  let(:controller_instance) { TestChangePublishableServiceValidatorController.new }
  let(:mock_change) { double('change') }

  before do
    controller_instance.instance_variable_set(:@change, mock_change)
  end

  describe 'concern inclusion' do
    it 'should be includable in controllers' do
      expect(TestChangePublishableServiceValidatorController.included_modules).to include(StatusPage::ServiceComponents::ChangePublishableServiceValidator)
    end

    it 'should extend ActiveSupport::Concern' do
      expect(StatusPage::ServiceComponents::ChangePublishableServiceValidator).to respond_to(:included)
    end

    it 'should add private methods to including class' do
      expected_methods = [
        :validate_change,
        :validate_change_visibility
      ]

      expected_methods.each do |method|
        expect(controller_instance.private_methods).to include(method)
      end
    end
  end

  describe '#validate_change' do
    context 'when change is not deleted' do
      it 'should not render any errors' do
        allow(mock_change).to receive(:deleted?).and_return(false)

        result = controller_instance.send(:validate_change)

        expect(result).to be_falsy
        expect(controller_instance.instance_variable_get(:@rendered_data)).to be_nil
        expect(controller_instance.instance_variable_get(:@rendered_options)).to be_nil
      end
    end

    context 'when change is deleted' do
      it 'should render visibility error' do
        allow(mock_change).to receive(:deleted?).and_return(true)

        result = controller_instance.send(:validate_change)

        expect(result).to be_truthy
        rendered_data = controller_instance.instance_variable_get(:@rendered_data)
        rendered_options = controller_instance.instance_variable_get(:@rendered_options)

        expect(rendered_data[:code]).to eq(I18n.t('application_errors.bad_request'))
        expect(rendered_data[:message]).to eq(I18n.t('itil.status_page.publishable_services_deleted_change'))
        expect(rendered_options[:status]).to eq(400)
      end
    end
  end

  describe '#validate_change_visibility' do
    context 'when change is not deleted' do
      it 'should return false (no error)' do
        allow(mock_change).to receive(:deleted?).and_return(false)

        result = controller_instance.send(:validate_change_visibility)

        expect(result).to be_falsy
        expect(controller_instance.instance_variable_get(:@rendered_data)).to be_nil
      end
    end

    context 'when change is deleted' do
      it 'should render error and return true' do
        allow(mock_change).to receive(:deleted?).and_return(true)

        result = controller_instance.send(:validate_change_visibility)

        expect(result).to be_truthy
        rendered_data = controller_instance.instance_variable_get(:@rendered_data)
        expect(rendered_data[:message]).to eq(I18n.t('itil.status_page.publishable_services_deleted_change'))
      end
    end
  end

  describe 'integration scenarios' do
    context 'allowing inactive changes for publishable services' do
      it 'should allow inactive changes if they are not deleted' do
        allow(mock_change).to receive(:active?).and_return(false)  # Inactive change
        allow(mock_change).to receive(:deleted?).and_return(false) # Not deleted

        result = controller_instance.send(:validate_change)

        expect(result).to be_falsy  # No error, validation passes
        expect(controller_instance.instance_variable_get(:@rendered_data)).to be_nil
      end
    end
  end

  describe 'error response consistency' do
    it 'should always return status 400 for validation errors' do
      allow(mock_change).to receive(:deleted?).and_return(true)

      controller_instance.send(:validate_change_visibility)

      rendered_options = controller_instance.instance_variable_get(:@rendered_options)
      expect(rendered_options[:status]).to eq(400)
    end

    it 'should have consistent error structure' do
      allow(mock_change).to receive(:deleted?).and_return(true)

      controller_instance.send(:validate_change_visibility)

      rendered_data = controller_instance.instance_variable_get(:@rendered_data)
      expect(rendered_data).to have_key(:code)
      expect(rendered_data).to have_key(:message)
      expect(rendered_data.keys.size).to eq(2)
    end
  end

  describe 'localized error messages' do
    it 'should use I18n keys for error messages' do
      allow(mock_change).to receive(:deleted?).and_return(true)
      controller_instance.send(:validate_change_visibility)

      rendered_data = controller_instance.instance_variable_get(:@rendered_data)
      expect(rendered_data[:message]).to eq(I18n.t('itil.status_page.publishable_services_deleted_change'))
    end

    it 'should use consistent error codes' do
      allow(mock_change).to receive(:deleted?).and_return(true)
      controller_instance.send(:validate_change_visibility)

      rendered_data = controller_instance.instance_variable_get(:@rendered_data)
      expect(rendered_data[:code]).to eq(I18n.t('application_errors.bad_request'))
    end
  end

  describe 'change-specific validation context' do
    it 'should be designed specifically for change validation in service components context' do
      # Verify that this validator is scoped to changes within service components
      expect(described_class.name).to include('Change')
      expect(described_class.name).to include('ServiceComponents')
      expect(described_class.name).to include('PublishableService')
    end

    it 'should have change-focused method names' do
      private_methods = controller_instance.private_methods
      change_focused_methods = private_methods.select { |method| method.to_s.include?('change') }

      expect(change_focused_methods).to include(:validate_change)
      expect(change_focused_methods).to include(:validate_change_visibility)
    end
  end
end
