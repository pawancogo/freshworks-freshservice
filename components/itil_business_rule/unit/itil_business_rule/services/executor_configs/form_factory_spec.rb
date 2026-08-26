# frozen_string_literal: true

require "#{ROOT}/components/itil_business_rule/lib/itil_business_rule/services/executor_configs/form_factory"

RSpec.describe ItilBusinessRule::Services::ExecutorConfigs::FormFactory, type: :unit do
  let(:edit_form_class) { class_double('ItilBusinessRule::Services::ExecutorConfigs::Forms::EditForm') }
  let(:new_form_class) { class_double('ItilBusinessRule::Services::ExecutorConfigs::Forms::NewForm') }
  let(:edit_form_instance) { instance_double('ItilBusinessRule::Services::ExecutorConfigs::Forms::EditForm') }
  let(:new_form_instance) { instance_double('ItilBusinessRule::Services::ExecutorConfigs::Forms::NewForm') }
  let(:workspace) { double('Workspace', id: 123) }

  before do
    stub_const('ItilBusinessRule::Services::ExecutorConfigs::Forms::EditForm', edit_form_class)
    stub_const('ItilBusinessRule::Services::ExecutorConfigs::Forms::NewForm', new_form_class)
    stub_const('Workspace', Class.new) unless defined?(Workspace)
    allow(Workspace).to receive(:current).and_return(workspace)
  end

  describe 'constants' do
    describe 'MODULE_NAME_TO_CLASS_MAP' do
      it 'maps edit_form to EditForm class name' do
        expect(described_class::MODULE_NAME_TO_CLASS_MAP[:edit_form]).to eq('ItilBusinessRule::Services::ExecutorConfigs::Forms::EditForm')
      end

      it 'maps new_form to NewForm class name' do
        expect(described_class::MODULE_NAME_TO_CLASS_MAP[:new_form]).to eq('ItilBusinessRule::Services::ExecutorConfigs::Forms::NewForm')
      end

      it 'has correct number of mappings' do
        expect(described_class::MODULE_NAME_TO_CLASS_MAP.keys.size).to eq(2)
      end
    end
  end

  describe '.build' do
    context 'when form_type is edit_form' do
      let(:params) { { form_type: :edit_form, module_type: :problem, user_type: :agent } }

      before do
        allow(edit_form_class).to receive(:new).and_return(edit_form_instance)
      end

      it 'instantiates EditForm class' do
        expect(edit_form_class).to receive(:new).with(params: params, current_workspace: workspace)
        described_class.build(params)
      end

      it 'returns EditForm instance' do
        result = described_class.build(params)
        expect(result).to eq(edit_form_instance)
      end

      it 'passes current workspace to form' do
        expect(edit_form_class).to receive(:new).with(hash_including(current_workspace: workspace))
        described_class.build(params)
      end
    end

    context 'when form_type is new_form' do
      let(:params) { { form_type: :new_form, module_type: :problem, user_type: :requester } }

      before do
        allow(new_form_class).to receive(:new).and_return(new_form_instance)
      end

      it 'instantiates NewForm class' do
        expect(new_form_class).to receive(:new).with(params: params, current_workspace: workspace)
        described_class.build(params)
      end

      it 'returns NewForm instance' do
        result = described_class.build(params)
        expect(result).to eq(new_form_instance)
      end

      it 'passes current workspace to form' do
        expect(new_form_class).to receive(:new).with(hash_including(current_workspace: workspace))
        described_class.build(params)
      end
    end

    context 'when form_type is not mapped' do
      let(:params) { { form_type: :invalid_form } }

      it 'raises TypeError for unmapped form type' do
        expect { described_class.build(params) }.to raise_error(TypeError, /no implicit conversion of nil into String/)
      end
    end

    context 'when form_type is nil' do
      let(:params) { { form_type: nil } }

      it 'raises TypeError for nil form_type' do
        expect { described_class.build(params) }.to raise_error(TypeError, /no implicit conversion of nil into String/)
      end
    end

    context 'when form_type is missing' do
      let(:params) { { module_type: :problem } }

      it 'raises TypeError for missing form_type' do
        expect { described_class.build(params) }.to raise_error(TypeError, /no implicit conversion of nil into String/)
      end
    end
  end

  describe 'class method behavior' do
    it 'is a class method' do
      expect(described_class).to respond_to(:build)
    end

    it 'does not have instance methods defined' do
      expect(described_class.instance_methods(false)).to be_empty
    end
  end

  describe 'Object.const_get usage' do
    let(:params) { { form_type: :edit_form } }

    it 'uses Object.const_get to resolve class from string' do
      expect(Object).to receive(:const_get).with('ItilBusinessRule::Services::ExecutorConfigs::Forms::EditForm').and_return(edit_form_class)
      allow(edit_form_class).to receive(:new).and_return(edit_form_instance)

      described_class.build(params)
    end
  end

  describe 'parameter handling' do
    let(:complex_params) do
      {
        form_type: :edit_form,
        module_type: :problem,
        module_id: 123,
        user_type: :agent,
        additional_data: { key: 'value' }
      }
    end

    before do
      allow(edit_form_class).to receive(:new).and_return(edit_form_instance)
    end

    it 'passes all parameters to the form constructor' do
      expect(edit_form_class).to receive(:new).with(
        params: complex_params,
        current_workspace: workspace
      )

      described_class.build(complex_params)
    end

    it 'preserves parameter integrity' do
      original_params = complex_params.dup
      described_class.build(complex_params)

      expect(complex_params).to eq(original_params)
    end
  end

  describe 'workspace handling' do
    context 'when Workspace.current returns nil' do
      before do
        allow(Workspace).to receive(:current).and_return(nil)
        allow(edit_form_class).to receive(:new).and_return(edit_form_instance)
      end

      let(:params) { { form_type: :edit_form } }

      it 'passes nil workspace to form' do
        expect(edit_form_class).to receive(:new).with(
          params: params,
          current_workspace: nil
        )

        described_class.build(params)
      end
    end

    context 'when Workspace.current raises error' do
      before do
        allow(Workspace).to receive(:current).and_raise(StandardError, 'Workspace error')
      end

      let(:params) { { form_type: :edit_form } }

      it 'propagates workspace error' do
        expect { described_class.build(params) }.to raise_error(StandardError, 'Workspace error')
      end
    end
  end

  describe 'edge cases' do
    context 'with string form_type' do
      let(:params) { { form_type: 'edit_form' } }

      it 'handles string form_type that does not match symbol keys' do
        expect { described_class.build(params) }.to raise_error(TypeError, /no implicit conversion of nil into String/)
      end
    end

    context 'with symbol form_type that exists' do
      let(:params) { { form_type: :edit_form } }

      before do
        allow(edit_form_class).to receive(:new).and_return(edit_form_instance)
      end

      it 'successfully builds form with symbol form_type' do
        result = described_class.build(params)
        expect(result).to eq(edit_form_instance)
      end
    end
  end
end
