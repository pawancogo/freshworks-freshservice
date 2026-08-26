# frozen_string_literal: true

RSpec.describe 'Shared::Services::ConditionFilters::Base', type: :unit do
  # Define mock modules and classes before requiring the source file
  # These are scoped to this spec file only and won't affect other specs
  module TestWorkspace
    module Services
      class PublicInterface
        def workspace_choices_for_business_rules(*args)
          # Mock method
        end

        def non_business_workspace_ids(*args)
          # Mock method
        end
      end
    end
  end

  # Require the source file after setting up mocks
  require "#{ROOT}/lib/shared/services/condition_filters/base"

  let(:described_class) { Shared::Services::ConditionFilters::Base }

  let(:fields_data_service) { class_double('Shared::Services::ConditionFilters::FieldsDataService') }
  let(:fields_presenter_service) { class_double('Shared::Services::ConditionFilters::FieldsPresenterService') }
  let(:workspace_interface_class) { class_double('TestWorkspace::Services::PublicInterface') }
  let(:workspace_interface_instance) { double('TestWorkspace::Services::PublicInterface') }

  before do
    allow(workspace_interface_class).to receive(:new).and_return(workspace_interface_instance)
  end

  subject(:service) do
    described_class.new(
      fields_data_service: fields_data_service,
      fields_presenter_service: fields_presenter_service,
      workspace_interface: workspace_interface_class
    )
  end

  describe '#conditions_data' do
    it 'raises NoMethodError (abstract)' do
      expect { service.conditions_data }.to raise_error(NoMethodError)
    end
  end

  describe '#basic_data' do
    it 'initializes @module_data with defaults' do
      stub_const('I18n', Module.new) unless defined?(I18n)
      allow(service).to receive(:module_name).and_return(:problem)
      expect(I18n).to receive(:t).with('js_translations.business_rules/filter_component.problem'.tr('/', '.')).and_call_original.at_most(0)
      # Provide explicit label to avoid depending on I18n backend
      allow(service).to receive(:module_label).and_return('Problem Label')

      service.send(:basic_data)

      data = service.instance_variable_get(:@module_data)
      expect(data).to eq({ name: :problem, label: 'Problem Label', multilevel: true, choices: [] })
    end
  end

  describe '#fields_detailed_info' do
    it 'builds field services and post-processes non-blank field infos' do
      allow(service).to receive(:module_name).and_return(:problem)

      presenter1 = double('Presenter1')
      presenter2 = double('Presenter2')
      allow(fields_presenter_service).to receive(:build).with(field: :f1, module_name: :problem).and_return(presenter1)
      allow(fields_presenter_service).to receive(:build).with(field: :f2, module_name: :problem).and_return(presenter2)

      fsvc1 = instance_double('FieldsDataService1', field_info: double('FI1', blank?: true))
      fsvc2_info = double('FI2', blank?: false)
      fsvc2 = instance_double('FieldsDataService2', field_info: fsvc2_info)
      expect(fields_data_service).to receive(:new).with(field: presenter1, module_name: :problem).and_return(fsvc1)
      expect(fields_data_service).to receive(:new).with(field: presenter2, module_name: :problem).and_return(fsvc2)

      expect(service).to receive(:post_process_field_info).with(fsvc2_info)

      service.send(:fields_detailed_info, [:f1, :f2])
    end
  end

  describe '#post_process_field_info' do
    it 'pushes field info to choices' do
      service.instance_variable_set(:@module_data, { choices: [] })
      info = { key: 'v' }
      service.send(:post_process_field_info, info)
      expect(service.instance_variable_get(:@module_data)[:choices]).to eq([info])
    end
  end

  describe '#push_field_info_to_choices' do
    it 'appends to @module_data[:choices]' do
      service.instance_variable_set(:@module_data, { choices: [] })
      info = { id: 1 }
      service.send(:push_field_info_to_choices, info)
      expect(service.instance_variable_get(:@module_data)[:choices]).to eq([info])
    end
  end

  describe '#module_name' do
    it 'raises NoMethodError (abstract)' do
      expect { service.send(:module_name) }.to raise_error(NoMethodError)
    end
  end

  describe '#current_module' do
    it 'returns module_name' do
      allow(service).to receive(:module_name).and_return(:problem)
      expect(service.send(:current_module)).to eq(:problem)
    end
  end

  describe '#module_label' do
    it 'translates using I18n with the correct key' do
      stub_const('I18n', Module.new) unless defined?(I18n)
      allow(service).to receive(:module_name).and_return(:asset)
      expect(I18n).to receive(:t).with('js_translations.business_rules.filter_component.asset').and_return('Asset Label')
      expect(service.send(:module_label)).to eq('Asset Label')
    end
  end

  describe '#fields_in_module' do
    it 'returns empty by default' do
      expect(service.send(:fields_in_module)).to eq([])
    end
  end

  describe '#meta_fields_present?' do
    it 'returns false by default' do
      expect(service.send(:meta_fields_present?)).to eq(false)
    end
  end

  describe '#meta_fields_detailed_info' do
    it 'raises NoMethodError (abstract)' do
      expect { service.send(:meta_fields_detailed_info) }.to raise_error(NoMethodError)
    end
  end

  describe '#field_presenter' do
    it 'delegates to fields_presenter_service.build with field and current_module' do
      allow(service).to receive(:module_name).and_return(:problem)
      expect(fields_presenter_service).to receive(:build).with(field: :custom_field, module_name: :problem).and_return(:presented)
      expect(service.send(:field_presenter, :custom_field)).to eq(:presented)
    end
  end

  describe '#load_conditions' do
    it 'loads fields and meta fields when present and returns @module_data' do
      expect(service).to receive(:basic_data) { service.instance_variable_set(:@module_data, { seed: true }) }
      expect(service).to receive(:fields_in_module).and_return([:f1])
      expect(service).to receive(:fields_detailed_info).with([:f1])
      expect(service).to receive(:meta_fields_present?).and_return(true)
      expect(service).to receive(:meta_fields_detailed_info)

      expect(service.send(:load_conditions)).to eq({ seed: true })
    end

    it 'skips meta fields when meta_fields_present? is false' do
      expect(service).to receive(:basic_data) { service.instance_variable_set(:@module_data, { seed: true }) }
      expect(service).to receive(:fields_in_module).and_return([:f1, :f2])
      expect(service).to receive(:fields_detailed_info).with([:f1, :f2])
      expect(service).to receive(:meta_fields_present?).and_return(false)
      expect(service).not_to receive(:meta_fields_detailed_info)

      expect(service.send(:load_conditions)).to eq({ seed: true })
    end
  end

  describe '#workspace_meta_info' do
    let(:workspace_choices) { { 1 => 'Workspace 1', 2 => 'Workspace 2' } }
    let(:workspace_label) { 'Workspace Label' }

    before do
      service.instance_variable_set(:@module_data, { choices: [] })
      stub_const('Workspace', Class.new) unless defined?(Workspace)
      stub_const('CustomTranslate', Class.new) unless defined?(CustomTranslate)
    end

    context 'when Workspace.current.global_workspace? is false' do
      it 'returns early without processing workspace info' do
        current_workspace = double('Workspace')
        allow(Workspace).to receive(:current).and_return(current_workspace)
        allow(current_workspace).to receive(:global_workspace?).and_return(false)

        expect(service).not_to receive(:filtered_workspace_choices)
        expect(CustomTranslate).not_to receive(:by_strategy)
        expect(service).not_to receive(:push_field_info_to_choices)

        result = service.send(:workspace_meta_info)

        expect(result).to be_nil
        expect(service.instance_variable_get(:@module_data)[:choices]).to eq([])
      end
    end

    context 'when Workspace.current.global_workspace? is true' do
      let(:current_workspace) { double('Workspace') }

      before do
        allow(Workspace).to receive(:current).and_return(current_workspace)
        allow(current_workspace).to receive(:global_workspace?).and_return(true)
        allow(CustomTranslate).to receive(:by_strategy).with('problem_fields.fields.workspace').and_return(workspace_label)
        allow(service).to receive(:filtered_workspace_choices).and_return(workspace_choices)
      end

      context 'when module_name is :current_user' do
        it 'uses workspace_ids as condition name and pushes workspace info to choices' do
          allow(service).to receive(:module_name).and_return(:current_user)

          service.send(:workspace_meta_info)

          choices = service.instance_variable_get(:@module_data)[:choices]
          expect(choices.length).to eq(1)
          expect(choices.first).to eq({
            name: 'workspace_ids',
            label: workspace_label,
            field_type: 'ws_operator_list',
            dom_type: 'dropdown_blank',
            choices: workspace_choices
          })
        end
      end

      context 'when module_name is not :current_user' do
        it 'uses workspace_id as condition name and pushes workspace info to choices' do
          allow(service).to receive(:module_name).and_return(:problem)

          service.send(:workspace_meta_info)

          choices = service.instance_variable_get(:@module_data)[:choices]
          expect(choices.length).to eq(1)
          expect(choices.first).to eq({
            name: 'workspace_id',
            label: workspace_label,
            field_type: 'ws_operator_list',
            dom_type: 'dropdown_blank',
            choices: workspace_choices
          })
        end

        it 'handles string module_name correctly' do
          allow(service).to receive(:module_name).and_return('asset')

          service.send(:workspace_meta_info)

          choices = service.instance_variable_get(:@module_data)[:choices]
          expect(choices.length).to eq(1)
          expect(choices.first[:name]).to eq('workspace_id')
        end
      end

      it 'calls CustomTranslate.by_strategy with correct key' do
        allow(service).to receive(:module_name).and_return(:problem)
        expect(CustomTranslate).to receive(:by_strategy).with('problem_fields.fields.workspace').and_return(workspace_label)

        service.send(:workspace_meta_info)
      end

      it 'calls filtered_workspace_choices to get workspace choices' do
        allow(service).to receive(:module_name).and_return(:problem)
        expect(service).to receive(:filtered_workspace_choices).and_return(workspace_choices)

        service.send(:workspace_meta_info)
      end

      it 'pushes workspace info to choices via push_field_info_to_choices' do
        allow(service).to receive(:module_name).and_return(:problem)
        expect(service).to receive(:push_field_info_to_choices).with(
          hash_including(
            name: 'workspace_id',
            label: workspace_label,
            field_type: 'ws_operator_list',
            dom_type: 'dropdown_blank',
            choices: workspace_choices
          )
        )

        service.send(:workspace_meta_info)
      end
    end
  end

  describe '#filtered_workspace_choices' do
    let(:workspace_choices) { { 1 => 'Workspace 1', 2 => 'Workspace 2' } }

    it 'calls workspace_choices_for_business_rules on workspace_interface' do
      expect(workspace_interface_instance).to receive(:workspace_choices_for_business_rules).and_return(workspace_choices)

      result = service.send(:filtered_workspace_choices)

      expect(result).to eq(workspace_choices)
    end

    it 'returns the result from workspace_interface' do
      allow(workspace_interface_instance).to receive(:workspace_choices_for_business_rules).and_return(workspace_choices)

      result = service.send(:filtered_workspace_choices)

      expect(result).to eq(workspace_choices)
    end
  end
end
