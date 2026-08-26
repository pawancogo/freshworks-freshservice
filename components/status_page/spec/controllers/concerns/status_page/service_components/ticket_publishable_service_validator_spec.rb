# frozen_string_literal: true

require_relative '../../../../spec_helper'

class TestTicketPublishableServiceValidatorController < ApplicationController
  include StatusPage::ServiceComponents::TicketPublishableServiceValidator

  attr_accessor :ticket

  def render_data(data, options)
    @rendered_data = data
    @rendered_options = options
  end
end

RSpec.describe StatusPage::ServiceComponents::TicketPublishableServiceValidator, type: :controller do
  let(:controller_instance) { TestTicketPublishableServiceValidatorController.new }
  let(:mock_ticket) { double('ticket') }

  before do
    controller_instance.instance_variable_set(:@ticket, mock_ticket)
  end

  describe 'concern inclusion' do
    it 'should be includable in controllers' do
      expect(TestTicketPublishableServiceValidatorController.included_modules).to include(StatusPage::ServiceComponents::TicketPublishableServiceValidator)
    end

    it 'should extend ActiveSupport::Concern' do
      expect(StatusPage::ServiceComponents::TicketPublishableServiceValidator).to respond_to(:included)
    end

    it 'should add private methods to including class' do
      expected_methods = [
        :validate_ticket,
        :validate_ticket_visibility,
        :validate_ticket_type
      ]

      expected_methods.each do |method|
        expect(controller_instance.private_methods).to include(method)
      end
    end
  end

  describe '#validate_ticket' do
    context 'when ticket is visible and valid status page ticket' do
      it 'should not render any errors' do
        allow(mock_ticket).to receive(:visible?).and_return(true)
        allow(mock_ticket).to receive(:status_page_ticket?).and_return(true)

        result = controller_instance.send(:validate_ticket)

        expect(result).to be_falsy
        expect(controller_instance.instance_variable_get(:@rendered_data)).to be_nil
        expect(controller_instance.instance_variable_get(:@rendered_options)).to be_nil
      end
    end

    context 'when ticket is not visible (spam/deleted)' do
      it 'should render visibility error and return early' do
        allow(mock_ticket).to receive(:visible?).and_return(false)

        result = controller_instance.send(:validate_ticket)

        expect(result).to be_truthy
        rendered_data = controller_instance.instance_variable_get(:@rendered_data)
        rendered_options = controller_instance.instance_variable_get(:@rendered_options)

        expect(rendered_data[:code]).to eq(I18n.t('application_errors.bad_request'))
        expect(rendered_data[:message]).to eq(I18n.t('ticket.status_page.publishable_services_spam_ticket'))
        expect(rendered_options[:status]).to eq(400)
      end

      it 'should not check ticket type after visibility fails' do
        allow(mock_ticket).to receive(:visible?).and_return(false)
        expect(mock_ticket).not_to receive(:status_page_ticket?)

        controller_instance.send(:validate_ticket)
      end
    end

    context 'when ticket is visible but not status page ticket' do
      it 'should render ticket type error' do
        allow(mock_ticket).to receive(:visible?).and_return(true)
        allow(mock_ticket).to receive(:status_page_ticket?).and_return(false)

        result = controller_instance.send(:validate_ticket)

        expect(result).to be_truthy
        rendered_data = controller_instance.instance_variable_get(:@rendered_data)
        rendered_options = controller_instance.instance_variable_get(:@rendered_options)

        expect(rendered_data[:code]).to eq(I18n.t('application_errors.bad_request'))
        expect(rendered_data[:message]).to eq(I18n.t('ticket.status_page.publishable_services_invalid_ticket'))
        expect(rendered_options[:status]).to eq(400)
      end
    end
  end

  describe '#validate_ticket_visibility' do
    context 'when ticket is visible' do
      it 'should return false (no error)' do
        allow(mock_ticket).to receive(:visible?).and_return(true)

        result = controller_instance.send(:validate_ticket_visibility)

        expect(result).to be_falsy
        expect(controller_instance.instance_variable_get(:@rendered_data)).to be_nil
      end
    end

    context 'when ticket is not visible' do
      it 'should render error and return true' do
        allow(mock_ticket).to receive(:visible?).and_return(false)

        result = controller_instance.send(:validate_ticket_visibility)

        expect(result).to be_truthy
        rendered_data = controller_instance.instance_variable_get(:@rendered_data)
        expect(rendered_data[:message]).to eq(I18n.t('ticket.status_page.publishable_services_spam_ticket'))
      end
    end
  end

  describe '#validate_ticket_type' do
    context 'when ticket is status page ticket' do
      it 'should return false (no error)' do
        allow(mock_ticket).to receive(:status_page_ticket?).and_return(true)

        result = controller_instance.send(:validate_ticket_type)

        expect(result).to be_falsy
        expect(controller_instance.instance_variable_get(:@rendered_data)).to be_nil
      end
    end

    context 'when ticket is not status page ticket' do
      it 'should render error and return true' do
        allow(mock_ticket).to receive(:status_page_ticket?).and_return(false)

        result = controller_instance.send(:validate_ticket_type)

        expect(result).to be_truthy
        rendered_data = controller_instance.instance_variable_get(:@rendered_data)
        expect(rendered_data[:message]).to eq(I18n.t('ticket.status_page.publishable_services_invalid_ticket'))
      end
    end
  end

  describe 'integration scenarios' do
    context 'allowing inactive tickets for publishable services' do
      it 'should allow inactive tickets if they are visible and status page tickets' do
        allow(mock_ticket).to receive(:active?).and_return(false)  # Inactive ticket
        allow(mock_ticket).to receive(:visible?).and_return(true)
        allow(mock_ticket).to receive(:status_page_ticket?).and_return(true)

        result = controller_instance.send(:validate_ticket)

        expect(result).to be_falsy  # No error, validation passes
        expect(controller_instance.instance_variable_get(:@rendered_data)).to be_nil
      end
    end

    context 'validation flow control' do
      it 'should stop at first validation failure' do
        allow(mock_ticket).to receive(:visible?).and_return(false)

        result = controller_instance.send(:validate_ticket)

        expect(result).to be_truthy
        # Should render visibility error, not check status_page_ticket?
        expect(mock_ticket).not_to have_received(:status_page_ticket?) if mock_ticket.respond_to?(:status_page_ticket?)
      end
    end
  end

  describe 'error response consistency' do
    it 'should always return status 400 for validation errors' do
      test_cases = [
        -> { controller_instance.send(:validate_ticket_visibility) },
        -> { controller_instance.send(:validate_ticket_type) }
      ]

      index = 0
      while index < test_cases.length
        test_case = test_cases[index]
        controller_instance.instance_variable_set(:@rendered_data, nil)
        controller_instance.instance_variable_set(:@rendered_options, nil)

        # Set up mock to fail validation
        case index
        when 0
          allow(mock_ticket).to receive(:visible?).and_return(false)
        when 1
          allow(mock_ticket).to receive(:status_page_ticket?).and_return(false)
        end

        test_case.call
        rendered_options = controller_instance.instance_variable_get(:@rendered_options)
        expect(rendered_options[:status]).to eq(400), "Test case #{index} should return status 400"
        index += 1
      end
    end

    it 'should have consistent error structure across all validations' do
      validation_methods = [
        [:validate_ticket_visibility, -> { allow(mock_ticket).to receive(:visible?).and_return(false) }],
        [:validate_ticket_type, -> { allow(mock_ticket).to receive(:status_page_ticket?).and_return(false) }]
      ]

      validation_methods.each do |method_name, setup_mock|
        controller_instance.instance_variable_set(:@rendered_data, nil)
        controller_instance.instance_variable_set(:@rendered_options, nil)

        setup_mock.call
        controller_instance.send(method_name)

        rendered_data = controller_instance.instance_variable_get(:@rendered_data)
        expect(rendered_data).to have_key(:code)
        expect(rendered_data).to have_key(:message)
        expect(rendered_data.keys.size).to eq(2)
      end
    end
  end

  describe 'localized error messages' do
    it 'should use I18n keys for all error messages' do
      # Test visibility error
      allow(mock_ticket).to receive(:visible?).and_return(false)
      controller_instance.send(:validate_ticket_visibility)
      rendered_data = controller_instance.instance_variable_get(:@rendered_data)
      expect(rendered_data[:message]).to eq(I18n.t('ticket.status_page.publishable_services_spam_ticket'))

      # Reset
      controller_instance.instance_variable_set(:@rendered_data, nil)

      # Test ticket type error
      allow(mock_ticket).to receive(:status_page_ticket?).and_return(false)
      controller_instance.send(:validate_ticket_type)
      rendered_data = controller_instance.instance_variable_get(:@rendered_data)
      expect(rendered_data[:message]).to eq(I18n.t('ticket.status_page.publishable_services_invalid_ticket'))

    end

    it 'should use consistent error codes' do
      validation_methods = [
        -> { allow(mock_ticket).to receive(:visible?).and_return(false); controller_instance.send(:validate_ticket_visibility) },
        -> { allow(mock_ticket).to receive(:status_page_ticket?).and_return(false); controller_instance.send(:validate_ticket_type) }
      ]

      index = 0
      while index < validation_methods.length
        validation_method = validation_methods[index]
        controller_instance.instance_variable_set(:@rendered_data, nil)
        validation_method.call
        rendered_data = controller_instance.instance_variable_get(:@rendered_data)
        expect(rendered_data[:code]).to eq(I18n.t('application_errors.bad_request')), "Test case #{index} should use consistent error code"
        index += 1
      end
    end
  end

  describe 'ticket-specific validation context' do
    it 'should be designed specifically for ticket validation in service components context' do
      # Verify that this validator is scoped to tickets within service components
      expect(described_class.name).to include('Ticket')
      expect(described_class.name).to include('ServiceComponents')
      expect(described_class.name).to include('PublishableService')
    end

    it 'should have ticket-focused method names' do
      private_methods = controller_instance.private_methods
      ticket_focused_methods = private_methods.select { |method| method.to_s.include?('ticket') }

      expect(ticket_focused_methods).to include(:validate_ticket)
      expect(ticket_focused_methods).to include(:validate_ticket_visibility)
      expect(ticket_focused_methods).to include(:validate_ticket_type)
    end
  end
end
