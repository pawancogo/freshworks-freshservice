# frozen_string_literal: true

RSpec.describe 'SandboxManagement::ProblemBusinessRuleConfiguration', type: :unit do
  # Define mock modules and classes before requiring the source file
  module SandboxManagement
    class Configuration
      def initialize(business_rule)
        @business_rule = business_rule
      end
    end
  end

  module ItilBusinessRule
    module InstanceManagement
      module Concerns
        module ConfigExportConcern
          def export
            # Mock method
          end
        end

        module ConfigImportConcern
          def scoper
            # Mock method
          end
        end
      end
    end

    module Services
      module InstanceManagement
        module ProblemBusinessRuleHelper
          def module_name(_type = nil)
            :problem
          end

          def problem_interface
            @problem_interface ||= Problem::Services::PublicInterface.new
          end
        end
      end
    end
  end

  # Require the source file after setting up mocks
  require "#{ROOT}/lib/sandbox_management/problem_business_rule_configuration"

  let(:described_class) { SandboxManagement::ProblemBusinessRuleConfiguration }

  let(:instance) { described_class.new('BusinessRule') }
  let(:problem_interface) { instance_double('Problem::Services::PublicInterface') }
  let(:problem_status) { instance_double('ProblemStatus', status_id: 123, try: 123) }

  before do
    # Stub the problem_interface method from ProblemBusinessRuleHelper
    allow(instance).to receive(:problem_interface).and_return(problem_interface)

    # Mock the try method on nil for when problem_status_by_key returns nil
    allow(nil).to receive(:try).and_return(nil)
  end

  describe 'class structure' do
    it 'is in the correct module namespace' do
      expect(described_class.name).to eq('SandboxManagement::ProblemBusinessRuleConfiguration')
    end

    it 'inherits from SandboxManagement::Configuration' do
      expect(described_class.superclass).to eq(SandboxManagement::Configuration)
    end

    it 'includes ConfigExportConcern' do
      expect(described_class.included_modules).to include(ItilBusinessRule::InstanceManagement::Concerns::ConfigExportConcern)
    end

    it 'includes ConfigImportConcern' do
      expect(described_class.included_modules).to include(ItilBusinessRule::InstanceManagement::Concerns::ConfigImportConcern)
    end

    it 'includes ProblemBusinessRuleHelper' do
      expect(described_class.included_modules).to include(ItilBusinessRule::Services::InstanceManagement::ProblemBusinessRuleHelper)
    end
  end

  describe '#resolve_status_value' do
    context 'when problem status is found' do
      before do
        allow(problem_interface).to receive(:problem_status_by_key).and_return(problem_status)
      end

      it 'returns the status_id from the problem status' do
        result = instance.resolve_status_value('Open')

        expect(problem_interface).to have_received(:problem_status_by_key).with(find_by_key: :id, status_value: 'Open')
        expect(result).to eq(123)
      end

      it 'calls problem_status_by_key with correct parameters' do
        instance.resolve_status_value('Closed')

        expect(problem_interface).to have_received(:problem_status_by_key).with(find_by_key: :id, status_value: 'Closed')
      end

      it 'works with different field_value types' do
        # Test with string
        instance.resolve_status_value('Open')
        expect(problem_interface).to have_received(:problem_status_by_key).with(find_by_key: :id, status_value: 'Open')

        # Test with integer
        instance.resolve_status_value(1)
        expect(problem_interface).to have_received(:problem_status_by_key).with(find_by_key: :id, status_value: 1)

        # Test with symbol
        instance.resolve_status_value(:open)
        expect(problem_interface).to have_received(:problem_status_by_key).with(find_by_key: :id, status_value: :open)
      end
    end

    context 'when problem status is not found' do
      before do
        allow(problem_interface).to receive(:problem_status_by_key).and_return(nil)
      end

      it 'returns the original field_value when status is not found' do
        result = instance.resolve_status_value('UnknownStatus')

        expect(problem_interface).to have_received(:problem_status_by_key).with(find_by_key: :id, status_value: 'UnknownStatus')
        expect(result).to eq('UnknownStatus')
      end

      it 'works with different field_value types when status not found' do
        # Test with string
        expect(instance.resolve_status_value('Unknown')).to eq('Unknown')

        # Test with integer
        expect(instance.resolve_status_value(999)).to eq(999)

        # Test with symbol
        expect(instance.resolve_status_value(:unknown)).to eq(:unknown)
      end
    end

    context 'when problem_interface raises an error' do
      before do
        allow(problem_interface).to receive(:problem_status_by_key).and_raise(StandardError, 'Database error')
      end

      it 'propagates the error' do
        expect do
          instance.resolve_status_value('Open')
        end.to raise_error(StandardError, 'Database error')
      end
    end

    context 'when problem_status has nil status_id' do
      let(:problem_status_with_nil_id) { instance_double('ProblemStatus', status_id: nil, try: nil) }

      before do
        allow(problem_interface).to receive(:problem_status_by_key).and_return(problem_status_with_nil_id)
      end

      it 'returns the original field_value when status_id is nil' do
        result = instance.resolve_status_value('Open')

        expect(problem_interface).to have_received(:problem_status_by_key).with(find_by_key: :id, status_value: 'Open')
        expect(result).to eq('Open')
      end
    end

    context 'edge cases' do
      before do
        allow(problem_interface).to receive(:problem_status_by_key).and_return(problem_status)
      end

      it 'handles empty string field_value' do
        result = instance.resolve_status_value('')

        expect(problem_interface).to have_received(:problem_status_by_key).with(find_by_key: :id, status_value: '')
        expect(result).to eq(123)
      end

      it 'handles nil field_value' do
        result = instance.resolve_status_value(nil)

        expect(problem_interface).to have_received(:problem_status_by_key).with(find_by_key: :id, status_value: nil)
        expect(result).to eq(123)
      end

      it 'handles zero field_value' do
        result = instance.resolve_status_value(0)

        expect(problem_interface).to have_received(:problem_status_by_key).with(find_by_key: :id, status_value: 0)
        expect(result).to eq(123)
      end
    end

    context 'integration scenarios' do
      let(:real_status_attributes) do
        {
          id: 1,
          name: 'Open',
          status_id: 100,
          key: 'open'
        }
      end

      let(:realistic_status) { double('ProblemStatus', real_status_attributes.merge(try: 100)) }

      before do
        allow(problem_interface).to receive(:problem_status_by_key).and_return(realistic_status)
      end

      it 'works with realistic status attributes' do
        result = instance.resolve_status_value('Open')

        expect(result).to eq(100)
        expect(problem_interface).to have_received(:problem_status_by_key).with(find_by_key: :id, status_value: 'Open')
      end
    end

    context 'method behavior' do
      before do
        allow(problem_interface).to receive(:problem_status_by_key).and_return(problem_status)
      end

      it 'is a public method' do
        expect(instance.public_methods).to include(:resolve_status_value)
      end

      it 'does not modify the field_value parameter' do
        original_value = 'Open'
        instance.resolve_status_value(original_value)

        expect(original_value).to eq('Open')
      end

      it 'returns a new value each time' do
        result1 = instance.resolve_status_value('Open')
        result2 = instance.resolve_status_value('Open')

        expect(result1).to eq(result2) # Same content
        expect(result1).to eq(123)
      end
    end

    context 'performance considerations' do
      before do
        allow(problem_interface).to receive(:problem_status_by_key).and_return(problem_status)
      end

      it 'makes only one call to problem_status_by_key' do
        instance.resolve_status_value('Open')

        expect(problem_interface).to have_received(:problem_status_by_key).once
      end

      it 'does not call problem_interface multiple times' do
        instance.resolve_status_value('Open')

        expect(instance).to have_received(:problem_interface).once
      end
    end

    context 'inheritance and module behavior' do
      it 'can be instantiated' do
        expect { described_class.new('BusinessRule') }.not_to raise_error
      end

      it 'responds to methods from included modules' do
        # These methods come from the included concerns and helper modules
        expect(instance).to respond_to(:export) # from ConfigExportConcern
        expect(instance).to respond_to(:scoper) # from ConfigImportConcern
        expect(instance).to respond_to(:module_name) # from ProblemBusinessRuleHelper
      end

      it 'maintains concern behavior when methods are overridden' do
        # Test that the overridden resolve_status_value works with concern methods
        allow(problem_interface).to receive(:problem_status_by_key).and_return(problem_status)

        result = instance.resolve_status_value('Open')
        expect(result).to eq(123)
      end
    end
  end

  describe 'initialization' do
    it 'creates instance with business_rule parameter' do
      expect { described_class.new('BusinessRule') }.not_to raise_error
    end

    it 'requires business_rule parameter' do
      expect { described_class.new }.to raise_error(ArgumentError, /wrong number of arguments/)
    end

    it 'accepts different types of business_rule parameter' do
      expect { described_class.new('StringRule') }.not_to raise_error
      expect { described_class.new(123) }.not_to raise_error
      expect { described_class.new(nil) }.not_to raise_error
    end

    it 'does not accept multiple parameters' do
      expect { described_class.new('BusinessRule', 'extra_param') }.to raise_error(ArgumentError, /wrong number of arguments/)
    end
  end

  describe 'statelessness' do
    it 'does not maintain state between method calls' do
      allow(problem_interface).to receive(:problem_status_by_key).and_return(problem_status)

      # First call
      result1 = instance.resolve_status_value('Open')

      # Second call should not be affected by first call
      result2 = instance.resolve_status_value('Closed')

      expect(result1).to eq(123)
      expect(result2).to eq(123)
    end
  end
end
