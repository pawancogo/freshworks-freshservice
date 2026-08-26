# frozen_string_literal: true

require_relative '../../../spec_helper'

RSpec.describe IntelligentAssignment::PolicyActivationWorker, type: :worker do
  include IntelligentAssignment::PolicyHelper

  setup :activate_authlogic

  let(:args) { { active: true } }
  let(:worker) { described_class.new }

  before do
    login_admin
  end

  describe '#perform' do
    context 'when service executes successfully' do
      let(:service_instance) { instance_double(IntelligentAssignment::PolicyActivationService) }

      before do
        allow(IntelligentAssignment::PolicyActivationService).to receive(:new)
          .with(args: args)
          .and_return(service_instance)
        allow(service_instance).to receive(:call)
      end

      it 'calls PolicyActivationService with correct arguments' do
        expect(IntelligentAssignment::PolicyActivationService).to receive(:new).with(args: args)
        expect(service_instance).to receive(:call)

        worker.perform(args)
      end
    end

    context 'when service raises an error' do
      let(:error_message) { 'Service failed' }
      let(:service_instance) { instance_double(IntelligentAssignment::PolicyActivationService) }

      before do
        allow(IntelligentAssignment::PolicyActivationService).to receive(:new)
          .with(args: args)
          .and_return(service_instance)
        allow(service_instance).to receive(:call).and_raise(StandardError.new(error_message))
        allow(Rails.logger).to receive(:error)
      end

      it 'logs the error and re-raises it' do
        expect(Rails.logger).to receive(:error).with(/SkillBasedRoutingPolicyToggleWorker failed/)

        expect { worker.perform(args) }.to raise_error(StandardError, error_message)
      end
    end
  end
end
