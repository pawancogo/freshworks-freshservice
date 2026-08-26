# frozen_string_literal: true

require 'spec_helper'

RSpec.describe IntegrationServices::Service, type: :service do
  include IntegrationsHelper
  include SalesforceHelper

  setup :activate_authlogic

  let(:account) { @account }
  let(:app_configs) { { 'instance_url' => 'https://test.salesforce.com' } }
  let(:default_inst_app_configs) { { 'salesforce_sync_option' => '1' } }
  let(:installed_app) do
    create_installed_applications({account_id: @account.id, application_name: 'salesforce',
                                   configs: { inputs: app_configs.merge(default_inst_app_configs) } })
  end
  let(:payload) { { data_object: 'test_data', ticket_id: 456 } }

  before do
    log_in(@agent)

    # Stub marketplace API calls
    stub_request(:get, 'https://gapi-staging.freshcloud.io/product/8/extensions/latest/salesforce-freshservice.json')
      .to_return(status: 200, body: { id: 1763, name: 'salesforce-freshservice' }.to_json, headers: {})

    stub_request(:post, 'https://accapi-staging.freshcloud.io/product/8/account/1/extensions/1763.json')
      .to_return(status: 200, body: '', headers: {})
  end

  describe '.default_http_options' do
    it 'returns default HTTP configuration options' do
      options = IntegrationServices::Service.default_http_options

      expect(options[:request][:timeout]).to eq(10)
      expect(options[:request][:open_timeout]).to eq(5)
      expect(options[:ssl][:verify]).to be_falsey
      expect(options[:ssl][:verify_depth]).to eq(5)
      expect(options[:headers]).to eq({})
    end

    it 'memoizes the default options' do
      first_call = IntegrationServices::Service.default_http_options
      second_call = IntegrationServices::Service.default_http_options

      expect(first_call).to be(second_call)
    end
  end

  describe '.responds_to_events' do
    let(:test_service_class) do
      Class.new(IntegrationServices::Service) do
        def receive_create; end
        def receive_update; end
        def receive_delete; end
        def some_other_method; end

        def self.title
          'TestService'
        end
      end
    end

    it 'returns list of events based on receive_ method names' do
      events = test_service_class.responds_to_events

      expect(events).to include(:create, :update, :delete)
      expect(events).not_to include(:some_other_method)
    end

    it 'excludes inherited receive methods from parent class' do
      empty_service_class = Class.new(IntegrationServices::Service) do
        def self.title; 'EmptyService'; end
      end

      events = empty_service_class.responds_to_events
      # Should only include methods defined in the base Service class
      expect(events).to include(:integrated_resource)
      expect(events).not_to include(:create, :update, :delete)
    end
  end

  describe '.responds_to_event' do
    let(:test_service_class) do
      Class.new(IntegrationServices::Service) do
        def receive_create; end
        def receive_update; end

        def self.title
          'TestService'
        end
      end
    end

    it 'returns true when service responds to the event' do
      expect(test_service_class.responds_to_event(:create)).to be_truthy
      expect(test_service_class.responds_to_event('update')).to be_truthy
    end

    it 'returns false when service does not respond to the event' do
      expect(test_service_class.responds_to_event(:delete)).to be_falsey
      expect(test_service_class.responds_to_event(:unknown)).to be_falsey
    end
  end

  describe '#receive' do
    let(:test_service) do
      Class.new(IntegrationServices::Service) do
        def receive_test_event
          'test_event_executed'
        end

        def self.title
          'TestService'
        end
      end.new(installed_app, payload)
    end

    context 'when service responds to the event' do
      before do
        allow(test_service).to receive(:paid_slack_account?).and_return(false)
      end

      it 'executes the event method successfully' do
        result = test_service.receive(:test_event)
        expect(result).to eq('test_event_executed')
      end

      it 'logs the event execution' do
        expect(test_service.logger).to receive(:info).with('Sending :test_event using TestService')
        test_service.receive(:test_event)
      end

      it 'includes account ID in log message for paid slack accounts' do
        allow(test_service).to receive(:paid_slack_account?).and_return(true)
        expect(test_service.logger).to receive(:info).with("Sending :test_event using TestService for account_id: #{Account.current.id}")

        test_service.receive(:test_event)
      end
    end

    context 'when service does not respond to the event' do
      it 'logs ignore message and returns nil' do
        expect(test_service.logger).to receive(:info).with('TestService ignoring event :unknown_event')

        result = test_service.receive(:unknown_event)
        expect(result).to be_nil
      end
    end

    context 'when timeout occurs during execution' do
      it 'handles timeout parameter correctly' do
        service_instance = Class.new(IntegrationServices::Service) do
          def receive_test_event
            'success'
          end

          def self.title
            'TimeoutTestService'
          end
        end.new(installed_app, payload)

        # Test that timeout parameter is accepted and method executes
        result = service_instance.receive(:test_event, 30)
        expect(result).to eq('success')
      end
    end

    context 'when service errors occur' do
      let(:error_service) do
        Class.new(IntegrationServices::Service) do
          def receive_error_event
            raise Errno::EHOSTUNREACH, 'Host unreachable'
          end

          def self.title
            'ErrorService'
          end
        end.new(installed_app, payload)
      end

      it 'converts network errors to ConfigurationError' do
        expect { error_service.receive(:error_event) }.to raise_error(IntegrationServices::Service::ConfigurationError)
      end

      it 'preserves existing Service::Error instances' do
        service_with_config_error = Class.new(IntegrationServices::Service) do
          def receive_config_error
            raise IntegrationServices::Service::ConfigurationError, 'Config error'
          end

          def self.title
            'ConfigErrorService'
          end
        end.new(installed_app, payload)

        expect { service_with_config_error.receive(:config_error) }.to raise_error(IntegrationServices::Service::ConfigurationError, 'Config error')
      end
    end
  end

  describe '#receive_integrated_resource' do
    let(:integrated_resource) { double('IntegratedResource', attributes: { id: 123, local_integratable_id: 456, remote_integratable_id: 'remote123' }) }
    let(:payload_with_ticket) { { ticket_id: 456 } }
    let(:service_with_ticket) { IntegrationServices::Service.new(installed_app, payload_with_ticket) }

    it 'returns integrated resource attributes when resource exists' do
      allow(installed_app).to receive_message_chain(:integrated_resources, :where, :select, :first).and_return(integrated_resource)

      result = service_with_ticket.receive_integrated_resource
      expect(result).to eq({ id: 123, local_integratable_id: 456, remote_integratable_id: 'remote123' })
    end

    it 'returns empty hash when no integrated resource exists' do
      allow(installed_app).to receive_message_chain(:integrated_resources, :where, :select, :first).and_return(nil)

      result = service_with_ticket.receive_integrated_resource
      expect(result).to eq({})
    end

    it 'queries with correct parameters' do
      integrated_resources_relation = double('IntegratedResourcesRelation')
      allow(installed_app).to receive(:integrated_resources).and_return(integrated_resources_relation)

      expect(integrated_resources_relation).to receive(:where).with(
        local_integratable_id: 456,
        local_integratable_type: 'Helpdesk::Ticket'
      ).and_return(integrated_resources_relation)

      expect(integrated_resources_relation).to receive(:select).with([:id, :local_integratable_id, :remote_integratable_id]).and_return(integrated_resources_relation)
      expect(integrated_resources_relation).to receive(:first).and_return(nil)

      service_with_ticket.receive_integrated_resource
    end
  end

  describe '#update_configs' do
    let(:service_instance) { IntegrationServices::Service.new(installed_app, payload) }

    it 'updates installed app configs with provided options' do
      config_options = [
        { key: 'oauth_token', value: 'new_token_123' },
        { key: 'refresh_token', value: 'refresh_456' }
      ]

      expect(installed_app).to receive(:save!)

      service_instance.update_configs(config_options)

      expect(installed_app.configs[:inputs]['oauth_token']).to eq('new_token_123')
      expect(installed_app.configs[:inputs]['refresh_token']).to eq('refresh_456')
      expect(service_instance.configs['oauth_token']).to eq('new_token_123')
      expect(service_instance.configs['refresh_token']).to eq('refresh_456')
    end

    it 'handles empty options array' do
      expect(installed_app).to receive(:save!)

      expect { service_instance.update_configs([]) }.not_to raise_error
    end

    it 'handles single option' do
      config_option = [{ key: 'api_key', value: 'secret_key' }]

      expect(installed_app).to receive(:save!)

      service_instance.update_configs(config_option)
      expect(service_instance.configs['api_key']).to eq('secret_key')
    end
  end

  describe '.title' do
    it 'raises NotImplementedError for base service class' do
      expect { IntegrationServices::Service.title }.to raise_error(NotImplementedError)
    end

    it 'is implemented by subclasses' do
      test_subclass = Class.new(IntegrationServices::Service) do
        def self.title
          'TestSubclassService'
        end
      end

      expect(test_subclass.title).to eq('TestSubclassService')
    end
  end
end
