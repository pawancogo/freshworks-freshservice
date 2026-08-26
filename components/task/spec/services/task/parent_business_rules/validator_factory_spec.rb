# frozen_string_literal: true

require_relative '../../../spec_helper'

RSpec.describe Task::ParentBusinessRules::ValidatorFactory, type: :unit do
  let(:controller) { double('controller') }
  let(:params) { {} }
  let(:action_name) { :create }

  describe '.build' do
    context 'when parent is a Helpdesk::Ticket' do
      let(:parent) do
        instance_double('Helpdesk::Ticket').tap do |p|
          allow(Helpdesk::Ticket).to receive(:===).with(p).and_return(true)
          allow(Itil::Change).to receive(:===).with(p).and_return(false)
          allow(Itil::Problem).to receive(:===).with(p).and_return(false)
        end
      end

      it 'should return ItilBusinessRulesV1Validator' do
        validator = described_class.build(
          parent: parent,
          action_name: action_name,
          params: params,
          controller: controller
        )

        expect(validator).to be_a(Task::ParentBusinessRules::ItilBusinessRulesV1Validator)
      end

      it 'should initialize validator with correct attributes' do
        validator = described_class.build(
          parent: parent,
          action_name: action_name,
          params: params,
          controller: controller
        )

        expect(validator.parent).to eq(parent)
        expect(validator.action_name).to eq(action_name)
        expect(validator.params).to eq(params)
        expect(validator.controller).to eq(controller)
      end
    end

    context 'when parent is an Itil::Change' do
      let(:parent) do
        instance_double('Itil::Change').tap do |p|
          allow(Helpdesk::Ticket).to receive(:===).with(p).and_return(false)
          allow(Itil::Change).to receive(:===).with(p).and_return(true)
          allow(Itil::Problem).to receive(:===).with(p).and_return(false)
        end
      end

      it 'should return ItilBusinessRulesV1Validator' do
        validator = described_class.build(
          parent: parent,
          action_name: action_name,
          params: params,
          controller: controller
        )

        expect(validator).to be_a(Task::ParentBusinessRules::ItilBusinessRulesV1Validator)
      end
    end

    context 'when parent is an Itil::Problem' do
      let(:parent) do
        instance_double('Itil::Problem').tap do |p|
          allow(Helpdesk::Ticket).to receive(:===).with(p).and_return(false)
          allow(Itil::Change).to receive(:===).with(p).and_return(false)
          allow(Itil::Problem).to receive(:===).with(p).and_return(true)
        end
      end

      it 'should return ItilBusinessRulesV2Validator' do
        validator = described_class.build(
          parent: parent,
          action_name: action_name,
          params: params,
          controller: controller
        )

        expect(validator).to be_a(Task::ParentBusinessRules::ItilBusinessRulesV2Validator)
      end

      it 'should initialize validator with correct attributes' do
        validator = described_class.build(
          parent: parent,
          action_name: action_name,
          params: params,
          controller: controller
        )

        expect(validator.parent).to eq(parent)
        expect(validator.action_name).to eq(action_name)
        expect(validator.params).to eq(params)
        expect(validator.controller).to eq(controller)
      end
    end

    context 'when parent is an unsupported type' do
      let(:parent) do
        instance_double('UnsupportedType').tap do |p|
          allow(Helpdesk::Ticket).to receive(:===).with(p).and_return(false)
          allow(Itil::Change).to receive(:===).with(p).and_return(false)
          allow(Itil::Problem).to receive(:===).with(p).and_return(false)
        end
      end

      it 'should return nil' do
        validator = described_class.build(
          parent: parent,
          action_name: action_name,
          params: params,
          controller: controller
        )

        expect(validator).to be_nil
      end
    end
  end
end
