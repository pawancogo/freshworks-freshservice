# frozen_string_literal: true
require "#{ROOT}/components/intelligent_assignment/app/services/intelligent_assignment/policies/base.rb"

RSpec.describe IntelligentAssignment::Policies::Base, type: :unit do

  let(:validator) { double('test_validator') }
  let(:delegator) { double('test delegator') }

  before do
    stub_const('RailsFullSanitizer', class_double('RailsFullSanitizer'))
  end

  RSpec.shared_examples 'base_cases' do |input_method, expected|
    context 'validator' do
      it 'should return success true if valid params' do
        allow(validator).to receive(:valid?).and_return(true)
        allow_any_instance_of(described_class).to receive(:action).and_return(:create)
        base_obj = described_class.new(validator: validator, delegator: delegator)
        expect(base_obj.send(:invalid_params?)).to be(false)
        expect(base_obj.send(input_method)).to be(expected)
      end

      it 'should return success false if invalid params' do
        allow(validator).to receive(:valid?).and_return(false)
        allow_any_instance_of(described_class).to receive(:action).and_return(:create)
        base_obj = described_class.new(validator: validator, delegator: delegator)
        expect(base_obj.send(:invalid_params?)).to be(true)
        expect(base_obj.send(input_method)).to be(!expected)
        expect(base_obj.response).to be(validator)
      end
    end

    context 'delegator' do
      it 'should return success true if valid db params' do
        allow(delegator).to receive(:valid?).and_return(true)
        allow_any_instance_of(described_class).to receive(:action).and_return(:create)
        base_obj = described_class.new(validator: validator, delegator: delegator)
        expect(base_obj.send(:invalid_db_data?)).to be(false)
        expect(base_obj.send(input_method)).to be(expected)
      end

      it 'should return false if invalid db params' do
        allow(delegator).to receive(:valid?).and_return(false)
        allow_any_instance_of(described_class).to receive(:action).and_return(:create)
        base_obj = described_class.new(validator: validator, delegator: delegator)
        expect(base_obj.send(:invalid_db_data?)).to be(true)
        expect(base_obj.send(input_method)).to be(!expected)
        expect(base_obj.response).to be(delegator)
      end
    end
  end
  describe '#success?' do
    it_behaves_like 'base_cases', 'success?', true

  end

  describe '#failure?' do
    it_behaves_like 'base_cases', 'failure?', false
  end

  describe '#before_validation' do
    context 'before_validation' do
      it 'should sanitize and strip name and description' do
        params_hash = {
          name: '  <script>alert("test")</script>Test Name  ',
          description: '  <b>Test</b> Description  '
        }
        allow_any_instance_of(described_class).to receive(:params).and_return(params_hash)
        expect(RailsFullSanitizer).to receive(:sanitize).with('<script>alert("test")</script>Test Name').and_return('Test Name')
        expect(RailsFullSanitizer).to receive(:sanitize).with('<b>Test</b> Description').and_return('Test Description')
        base_obj = described_class.new(validator: validator, delegator: delegator)
        base_obj.send(:before_validation)
        expect(params_hash[:name]).to eq('Test Name')
        expect(params_hash[:description]).to eq('Test Description')
      end

      it 'should sanitize and strip only name' do
        params_hash = {
          name: '  <p>Test Name</p>  '
        }
        allow_any_instance_of(described_class).to receive(:params).and_return(params_hash)
        expect(RailsFullSanitizer).to receive(:sanitize).with('<p>Test Name</p>').and_return('Test Name')
        base_obj = described_class.new(validator: validator, delegator: delegator)
        base_obj.send(:before_validation)
        expect(params_hash[:name]).to eq('Test Name')
      end

      it 'should sanitize and strip only description' do
        params_hash = {
          description: '  <div>Test Description</div>  '
        }
        allow_any_instance_of(described_class).to receive(:params).and_return(params_hash)
        expect(RailsFullSanitizer).to receive(:sanitize).with('<div>Test Description</div>').and_return('Test Description')
        base_obj = described_class.new(validator: validator, delegator: delegator)
        base_obj.send(:before_validation)
        expect(params_hash[:description]).to eq('Test Description')
      end

      it 'should not raise any error when params do not include name or description' do
        params_hash = { other_field: 'value' }
        allow_any_instance_of(described_class).to receive(:params).and_return(params_hash)
        base_obj = described_class.new(validator: validator, delegator: delegator)
        expect { base_obj.send(:before_validation) }.not_to raise_error
        expect(params_hash[:other_field]).to eq('value')
      end

      it 'should handle nil values gracefully' do
        params_hash = {
          name: nil,
          description: nil
        }
        expect(RailsFullSanitizer).to receive(:sanitize).with(nil).and_return(nil).twice
        allow_any_instance_of(described_class).to receive(:params).and_return(params_hash)
        base_obj = described_class.new(validator: validator, delegator: delegator)
        expect { base_obj.send(:before_validation) }.not_to raise_error
      end

      it 'should handle empty strings' do
        params_hash = {
          name: '   ',
          description: ''
        }
        allow_any_instance_of(described_class).to receive(:params).and_return(params_hash)
        expect(RailsFullSanitizer).to receive(:sanitize).with('').and_return('')
        expect(RailsFullSanitizer).to receive(:sanitize).with('').and_return('')
        base_obj = described_class.new(validator: validator, delegator: delegator)
        base_obj.send(:before_validation)
        expect(params_hash[:name]).to eq('')
        expect(params_hash[:description]).to eq('')
      end
    end
  end

  describe '#assign_attributes' do
    context 'assign_attributes' do
      it 'should call assign_attributes on item with params' do
        params_hash = { name: 'Test Policy', description: 'Test Description' }
        item_mock = double('item')
        allow(item_mock).to receive(:assign_attributes)
        allow_any_instance_of(described_class).to receive(:item).and_return(item_mock)
        allow_any_instance_of(described_class).to receive(:params).and_return(params_hash)
        expect(item_mock).to receive(:assign_attributes).with(params_hash)
        base_obj = described_class.new(validator: validator, delegator: delegator)
        base_obj.send(:assign_attributes)
      end

      it 'should call assign_attributes with empty params' do
        params_hash = {}
        item_mock = double('item')
        allow(item_mock).to receive(:assign_attributes)
        allow_any_instance_of(described_class).to receive(:item).and_return(item_mock)
        allow_any_instance_of(described_class).to receive(:params).and_return(params_hash)
        expect(item_mock).to receive(:assign_attributes).with(params_hash)
        base_obj = described_class.new(validator: validator, delegator: delegator)
        base_obj.send(:assign_attributes)
      end

      it 'should call assign_attributes with nil params' do
        params_hash = nil
        item_mock = double('item')
        allow(item_mock).to receive(:assign_attributes)
        allow_any_instance_of(described_class).to receive(:item).and_return(item_mock)
        allow_any_instance_of(described_class).to receive(:params).and_return(params_hash)
        expect(item_mock).to receive(:assign_attributes).with(params_hash)
        base_obj = described_class.new(validator: validator, delegator: delegator)
        base_obj.send(:assign_attributes)
      end

      it 'should call assign_attributes with complex params' do
        params_hash = {
          name: 'Policy Name',
          description: 'Policy Description',
          conditions: [{ field: 'status', operator: 'is', value: 'open' }],
          actions: [{ field: 'agent_id', value: 123 }]
        }
        item_mock = double('item')
        allow(item_mock).to receive(:assign_attributes)
        allow_any_instance_of(described_class).to receive(:item).and_return(item_mock)
        allow_any_instance_of(described_class).to receive(:params).and_return(params_hash)
        expect(item_mock).to receive(:assign_attributes).with(params_hash)
        base_obj = described_class.new(validator: validator, delegator: delegator)
        base_obj.send(:assign_attributes)
      end
    end
  end
end
