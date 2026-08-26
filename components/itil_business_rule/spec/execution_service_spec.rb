# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ItilBusinessRule::ExecutionService, type: :service do
  describe '#initialize' do
    let(:entity) { double('Itil::Problem', class: Itil::Problem) }
    let(:current_user) { double('User', agent?: true) }
    let(:workspace_id) { 123 }
    let(:context) do
      {
        entity: entity,
        current_user: current_user,
        action: :update,
        module_type: :problem,
        workspace_id: workspace_id,
        private_api: false
      }
    end

    it 'sets context attribute' do
      service = described_class.new(context: context)
      expect(service.context).to eq(context)
    end

    it 'uses default executor_class and response_builder_class when not provided' do
      service = described_class.new(context: context)
      expect(service.executor_class).to eq(ItilBusinessRule::Executor::Base)
      expect(service.response_builder_class).to eq(ItilBusinessRuleCore::ValidationResult)
    end

    it 'allows custom executor_class and response_builder_class as parameter' do
      custom_executor = class_double('CustomExecutor')
      custom_builder = class_double('CustomResponseBuilder')
      service = described_class.new(context: context, executor_class: custom_executor, response_builder_class: custom_builder)
      expect(service.response_builder_class).to eq(custom_builder)
      expect(service.executor_class).to eq(custom_executor)
    end
  end

  describe '#execute' do
    let(:entity) { double('Itil::Problem', class: Itil::Problem) }
    let(:current_user) { double('User', agent?: true) }
    let(:workspace_id) { 123 }
    let(:rule_filter) do
      {
        module_type: :problem,
        form_type: :edit_form,
        user_type: :agent,
        rule_type: :both,
        workspace_id: workspace_id
      }
    end
    let(:context) do
      {
        entity: entity,
        current_user: current_user,
        action: :update,
        module_type: :problem,
        workspace_id: workspace_id,
        private_api: false,
        rule_filter: rule_filter
      }
    end
    let(:pre_processor_result) do
      double('PreProcessorResult',
                      response: {
                        saved_entity: { id: 1, status: 1 },
                        modified_entity: { status: 2 },
                        meta_info: { status: { mandatory: false } }
                      })
    end
    let(:executor_instance) { double('ItilBusinessRule::Executor::Base') }
    let(:validation_result) { double('ItilBusinessRuleCore::ValidationResult', success: true, errors: [], private_api: false) }

    before do
      allow(ItilBusinessRule::Executor::Base).to receive(:new).and_return(executor_instance)
      allow(executor_instance).to receive(:execute).and_return({ errors: [] })
      allow(ItilBusinessRuleCore::ValidationResult).to receive(:new).and_return(validation_result)
    end

    context 'when validation succeeds' do
      it 'returns ValidationResult with success=true' do
        allow(validation_result).to receive(:success).and_return(true)
        allow(validation_result).to receive(:errors).and_return([])

        service = described_class.new(context: context)
        result = service.execute(pre_processor_result)

        expect(result.success).to be true
        expect(result.errors).to be_empty
      end

      it 'calls executor with correct parameters' do
        service = described_class.new(context: context)
        service.execute(pre_processor_result)

        expect(ItilBusinessRule::Executor::Base).to have_received(:new).with(
          { status: 2 },
          { id: 1, status: 1 },
          { status: { mandatory: false } },
          rule_filter,
          hash_including(:form_type, :current_action)
        )
        expect(executor_instance).to have_received(:execute)
      end
    end

    context 'when validation fails' do
      it 'returns ValidationResult with success=false and errors' do
        errors = [{ field: 'description', message: 'Description is mandatory' }]
        allow(executor_instance).to receive(:execute).and_return({ errors: errors })
        failed_validation_result = double('ItilBusinessRuleCore::ValidationResult',
                                                    success: false,
                                                    errors: errors,
                                                    private_api: false)
        allow(ItilBusinessRuleCore::ValidationResult).to receive(:new).and_return(failed_validation_result)

        service = described_class.new(context: context)
        result = service.execute(pre_processor_result)

        expect(result.success).to be false
        expect(result.errors).to eq(errors)
      end
    end

    context 'with create action' do
      it 'executes correctly for create action' do
        create_rule_filter = rule_filter.merge(form_type: :new_form)
        create_context = context.merge(action: :create, rule_filter: create_rule_filter)
        service = described_class.new(context: create_context)
        result = service.execute(pre_processor_result)

        expect(result.success).to be true
      end
    end

    context 'with private_api flag' do
      it 'passes private_api to ValidationResult' do
        private_api_context = context.merge(private_api: true)
        private_api_result = double('ItilBusinessRuleCore::ValidationResult',
                                             success: true,
                                             errors: [],
                                             private_api: true)
        allow(ItilBusinessRuleCore::ValidationResult).to receive(:new).and_return(private_api_result)

        service = described_class.new(context: private_api_context)
        result = service.execute(pre_processor_result)

        expect(result.private_api).to be true
      end
    end
  end

  describe '#private_methods' do
    let(:entity) { double('Itil::Problem', class: Itil::Problem) }
    let(:current_user) { double('User', agent?: true) }
    let(:workspace_id) { 123 }
    let(:rule_filter) do
      {
        module_type: :problem,
        form_type: :edit_form,
        user_type: :agent,
        rule_type: :both,
        workspace_id: workspace_id
      }
    end

    describe '#rule_filter' do
      it 'returns rule_filter from context' do
        context = {
          entity: entity,
          current_user: current_user,
          action: :update,
          module_type: :problem,
          workspace_id: workspace_id,
          private_api: false,
          rule_filter: rule_filter
        }

        service = described_class.new(context: context)
        result = service.send(:rule_filter)

        expect(result).to eq(rule_filter)
      end
    end

    describe '#executor_options' do
      it 'includes base options from rule_filter and context' do
        context = {
          entity: entity,
          current_user: current_user,
          action: :update,
          module_type: :problem,
          workspace_id: workspace_id,
          private_api: false,
          rule_filter: rule_filter
        }

        service = described_class.new(context: context)
        executor_options = service.send(:executor_options)

        expect(executor_options[:form_type]).to eq(:edit_form)
        expect(executor_options[:current_action]).to eq(:update)
        expect(executor_options[:br_action_explicit_verify]).to be_nil
        expect(executor_options[:explicit_br_actions]).to be_nil
      end

      it 'includes additional options from context when present' do
        context = {
          entity: entity,
          current_user: current_user,
          action: :update,
          module_type: :problem,
          workspace_id: workspace_id,
          private_api: false,
          rule_filter: rule_filter,
          br_action_explicit_verify: :add_task,
          explicit_br_actions: [:add_task]
        }

        service = described_class.new(context: context)
        executor_options = service.send(:executor_options)

        expect(executor_options[:br_action_explicit_verify]).to eq(:add_task)
        expect(executor_options[:explicit_br_actions]).to eq([:add_task])
        expect(executor_options[:form_type]).to eq(:edit_form)
        expect(executor_options[:current_action]).to eq(:update)
      end

      it 'uses form_type from rule_filter for create action' do
        create_rule_filter = rule_filter.merge(form_type: :new_form)
        context = {
          entity: entity,
          current_user: current_user,
          action: :create,
          module_type: :problem,
          workspace_id: workspace_id,
          private_api: false,
          rule_filter: create_rule_filter
        }

        service = described_class.new(context: context)
        executor_options = service.send(:executor_options)

        expect(executor_options[:form_type]).to eq(:new_form)
        expect(executor_options[:current_action]).to eq(:create)
      end

      it 'includes current_action as move_ws for move workspace actions' do
        move_rule_filter = rule_filter.merge(filter_by_move_form_action: true)
        context = {
          entity: entity,
          current_user: current_user,
          action: :move_ws,
          module_type: :problem,
          workspace_id: workspace_id,
          private_api: false,
          rule_filter: move_rule_filter
        }

        service = described_class.new(context: context)
        executor_options = service.send(:executor_options)

        expect(executor_options[:current_action]).to eq(:move_ws)
      end
    end
  end

  describe 'ItilBusinessRule::Services::BusinessRulesFinder#fetch_rules' do
    let(:account) { double('Account', id: 1) }
    let(:business_rules_relation) { double('BusinessRulesRelation') }

    before do
      allow(Account).to receive(:current).and_return(account)
      allow(account).to receive(:business_rules).and_return(business_rules_relation)
      allow(business_rules_relation).to receive(:where).and_return(business_rules_relation)
    end

    it 'calls apply_form_flags on the result' do
      finder = ItilBusinessRule::Services::BusinessRulesFinder.new(account: account)
      rule_filter = {
        module_type: :problem,
        form_type: :edit_form,
        user_type: :agent,
        rule_type: :both,
        workspace_id: 123
      }

      allow(finder).to receive(:apply_form_flags).and_return(business_rules_relation)

      finder.fetch_rules(rule_filter)

      expect(finder).to have_received(:apply_form_flags).with(
        business_rules_relation,
        rule_filter,
        ItilBusinessRule::Constants::MODULE_TYPE[:problem]
      )
    end
  end

  describe 'ItilBusinessRule::Services::ExecutorConfigs::Forms::Base' do
    let(:workspace) { double('Workspace', business_rules: double('BusinessRulesRelation')) }
    let(:params) do
      {
        module_type: :problem,
        module_id: 1,
        form_type: :edit_form,
        user_type: :agent,
        filter_by_default_form_action: true,
        filter_by_move_form_action: true
      }
    end

    before do
      allow(Workspace).to receive(:current).and_return(workspace)
      allow(workspace.business_rules).to receive(:by_status).and_return(workspace.business_rules)
      allow(workspace.business_rules).to receive(:where).and_return(workspace.business_rules)
      allow(Workspace).to receive(:ws_execution_rules_order).and_return([])
    end

    describe '#initialize' do
      it 'sets params instance variable' do
        # Create a concrete subclass for testing
        concrete_class = Class.new(ItilBusinessRule::Services::ExecutorConfigs::Forms::Base) do
          def executor_configs_as_json
            {}
          end
        end

        instance = concrete_class.new(params: params, current_workspace: workspace)

        expect(instance.instance_variable_get(:@params)).to eq(params)
        expect(instance.instance_variable_get(:@module_type)).to eq(:problem)
      end
    end

    describe '#filter_executor_configs' do
      let(:concrete_class) do
        Class.new(ItilBusinessRule::Services::ExecutorConfigs::Forms::Base) do
          def executor_configs_as_json
            {}
          end

          # Expose the private method for testing
          def test_filter_executor_configs
            filter_executor_configs
          end
        end
      end

      it 'calls apply_form_flags with sliced params' do
        instance = concrete_class.new(params: params, current_workspace: workspace)

        allow(instance).to receive(:apply_form_flags).and_return(workspace.business_rules)

        instance.test_filter_executor_configs

        expect(instance).to have_received(:apply_form_flags).with(
          workspace.business_rules,
          { filter_by_default_form_action: true, filter_by_move_form_action: true },
          ItilBusinessRule::Constants::MODULE_TYPE[:problem]
        )
      end
    end
  end
end
