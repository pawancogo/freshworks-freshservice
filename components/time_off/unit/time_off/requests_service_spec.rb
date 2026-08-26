# frozen_string_literal: true
require_relative '../../app/services/time_off/requests_service.rb'

module TimeOff
  class Request; end
  class RequestValidation; end
  class RequestDelegator; end
end

RSpec.describe TimeOff::RequestsService, type: :unit do
  let(:current_user) { double('User', id: 1) }
  let(:valid_params) { { start_date:  Time.now.getlocal.to_date, end_date: (Time.now.getlocal + 5 * 24 * 60 * 60).to_date } }
  let(:invalid_params) { { start_date: nil, end_date: nil } }
  let(:item) { double('TimeOff::Request', assign_attributes: true, save: true, errors: []) }
  let(:active_model_errors) { MockActiveModelErrors.new }

  describe '#initialize' do
    it 'initializes with params, current_user, and item' do
      service = described_class.new(valid_params, current_user, item)
      expect(service.instance_variable_get(:@params)).to eq(valid_params)
      expect(service.instance_variable_get(:@current_user)).to eq(current_user)
      expect(service.instance_variable_get(:@item)).to eq(item)
    end

    it 'initializes with a new item if none is provided' do
      allow(TimeOff::Request).to receive(:new).and_return(item)
      service = described_class.new(valid_params, current_user)
      expect(service.instance_variable_get(:@item)).to eq(item)
    end
  end

  describe '#process_request' do
    let(:service) { described_class.new(valid_params, current_user, item) }

    context 'when params are invalid' do
      it 'returns errors for invalid params' do
        validation_instance = double('TimeOff::RequestValidation', invalid?: true, errors: ['Invalid params'])
        allow(TimeOff::RequestValidation).to receive(:new).and_return(validation_instance)

        result = service.process_request(:create)

        expect(result).to eq({ success: false, item: validation_instance })
      end
    end

    context 'when item validation fails' do
      it 'returns errors for invalid item' do
        allow(TimeOff::RequestValidation).to receive(:new).and_return(double('TimeOff::RequestValidation', invalid?: false))
        delegator_instance = double('TimeOff::RequestDelegator', valid?: false, errors: ['Invalid item'])
        allow(TimeOff::RequestDelegator).to receive(:new).and_return(delegator_instance)

        result = service.process_request(:create)

        expect(result).to eq({ success: false, item: delegator_instance })
      end
    end

    context 'when item saves successfully' do
      it 'returns success with the item' do
        allow(TimeOff::RequestValidation).to receive(:new).and_return(double('TimeOff::RequestValidation', invalid?: false))
        allow(TimeOff::RequestDelegator).to receive(:new).and_return(double('TimeOff::RequestDelegator', valid?: true))
        allow(item).to receive(:save).and_return(true)

        result = service.process_request(:create)

        expect(result).to eq({ success: true, item: item })
      end
    end

    context 'when item fails to save' do
      it 'returns errors for failed save' do
        active_model_errors.add(:base, 'Save failed')
        allow(item).to receive(:errors).and_return(active_model_errors)
        allow(TimeOff::RequestValidation).to receive(:new).and_return(double('TimeOff::RequestValidation', invalid?: false))
        allow(TimeOff::RequestDelegator).to receive(:new).and_return(double('TimeOff::RequestDelegator', valid?: true))
        allow(item).to receive(:save).and_return(false)

        result = service.process_request(:create)

        expect(result).to eq({ success: false, item: item })
      end
    end
  end

  describe '#set_user_request_params' do
    it 'sets requested_by_id and user_id to current_user.id' do
      service = described_class.new(valid_params, current_user, item)
      service.send(:set_user_request_params)

      expect(service.instance_variable_get(:@params)[:requested_by_id]).to eq(current_user.id)
      expect(service.instance_variable_get(:@params)[:user_id]).to eq(current_user.id)
    end
  end

  describe '#validate_item' do
    let(:service) { described_class.new(valid_params, current_user, item) }

    it 'returns failure if validation is invalid' do
      validation_instance = double('TimeOff::RequestValidation', invalid?: true, errors: ['Invalid params'])
      allow(TimeOff::RequestValidation).to receive(:new).and_return(validation_instance)

      result = service.send(:validate_item, :create)

      expect(result).to eq({ success: false, item: validation_instance })
    end

    it 'returns failure if delegator is invalid' do
      allow(TimeOff::RequestValidation).to receive(:new).and_return(double('TimeOff::RequestValidation', invalid?: false))
      delegator_instance = double('TimeOff::RequestDelegator', valid?: false, errors: ['Invalid item'])
      allow(TimeOff::RequestDelegator).to receive(:new).and_return(delegator_instance)

      result = service.send(:validate_item, :create)

      expect(result).to eq({ success: false, item: delegator_instance })
    end

    it 'returns success if validation and delegator are valid' do
      allow(TimeOff::RequestValidation).to receive(:new).and_return(double('TimeOff::RequestValidation', invalid?: false))
      delegator_instance = double('TimeOff::RequestDelegator', valid?: true)
      allow(TimeOff::RequestDelegator).to receive(:new).and_return(delegator_instance)

      result = service.send(:validate_item, :create)

      expect(result).to eq({ success: true, item: nil })
    end
  end
end
