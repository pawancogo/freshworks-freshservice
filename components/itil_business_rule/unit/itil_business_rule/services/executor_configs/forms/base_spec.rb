# frozen_string_literal: true

require "#{ROOT}/components/itil_business_rule/lib/itil_business_rule/services/executor_configs/forms/base"

RSpec.describe ItilBusinessRule::Services::ExecutorConfigs::Forms::Base, type: :unit do
  let(:params) do
    {
      module_type: :problem,
      module_id: 123,
      form_type: :edit_form,
      user_type: :agent
    }
  end

  let(:current_workspace) { double('Workspace', display_id: 1) }
  let(:field_handler_factory) { class_double('ItilBusinessRule::Services::ExecutorConfigs::CustomFieldHandlerFactory') }
  let(:field_handler) { instance_double('ItilBusinessRule::Services::ExecutorConfigs::CustomFieldHandler::Problem') }
  let(:business_rules_relation) { double('BusinessRulesRelation') }
  let(:filtered_rules) { double('FilteredRules') }
  let(:ordered_rules) { double('OrderedRules') }

  let(:mock_rules) do
    [
      {
        'id' => 1,
        'name' => 'Test Rule 1',
        'condition_data' => { 'all' => [] },
        'action_data' => { 'action' => [] }
      },
      {
        'id' => 2,
        'name' => 'Test Rule 2',
        'condition_data' => { 'any' => [] },
        'action_data' => { 'action' => [] }
      }
    ]
  end

  let(:processed_rules) { mock_rules }

  before do
    stub_const('ItilBusinessRule::Constants::MODULE_TYPE', { problem: 3 })
    stub_const('ItilBusinessRule::Constants::FORM_TYPE', { edit_form: 2, both: 3 })
    stub_const('ItilBusinessRule::Constants::USER_TYPE', { agent: 1, both: 3 })
    stub_const('ItilBusinessRule::Constants::RULE_FILTER', { client_side: [1, 3] })

    # Stub Workspace class
    stub_const('Workspace', Class.new) unless defined?(Workspace)
    stub_const('Account', Class.new)
    allow(Account).to receive(:current).and_return(instance_double('Account'))

    # Stub ItilBusinessRule classes
    stub_const('ItilBusinessRule::ConfigBlueprint', Class.new do
      def self.render_as_json(*args, **kwargs); end
    end)
    stub_const('ItilBusinessRule::Services::ExecutorConfigs::RulesProcessor', class_double('ItilBusinessRule::Services::ExecutorConfigs::RulesProcessor').as_stubbed_const)
    stub_const('ItilBusinessRule::Services::ExecutorConfigs::CustomFieldHandlerFactory', class_double('ItilBusinessRule::Services::ExecutorConfigs::CustomFieldHandlerFactory').as_stubbed_const)

    allow(field_handler_factory).to receive(:build).and_return(field_handler)
    allow(current_workspace).to receive(:business_rules).and_return(business_rules_relation)
    allow(business_rules_relation).to receive(:by_status).with(:active).and_return(business_rules_relation)
    allow(business_rules_relation).to receive(:where).and_return(filtered_rules)
    allow(Workspace).to receive(:ws_execution_rules_order).and_return(ordered_rules)

    # Mock Blueprint rendering
    allow(ItilBusinessRule::ConfigBlueprint).to receive(:render_as_json)
      .with(ordered_rules, view: :public_api_show)
      .and_return(mock_rules)

    # Mock RulesProcessor
    rules_processor = instance_double('ItilBusinessRule::Services::ExecutorConfigs::RulesProcessor')
    allow(ItilBusinessRule::Services::ExecutorConfigs::RulesProcessor)
      .to receive(:new).with(rules_list: mock_rules).and_return(rules_processor)
    allow(rules_processor).to receive(:process_rules).and_return(processed_rules)
  end

  subject(:form) do
    described_class.new(
      params: params,
      field_handler_factory: field_handler_factory,
      current_workspace: current_workspace
    )
  end

  describe 'initialization' do
    it 'sets instance variables correctly' do
      expect(form.instance_variable_get(:@module_type)).to eq(:problem)
      expect(form.instance_variable_get(:@module_id)).to eq(123)
      expect(form.instance_variable_get(:@form_type)).to eq(:edit_form)
      expect(form.instance_variable_get(:@user_type)).to eq(:agent)
      expect(form.instance_variable_get(:@field_handler_factory)).to eq(field_handler_factory)
      expect(form.instance_variable_get(:@current_workspace)).to eq(current_workspace)
    end

    it 'uses default field handler factory when not provided' do
      default_form = described_class.new(params: params, current_workspace: current_workspace)
      expect(default_form.instance_variable_get(:@field_handler_factory))
        .to eq(ItilBusinessRule::Services::ExecutorConfigs::CustomFieldHandlerFactory)
    end

    it 'uses default current workspace when not provided' do
      allow(Workspace).to receive(:current).and_return(current_workspace)
      default_form = described_class.new(params: params)
      expect(default_form.instance_variable_get(:@current_workspace)).to eq(current_workspace)
    end
  end

  describe '#executor_configs_as_json' do
    it 'raises StandardError as abstract method' do
      expect { form.executor_configs_as_json }
        .to raise_error(StandardError, 'Subclasses must implement executor_configs_as_json')
    end
  end

  describe 'private methods' do
    describe '#load_rules' do
      it 'filters, renders, and processes rules correctly' do
        result = form.send(:load_rules)

        expect(current_workspace).to have_received(:business_rules)
        expect(business_rules_relation).to have_received(:by_status).with(:active)
        expect(business_rules_relation).to have_received(:where).with({
          module_type: 3,
          form_type: [2, 3],
          user_type: [1, 3],
          rule_type: [1, 3]
        })
        expect(Workspace).to have_received(:ws_execution_rules_order)
          .with(filtered_rules, workspace_id: :asc, position: :asc)
        expect(ItilBusinessRule::ConfigBlueprint).to have_received(:render_as_json)
          .with(ordered_rules, view: :public_api_show)
        expect(ItilBusinessRule::Services::ExecutorConfigs::RulesProcessor)
          .to have_received(:new).with(rules_list: mock_rules)
        expect(result).to eq(processed_rules)
      end
    end

    describe '#filter_executor_configs' do

      it 'queries business rules with correct scope' do
        form.send(:filter_executor_configs)

        expect(current_workspace).to have_received(:business_rules)
        expect(business_rules_relation).to have_received(:by_status).with(:active)
      end

      it 'orders results correctly' do
        form.send(:filter_executor_configs)

        expect(Workspace).to have_received(:ws_execution_rules_order)
          .with(filtered_rules, workspace_id: :asc, position: :asc)
      end
    end

    describe '#field_handler' do
      it 'creates field handler with correct params' do
        handler = form.send(:field_handler)

        expect(field_handler_factory).to have_received(:build)
          .with(params: { cf_name_prefix: '', module_id: 123, module_type: :problem })
        expect(handler).to eq(field_handler)
      end

      it 'memoizes field handler' do
        handler1 = form.send(:field_handler)
        handler2 = form.send(:field_handler)

        expect(field_handler_factory).to have_received(:build).once
        expect(handler1).to eq(handler2)
      end
    end
  end

  describe 'parameter handling' do
    context 'with different module types' do
      let(:params) { { module_type: :ticket, module_id: 456, form_type: :new_form, user_type: :requester } }

      before do
        stub_const('ItilBusinessRule::Constants::MODULE_TYPE', { ticket: 1 })
        stub_const('ItilBusinessRule::Constants::FORM_TYPE', { new_form: 1, both: 3 })
        stub_const('ItilBusinessRule::Constants::USER_TYPE', { requester: 2, both: 3 })
      end

      it 'handles different module types correctly' do
        form.send(:filter_executor_configs)

        expect(business_rules_relation).to have_received(:where).with({
          module_type: 1,
          form_type: [1, 3],
          user_type: [2, 3],
          rule_type: [1, 3]
        })
      end
    end

    context 'with nil module_id' do
      let(:params) { { module_type: :problem, module_id: nil, form_type: :edit_form, user_type: :agent } }

      it 'handles nil module_id correctly' do
        handler = form.send(:field_handler)

        expect(field_handler_factory).to have_received(:build)
          .with(params: { cf_name_prefix: '', module_id: nil, module_type: :problem })
        expect(handler).to eq(field_handler)
      end
    end
  end

  describe 'error handling' do
    context 'when business_rules relation fails' do
      before do
        allow(current_workspace).to receive(:business_rules).and_raise(StandardError, 'Database error')
      end

      it 'propagates database errors' do
        expect { form.send(:filter_executor_configs) }
          .to raise_error(StandardError, 'Database error')
      end
    end

    context 'when blueprint rendering fails' do
      before do
        allow(ItilBusinessRule::ConfigBlueprint).to receive(:render_as_json)
          .and_raise(StandardError, 'Blueprint error')
      end

      it 'propagates blueprint errors' do
        expect { form.send(:load_rules) }
          .to raise_error(StandardError, 'Blueprint error')
      end
    end

    context 'when rules processor fails' do
      before do
        rules_processor = instance_double('ItilBusinessRule::Services::ExecutorConfigs::RulesProcessor')
        allow(ItilBusinessRule::Services::ExecutorConfigs::RulesProcessor)
          .to receive(:new).and_return(rules_processor)
        allow(rules_processor).to receive(:process_rules).and_raise(StandardError, 'Processing error')
      end

      it 'propagates processing errors' do
        expect { form.send(:load_rules) }
          .to raise_error(StandardError, 'Processing error')
      end
    end
  end
end
