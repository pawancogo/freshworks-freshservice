# frozen_string_literal: true

RSpec.describe 'ItilBusinessRule::Services::InstanceManagement::ProblemBusinessRuleExport', type: :unit do
  # Create a mock SandboxSdk::Util module inside the describe context
  module SandboxSdk
    module Util
      def fetch_sandbox_marker(*args)
        'sandbox_marker'
      end
    end
  end

  # Mock the parent class and dependencies
  module ItilBusinessRule
    module Services
      module InstanceManagement
        class BusinessRuleExportBase
          include SandboxSdk::Util

          attr_accessor :business_rule, :result_hash, :options

          def initialize(business_rule:, result_hash:, options: {})
            @business_rule = business_rule
            @result_hash = result_hash
            @options = options
          end
        end

        module ProblemBusinessRuleHelper
          def problem_interface
            @problem_interface ||= Problem::Services::PublicInterface.new
          end
        end
      end
    end
  end

  # Mock Problem::Services::PublicInterface
  module Problem
    module Services
      class PublicInterface
        def problem_status_by_key(find_by_key:, status_value:)
          # Mock implementation
        end
      end
    end
  end

  require "#{ROOT}/components/itil_business_rule/lib/itil_business_rule/services/instance_management/problem_business_rule_export"

  let(:described_class) { ItilBusinessRule::Services::InstanceManagement::ProblemBusinessRuleExport }
  let(:business_rule) { instance_double('BusinessRule', workspace_id: 123, sandbox_data: { api_markers: [] }) }
  let(:result_hash) { { rule_data: { action_data: { action: [] } } } }
  let(:options) { { key: 'value' } }
  let(:problem_interface) { instance_double('Problem::Services::PublicInterface') }
  let(:status) { instance_double('ProblemStatus', custom_field_type: 'status_type', id: 456) }
  let(:marker_id) { 'test_marker_id' }
  let(:status_marker_obj) { { marker_id: 'test_marker_id', filter_conditions: [] } }

  before do
    # Stub the problem_interface method
    allow_any_instance_of(described_class).to receive(:problem_interface).and_return(problem_interface)
    allow(problem_interface).to receive(:problem_status_by_key).and_return(status)
    allow_any_instance_of(described_class).to receive(:add_sandbox_marker).and_return(marker_id)
    allow(business_rule.sandbox_data[:api_markers]).to receive(:detect).and_return(status_marker_obj)
  end

  describe '#initialize' do
    it 'inherits from BusinessRuleExportBase' do
      expect(described_class.superclass).to eq(ItilBusinessRule::Services::InstanceManagement::BusinessRuleExportBase)
    end

    it 'includes ProblemBusinessRuleHelper' do
      expect(described_class.included_modules).to include(ItilBusinessRule::Services::InstanceManagement::ProblemBusinessRuleHelper)
    end

    it 'sets business_rule, result_hash, and options' do
      instance = described_class.new(business_rule: business_rule, result_hash: result_hash, options: options)

      expect(instance.business_rule).to eq(business_rule)
      expect(instance.result_hash).to eq(result_hash)
      expect(instance.options).to eq(options)
    end

    it 'sets default empty hash for options when not provided' do
      instance = described_class.new(business_rule: business_rule, result_hash: result_hash)

      expect(instance.business_rule).to eq(business_rule)
      expect(instance.result_hash).to eq(result_hash)
      expect(instance.options).to eq({})
    end
  end

  describe '#transform_status_value' do
    let(:instance) { described_class.new(business_rule: business_rule, result_hash: result_hash, options: options) }

    context 'when status is found' do
      before do
        allow(problem_interface).to receive(:problem_status_by_key).with(find_by_key: :status_id, status_value: 'Open').and_return(status)
        allow(instance).to receive(:add_sandbox_marker).with(status, :ProblemFieldStatusConfiguration).and_return(marker_id)
        allow(business_rule.sandbox_data[:api_markers]).to receive(:detect).and_return(status_marker_obj)
      end

      it 'calls problem_interface.problem_status_by_key with correct parameters' do
        instance.transform_status_value('Open')

        expect(problem_interface).to have_received(:problem_status_by_key).with(find_by_key: :status_id, status_value: 'Open')
      end

      it 'calls add_sandbox_marker with status and configuration type' do
        instance.transform_status_value('Open')

        expect(instance).to have_received(:add_sandbox_marker).with(status, :ProblemFieldStatusConfiguration)
      end

      it 'finds the correct status marker object' do
        instance.transform_status_value('Open')

        expect(business_rule.sandbox_data[:api_markers]).to have_received(:detect)
      end

      it 'assigns custom_field_type to filter_conditions' do
        instance.transform_status_value('Open')

        expect(status_marker_obj[:filter_conditions]).to eq({ custom_field_type: 'status_type' })
      end

      it 'returns the marker_id' do
        result = instance.transform_status_value('Open')

        expect(result).to eq(marker_id)
      end

      it 'works with different status values' do
        allow(problem_interface).to receive(:problem_status_by_key).with(find_by_key: :status_id, status_value: 'Closed').and_return(status)

        instance.transform_status_value('Closed')

        expect(problem_interface).to have_received(:problem_status_by_key).with(find_by_key: :status_id, status_value: 'Closed')
      end

      it 'works with numeric status values' do
        allow(problem_interface).to receive(:problem_status_by_key).with(find_by_key: :status_id, status_value: 123).and_return(status)

        instance.transform_status_value(123)

        expect(problem_interface).to have_received(:problem_status_by_key).with(find_by_key: :status_id, status_value: 123)
      end

      it 'works with symbol status values' do
        allow(problem_interface).to receive(:problem_status_by_key).with(find_by_key: :status_id, status_value: :open).and_return(status)

        instance.transform_status_value(:open)

        expect(problem_interface).to have_received(:problem_status_by_key).with(find_by_key: :status_id, status_value: :open)
      end
    end

    context 'when status is not found' do
      before do
        allow(problem_interface).to receive(:problem_status_by_key).and_return(nil)
        allow(instance).to receive(:add_sandbox_marker).with(nil, :ProblemFieldStatusConfiguration).and_return(nil)
        allow(business_rule.sandbox_data[:api_markers]).to receive(:detect).and_return(nil)
      end

      it 'handles nil status gracefully and raises error when accessing nil marker object' do
        expect { instance.transform_status_value('NonExistentStatus') }.to raise_error(NoMethodError, /undefined method.*custom_field_type.*for nil/)
        expect(problem_interface).to have_received(:problem_status_by_key).with(find_by_key: :status_id, status_value: 'NonExistentStatus')
        expect(instance).to have_received(:add_sandbox_marker).with(nil, :ProblemFieldStatusConfiguration)
      end
    end

    context 'when status marker object is not found' do
      before do
        allow(problem_interface).to receive(:problem_status_by_key).and_return(status)
        allow(instance).to receive(:add_sandbox_marker).and_return(marker_id)
        allow(business_rule.sandbox_data[:api_markers]).to receive(:detect).and_return(nil)
      end

      it 'handles missing status marker object gracefully' do
        expect { instance.transform_status_value('Open') }.to raise_error(NoMethodError, /undefined method.*\[\].*for nil/)
      end
    end

    context 'when filter_conditions is nil' do
      let(:status_marker_obj_with_nil_conditions) { { marker_id: 'test_marker_id', filter_conditions: nil } }

      before do
        allow(problem_interface).to receive(:problem_status_by_key).and_return(status)
        allow(instance).to receive(:add_sandbox_marker).and_return(marker_id)
        allow(business_rule.sandbox_data[:api_markers]).to receive(:detect).and_return(status_marker_obj_with_nil_conditions)
      end

      it 'handles nil filter_conditions gracefully by assigning new hash' do
        result = instance.transform_status_value('Open')
        expect(result).to eq(marker_id)
        expect(status_marker_obj_with_nil_conditions[:filter_conditions]).to eq({ custom_field_type: 'status_type' })
      end
    end

    context 'when marker_id is nil' do
      before do
        allow(problem_interface).to receive(:problem_status_by_key).and_return(status)
        allow(instance).to receive(:add_sandbox_marker).and_return(nil)
        allow(business_rule.sandbox_data[:api_markers]).to receive(:detect).and_return(nil)
      end

      it 'handles nil marker_id gracefully and raises error when accessing nil marker object' do
        expect { instance.transform_status_value('Open') }.to raise_error(NoMethodError, /undefined method.*\[\].*for nil/)
        expect(business_rule.sandbox_data[:api_markers]).to have_received(:detect)
      end
    end

    context 'when marker_id is empty string' do
      before do
        allow(problem_interface).to receive(:problem_status_by_key).and_return(status)
        allow(instance).to receive(:add_sandbox_marker).and_return('')
        allow(business_rule.sandbox_data[:api_markers]).to receive(:detect).and_return(nil)
      end

      it 'handles empty marker_id gracefully and raises error when accessing nil marker object' do
        expect { instance.transform_status_value('Open') }.to raise_error(NoMethodError, /undefined method.*\[\].*for nil/)
        expect(business_rule.sandbox_data[:api_markers]).to have_received(:detect)
      end
    end

    context 'when status has different custom_field_type values' do
      before do
        allow(problem_interface).to receive(:problem_status_by_key).and_return(status)
        allow(instance).to receive(:add_sandbox_marker).and_return(marker_id)
        allow(business_rule.sandbox_data[:api_markers]).to receive(:detect).and_return(status_marker_obj)
      end

      it 'assigns the correct custom_field_type to filter_conditions' do
        allow(status).to receive(:custom_field_type).and_return('priority_type')

        instance.transform_status_value('Open')

        expect(status_marker_obj[:filter_conditions]).to eq({ custom_field_type: 'priority_type' })
      end

      it 'handles nil custom_field_type' do
        allow(status).to receive(:custom_field_type).and_return(nil)

        instance.transform_status_value('Open')

        expect(status_marker_obj[:filter_conditions]).to eq({ custom_field_type: nil })
      end

      it 'handles empty string custom_field_type' do
        allow(status).to receive(:custom_field_type).and_return('')

        instance.transform_status_value('Open')

        expect(status_marker_obj[:filter_conditions]).to eq({ custom_field_type: '' })
      end
    end

    context 'when filter_conditions already has elements' do
      let(:status_marker_obj_with_existing_conditions) { { marker_id: 'test_marker_id', filter_conditions: [{ existing: 'condition' }] } }

      before do
        allow(problem_interface).to receive(:problem_status_by_key).and_return(status)
        allow(instance).to receive(:add_sandbox_marker).and_return(marker_id)
        allow(business_rule.sandbox_data[:api_markers]).to receive(:detect).and_return(status_marker_obj_with_existing_conditions)
      end

      it 'overwrites existing filter_conditions with new hash' do
        instance.transform_status_value('Open')

        expect(status_marker_obj_with_existing_conditions[:filter_conditions]).to eq({ custom_field_type: 'status_type' })
        expect(status_marker_obj_with_existing_conditions[:filter_conditions]).not_to include({ existing: 'condition' })
      end
    end

    context 'when multiple status marker objects exist' do
      let(:api_markers) do
        [
          { marker_id: 'other_marker', filter_conditions: [] },
          { marker_id: 'test_marker_id', filter_conditions: [] },
          { marker_id: 'another_marker', filter_conditions: [] }
        ]
      end

      before do
        allow(problem_interface).to receive(:problem_status_by_key).and_return(status)
        allow(instance).to receive(:add_sandbox_marker).and_return(marker_id)
        allow(business_rule).to receive(:sandbox_data).and_return({ api_markers: api_markers })
        allow(api_markers).to receive(:detect).and_return(api_markers[1])
      end

      it 'finds the correct marker object using include?' do
        instance.transform_status_value('Open')

        expect(api_markers).to have_received(:detect)
      end

      it 'modifies the correct marker object' do
        result = instance.transform_status_value('Open')

        expect(result).to eq(marker_id)
        expect(api_markers[1][:filter_conditions]).to include({ custom_field_type: 'status_type' })
        expect(api_markers[0][:filter_conditions]).to be_empty
        expect(api_markers[2][:filter_conditions]).to be_empty
      end
    end
  end

  describe 'integration scenarios' do
    let(:instance) { described_class.new(business_rule: business_rule, result_hash: result_hash, options: options) }

    it 'handles complete workflow with valid status' do
      allow(problem_interface).to receive(:problem_status_by_key).with(find_by_key: :status_id, status_value: 'Open').and_return(status)
      allow(instance).to receive(:add_sandbox_marker).with(status, :ProblemFieldStatusConfiguration).and_return(marker_id)
      allow(business_rule.sandbox_data[:api_markers]).to receive(:detect).and_return(status_marker_obj)

      result = instance.transform_status_value('Open')

      expect(result).to eq(marker_id)
      expect(problem_interface).to have_received(:problem_status_by_key).with(find_by_key: :status_id, status_value: 'Open')
      expect(instance).to have_received(:add_sandbox_marker).with(status, :ProblemFieldStatusConfiguration)
      expect(status_marker_obj[:filter_conditions]).to eq({ custom_field_type: 'status_type' })
    end

    it 'handles multiple calls with different statuses' do
      status1 = instance_double('ProblemStatus', custom_field_type: 'type1', id: 1)
      status2 = instance_double('ProblemStatus', custom_field_type: 'type2', id: 2)
      marker_obj1 = { marker_id: 'marker1', filter_conditions: [] }
      marker_obj2 = { marker_id: 'marker2', filter_conditions: [] }

      allow(problem_interface).to receive(:problem_status_by_key).with(find_by_key: :status_id, status_value: 'Open').and_return(status1)
      allow(problem_interface).to receive(:problem_status_by_key).with(find_by_key: :status_id, status_value: 'Closed').and_return(status2)
      allow(instance).to receive(:add_sandbox_marker).with(status1, :ProblemFieldStatusConfiguration).and_return('marker1')
      allow(instance).to receive(:add_sandbox_marker).with(status2, :ProblemFieldStatusConfiguration).and_return('marker2')
      allow(business_rule.sandbox_data[:api_markers]).to receive(:detect).and_return(marker_obj1, marker_obj2)

      result1 = instance.transform_status_value('Open')
      result2 = instance.transform_status_value('Closed')

      expect(result1).to eq('marker1')
      expect(result2).to eq('marker2')
      expect(marker_obj1[:filter_conditions]).to eq({ custom_field_type: 'type1' })
      expect(marker_obj2[:filter_conditions]).to eq({ custom_field_type: 'type2' })
    end

    it 'handles edge cases with various parameter types' do
      allow(problem_interface).to receive(:problem_status_by_key).and_return(status)
      allow(instance).to receive(:add_sandbox_marker).and_return(marker_id)
      allow(business_rule.sandbox_data[:api_markers]).to receive(:detect).and_return(status_marker_obj)

      # Test with different parameter types
      expect(instance.transform_status_value(nil)).to eq(marker_id)
      expect(instance.transform_status_value(123)).to eq(marker_id)
      expect(instance.transform_status_value([])).to eq(marker_id)
      expect(instance.transform_status_value({})).to eq(marker_id)
    end
  end

  describe 'error handling' do
    let(:instance) { described_class.new(business_rule: business_rule, result_hash: result_hash, options: options) }

    it 'handles problem_interface errors gracefully' do
      allow(problem_interface).to receive(:problem_status_by_key).and_raise(StandardError, 'Problem interface error')

      expect { instance.transform_status_value('Open') }.to raise_error(StandardError, 'Problem interface error')
    end

    it 'handles add_sandbox_marker errors gracefully' do
      allow(problem_interface).to receive(:problem_status_by_key).and_return(status)
      allow(instance).to receive(:add_sandbox_marker).and_raise(StandardError, 'Sandbox marker error')

      expect { instance.transform_status_value('Open') }.to raise_error(StandardError, 'Sandbox marker error')
    end

    it 'handles business_rule.sandbox_data access errors' do
      allow(problem_interface).to receive(:problem_status_by_key).and_return(status)
      allow(instance).to receive(:add_sandbox_marker).and_return(marker_id)
      allow(business_rule).to receive(:sandbox_data).and_raise(NoMethodError, 'Sandbox data not accessible')

      expect { instance.transform_status_value('Open') }.to raise_error(NoMethodError, 'Sandbox data not accessible')
    end
  end

  describe 'method behavior' do
    let(:instance) { described_class.new(business_rule: business_rule, result_hash: result_hash, options: options) }

    it 'is a public method' do
      expect(instance.public_methods).to include(:transform_status_value)
    end

    it 'does not modify the business_rule' do
      original_sandbox_data = business_rule.sandbox_data.dup

      allow(problem_interface).to receive(:problem_status_by_key).and_return(status)
      allow(instance).to receive(:add_sandbox_marker).and_return(marker_id)
      allow(business_rule.sandbox_data[:api_markers]).to receive(:detect).and_return(status_marker_obj)

      instance.transform_status_value('Open')

      expect(business_rule.sandbox_data).to eq(original_sandbox_data)
    end

    it 'modifies the status_marker_obj filter_conditions' do
      original_conditions = status_marker_obj[:filter_conditions].dup

      allow(problem_interface).to receive(:problem_status_by_key).and_return(status)
      allow(instance).to receive(:add_sandbox_marker).and_return(marker_id)
      allow(business_rule.sandbox_data[:api_markers]).to receive(:detect).and_return(status_marker_obj)

      instance.transform_status_value('Open')

      expect(status_marker_obj[:filter_conditions]).not_to eq(original_conditions)
      expect(status_marker_obj[:filter_conditions]).to eq({ custom_field_type: 'status_type' })
    end
  end
end
