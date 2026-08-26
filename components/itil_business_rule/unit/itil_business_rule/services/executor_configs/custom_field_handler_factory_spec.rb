# frozen_string_literal: true

require "#{ROOT}/components/itil_business_rule/lib/itil_business_rule/services/executor_configs/custom_field_handler_factory"

RSpec.describe ItilBusinessRule::Services::ExecutorConfigs::CustomFieldHandlerFactory, type: :unit do
  let(:problem_handler_class) { class_double('ItilBusinessRule::Services::ExecutorConfigs::CustomFieldHandler::Problem') }
  let(:problem_handler_instance) { instance_double('ItilBusinessRule::Services::ExecutorConfigs::CustomFieldHandler::Problem') }

  before do
    stub_const('ItilBusinessRule::Constants::TASK_MODULES', %i[ticket_task change_task problem_task])
    stub_const('ItilBusinessRule::Services::ExecutorConfigs::CustomFieldHandler::Problem', problem_handler_class)
  end

  describe 'constants' do
    describe 'MODULE_NAME_TO_CLASS_MAP' do
      it 'maps problem to Problem handler class name' do
        expect(described_class::MODULE_NAME_TO_CLASS_MAP[:problem]).to eq('ItilBusinessRule::Services::ExecutorConfigs::CustomFieldHandler::Problem')
      end

      it 'only contains expected module types' do
        expect(described_class::MODULE_NAME_TO_CLASS_MAP.keys).to match_array([:problem, :task])
      end
    end
  end

  describe '.build' do
    context 'when module_type is problem' do
      let(:params) { { module_type: :problem, module_id: 123, user_type: :agent } }

      before do
        allow(problem_handler_class).to receive(:new).and_return(problem_handler_instance)
      end

      it 'returns Problem handler instance' do
        result = described_class.build(params: params)
        expect(result).to eq(problem_handler_instance)
      end

      it 'passes params correctly to handler constructor' do
        expect(problem_handler_class).to receive(:new).with(params: params)
        described_class.build(params: params)
      end
    end

    context 'when module_type is not mapped' do
      let(:params) { { module_type: :change, module_id: 456 } }

      it 'raises TypeError for unmapped module type' do
        expect { described_class.build(params: params) }.to raise_error(TypeError, /no implicit conversion of nil into String/)
      end
    end

    context 'when module_type is nil' do
      let(:params) { { module_type: nil } }

      it 'raises TypeError for nil module_type' do
        expect { described_class.build(params: params) }.to raise_error(TypeError, /no implicit conversion of nil into String/)
      end
    end

    context 'when module_type is missing' do
      let(:params) { { module_id: 123 } }

      it 'raises TypeError for missing module_type' do
        expect { described_class.build(params: params) }.to raise_error(TypeError, /no implicit conversion of nil into String/)
      end
    end

    context 'when params is nil' do
      it 'raises NoMethodError for nil params' do
        expect { described_class.build(params: nil) }.to raise_error(NoMethodError, /undefined method.*for nil/)
    end
  end

    context 'when handler class constructor raises error' do
      let(:params) { { module_type: :problem } }

      before do
        allow(problem_handler_class).to receive(:new).and_raise(StandardError, 'Constructor error')
      end

      it 'propagates constructor error' do
        expect { described_class.build(params: params) }.to raise_error(StandardError, 'Constructor error')
      end
    end
  end

  describe '.module_type' do
    context 'when module_type is in TASK_MODULES' do
      it 'returns :task for ticket_task' do
        params = { module_type: :ticket_task }
        result = described_class.send(:module_type, params)
        expect(result).to eq(:task)
      end

      it 'returns :task for change_task' do
        params = { module_type: :change_task }
        result = described_class.send(:module_type, params)
        expect(result).to eq(:task)
      end

      it 'returns :task for problem_task' do
        params = { module_type: :problem_task }
        result = described_class.send(:module_type, params)
        expect(result).to eq(:task)
      end
    end

    context 'when module_type is not in TASK_MODULES' do
      it 'returns the original module_type for problem' do
        params = { module_type: :problem }
        result = described_class.send(:module_type, params)
        expect(result).to eq(:problem)
      end

      it 'returns the original module_type for change' do
        params = { module_type: :change }
        result = described_class.send(:module_type, params)
        expect(result).to eq(:change)
      end

      it 'returns the original module_type for ticket' do
        params = { module_type: :ticket }
        result = described_class.send(:module_type, params)
        expect(result).to eq(:ticket)
      end
    end
  end
end
