# frozen_string_literal: true
require 'spec_helper'

RSpec.describe IntelligentAssignment::PolicyValidation, type: :validation do
  let(:valid_params) do
    {
      module_type: IntelligentAssignment::Public::Constants::MODULE_TYPES.first,
      name: 'Valid Name',
      description: 'A description',
      data: { some_key: 'value' },
      active: true,
      assignment_config: {
        availability: true,
        load_score: 10,
        skill_score: 5
      },
      conditions: {
        any: [],
        all: []
      }
    }
  end

  RSpec.shared_examples 'validation' do |action|

      context 'validations' do
        it 'is valid with all correct attributes' do
          response = described_class.new(valid_params)
          expect(response.valid?(action)).to be(true)
        end

        it 'is invalid if module_type is not a string' do
          response = described_class.new(valid_params.merge(module_type: 123))
          expect(response.valid?(action)).to be(false)
          expect(response.errors).to be_of_kind(:module_type, :datatype_mismatch)
        end

        it 'is invalid if module_type is not in the allowed list' do
          response = described_class.new(valid_params.merge(module_type: 'invalid_type'))
          expect(response.valid?(action)).to be(false)
          expect(response.errors).to be_of_kind(:module_type, :not_included)
        end

        it 'is invalid if name is missing' do
          response = described_class.new(valid_params.except(:name))
          expect(response.valid?(action)).to be(false)
          expect(response.errors).to be_of_kind(:name, :missing_field)
        end

        it 'is invalid if name is too long' do
          response = described_class.new(valid_params.merge(name: 'a' * (ApiConstants::MAX_LENGTH_STRING + 1)))
          expect(response.valid?(action)).to be(false)
          expect(response.errors).to be_of_kind(:name, :too_long)
        end

        it 'is invalid if description is too long' do
          response = described_class.new(valid_params.merge(description: 'a' * (ApiConstants::MAX_LENGTH_TEXT + 1)))
          expect(response.valid?(action)).to be(false)
          expect(response.errors).to be_of_kind(:description, :too_long)
        end

        it 'is invalid if data is not a hash' do
          response = described_class.new(valid_params.merge(data: 'not_a_hash'))
          expect(response.valid?(action)).to be(false)
          expect(response.errors).to be_of_kind(:data, :datatype_mismatch)
        end

        it 'is invalid if assignment_config is missing keys' do
          response = described_class.new(valid_params.merge(assignment_config: {}))
          expect(response.valid?(action)).to be(false)
          expect(response.errors).to be_of_kind(:assignment_config, :too_long_too_short)
        end

        it 'is invalid if assignment_config values have wrong types' do
          config = {
            availability: 'yes',
            load_score: 'high',
            skill_score: nil
          }
          response = described_class.new(valid_params.merge(assignment_config: config))
          expect(response.valid?(action)).to be(false)
          expect(response.errors).to be_of_kind(:assignment_config, :datatype_mismatch)
        end

        it 'is invalid if conditions have wrong structure' do
          bad_conditions = []
          response = described_class.new(valid_params.merge(conditions: bad_conditions))
          expect(response.valid?(action)).to be(false)
        end

        it 'is invalid if conditions.any exceeds max conditions' do
          too_many_conditions = Array.new(IntelligentAssignment::Public::Constants::MAX_CONDITIONS + 1) { {} }
          response = described_class.new(valid_params.merge(conditions: { any: too_many_conditions, all: [] }))
          expect(response.valid?(action)).to be(false)
          expect(response.errors).to be_of_kind(:conditions, :too_long_too_short)
        end
      end
    end

  it_behaves_like 'validation', :create

  it_behaves_like 'validation', :update

  it 'should validate the presence of active if action is toggle' do
    response = described_class.new(valid_params.except(:active))
    expect(response).not_to be_valid(:toggle)
    expect(response.errors.full_messages.first).to include('Active This field cannot be empty')
  end

  context 'filter_component_source_data' do
    it 'should validate the presence of modules key' do
      response = described_class.new(valid_params)
      expect(response).not_to be_valid(:filter_component_source_data)
      expect(response.errors).to be_of_kind(:modules, :missing_field)
    end

    it 'should validate the datatype mismatch of the modules key' do
      response = described_class.new({modules: Faker::Name.name})
      expect(response).not_to be_valid(:filter_component_source_data)
      expect(response.errors).to be_of_kind(:modules, :datatype_mismatch)
    end

    it 'should validate the data inclusion inside the modules key' do
     response = described_class.new({modules: [Faker::Name.name, Faker::Name.name]})
     expect(response).not_to be_valid(:filter_component_source_data)
     expect(response.errors).to be_of_kind(:modules, :inclusion)
   end

    it 'should pass without error' do
      response = described_class.new({modules: %w[ticket requester]})
      expect(response.valid?(:filter_component_source_data)).to be(true)
    end
  end

  context 'params nil case' do
    it 'should not raise errror if the params are nil' do
      response = described_class.new(nil)
      expect { response.valid? }.not_to raise_error
    end
  end

end
