# frozen_string_literal: true

require "#{ROOT}/lib/itil_business_rule_core/validator.rb"

RSpec.describe ::ItilBusinessRuleCore::Validator, type: :unit do
  let(:entity) { double('Entity', taskable_type: 'Helpdesk::Ticket') }
  let(:current_user) { double('User', agent?: true) }
  let(:context) do
    {
      entity: entity,
      params: {},
      action: :create,
      is_mobile: false,
      module_type: :task,
      private_api: false,
      current_user: current_user,
      workspace_id: nil
    }
  end
  let(:execution_service_class) { class_double('ItilBusinessRule::ExecutionService').as_stubbed_const }
  let(:response_builder_class) { class_double('ItilBusinessRuleCore::ValidationResult').as_stubbed_const }
  let(:preprocessor_class) { class_double('Task::Services::BusinessRule::PreProcessor').as_stubbed_const }
  let(:rules_checker_class) { class_double('ItilBusinessRule::Services::BusinessRulesFinder').as_stubbed_const }
  let(:rules_checker_instance) { instance_double('ItilBusinessRule::Services::BusinessRulesFinder') }

  let(:validator) do
    described_class.new(
      context: context,
      preprocessor_class: preprocessor_class,
      execution_service_class: execution_service_class,
      response_builder_class: response_builder_class,
      rules_checker: rules_checker_class
    )
  end

  let(:preprocessor_instance) { instance_double('Task::Services::BusinessRule::PreProcessor') }
  let(:execution_service_instance) { instance_double('ItilBusinessRule::ExecutionService') }
  let(:preprocessor_result) { instance_double('PreProcessorResult', success?: true, response: {}, errors: []) }
  let(:execution_result) { instance_double('ExecutionResult', success?: true, response: {}, errors: []) }
  let(:validation_result) { instance_double('ItilBusinessRuleCore::ValidationResult') }

  before do
    stub_const('User', Class.new)
    stub_const('Account', Class.new)
    stub_const('Itil::ApiProblemConstants::MOVE_WS_ACTIONS', [])
    stub_const('Workspace', Class.new)
    stub_const('Workspace::GLOBAL_WORKSPACE_DISPLAY_ID', 0)

    allow(User).to receive(:current).and_return(current_user)
    allow(Account).to receive(:current).and_return(instance_double('Account'))
    allow(preprocessor_class).to receive(:new).and_return(preprocessor_instance)
    allow(execution_service_class).to receive(:new).and_return(execution_service_instance)
    allow(response_builder_class).to receive(:new).and_return(validation_result)
    allow(rules_checker_class).to receive(:new).and_return(rules_checker_instance)
  end

  describe '#initialize' do
    it 'initializes with context' do
      expect(validator.context).to eq(context)
    end

    it 'initializes with execution_service_class' do
      expect(validator.execution_service_class).to eq(execution_service_class)
    end

    it 'initializes with response_builder_class' do
      expect(validator.response_builder_class).to eq(response_builder_class)
    end

    it 'initializes with preprocessor_class' do
      expect(validator.preprocessor_class).to eq(preprocessor_class)
    end

    it 'initializes with rules_checker' do
      expect(validator.rules_checker).to eq(rules_checker_class)
    end

    it 'uses default classes when not provided' do
      stub_const('ItilBusinessRule::ExecutionService', execution_service_class)
      stub_const('ItilBusinessRuleCore::ValidationResult', response_builder_class)
      stub_const('Task::Services::BusinessRule::PreProcessor', preprocessor_class)
      stub_const('ItilBusinessRule::Services::BusinessRulesFinder', rules_checker_class)

      validator = described_class.new(context: context, preprocessor_class: preprocessor_class)
      expect(validator.execution_service_class).to eq(ItilBusinessRule::ExecutionService)
      expect(validator.response_builder_class).to eq(ItilBusinessRuleCore::ValidationResult)
      expect(validator.preprocessor_class).to eq(Task::Services::BusinessRule::PreProcessor)
      expect(validator.rules_checker).to eq(ItilBusinessRule::Services::BusinessRulesFinder)
    end
  end

  describe '#validate' do
    context 'when no rules are present' do
      before do
        allow(rules_checker_instance).to receive(:rules_exist?).and_return(false)
        allow(preprocessor_instance).to receive(:execute)
        allow(execution_service_instance).to receive(:execute)
      end

      it 'returns success result without calling preprocessor or executor' do
        result = validator.validate

        expect(rules_checker_class).to have_received(:new)
        expect(rules_checker_instance).to have_received(:rules_exist?)
        expect(preprocessor_instance).not_to have_received(:execute)
        expect(execution_service_instance).not_to have_received(:execute)
        expect(result).to eq(validation_result)
        expect(response_builder_class).to have_received(:new).with(
          success: true,
          response: {},
          errors: [],
          private_api: false
        )
      end
    end

    context 'when rules are present' do
      before do
        allow(rules_checker_instance).to receive(:rules_exist?).and_return(true)
      end

      context 'when preprocessor response is blank' do
        let(:empty_response) { {} }

        before do
          allow(preprocessor_instance).to receive(:execute).and_return(preprocessor_result)
          allow(preprocessor_result).to receive(:response).and_return(empty_response)
          allow(empty_response).to receive(:blank?).and_return(true)
          allow(execution_service_instance).to receive(:execute)
        end

        it 'returns preprocessor result without calling executor' do
          result = validator.validate

          expect(preprocessor_instance).to have_received(:execute)
          expect(execution_service_instance).not_to have_received(:execute)
          expect(result).to eq(preprocessor_result)
        end
      end

      context 'when preprocessor response is present' do
        let(:preprocessor_response) { { saved_entity: {}, modified_entity: {} } }

        before do
          allow(preprocessor_instance).to receive(:execute).and_return(preprocessor_result)
          allow(preprocessor_result).to receive(:response).and_return(preprocessor_response)
          allow(preprocessor_response).to receive(:blank?).and_return(false)
          allow(execution_service_instance).to receive(:execute).and_return(execution_result)
        end

        it 'calls preprocessor and executor' do
          validator.validate

          expect(preprocessor_instance).to have_received(:execute)
          expect(execution_service_instance).to have_received(:execute)
        end

        it 'passes execution_context to executor' do
          validator.validate

          expect(execution_service_class).to have_received(:new).with(
            context: hash_including(
              params: {},
              action: :create,
              is_mobile: false,
              module_type: :task,
              private_api: false,
              current_user: current_user,
              workspace_id: nil,
              rule_filter: hash_including(
                module_type: :task,
                form_type: :new_form,
                user_type: :agent,
                rule_type: :both
              )
            )
          )
        end
      end
    end
  end

  describe 'private methods' do
    describe '#rules_present?' do
      it 'checks if rules exist using rules_checker' do
        allow(rules_checker_instance).to receive(:rules_exist?).and_return(true)

        result = validator.send(:rules_present?)

        expect(rules_checker_class).to have_received(:new)
        expect(rules_checker_instance).to have_received(:rules_exist?).with(
          hash_including(
            module_type: :task,
            form_type: :new_form,
            user_type: :agent,
            rule_type: :both,
            workspace_id: nil
          )
        )
        expect(result).to be true
      end
    end

    describe '#pre_process_data' do
      it 'passes context directly to preprocessor' do
        allow(preprocessor_instance).to receive(:execute).and_return(preprocessor_result)
        allow(preprocessor_result).to receive(:response).and_return({})

        result = validator.send(:pre_process_data)

        expect(preprocessor_class).to have_received(:new).with(context: context)
        expect(result).to eq(preprocessor_result)
      end
    end

    describe '#execute_business_rules' do
      it 'creates execution service with execution_context' do
        allow(execution_service_instance).to receive(:execute).and_return(execution_result)

        result = validator.send(:execute_business_rules, preprocessor_result)

        expect(execution_service_class).to have_received(:new).with(
          context: hash_including(
            params: {},
            action: :create,
            module_type: :task,
            rule_filter: hash_including(module_type: :task, form_type: :new_form)
          )
        )
        expect(result).to eq(execution_result)
      end
    end

    describe '#rule_filter' do
      it 'builds rule filter from context for create action' do
        filter = validator.send(:rule_filter)

        expect(filter).to include(
          module_type: :task,
          form_type: :new_form,
          user_type: :agent,
          rule_type: :both,
          workspace_id: nil
        )
      end

      it 'builds rule filter with edit_form for update action' do
        context[:action] = :update
        filter = validator.send(:rule_filter)

        expect(filter[:form_type]).to eq(:edit_form)
      end

      it 'builds rule filter with requester user_type when user is not agent' do
        allow(current_user).to receive(:agent?).and_return(false)
        filter = validator.send(:rule_filter)

        expect(filter[:user_type]).to eq(:requester)
      end
    end

    describe '#success_result' do
      it 'builds success result with correct parameters' do
        result = validator.send(:success_result)

        expect(response_builder_class).to have_received(:new).with(
          success: true,
          response: {},
          errors: [],
          private_api: false
        )
        expect(result).to eq(validation_result)
      end

      it 'uses private_api from context' do
        context[:private_api] = true
        validator.send(:success_result)

        expect(response_builder_class).to have_received(:new).with(
          success: true,
          response: {},
          errors: [],
          private_api: true
        )
      end
    end
  end

end
