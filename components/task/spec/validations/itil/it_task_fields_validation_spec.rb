# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Itil::ItTaskFieldsValidation, type: :unit do
  let(:task_form) do
    double(
      'Itil::ItTaskForm',
      flat_fields: [],
      flat_fields_by_id: {},
      valid_formula_operand_field_names_set: Set.new
    )
  end
  let(:cname) { 'ticket_task_fields' }

  before do
    allow(task_form).to receive(:flat_fields).and_return([])
  end

  # Helper: build a minimal formula-field hash
  def formula_field_hash(overrides = {})
    {
      'id'           => nil,
      'action'       => 'create',
      'label'        => 'Compute Me',
      'type'         => Itil::ItTaskFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text],
      'placeholder'  => '',
      'required'     => false,
      'field_options' => { 'formula' => 'true', 'expr' => "concat('hello ', {{title}})" }
    }.merge(overrides)
  end

  # Helper: enable feature flags so formula validation runs
  def enable_formula_feature
    allow(Account.current).to receive(:features_included?).with(:formula_attachment_fields).and_return(true)
    allow(Account.current).to receive(:itsm_task_new_field_types?).and_return(true)
  end

  def make_validation(fields, action: 'update')
    params = { cname => fields.to_json }
    described_class.new(params, task_form, cname: cname)
  end

  # ---------------------------------------------------------------------------
  # Basic cases
  # ---------------------------------------------------------------------------

  describe '#valid?' do
    it 'returns true for empty fields' do
      validation = make_validation([])
      expect(validation).to be_valid
    end

    it 'skips validation for deleted fields (action: delete without deleted flag)' do
      field = { 'id' => '1', 'action' => 'delete', 'label' => 'To Remove',
                'type' => 1004, 'field_options' => {} }
      validation = make_validation([field])
      expect(validation).to be_valid
    end
  end

  # ---------------------------------------------------------------------------
  # Feature flag gate
  # ---------------------------------------------------------------------------

  describe 'formula feature flag' do
    context 'when formula_attachment_fields is disabled' do
      before do
        allow(Account.current).to receive(:features_included?).with(:formula_attachment_fields).and_return(false)
        allow(Account.current).to receive(:itsm_task_new_field_types?).and_return(true)
      end

      it 'rejects a formula field with formula_fields_not_supported error' do
        validation = make_validation([formula_field_hash('action' => 'create')])
        expect(validation).not_to be_valid
        expect(validation.errors).to include(I18n.t('custom_fields.formula_fields_not_supported'))
      end

      it 'passes a non-formula custom field through unchanged' do
        field = { 'id' => '1', 'action' => 'edit', 'label' => 'Normal', 'type' => 1004, 'field_options' => {} }
        validation = make_validation([field])
        expect(validation).to be_valid
      end
    end

    context 'when itsm_task_new_field_types? is disabled' do
      before do
        allow(Account.current).to receive(:features_included?).with(:formula_attachment_fields).and_return(true)
        allow(Account.current).to receive(:itsm_task_new_field_types?).and_return(false)
      end

      it 'rejects formula fields' do
        validation = make_validation([formula_field_hash])
        expect(validation).not_to be_valid
        expect(validation.errors).to include(I18n.t('custom_fields.formula_fields_not_supported'))
      end
    end
  end

  # ---------------------------------------------------------------------------
  # Invalid field type
  # ---------------------------------------------------------------------------

  describe 'invalid field type on create' do
    it 'adds invalid_field_type error for an unrecognised type code' do
      field = { 'action' => 'create', 'label' => 'Bad', 'type' => 9999, 'field_options' => {} }
      validation = make_validation([field])
      expect(validation).not_to be_valid
      expect(validation.errors).to include(I18n.t('custom_fields.invalid_field_type'))
    end

    it 'does not fire for an edit action (not a create)' do
      field = { 'id' => '1', 'action' => 'edit', 'label' => 'OK', 'type' => 9999, 'field_options' => {} }
      validation = make_validation([field])
      # Type validation only fires on create; edit passes through
      expect(validation.errors).not_to include(I18n.t('custom_fields.invalid_field_type'))
    end
  end

  # ---------------------------------------------------------------------------
  # Formula field cannot be mandatory
  # ---------------------------------------------------------------------------

  describe 'formula field cannot be mandatory' do
    before { enable_formula_feature }

    it 'is invalid when required: true is set on a formula field' do
      field = formula_field_hash('action' => 'update', 'id' => 'uuid-1', 'required' => true)
      allow(task_form).to receive(:flat_fields).and_return([
        double('ExistingField', id: 'uuid-1', type: field['type'], formula_field?: true,
               field_options: { 'formula' => 'true', 'expr' => "concat('hi', {{title}})" })
      ])
      allow(task_form).to receive(:flat_fields_by_id).and_return({ 'uuid-1' => double(type: field['type']) })
      allow(task_form).to receive(:valid_formula_operand_field_names_set).and_return(Set.new)

      validation = make_validation([field], action: 'update')
      expect(validation).not_to be_valid
      expect(validation.errors.first).to include('cannot be mandatory')
    end

    it 'is valid when required: false (default)' do
      field = formula_field_hash('action' => 'update', 'id' => 'uuid-2', 'required' => false)
      allow(task_form).to receive(:flat_fields_by_id).and_return({})
      allow(task_form).to receive(:valid_formula_operand_field_names_set).and_return(Set.new(%w[title]))

      validation = make_validation([field], action: 'update')
      # Expression validation may still fail; we only assert the mandatory error is absent
      expect(validation.errors).not_to include(include('cannot be mandatory'))
    end
  end

  # ---------------------------------------------------------------------------
  # Placeholder must be empty
  # ---------------------------------------------------------------------------

  describe 'formula field placeholder must be empty' do
    before { enable_formula_feature }

    it 'rejects a formula field that has a non-empty placeholder' do
      field = formula_field_hash(
        'action'      => 'update',
        'id'          => 'uuid-3',
        'placeholder' => 'Enter value here'
      )
      allow(task_form).to receive(:flat_fields_by_id).and_return({})
      allow(task_form).to receive(:valid_formula_operand_field_names_set).and_return(Set.new)

      validation = make_validation([field], action: 'update')
      expect(validation).not_to be_valid
      expect(validation.errors.first).to include('Placeholder must be empty')
    end
  end

  # ---------------------------------------------------------------------------
  # Expression blank → validation error
  # ---------------------------------------------------------------------------

  describe 'formula expression cannot be blank' do
    before { enable_formula_feature }

    it 'blocks save when expr is blank' do
      field = formula_field_hash(
        'action'       => 'update',
        'id'           => 'uuid-4',
        'field_options' => { 'formula' => 'true', 'expr' => '' }
      )
      allow(task_form).to receive(:flat_fields_by_id).and_return({})
      allow(task_form).to receive(:valid_formula_operand_field_names_set).and_return(Set.new)

      validation = make_validation([field], action: 'update')
      expect(validation).not_to be_valid
      expect(validation.errors.first).to include('Expression is required')
    end
  end

  # ---------------------------------------------------------------------------
  # Output type immutability
  # ---------------------------------------------------------------------------

  describe 'output type cannot be changed after creation' do
    before { enable_formula_feature }

    it 'blocks update when field type differs from the existing field type' do
      original_type = Itil::ItTaskFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text]
      new_type      = Itil::ItTaskFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_decimal]

      field = formula_field_hash('action' => 'update', 'id' => 'uuid-5', 'type' => new_type)
      existing_field = double('ExistingF', id: 'uuid-5', type: original_type)
      allow(task_form).to receive(:flat_fields_by_id).and_return({ 'uuid-5' => existing_field })
      allow(task_form).to receive(:valid_formula_operand_field_names_set).and_return(Set.new)

      validation = make_validation([field], action: 'update')
      expect(validation).not_to be_valid
      expect(validation.errors.first).to include('Field type cannot be changed')
    end

    it 'is valid when field type stays the same' do
      type = Itil::ItTaskFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text]
      field = formula_field_hash('action' => 'update', 'id' => 'uuid-6', 'type' => type)
      existing_field = double('ExistingF', id: 'uuid-6', type: type)
      allow(task_form).to receive(:flat_fields_by_id).and_return({ 'uuid-6' => existing_field })
      allow(task_form).to receive(:valid_formula_operand_field_names_set).and_return(Set.new(%w[title]))

      validation = make_validation([field], action: 'update')
      expect(validation.errors).not_to include(include('Field type cannot be changed'))
    end
  end

  # ---------------------------------------------------------------------------
  # Deleting a field referenced in another formula
  # ---------------------------------------------------------------------------

  describe 'deleting a field referenced in a formula' do
    before { enable_formula_feature }

    let(:referenced_field_name) { 'cf_some_field' }

    def setup_referenced_form_field
      # Simulate another formula field that references cf_some_field in its expression
      formula_field = double(
        'FormulaF',
        formula_field?: true,
        field_options: { 'expr' => "{{#{referenced_field_name}}}" }
      )
      allow(task_form).to receive(:flat_fields).and_return([formula_field])
      allow(task_form).to receive(:flat_fields_by_id).and_return({})
    end

    it 'blocks deletion of a field referenced in a formula and adds an error' do
      setup_referenced_form_field

      field = { 'name' => referenced_field_name, 'deleted' => true, 'label' => 'Ref Field',
                'type' => 1004, 'field_options' => {} }
      validation = make_validation([field], action: 'update')

      expect(validation).not_to be_valid
      expect(validation.errors.first).to include("can't be deleted since it's used")
    end

    it 'allows deletion of a field NOT referenced in any formula' do
      unreferenced_formula = double(
        'UnrelatedFormulaF',
        formula_field?: true,
        field_options: { 'expr' => "concat('hello', {{title}})" }
      )
      allow(task_form).to receive(:flat_fields).and_return([unreferenced_formula])
      allow(task_form).to receive(:flat_fields_by_id).and_return({})

      field = { 'name' => 'cf_unrelated', 'deleted' => true, 'label' => 'Unref Field',
                'type' => 1004, 'field_options' => {} }
      validation = make_validation([field], action: 'update')
      expect(validation).to be_valid
    end

    it 'allows deletion on a create-action payload (referenced check skipped for create)' do
      setup_referenced_form_field

      field = { 'name' => referenced_field_name, 'deleted' => true, 'label' => 'Ref Field',
                'type' => 1004, 'field_options' => {} }
      validation = make_validation([field], action: 'create')
      expect(validation.valid?('create')).to be true
    end

    it 'does not raise when @formula_referenced_field_names is nil (feature disabled path)' do
      allow(Account.current).to receive(:features_included?).with(:formula_attachment_fields).and_return(false)
      allow(Account.current).to receive(:itsm_task_new_field_types?).and_return(true)

      field = { 'name' => 'cf_some_field', 'deleted' => true, 'label' => 'Field',
                'type' => 1004, 'field_options' => {} }
      expect { make_validation([field], action: 'update').valid? }.not_to raise_error
    end
  end

  # ---------------------------------------------------------------------------
  # private_api? helper
  # ---------------------------------------------------------------------------

  describe '#private_api?' do
    it 'always returns true (task admin API is always private)' do
      validation = described_class.new({ cname => [].to_json }, task_form, cname: cname)
      expect(validation.send(:private_api?)).to eq(true)
    end
  end

  # ---------------------------------------------------------------------------
  # Archiving is not a task form field concept
  # ---------------------------------------------------------------------------

  describe 'field_being_archived? is not checked for task fields' do
    before { enable_formula_feature }

    it 'does NOT treat field_options archived:true as a blocked operation' do
      # Task form fields have no archived state; such a payload is treated as a
      # normal field update and passes through to formula/type validation.
      field = { 'id' => 'uuid-arch', 'label' => 'Field', 'type' => 1004,
                'field_options' => { 'archived' => 'true' } }
      allow(task_form).to receive(:flat_fields_by_id).and_return({})
      validation = make_validation([field], action: 'update')
      # No deletion-reference error; field is validated normally as a non-formula field
      expect(validation.errors).not_to include(include("can't be deleted since it's used"))
    end
  end

  # ---------------------------------------------------------------------------
  # validate_referenced_field_deletion (unit-level)
  # ---------------------------------------------------------------------------

  describe '#validate_referenced_field_deletion' do
    before { enable_formula_feature }

    it 'returns false and adds no error when field is not referenced' do
      allow(task_form).to receive(:flat_fields).and_return([])
      field_hash = { 'name' => 'cf_any', 'type' => 1004, 'field_options' => {} }
      validation = described_class.new({ cname => [].to_json }, task_form, cname: cname)
      validation.valid?('update')
      result = validation.send(:validate_referenced_field_deletion, field_hash)
      expect(result).to eq(false)
      expect(validation.errors).to be_empty
    end

    it 'returns true and records an error when field is referenced' do
      formula_field = double('F', formula_field?: true, field_options: { 'expr' => '{{cf_target}}' })
      allow(task_form).to receive(:flat_fields).and_return([formula_field])
      field_hash = { 'name' => 'cf_target', 'type' => 1004, 'field_options' => {} }

      validation = described_class.new({ cname => [].to_json }, task_form, cname: cname)
      validation.valid?('update')
      result = validation.send(:validate_referenced_field_deletion, field_hash)
      expect(result).to eq(true)
      expect(validation.errors.first).to include("can't be deleted since it's used")
    end
  end

  # ---------------------------------------------------------------------------
  # clone_operation?
  # ---------------------------------------------------------------------------

  describe '#clone_operation?' do
    it 'always returns false (task does not support clone)' do
      validation = described_class.new({ cname => [].to_json }, task_form, cname: cname)
      expect(validation.send(:clone_operation?)).to eq(false)
    end
  end

  # ---------------------------------------------------------------------------
  # formula_referenced_field_name – no account_id suffix for task
  # ---------------------------------------------------------------------------

  describe '#formula_referenced_field_name' do
    it 'returns the operand name unchanged (no account_id suffix)' do
      validation = described_class.new({ cname => [].to_json }, task_form, cname: cname)
      expect(validation.send(:formula_referenced_field_name, 'cf_my_field')).to eq('cf_my_field')
    end
  end

  # ---------------------------------------------------------------------------
  # formula_default_operands – task uses task-specific operands
  # ---------------------------------------------------------------------------

  describe '#formula_default_operands' do
    it 'returns the task DEFAULT_FORMULA_OPERANDS' do
      validation = described_class.new({ cname => [].to_json }, task_form, cname: cname)
      expect(validation.send(:formula_default_operands)).to eq(Itil::ItTaskFormField::DEFAULT_FORMULA_OPERANDS)
    end

    it 'includes task-specific operands like planned_start_date' do
      validation = described_class.new({ cname => [].to_json }, task_form, cname: cname)
      expect(validation.send(:formula_default_operands)).to include('planned_start_date', 'due_date', 'title')
    end
  end

  # ---------------------------------------------------------------------------
  # parsed_fields_from_params – both JSON string and array
  # ---------------------------------------------------------------------------

  describe '#parsed_fields_from_params' do
    it 'parses a JSON string correctly' do
      fields = [{ 'label' => 'F1' }]
      params = { cname => fields.to_json }
      validation = described_class.new(params, task_form, cname: cname)
      expect(validation.fields).to eq(fields)
    end

    it 'accepts an array directly without re-parsing' do
      fields = [{ 'label' => 'F2' }]
      params = { cname => fields }
      validation = described_class.new(params, task_form, cname: cname)
      expect(validation.fields).to eq(fields)
    end

    it 'returns empty array when param key is blank' do
      validation = described_class.new({}, task_form, cname: cname)
      expect(validation.fields).to eq([])
    end
  end
end
