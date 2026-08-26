# frozen_string_literal: true
require 'spec_helper'

RSpec.describe AgentsBulkActionsValidation, type: :validation do
  let(:valid_params) do
    {
      ids: [1, 2, 3],
      work_schedule_id: 123,
      workload_configs: [
        {
          module_name: 'ticket',
          load_limit: 10
        }
      ]
    }
  end

  RSpec.shared_examples 'validation' do |action|
    context 'validations' do
      it 'is valid with all correct attributes' do
        response = described_class.new(valid_params)
        expect(response.valid?(action)).to be(true)
      end

      context 'ids validation' do
        it 'is invalid if ids is missing' do
          response = described_class.new(valid_params.except(:ids))
          expect(response.valid?(action)).to be(false)
          expect(response.errors).to be_of_kind(:ids, :missing_field)
        end

        it 'is invalid if ids is not an array' do
          response = described_class.new(valid_params.merge(ids: 'not_an_array'))
          expect(response.valid?(action)).to be(false)
          expect(response.errors).to be_of_kind(:ids, :datatype_mismatch)
        end

        it 'is invalid if ids contains non-integer values' do
          response = described_class.new(valid_params.merge(ids: [1, '2', 3.5]))
          expect(response.valid?(action)).to be(false)
          expect(response.errors).to be_of_kind(:ids, :datatype_mismatch)
        end

        it 'is invalid if ids contains non-positive integers' do
          response = described_class.new(valid_params.merge(ids: [1, 0, -1]))
          expect(response.valid?(action)).to be(false)
          expect(response.errors).to be_of_kind(:ids, :datatype_mismatch)
        end

        it 'is invalid if ids array exceeds bulk update limit' do
          too_many_ids = Array.new(AgentConstants::BULK_UPDATE_LIMIT + 1) { |i| i + 1 }
          response = described_class.new(valid_params.merge(ids: too_many_ids))
          expect(response.valid?(action)).to be(false)
          expect(response.errors).to be_of_kind(:ids, :array_too_long)
        end
      end

      context 'work_schedule_id validation' do
        it 'is valid when work_schedule_id is not provided' do
          response = described_class.new(valid_params.except(:work_schedule_id))
          expect(response.valid?(action)).to be(true)
        end

        it 'is valid when work_schedule_id is provided and is an integer' do
          response = described_class.new(valid_params)
          expect(response.valid?(action)).to be(true)
        end

        it 'is invalid when work_schedule_id is provided but not an integer' do
          response = described_class.new(valid_params.merge(work_schedule_id: 'not_an_integer'))
          response.instance_variable_set(:@work_schedule_id_set, true)
          expect(response.valid?(action)).to be(false)
          expect(response.errors).to be_of_kind(:work_schedule_id, :datatype_mismatch)
        end

        it 'is invalid when work_schedule_id is provided but is nil' do
          response = described_class.new(valid_params.merge(work_schedule_id: nil))
          response.instance_variable_set(:@work_schedule_id_set, true)
          expect(response.valid?(action)).to be(false)
          expect(response.errors).to be_of_kind(:work_schedule_id, :datatype_mismatch)
        end
      end

      context 'workload_configs validation' do
        it 'is valid when workload_configs is not provided' do
          response = described_class.new(valid_params.except(:workload_configs))
          expect(response.valid?(action)).to be(true)
        end

        it 'is valid when workload_configs is provided with correct structure' do
          response = described_class.new(valid_params)
          response.instance_variable_set(:@workload_configs_set, true)
          expect(response.valid?(action)).to be(true)
        end

        it 'is invalid when workload_configs is not an array' do
          response = described_class.new(valid_params.merge(workload_configs: 'not_an_array'))
          response.instance_variable_set(:@workload_configs_set, true)
          expect(response.valid?(action)).to be(false)
          expect(response.errors).to be_of_kind(:workload_configs, :datatype_mismatch)
        end

        it 'is invalid when workload_configs contains non-hash elements' do
          response = described_class.new(valid_params.merge(workload_configs: ['not_a_hash', { module_name: 'ticket', load_limit: 10 }]))
          response.instance_variable_set(:@workload_configs_set, true)
          expect(response.valid?(action)).to be(false)
          expect(response.errors).to be_of_kind(:workload_configs, :datatype_mismatch)
        end

        context 'module_name validation' do
          it 'is invalid when module_name is missing' do
            invalid_config = valid_params.merge(workload_configs: [{ load_limit: 10 }])
            response = described_class.new(invalid_config)
            response.instance_variable_set(:@workload_configs_set, true)
            expect(response.valid?(action)).to be(false)
            expect(response.errors).to be_of_kind(:workload_configs, :datatype_mismatch)
          end

          it 'is invalid when module_name is not a string' do
            invalid_config = valid_params.merge(workload_configs: [{ module_name: 123, load_limit: 10 }])
            response = described_class.new(invalid_config)
            response.instance_variable_set(:@workload_configs_set, true)
            expect(response.valid?(action)).to be(false)
            expect(response.errors).to be_of_kind(:workload_configs, :datatype_mismatch)
          end

          it 'is invalid when module_name is nil' do
            invalid_config = valid_params.merge(workload_configs: [{ module_name: nil, load_limit: 10 }])
            response = described_class.new(invalid_config)
            response.instance_variable_set(:@workload_configs_set, true)
            expect(response.valid?(action)).to be(false)
            expect(response.errors).to be_of_kind(:workload_configs, :datatype_mismatch)
          end

          it 'is invalid when module_name is not in supported types' do
            invalid_config = valid_params.merge(workload_configs: [{ module_name: 'unsupported_module', load_limit: 10 }])
            response = described_class.new(invalid_config)
            response.instance_variable_set(:@workload_configs_set, true)
            expect(response.valid?(action)).to be(false)
          end
        end

        context 'load_limit validation' do
          it 'is invalid when load_limit is missing' do
            invalid_config = valid_params.merge(workload_configs: [{ module_name: 'ticket' }])
            response = described_class.new(invalid_config)
            response.instance_variable_set(:@workload_configs_set, true)
            expect(response.valid?(action)).to be(false)
            expect(response.errors).to be_of_kind(:workload_configs, :datatype_mismatch)
          end

          it 'is invalid when load_limit is not an integer' do
            invalid_config = valid_params.merge(workload_configs: [{ module_name: 'ticket', load_limit: 'not_an_integer' }])
            response = described_class.new(invalid_config)
            response.instance_variable_set(:@workload_configs_set, true)
            expect(response.valid?(action)).to be(false)
            expect(response.errors).to be_of_kind(:workload_configs, :datatype_mismatch)
          end

          it 'is invalid when load_limit is nil' do
            invalid_config = valid_params.merge(workload_configs: [{ module_name: nil, load_limit: 10 }])
            response = described_class.new(invalid_config)
            response.instance_variable_set(:@workload_configs_set, true)
            expect(response.valid?(action)).to be(false)
            expect(response.errors).to be_of_kind(:workload_configs, :datatype_mismatch)
          end

          it 'is invalid when load_limit is not positive' do
            invalid_config = valid_params.merge(workload_configs: [{ module_name: 'ticket', load_limit: 0 }])
            response = described_class.new(invalid_config)
            response.instance_variable_set(:@workload_configs_set, true)
            expect(response.valid?(action)).to be(false)
          end

          it 'is invalid when load_limit exceeds maximum value' do
            invalid_config = valid_params.merge(workload_configs: [{ module_name: 'ticket', load_limit: AgentConstants::LOAD_LIMIT_MAX_VALUE + 1 }])
            response = described_class.new(invalid_config)
            response.instance_variable_set(:@workload_configs_set, true)
            expect(response.valid?(action)).to be(false)
          end
        end
      end
    end
  end

  it_behaves_like 'validation', :create
  it_behaves_like 'validation', :update

  context 'params nil case' do
    it 'should raise error if the params are nil' do
      expect { described_class.new(nil) }.to raise_error(NoMethodError)
    end
  end
end
