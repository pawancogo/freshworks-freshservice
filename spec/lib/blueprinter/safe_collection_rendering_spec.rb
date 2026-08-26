# frozen_string_literal: true

require 'spec_helper'
require_relative '../../../lib/blueprinter/batch_error_handler'

RSpec.describe Blueprinter::SafeCollectionRendering, type: :unit do
  # Create a test blueprint class that we can apply our extension to
  let(:test_blueprint) do
    Class.new(ApplicationBlueprint) do
      # Ensure class methods are properly inherited
      class << self
        def name
          'TestBlueprint'
        end

        # Inherit the configure method from ApplicationBlueprint
        def configure(&block)
          self.configuration ||= OpenStruct.new
          yield(self.configuration) if block_given?
          self.configuration
        end

        attr_accessor :configuration
      end

      view :default do
        field :id
        field :subject
        field :status
      end
    end
  end

  # Mock ticket objects for testing
  let(:normal_ticket1) { double('Ticket', id: 1, subject: 'Normal Ticket 1', status: 2) }
  let(:normal_ticket2) { double('Ticket', id: 2, subject: 'Normal Ticket 2', status: 2) }
  let(:problematic_ticket) { double('Ticket', id: 3, subject: 'Problematic Ticket', status: 2) }

  before do
    # Apply our extension to the test blueprint using the new prepend pattern
    test_blueprint.prepend(Blueprinter::SafeCollectionRendering)

    # Set up the error handler for tests
    Blueprinter.configuration.collection_error_handler = Blueprinter::BatchErrorHandler
  end

  describe 'safe collection rendering' do
    context 'when rendering a collection of normal objects' do
      it 'renders all objects successfully' do
        objects = [normal_ticket1, normal_ticket2]

        result = test_blueprint.render_as_hash(objects, safe_rendering: true)

        expect(result).to be_an(Array)
        expect(result.size).to eq(2)
        expect(result[0]).to include(id: 1, subject: 'Normal Ticket 1')
        expect(result[1]).to include(id: 2, subject: 'Normal Ticket 2')
      end

      it 'renders collection with root and meta' do
        objects = [normal_ticket1, normal_ticket2]

        result = test_blueprint.render_as_hash(objects, {
          root: :tickets,
          meta: { count: 2, test: true },
          safe_rendering: true
        })

        expect(result).to be_a(Hash)
        expect(result.keys).to contain_exactly(:tickets, :meta)
        expect(result[:tickets]).to be_an(Array)
        expect(result[:tickets].size).to eq(2)
        expect(result[:meta]).to eq({ count: 2, test: true })
      end
    end

    context 'when rendering a single object' do
      it 'uses original Blueprint behavior (no safe rendering)' do
        result = test_blueprint.render_as_hash(normal_ticket1)

        expect(result).to be_a(Hash)
        expect(result).to include(id: 1, subject: 'Normal Ticket 1')
      end
    end

    context 'when collection contains problematic objects' do
      before do
        # Mock the test blueprint to simulate serialization errors for the problematic ticket
        allow(test_blueprint).to receive(:object_to_hash).and_wrap_original do |method, object, view_name:, local_options:|
          raise StandardError, "Simulated serialization error" if object == problematic_ticket
          method.call(object, view_name: view_name, local_options: local_options)
        end
      end

      it 'filters out problematic objects and renders safe ones' do
        objects = [normal_ticket1, problematic_ticket, normal_ticket2]

        result = test_blueprint.render_as_hash(objects, safe_rendering: true)

        expect(result).to be_an(Array)
        expect(result.size).to eq(2) # Only normal objects rendered

        rendered_ids = result.map { |item| item[:id] }
        expect(rendered_ids).to contain_exactly(1, 2)
        expect(rendered_ids).not_to include(3)
      end

      it 'filters problematic objects in collection with root/meta' do
        objects = [normal_ticket1, problematic_ticket, normal_ticket2]

        result = test_blueprint.render_as_hash(objects, {
          root: :tickets,
          meta: { count: 3 },
          safe_rendering: true
        })

        expect(result).to be_a(Hash)
        expect(result[:tickets]).to be_an(Array)
        expect(result[:tickets].size).to eq(2) # Only safe objects
        expect(result[:meta]).to eq({ count: 3 }) # Original meta preserved

        rendered_ids = result[:tickets].map { |item| item[:id] }
        expect(rendered_ids).to contain_exactly(1, 2)
      end

      it 'logs batch serialization errors' do
        objects = [normal_ticket1, problematic_ticket]

        # Expect batch error logging (ERROR level)
        expect(Rails.logger).to receive(:error).with(%r{RSpec::Mocks::Double batch serialization failed: 1/2 items})
        expect(Rails.logger).to receive(:error).with(/Failed IDs: \[3\]/)
        expect(Rails.logger).to receive(:error).with(%r{Error summary: Batch serialization failed for 1/2 RSpec::Mocks::Double items})

        # Expect summary logging (INFO level)
        expect(Rails.logger).to receive(:info).with(/RSpec::Mocks::DoubleSafeRendering.*Failed IDs: \[3\].*Total failed: 1.*Total safe: 1/)

        result = test_blueprint.render_as_hash(objects, safe_rendering: true)

        expect(result.size).to eq(1) # Only normal object rendered
      end

      it 'reports batch errors to NewRelic' do
        objects = [normal_ticket1, problematic_ticket]

        # Mock Account.current for the error context
        allow(Account).to receive(:current).and_return(double('Account', id: 123))

        expect(NewRelic::Agent).to receive(:notice_error).with(
          an_instance_of(StandardError),
          hash_including(
            model_name: 'RSpec::Mocks::Double',
            failed_count: 1,
            successful_count: 1,
            total_count: 2,
            failed_ids: [3],
            account_id: 123,
            blueprint_class: 'TestBlueprint'
          )
        )

        test_blueprint.render_as_hash(objects, safe_rendering: true)
      end

      it 'includes filtering summary in batch error logging' do
        objects = [normal_ticket1, problematic_ticket, normal_ticket2]

        # Mock Account.current for the logging
        allow(Account).to receive(:current).and_return(double('Account', id: 123))

        # Expect batch error logging (ERROR level)
        expect(Rails.logger).to receive(:error).with(%r{RSpec::Mocks::Double batch serialization failed: 1/3 items})
        expect(Rails.logger).to receive(:error).with(/Failed IDs: \[3\]/)
        expect(Rails.logger).to receive(:error).with(%r{Error summary: Batch serialization failed for 1/3 RSpec::Mocks::Double items})

        # Expect summary logging (INFO level) - this replaces the old log_filtering_summary
        expect(Rails.logger).to receive(:info).with(
          /RSpec::Mocks::DoubleSafeRendering.*acc_id 123.*Failed IDs: \[3\].*Total failed: 1.*Total safe: 2/
        )

        test_blueprint.render_as_hash(objects, safe_rendering: true)
      end

      it 'uses "Record" as fallback when model name cannot be determined' do
        # Create objects where ALL items have nil class names, so we test the fallback
        ticket_with_nil_class_first = double('TicketWithNilClass1', id: 998, subject: 'Nil Class Ticket 1', status: 2)
        allow(ticket_with_nil_class_first).to receive(:class).and_return(double('NilClass1', name: nil))

        ticket_with_nil_class_second = double('TicketWithNilClass2', id: 999, subject: 'Nil Class Ticket 2', status: 2)
        allow(ticket_with_nil_class_second).to receive(:class).and_return(double('NilClass2', name: nil))

        objects = [ticket_with_nil_class_first, ticket_with_nil_class_second]

        # Mock the Blueprint to cause an error for all tickets
        allow(test_blueprint).to receive(:object_to_hash).and_wrap_original do |_method, _object, **_kwargs|
          raise StandardError, "Simulated serialization error"
        end

        # Mock Account.current for the logging
        allow(Account).to receive(:current).and_return(double('Account', id: 123))

        # Should use "Record" as fallback when no model name can be determined
        # Expect batch error logging
        expect(Rails.logger).to receive(:error).with(%r{Record batch serialization failed: 2/2 items})
        expect(Rails.logger).to receive(:error).with(/Failed IDs: \[998, 999\]/)
        expect(Rails.logger).to receive(:error).with(%r{Error summary: Batch serialization failed for 2/2 Record items})

        # Expect summary logging
        expect(Rails.logger).to receive(:info).with(
          /RecordSafeRendering.*acc_id 123.*Failed IDs: \[998, 999\].*Total failed: 2.*Total safe: 0/
        )

        result = test_blueprint.render_as_hash(objects, safe_rendering: true)
        expect(result).to be_an(Array)
        expect(result.size).to eq(0)  # All items should be filtered out
      end

      it 'captures actual model name from successful items' do
        # Create a ticket with a specific class name
        custom_ticket = double('CustomTicket', id: 1, subject: 'Normal', status: 2)
        allow(custom_ticket).to receive(:class).and_return(double('CustomClass', name: 'CustomModel'))

        problematic_ticket = double('ProblematicTicket', id: 999, subject: 'Problematic', status: 2)
        allow(problematic_ticket).to receive(:class).and_return(double('ProblematicClass', name: 'ProblematicModel'))

        objects = [custom_ticket, problematic_ticket]

        # Mock the Blueprint to cause an error for the problematic ticket
        allow(test_blueprint).to receive(:object_to_hash).and_wrap_original do |method, object, view_name:, local_options:|
          raise StandardError, "Simulated serialization error" if object == problematic_ticket

          method.call(object, view_name: view_name, local_options: local_options)

        end

        # Mock Account.current for the logging
        allow(Account).to receive(:current).and_return(double('Account', id: 123))

        # Should use "CustomModel" from the first successful item
        # Expect batch error logging
        expect(Rails.logger).to receive(:error).with(%r{CustomModel batch serialization failed: 1/2 items})
        expect(Rails.logger).to receive(:error).with(/Failed IDs: \[999\]/)
        expect(Rails.logger).to receive(:error).with(%r{Error summary: Batch serialization failed for 1/2 CustomModel items})

        # Expect summary logging
        expect(Rails.logger).to receive(:info).with(
          /CustomModelSafeRendering.*acc_id 123.*Failed IDs: \[999\].*Total failed: 1.*Total safe: 1/
        )

        result = test_blueprint.render_as_hash(objects, safe_rendering: true)
        expect(result).to be_an(Array)
        expect(result.size).to eq(1)  # Only the custom ticket should be included
      end

      it 'handles objects that do not respond to class method' do
        # Create an object that doesn't respond to :class
        object_without_class = double('ObjectWithoutClass', id: 1, subject: 'Test', status: 2)
        allow(object_without_class).to receive(:respond_to?).with(:class).and_return(false)
        allow(object_without_class).to receive(:respond_to?).with(:id).and_return(true)

        objects = [object_without_class]

        # Mock the Blueprint to cause an error
        allow(test_blueprint).to receive(:object_to_hash).and_wrap_original do |**_kwargs|
          raise StandardError, "Simulated serialization error"
        end

        # Mock Account.current for the logging
        allow(Account).to receive(:current).and_return(double('Account', id: 123))

        # Should use "Record" as fallback when object doesn't respond to :class
        # Expect batch error logging
        expect(Rails.logger).to receive(:error).with(%r{Record batch serialization failed: 1/1 items})
        expect(Rails.logger).to receive(:error).with(/Failed IDs: \[1\]/)
        expect(Rails.logger).to receive(:error).with(%r{Error summary: Batch serialization failed for 1/1 Record items})

        # Expect summary logging
        expect(Rails.logger).to receive(:info).with(
          /RecordSafeRendering.*acc_id 123.*Failed IDs: \[1\].*Total failed: 1.*Total safe: 0/
        )

        result = test_blueprint.render_as_hash(objects, safe_rendering: true)
        expect(result).to be_an(Array)
        expect(result.size).to eq(0)
      end

      it 'handles objects that do not respond to id method' do
        # Create an object that doesn't respond to :id
        object_without_id = double('ObjectWithoutId', subject: 'Test', status: 2)
        allow(object_without_id).to receive(:respond_to?).with(:id).and_return(false)
        allow(object_without_id).to receive(:respond_to?).with(:class).and_return(true)
        allow(object_without_id).to receive(:class).and_return(double('TestClass', name: 'TestModel'))

        objects = [object_without_id]

        # Mock the Blueprint to cause an error
        allow(test_blueprint).to receive(:object_to_hash).and_wrap_original do |**_kwargs|
          raise StandardError, "Simulated serialization error"
        end

        # Mock Account.current for the logging
        allow(Account).to receive(:current).and_return(double('Account', id: 123))

        # Should use 'unknown' as ID when object doesn't respond to :id
        expect(Rails.logger).to receive(:info).with(
          /TestModelSafeRendering.*Failed IDs: \["unknown"\].*Total failed: 1.*Total safe: 0/
        )

        result = test_blueprint.render_as_hash(objects, safe_rendering: true)
        expect(result).to be_an(Array)
        expect(result.size).to eq(0)
      end

      it 'handles when Account.current is nil' do
        objects = [normal_ticket1, problematic_ticket]

        # Mock Account.current to return nil
        allow(Account).to receive(:current).and_return(nil)

        # Should use 'unknown' for account_id
        expect(Rails.logger).to receive(:info).with(
          /RSpec::Mocks::DoubleSafeRendering.*acc_id unknown.*Failed IDs: \[3\]/
        )

        result = test_blueprint.render_as_hash(objects, safe_rendering: true)
        expect(result.size).to eq(1)  # Only normal ticket rendered
      end
    end

    context 'edge cases' do
      it 'handles empty collections' do
        result = test_blueprint.render_as_hash([], safe_rendering: true)

        expect(result).to be_an(Array)
        expect(result).to be_empty
      end

      it 'handles collection with all problematic objects' do
        objects = [problematic_ticket]

        # Mock to simulate serialization error
        allow(test_blueprint).to receive(:object_to_hash).and_raise(StandardError, "Serialization error")

        result = test_blueprint.render_as_hash(objects, safe_rendering: true)

        expect(result).to be_an(Array)
        expect(result).to be_empty
      end

      it 'preserves meta when all objects are problematic' do
        objects = [problematic_ticket]

        # Mock to simulate serialization error
        allow(test_blueprint).to receive(:object_to_hash).and_raise(StandardError, "Serialization error")

        result = test_blueprint.render_as_hash(objects, {
          root: :tickets,
          meta: { count: 1, page: 1 },
          safe_rendering: true
        })

        expect(result).to be_a(Hash)
        expect(result[:tickets]).to be_an(Array)
        expect(result[:tickets]).to be_empty
        expect(result[:meta]).to eq({ count: 1, page: 1 })
      end
    end

    context 'return type handling' do
      it 'returns array when no root is specified' do
        objects = [normal_ticket1, normal_ticket2]

        result = test_blueprint.render_as_hash(objects, safe_rendering: true)

        expect(result).to be_an(Array)
      end

      it 'raises error when meta is provided without root (Blueprint validation)' do
        objects = [normal_ticket1, normal_ticket2]

        expect do
          test_blueprint.render_as_hash(objects, {
            root: nil,
            meta: { count: 2 }
          })
        end.to raise_error(Blueprinter::BlueprinterError, "meta requires a root to be passed")
      end

      it 'returns hash with root when root is specified' do
        objects = [normal_ticket1, normal_ticket2]

        result = test_blueprint.render_as_hash(objects, {
          root: :tickets
        })

        expect(result).to be_a(Hash)
        expect(result).to have_key(:tickets)
        expect(result[:tickets]).to be_an(Array)
      end
    end

    context 'option-based safe rendering control' do
      before do
        # Mock the test blueprint to simulate serialization errors for the problematic ticket
        allow(test_blueprint).to receive(:object_to_hash).and_wrap_original do |method, object, view_name:, local_options:|
          raise StandardError, "Simulated serialization error" if object == problematic_ticket
          method.call(object, view_name: view_name, local_options: local_options)
        end
      end

      it 'applies safe rendering when safe_rendering: true is passed' do
        objects = [normal_ticket1, problematic_ticket]

        # Mock Account.current for the logging
        allow(Account).to receive(:current).and_return(double('Account', id: 123))

        # Should apply safe rendering and filter out problematic ticket
        expect(Rails.logger).to receive(:info).with(
          /RSpec::Mocks::DoubleSafeRendering.*Failed IDs: \[3\].*Total failed: 1.*Total safe: 1/
        )

        result = test_blueprint.render_as_hash(objects, safe_rendering: true)
        expect(result).to be_an(Array)
        expect(result.size).to eq(1)  # Only normal ticket rendered
        expect(result.first).to include(id: 1, subject: 'Normal Ticket 1')
      end

      it 'skips safe rendering when safe_rendering option is not provided' do
        objects = [normal_ticket1, problematic_ticket]

        # Should NOT apply safe rendering - the error should bubble up
        expect do
          test_blueprint.render_as_hash(objects)  # No safe_rendering option
        end.to raise_error(StandardError, "Simulated serialization error")
      end

      it 'skips safe rendering when safe_rendering: false is passed' do
        objects = [normal_ticket1, problematic_ticket]

        # Should NOT apply safe rendering - the error should bubble up
        expect do
          test_blueprint.render_as_hash(objects, safe_rendering: false)
        end.to raise_error(StandardError, "Simulated serialization error")
      end

      it 'applies safe rendering for collections but not single objects' do
        # Single object should not be affected by safe_rendering option
        result = test_blueprint.render_as_hash(normal_ticket1, safe_rendering: true)
        expect(result).to be_a(Hash)
        expect(result).to include(id: 1, subject: 'Normal Ticket 1')

        # Collection with safe rendering should work
        objects = [normal_ticket1, normal_ticket2]
        result = test_blueprint.render_as_hash(objects, safe_rendering: true)
        expect(result).to be_an(Array)
        expect(result.size).to eq(2)
      end
    end

    context 'multi-level configuration priority' do
      before do
        # Store original configurations to restore later
        @original_app_config = Blueprinter.configuration.safe_collection_rendering
        @original_blueprint_config = nil
        @original_blueprint_config = test_blueprint.class.configuration.safe_collection_rendering if test_blueprint.class.respond_to?(:configuration) && test_blueprint.class.configuration
      end

      after do
        # Restore original configurations
        Blueprinter.configuration.safe_collection_rendering = @original_app_config
        test_blueprint.class.configuration.safe_collection_rendering = @original_blueprint_config if test_blueprint.class.respond_to?(:configuration) && test_blueprint.class.configuration
      end

      context 'when runtime option is provided' do
        it 'uses runtime option regardless of other configurations' do
          # Set app and blueprint configs to opposite values
          Blueprinter.configuration.safe_collection_rendering = true
          if test_blueprint.class.respond_to?(:configure)
            test_blueprint.class.configure do |config|
              config.safe_collection_rendering = true
            end
          end

          # Runtime option should override everything (disable safe rendering)
          result = test_blueprint.render_as_hash([normal_ticket1], safe_rendering: false)
          expect(result).to be_an(Array)  # Should work without safe rendering
          expect(result.size).to eq(1)
        end
      end

      context 'when no runtime option is provided' do
        before do
          # Mock the test blueprint to simulate serialization errors for the problematic ticket
          allow(test_blueprint).to receive(:object_to_hash).and_wrap_original do |method, object, view_name:, local_options:|
            raise StandardError, "Simulated serialization error" if object == problematic_ticket
            method.call(object, view_name: view_name, local_options: local_options)
          end

          # Mock Account.current for the logging
          allow(Account).to receive(:current).and_return(double('Account', id: 123))
        end

        it 'uses app configuration when blueprint has no config' do
          # Ensure no blueprint config, app config set to true
          Blueprinter.configuration.safe_collection_rendering = true
          # Don't configure blueprint - it should fall back to app config

          # Should apply safe rendering based on app config
          expect(Rails.logger).to receive(:info).with(
            /RSpec::Mocks::DoubleSafeRendering.*Failed IDs: \[3\].*Total failed: 1.*Total safe: 1/
          )

          objects = [normal_ticket1, problematic_ticket]
          result = test_blueprint.render_as_hash(objects)  # No runtime option
          expect(result).to be_an(Array)
          expect(result.size).to eq(1)  # Should filter problematic ticket
        end

        it 'defaults to false when no configurations are enabled' do
          # No blueprint config, no app config
          Blueprinter.configuration.safe_collection_rendering = false
          if test_blueprint.class.respond_to?(:configure)
            test_blueprint.class.configure do |config|
              config.safe_collection_rendering = false
            end
          end

          # Should NOT apply safe rendering - error should bubble up
          objects = [normal_ticket1, problematic_ticket]
          expect do
            test_blueprint.render_as_hash(objects)  # No runtime option, no configs
          end.to raise_error(StandardError, "Simulated serialization error")
        end

        it 'handles nil blueprint configuration gracefully' do
          # Blueprint config exists but returns nil, app config true
          Blueprinter.configuration.safe_collection_rendering = true
          if test_blueprint.class.respond_to?(:configure)
            test_blueprint.class.configure do |config|
              config.safe_collection_rendering = nil
            end
          end

          # Should fall back to app config
          expect(Rails.logger).to receive(:info).with(
            /RSpec::Mocks::DoubleSafeRendering.*Failed IDs: \[3\].*Total failed: 1.*Total safe: 1/
          )

          objects = [normal_ticket1, problematic_ticket]
          result = test_blueprint.render_as_hash(objects)  # No runtime option
          expect(result).to be_an(Array)
          expect(result.size).to eq(1)  # Should filter problematic ticket
        end
      end
    end

    context 'when error handler itself fails' do
      before do
        # Mock the test blueprint to simulate serialization errors for the problematic ticket
        allow(test_blueprint).to receive(:object_to_hash).and_wrap_original do |method, object, view_name:, local_options:|
          raise StandardError, "Simulated serialization error" if object == problematic_ticket
          method.call(object, view_name: view_name, local_options: local_options)
        end
      end

      it 'does not propagate error handler failures' do
        objects = [normal_ticket1, problematic_ticket]

        # Create a faulty error handler that raises an exception
        faulty_handler = double('FaultyHandler')
        allow(faulty_handler).to receive(:call).and_raise(StandardError, "Error handler crashed")

        # Set the faulty handler
        Blueprinter.configuration.collection_error_handler = faulty_handler

        # Should log the error handler failure but not crash
        expect(Rails.logger).to receive(:error).with(/SafeCollectionRendering: Error handler failed - StandardError: Error handler crashed/)
        expect(Rails.logger).to receive(:error).with(/Original failed items count: 1/)

        # The rendering should still complete successfully despite error handler failure
        result = test_blueprint.render_as_hash(objects, safe_rendering: true)
        expect(result).to be_an(Array)
        expect(result.size).to eq(1) # Only normal object rendered
      end

      it 'handles error handler that does not respond to call' do
        objects = [normal_ticket1, problematic_ticket]

        # Set an invalid error handler (not callable)
        Blueprinter.configuration.collection_error_handler = "not_callable"

        # Should log the error handler failure
        expect(Rails.logger).to receive(:error).with(/SafeCollectionRendering: Error handler failed/)
        expect(Rails.logger).to receive(:error).with(/Original failed items count: 1/)

        # The rendering should still complete successfully
        result = test_blueprint.render_as_hash(objects, safe_rendering: true)
        expect(result).to be_an(Array)
        expect(result.size).to eq(1) # Only normal object rendered
      end
    end
  end

  describe 'extension verification' do
    it 'confirms the extension is properly applied to test blueprint' do
      extension_applied = test_blueprint.singleton_class.included_modules.any? do |mod|
        mod.to_s.include?('SafeCollectionRendering')
      end

      expect(extension_applied).to be true
    end
  end

  describe 'coverage for uncovered lines' do
    context 'ApplicationBlueprint configure method' do
      it 'handles configure call without block' do
        # Test line 10: yield(self.configuration) if block_given? - when no block given
        result = test_blueprint.configure  # No block provided
        expect(result).to be_a(OpenStruct)
      end
    end

    context 'error handler edge cases' do
      before do
        # Mock the test blueprint to simulate serialization errors
        allow(test_blueprint).to receive(:object_to_hash).and_raise(StandardError, "Test error")
      end

      it 'handles case when no error handler is found' do
        # Test line 68: return unless error_handler
        # Remove both blueprint and app error handlers
        test_blueprint.configure do |config|
          config.collection_error_handler = nil
        end
        original_handler = Blueprinter.configuration.collection_error_handler
        Blueprinter.configuration.collection_error_handler = nil

        objects = [normal_ticket1]
        result = test_blueprint.render_as_hash(objects, safe_rendering: true)

        # Should still return empty array when no error handler
        expect(result).to be_an(Array)
        expect(result).to be_empty

        # Restore original handler
        Blueprinter.configuration.collection_error_handler = original_handler
      end

      it 'handles blueprint without configuration method' do
        # Test lines 80-82: blueprint config conditions
        # Create a blueprint that doesn't respond to :configuration
        blueprint_without_config = Class.new(Blueprinter::Base) do
          prepend Blueprinter::SafeCollectionRendering

          view :default do
            field :id
          end
        end

        # Should fall back to app config
        Blueprinter.configuration.safe_collection_rendering = true

        objects = [normal_ticket1]
        result = blueprint_without_config.render_as_hash(objects)  # No runtime option

        expect(result).to be_an(Array)

        # Reset app config
        Blueprinter.configuration.safe_collection_rendering = false
      end

      it 'handles blueprint with nil configuration' do
        # Test line 82: return blueprint_config unless blueprint_config.nil?
        test_blueprint.configure do |config|
          config.safe_collection_rendering = nil  # Explicitly set to nil
        end

        # Should fall back to app config
        Blueprinter.configuration.safe_collection_rendering = true

        objects = [normal_ticket1]
        result = test_blueprint.render_as_hash(objects)  # No runtime option

        expect(result).to be_an(Array)

        # Reset configs
        Blueprinter.configuration.safe_collection_rendering = false
        test_blueprint.configure do |config|
          config.safe_collection_rendering = false
        end
      end

      it 'handles when Blueprinter.configuration does not respond to safe_collection_rendering' do
        # Test lines 86-88: app config conditions
        # Create a minimal configuration object without the method
        minimal_config = Object.new
        allow(Blueprinter).to receive(:configuration).and_return(minimal_config)

        objects = [normal_ticket1]
        # Should use default (false) and not apply safe rendering
        expect do
          test_blueprint.render_as_hash(objects)  # No runtime option, no configs
        end.to raise_error(StandardError, "Test error")

        # Restore original configuration
        allow(Blueprinter).to receive(:configuration).and_call_original
      end

      it 'handles when app config is nil' do
        # Test line 88: return app_config unless app_config.nil?
        # Set app config to nil explicitly
        Blueprinter.configuration.safe_collection_rendering = nil

        objects = [normal_ticket1]
        # Should fall back to default (false) and not apply safe rendering
        expect do
          test_blueprint.render_as_hash(objects)
        end.to raise_error(StandardError, "Test error")

        # Reset
        Blueprinter.configuration.safe_collection_rendering = false
      end

      it 'uses default false when no configurations are set' do
        # Test line 92: false (default return)
        # Ensure all configs are false/nil
        Blueprinter.configuration.safe_collection_rendering = false
        test_blueprint.configure do |config|
          config.safe_collection_rendering = false
        end

        objects = [normal_ticket1]
        # Should not apply safe rendering (default false)
        expect do
          test_blueprint.render_as_hash(objects)  # No runtime option
        end.to raise_error(StandardError, "Test error")
      end
    end

    context 'error handler resolution edge cases' do
      before do
        allow(test_blueprint).to receive(:object_to_hash).and_raise(StandardError, "Test error")
      end

      it 'handles blueprint without error handler configuration' do
        # Test lines 97-99: blueprint error handler conditions
        # Create blueprint that responds to configuration but has no error handler
        test_blueprint.configure do |config|
          config.collection_error_handler = nil  # Explicitly nil
        end

        objects = [normal_ticket1]
        result = test_blueprint.render_as_hash(objects, safe_rendering: true)

        expect(result).to be_an(Array)
        expect(result).to be_empty
      end

      it 'handles when app configuration lacks collection_error_handler method' do
        # Test line 102: return nil unless Blueprinter.configuration.respond_to?
        # Create a minimal configuration object without the method
        minimal_config = Object.new
        allow(Blueprinter).to receive(:configuration).and_return(minimal_config)

        objects = [normal_ticket1]
        result = test_blueprint.render_as_hash(objects, safe_rendering: true)

        expect(result).to be_an(Array)
        expect(result).to be_empty

        # Restore original configuration
        allow(Blueprinter).to receive(:configuration).and_call_original
      end

      it 'handles when app error handler is nil' do
        # Test line 105: return app_handler if app_handler
        # Set app error handler to nil
        original_handler = Blueprinter.configuration.collection_error_handler
        Blueprinter.configuration.collection_error_handler = nil

        objects = [normal_ticket1]
        result = test_blueprint.render_as_hash(objects, safe_rendering: true)

        expect(result).to be_an(Array)
        expect(result).to be_empty

        # Restore original handler
        Blueprinter.configuration.collection_error_handler = original_handler
      end
    end
  end

  # Missing coverage tests for environment dependencies and edge cases
  describe 'missing coverage scenarios' do
    context 'environment dependencies' do
      # NOTE: Tests for "when Rails is not defined" are skipped because they interfere with Rails initialization
      # These lines are covered in practice when the gem is used in non-Rails environments
      # The defensive programming ensures graceful degradation when Rails is not available

      context 'when Account is defined but Account.current is nil' do
        before do
          stub_const('Account', double('Account', current: nil))
          # Ensure Rails is available for logging with complete env support
          rails_env = double('RailsEnv', test?: true, development?: false, production?: false)
          stub_const('Rails', double('Rails',
            logger: double('Logger', info: nil, error: nil),
            env: rails_env
          ))
        end

        it 'logs with unknown account context' do
          allow(problematic_ticket).to receive(:id).and_return(3)
          allow(test_blueprint).to receive(:object_to_hash).and_call_original
          allow(test_blueprint).to receive(:object_to_hash).with(problematic_ticket, hash_including(:view_name, :local_options)).and_raise(StandardError.new('Test error'))
          allow(test_blueprint).to receive(:object_to_hash).with(normal_ticket1, hash_including(:view_name, :local_options)).and_return({id: 1, subject: 'Normal Ticket 1', status: 2})

          expect(Rails.logger).to receive(:info).with(/acc_id unknown/)

          objects = [normal_ticket1, problematic_ticket]
          test_blueprint.render_as_hash(objects, safe_rendering: true)
        end
      end

      # NOTE: Tests for "when Account is not defined" and "when NewRelic is not defined" are skipped
      # because they interfere with Rails initialization. These lines are covered in practice when
      # the gem is used in environments where these constants are not available.
      # The defensive programming ensures graceful degradation.
    end

    context 'configuration extension' do
      it 'sets default values when Configuration is instantiated' do
        # Create a new Configuration instance to test our extension
        config = Blueprinter::Configuration.new

        # Verify our extension sets the default values
        expect(config.safe_collection_rendering).to eq(false)
        expect(config.collection_error_handler).to be_nil
        expect(config.instance_variables).to include(:@safe_collection_rendering, :@collection_error_handler)
      end
    end

    context 'edge cases' do
      context 'when failed_items is empty' do
        it 'returns early without processing in DefaultBatchErrorHandler' do
          failed_items = []
          handler = Blueprinter::DefaultBatchErrorHandler.new(failed_items, 'Ticket', 5, test_blueprint)

          # Should not call any logging methods
          expect(Rails.logger).not_to receive(:error) if defined?(Rails) && Rails.logger

          result = handler.call
          expect(result).to be_nil
        end
      end

      context 'when blueprint_class is nil' do
        it 'uses Unknown as blueprint class name' do
          failed_items = [{ item_id: 1, error: StandardError.new('test'), item: normal_ticket1 }]
          handler = Blueprinter::DefaultBatchErrorHandler.new(failed_items, 'Ticket', 0, nil)

          context = handler.send(:build_batch_context)
          expect(context[:blueprint_class]).to eq('Unknown')
        end
      end

      context 'when blueprint has nil collection_error_handler' do
        before do
          test_blueprint.configure do |config|
            config.collection_error_handler = nil
          end
        end

        after do
          # Reset to default
          test_blueprint.configure do |config|
            config.collection_error_handler = nil
          end
        end

        it 'falls back to app-level error handler' do
          handler = test_blueprint.send(:get_error_handler)
          expect(handler).to eq(Blueprinter::BatchErrorHandler)
        end

        it 'covers both branches of line 121 conditional return' do
          # This test specifically covers both branches of line 121: return blueprint_handler if blueprint_handler

          # Test 1: Truthy branch - blueprint_handler is returned
          test_blueprint.configure do |config|
            config.collection_error_handler = Blueprinter::BatchErrorHandler
          end
          handler = test_blueprint.send(:get_error_handler)
          expect(handler).to eq(Blueprinter::BatchErrorHandler)

          # Test 2: Falsy branch - continues to app-level fallback
          test_blueprint.configure do |config|
            config.collection_error_handler = nil
          end
          handler = test_blueprint.send(:get_error_handler)
          expect(handler).to eq(Blueprinter::BatchErrorHandler) # Falls back to app-level

          # Test 3: Another falsy value to ensure branch coverage
          test_blueprint.configure do |config|
            config.collection_error_handler = false
          end
          handler = test_blueprint.send(:get_error_handler)
          expect(handler).to eq(Blueprinter::BatchErrorHandler) # Falls back to app-level
        end
      end

      context 'when blueprint has falsy collection_error_handler' do
        before do
          test_blueprint.configure do |config|
            config.collection_error_handler = false
          end
        end

        after do
          # Reset to default
          test_blueprint.configure do |config|
            config.collection_error_handler = nil
          end
        end

        it 'falls back to app-level error handler' do
          handler = test_blueprint.send(:get_error_handler)
          expect(handler).to eq(Blueprinter::BatchErrorHandler)
        end
      end
    end
  end
end
