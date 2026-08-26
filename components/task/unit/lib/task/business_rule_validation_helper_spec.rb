# frozen_string_literal: true

require "#{ROOT}/components/task/lib/task/business_rule_validation_helper.rb"

RSpec.describe Task::BusinessRuleValidationHelper, type: :unit do
  let(:test_class) do
    Class.new do
      include Task::BusinessRuleValidationHelper

      attr_reader :item, :task_parent_mod, :options

      def initialize(item:, task_parent_mod:, options: {})
        @item = item
        @task_parent_mod = task_parent_mod
        @options = options
      end

      def task_params
        { name: 'Test Task' }
      end

      def build_response(success:, item:)
        Task::TaskResponse.new(success, item)
      end
    end
  end

  let(:item) { double('Itil::Task') }
  let(:task_parent_mod) { :task }
  let(:options) { {} }
  let(:subject_instance) { test_class.new(item: item, task_parent_mod: task_parent_mod, options: options) }

  let(:validator_class) { class_double('ItilBusinessRuleCore::Validator') }
  let(:validator_instance) { double('ItilBusinessRuleCore::Validator') }
  let(:execution_processor_class) { class_double('ItilBusinessRuleCore::BusinessRuleExecutionProcessor') }
  let(:execution_processor_instance) { double('ItilBusinessRuleCore::BusinessRuleExecutionProcessor') }
  let(:controller_util_class) { class_double('ItilBusinessRuleCore::ControllerUtil') }
  let(:user_class) { class_double('User') }
  let(:current_user) { double('User') }
  let(:task_response_class) { class_double('Task::TaskResponse') }
  let(:task_response_instance) { double('Task::TaskResponse', options: {}) }
  let(:validation_result_class) { class_double('ItilBusinessRuleCore::ValidationResult') }
  let(:preprocessor_class) { class_double('Task::Services::BusinessRule::PreProcessor') }

  before do
    stub_const('ItilBusinessRuleCore::Validator', validator_class)
    stub_const('ItilBusinessRuleCore::BusinessRuleExecutionProcessor', execution_processor_class)
    stub_const('ItilBusinessRuleCore::ControllerUtil', controller_util_class)
    stub_const('ItilBusinessRuleCore::ValidationResult', validation_result_class)
    stub_const('User', user_class)
    stub_const('Task::TaskResponse', task_response_class)
    stub_const('Task::Services::BusinessRule::PreProcessor', preprocessor_class)

    allow(validator_class).to receive(:new).and_return(validator_instance)
    allow(execution_processor_class).to receive(:new).and_return(execution_processor_instance)
    allow(user_class).to receive(:current).and_return(current_user)
    allow(task_response_class).to receive(:new).and_return(task_response_instance)
  end

  describe '#validate_business_rules' do
    let(:action) { :create }
    let(:params_validation_result) { double('Task::TaskResponse', item: nil) }
    let(:validation_result) { double('ItilBusinessRuleCore::ValidationResult') }

    before do
      allow(item).to receive(:workspace).and_return(nil)
      allow(execution_processor_instance).to receive(:execute).and_return(validation_result)
    end

    context 'when validation_result is a ValidationResult and success is true' do
      it 'returns success_response' do
        allow(validation_result).to receive(:is_a?).with(validation_result_class).and_return(true)
        allow(validation_result).to receive(:success?).and_return(true)

        result = subject_instance.send(:validate_business_rules, action, params_validation_result)

        expect(result).to eq(task_response_instance)
        expect(task_response_class).to have_received(:new).with(true, item)
      end
    end

    context 'when validation_result is a ValidationResult and success is false' do
      let(:br_errors) { ['Error 1', 'Error 2'] }
      let(:formatted_errors) { 'Formatted errors' }
      let(:item_errors) { double('ActiveModel::Errors') }
      let(:response_options) { {} }
      let(:failure_response_instance) { double('Task::TaskResponse') }

      before do
        allow(validation_result).to receive(:is_a?).with(validation_result_class).and_return(true)
        allow(validation_result).to receive(:success?).and_return(false)
        allow(validation_result).to receive(:errors).and_return(br_errors)
        allow(validation_result).to receive(:private_api).and_return(false)
        allow(item).to receive(:errors).and_return(item_errors)
        allow(item_errors).to receive(:add)
        allow(controller_util_class).to receive(:populate_br_errors).with(br_errors, false).and_return(formatted_errors)
        allow(task_response_class).to receive(:new).with(false, item).and_return(failure_response_instance)
        allow(failure_response_instance).to receive(:options).and_return(response_options)
      end

      it 'calls failure_response and sets business_rule_errors' do
        result = subject_instance.send(:validate_business_rules, action, params_validation_result)

        expect(controller_util_class).to have_received(:populate_br_errors).with(br_errors, false)
        expect(item_errors).to have_received(:add).with(:business_rules, message: formatted_errors)
        expect(task_response_class).to have_received(:new).with(false, item)
        expect(result).to eq(failure_response_instance)
        expect(response_options[:business_rule_errors]).to be true
      end
    end
  end

  describe '#build_context' do
    let(:action) { :update }
    let(:workspace) { double('Workspace', workspace_condition: 123) }

    context 'when item has workspace' do
      it 'includes workspace_id from workspace.workspace_condition' do
        allow(item).to receive(:workspace).and_return(workspace)

        context = subject_instance.send(:build_context, action)

        expect(context[:workspace_id]).to eq(123)
      end
    end

    context 'when item has no workspace' do
      it 'sets workspace_id to nil' do
        allow(item).to receive(:workspace).and_return(nil)

        context = subject_instance.send(:build_context, action)

        expect(context[:workspace_id]).to be_nil
      end
    end
  end
end
