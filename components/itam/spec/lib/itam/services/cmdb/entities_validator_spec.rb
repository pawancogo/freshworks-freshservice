# frozen_string_literal: true

require_relative '../../../../spec_helper'

RSpec.describe Itam::Services::Cmdb::EntitiesValidator, type: :service do
  subject(:service) { described_class.new }

  let(:valid_params) { { asset_ids: [1], device_ids: [2], action: :create } }
  let(:invalid_params) { { assets: [1], devices: [2] } }

  let(:valid_validation_stub) do
    Class.new do
      def self.create(_); new; end
      def valid?(_); true; end
    end
  end

  it 'returns invalid with validation errors on create' do
    stub_const('Itil::CiAssociationsValidation', Class.new do
      def self.create(_); new; end
      def valid?(_); false; end
      def errors; ActiveModel::Errors.new(Object.new).tap { |e| e.add(:base, 'invalid') }; end
    end)

    result = service.validate(invalid_params, :create)
    expect(result.valid).to be(false)
    expect(result.errors).to be_present
  end

  it 'returns unsupported action with validation on update' do
    result = service.validate(invalid_params, :update)
    expect(result.valid).to be(false)
  end

  it 'returns normalized ids when delegator is valid' do
    stub_const('Itil::CiAssociationsValidation', valid_validation_stub)
    delegator = instance_double('Itil::CiAssociationsDelegator', valid?: true, asset_ids: [1], device_ids: [2], resource_ids: [], businessapp_ids: [], invalid_ids: [], all_empty: false)
    stub_const('Itil::CiAssociationsDelegator', Class.new)
    allow(Itil::CiAssociationsDelegator).to receive(:new).and_return(delegator)

    result = service.validate(valid_params, :create)
    expect(result.valid).to be(true)
    expect(result.normalized_ids).to eq({ asset_ids: [1], device_ids: [2], resource_ids: [], businessapp_ids: [] })
  end

  it 'returns false validation when delegator is invalid' do
    stub_const('Itil::CiAssociationsValidation', valid_validation_stub)
    delegator = instance_double('Itil::CiAssociationsDelegator', valid?: true, asset_ids: [1], device_ids: [2], resource_ids: [], businessapp_ids: [], invalid_ids: [], all_empty: false)
    stub_const('Itil::CiAssociationsDelegator', Class.new)
    allow(Itil::CiAssociationsDelegator).to receive(:new).and_return(delegator)
    allow(delegator).to receive(:valid?).and_return(false)
    allow(delegator).to receive(:errors).and_return(ActiveModel::Errors.new(Object.new).tap { |e| e.add(:base, 'delegator invalid') })

    result = service.validate(valid_params, :create)
    expect(result.valid).to be(false)
  end

  it 'returns true with formatted errors when delegator is valid but has invalid_ids' do
    stub_const('Itil::CiAssociationsValidation', valid_validation_stub)
    invalid_ids = { 'devices' => [{ 'id' => 99, 'code' => 'not_found', 'msg' => 'not found' }] }
    delegator = instance_double('Itil::CiAssociationsDelegator', valid?: true, asset_ids: [], device_ids: [], resource_ids: [], businessapp_ids: [], invalid_ids: invalid_ids, all_empty: false)
    stub_const('Itil::CiAssociationsDelegator', Class.new)
    allow(Itil::CiAssociationsDelegator).to receive(:new).and_return(delegator)

    result = service.validate(valid_params, :create)
    expect(result.valid).to be(true)
    expect(result.errors.to_s).to include('not_found')
  end

  it 'returns invalid with formatted errors when delegator is valid but has invalid_ids' do
    stub_const('Itil::CiAssociationsValidation', valid_validation_stub)
    invalid_ids = { 'devices' => [{ 'id' => 99, 'code' => 'not_found', 'msg' => 'not found' }] }
    delegator = instance_double('Itil::CiAssociationsDelegator', valid?: true, asset_ids: [], device_ids: [], resource_ids: [], businessapp_ids: [], invalid_ids: invalid_ids, all_empty: true)
    stub_const('Itil::CiAssociationsDelegator', Class.new)
    allow(Itil::CiAssociationsDelegator).to receive(:new).and_return(delegator)

    result = service.validate(valid_params, :create)
    expect(result.valid).to be(false)
    expect(result.errors.to_s).to include('not_found')
  end
end
