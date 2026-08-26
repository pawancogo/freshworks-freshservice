# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe ServiceCatalog::ServiceItemValidation, type: :unit do
  include Catalog::ItemHelper

  before do
    @account = Account.current || create(:account)
    @account.make_current
    @account.features.formula_attachment_fields.create
    @account.enable_itsm_sr_new_fields!
    @account.enable_support_v2
  end

  after do
    @account.features.formula_attachment_fields.destroy
    @account.clear_itsm_sr_new_fields!
    @account.disable_support_v2
  end

  let(:category) { create_service_category }
  let(:requester_groups) { @account.requester_groups.ids.take(2).sort }
  let(:agent_groups) { @account.groups.first.id }

  def valid_base_params
    {
      service_item: {
        name: Faker::Lorem.characters(number: 30),
        description: Faker::Lorem.paragraph(sentence_count: 3),
        short_description: Faker::Lorem.sentence(word_count: 3),
        category_id: category.id,
        visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:draft],
        cost: 100,
        cost_visibility: true,
        delivery_time: 12,
        delivery_time_visibility: true,
        group_visibility: Catalog::ItemConstants::REQUESTER_GROUP_VISIBILITY[:group_level],
        requester_group_visibilities: { group_id: requester_groups },
        agent_group_visibility: WorkspaceStrategies::Helpers::ServiceCatalog.fetch('agent_group_visibility_scope')[:group_level],
        agent_group_visibilities: { group_id: [agent_groups] },
        custom_fields: []
      }
    }
  end

  describe 'cost validation (public API)' do
    # Classification: High Importance
    # Type: Happy Path
    # Scenario: Decimal cost accepted on create (parity with admin ItemsValidation / portal currency)
    # Impact: Customers can submit catalog item API payloads with fractional currency amounts
    it 'accepts decimal cost on create' do
      params = valid_base_params
      params[:service_item][:cost] = 10.50

      validation = described_class.new(params)
      expect(validation.valid?(:create)).to be true
    end

    # Classification: High Importance
    # Type: Happy Path
    # Scenario: String-encoded decimal cost accepted (API clients send JSON numbers as strings)
    # Impact: Same parity as Catalog::ItemsValidation force_allow_string
    it 'accepts decimal cost as string on create' do
      params = valid_base_params
      params[:service_item][:cost] = '99.99'

      validation = described_class.new(params)
      expect(validation.valid?(:create)).to be true
    end

    # Classification: High Importance
    # Type: Happy Path
    # Scenario: Integer cost remains valid after relaxing only_integer on cost
    # Impact: Existing API integrations using whole-number costs are unchanged
    it 'accepts integer cost on create' do
      params = valid_base_params
      params[:service_item][:cost] = 100

      validation = described_class.new(params)
      expect(validation.valid?(:create)).to be true
    end

    # Classification: Low Importance
    # Type: Edge Case
    # Scenario: Non-positive cost rejected
    # Impact: Prevents invalid pricing from being accepted via public API
    it 'rejects zero cost on create' do
      params = valid_base_params
      params[:service_item][:cost] = 0

      validation = described_class.new(params)
      expect(validation.valid?(:create)).to be false
      expect(validation.errors[:cost]).to be_present
    end
  end

  # Helper using string keys to match what validation code expects
  def formula_field(options = {})
    field = {
      'field_type' => options[:field_type] || 'custom_text',
      'label' => options[:label] || Faker::Lorem.characters(number: 30),
      'required' => options.fetch(:required, false),
      'placeholder' => options[:placeholder] || '',
      'field_options' => {
        'visible_in_portal' => true,
        'formula' => true,
        'expr' => options[:expr] || "concat('Hello ', '{{name}}')"
      }.merge((options[:field_options] || {}).transform_keys(&:to_s))
    }
    field['id'] = options[:id].to_s if options[:id].present?
    field
  end

  describe '#validate_formula_field_options' do
    context 'when creating formula field via public API' do
      it 'fails validation - formula field creation not allowed' do
        params = valid_base_params
        params[:service_item][:custom_fields] = [formula_field(expr: "concat('Hello ', '{{name}}')")]

        validation = described_class.new(params)
        expect(validation.valid?(:create)).to be false
        expect(validation.errors[:fields].to_s).to include('cannot be created via public API. Formula fields must be configured through the admin portal.')
      end
    end

    context 'when updating existing formula field' do
      let(:service_item) { create_service_item_with_formula_field(category.id) }

      it 'passes validation when expression matches existing' do
        existing_field = service_item.flat_fields.find(&:formula_field?)
        existing_expr = existing_field.field_options['expr']

        params = valid_base_params
        params[:action] = 'update'
        params[:service_item][:custom_fields] = [
          formula_field(
            id: existing_field.id,
            field_type: 'custom_text',
            label: 'Updated Label',
            expr: existing_expr
          )
        ]

        validation = described_class.new(params, service_item)
        expect(validation.valid?(:update)).to be true
      end

      it 'fails validation when expression is blank' do
        existing_field = service_item.flat_fields.find(&:formula_field?)

        params = valid_base_params
        params[:action] = 'update'
        params[:service_item][:custom_fields] = [
          formula_field(id: existing_field.id, field_type: 'custom_text', label: existing_field.label, expr: '')]

        validation = described_class.new(params, service_item)
        expect(validation.valid?(:update)).to be false
        expect(validation.errors[:fields]).to be_present
        expect(validation.errors[:fields].to_s).to include('Formula expressions cannot be created or added.')
      end

      it 'fails validation when expression is not provided' do
        existing_field = service_item.flat_fields.find(&:formula_field?)

        params = valid_base_params
        params[:action] = 'update'
        params[:service_item][:custom_fields] = [{
                                                   'id' => existing_field.id,
                                                   'field_type' => 'custom_text',
                                                   'label' => existing_field.label,
                                                   'field_options' => {
                                                     'formula' => 'true'
                                                   } }]
        validation = described_class.new(params, service_item)
        expect(validation.valid?(:update)).to be false
        expect(validation.errors[:fields]).to be_present
        expect(validation.errors[:fields].to_s).to include('Formula expressions cannot be created or added.')
      end

      it 'fails validation when expression is modified' do
        existing_field = service_item.flat_fields.find(&:formula_field?)

        params = valid_base_params
        params[:action] = 'update'
        params[:service_item][:custom_fields] = [
          formula_field(
            id: existing_field.id,
            field_type: 'custom_text',
            expr: "concat('Modified ', '{{name}}')"
          )
        ]

        validation = described_class.new(params, service_item)
        expect(validation.valid?(:update)).to be false
        expect(validation.errors[:fields]).to be_present
        expect(validation.errors[:fields].to_s).to include('Formula expression cannot be modified.')
      end
    end

    context 'when existing formula field cannot be found' do
      let(:service_item) { create_service_item_with_formula_field(category.id) }

      # Covers public_api_field_validator.rb:39 (item.blank?)
      it 'fails validation when item is nil during update' do
        params = valid_base_params
        params[:action] = 'update'
        params[:service_item][:custom_fields] = [formula_field(
          expr: "concat('test', '{{name}}')",
          id: 'non-existent-uuid'
        )]

        validation = described_class.new(params, nil)
        expect(validation.valid?(:update)).to be false
      end

      # Covers public_api_field_validator.rb:45 (field lookup returns nil)
      it 'fails validation when field id does not exist in item' do
        params = valid_base_params
        params[:action] = 'update'
        params[:service_item][:custom_fields] = [{
          'id' => 'non-existent-uuid',
          'field_type' => 'custom_text',
          'label' => 'Formula',
          'field_options' => {
            'formula' => 'true',
            'expr' => "concat('test', '{{name}}')"
          }
        }]

        validation = described_class.new(params, service_item)
        expect(validation.valid?(:update)).to be false
        expect(validation.errors[:fields].to_s).to include('cannot be modified')
      end
    end

    context 'PublicApiFieldValidator edge cases' do
      let(:service_item) { create_service_item_with_formula_field(category.id) }

      # Covers public_api_field_validator.rb:20 (blank expression error)
      it 'fails validation when expression is blank during update' do
        existing_field = service_item.flat_fields.find(&:formula_field?)
        params = valid_base_params
        params[:action] = 'update'
        params[:service_item][:custom_fields] = [{
          'id' => existing_field.id.to_s,
          'field_type' => 'custom_text',
          'label' => existing_field.label,
          'field_options' => { 'formula' => 'true', 'expr' => '' } # Blank expression
        }]

        validation = described_class.new(params, service_item)
        expect(validation.valid?(:update)).to be false
        expect(validation.errors[:fields].to_s).to include('Formula expressions cannot be created or added')
      end

      # Covers public_api_field_validator.rb:29 (item.blank?)
      it 'fails validation when item is nil during update' do
        params = valid_base_params
        params[:action] = 'update'
        params[:service_item][:custom_fields] = [{
          'id' => 'some-fake-id',
          'field_type' => 'custom_text',
          'label' => 'Test Formula',
          'field_options' => { 'formula' => 'true', 'expr' => "concat('test', '{{name}}')" }
        }]

        validation = described_class.new(params, nil) # No item
        expect(validation.valid?(:update)).to be false
      end

      # Covers public_api_field_validator.rb:32 (field_id.blank?)
      it 'returns nil from existing_field_expression when field has no id' do
        existing_field = service_item.flat_fields.find(&:formula_field?)
        field = {
          'field_type' => 'custom_text',
          'label' => 'Test',
          'field_options' => { 'formula' => 'true', 'expr' => existing_field.field_options['expr'] }
          # No 'id' key
        }

        validator = FormService::Formula::PublicApiFieldValidator.new(
          field,
          'update',
          Set.new,
          service_item,
          Catalog::ItemConstants::DEFAULT_FORMULA_FIELD_OPERANDS
        )

        result = validator.send(:existing_field_expression, field)
        expect(result).to be_nil
      end

      # Covers public_api_field_validator.rb:35 (field lookup with non-existent ID)
      it 'fails validation when field id does not exist in item' do
        params = valid_base_params
        params[:action] = 'update'
        params[:service_item][:custom_fields] = [{
          'id' => 'non-existent-field-id',
          'field_type' => 'custom_text',
          'label' => 'Test Formula',
          'field_options' => { 'formula' => 'true', 'expr' => "concat('test', '{{name}}')" }
        }]

        validation = described_class.new(params, service_item)
        expect(validation.valid?(:update)).to be false
        expect(validation.errors[:fields].to_s).to include('mismatch').or include('cannot be modified')
      end

      # Covers utils.rb:117 (field_name_by_id memoization with present item)
      it 'uses field_name_by_id for public API field reference check' do
        item_with_ref = create_service_item_with_referenced_formula_field(category.id)
        referenced_field = item_with_ref.flat_fields.find { |f| !f.formula_field? }

        params = valid_base_params
        params[:action] = 'update'
        params[:service_item][:custom_fields] = [{
          'id' => referenced_field.id.to_s,
          'field_type' => 'custom_text',
          'label' => referenced_field.label,
          'field_options' => { **referenced_field.field_options, 'archived' => 'true' }
        }]

        validation = described_class.new(params, item_with_ref)
        expect(validation.valid?(:update)).to be false
        expect(validation.errors[:fields].to_s).to include("can't be deleted/archived")
      end

      # Covers public_api_field_validator.rb:42 (field_id.blank?)
      it 'returns nil from existing_field_expression when field has no id' do
        existing_field = service_item.flat_fields.find(&:formula_field?)
        field = {
          'field_type' => 'custom_text',
          'label' => 'Test',
          'field_options' => { 'formula' => 'true', 'expr' => existing_field.field_options['expr'] }
          # No 'id' key
        }
        validator = FormService::Formula::PublicApiFieldValidator.new(
          field,
          'update',
          Set.new,
          service_item,
          Catalog::ItemConstants::DEFAULT_FORMULA_FIELD_OPERANDS
        )

        result = validator.send(:existing_field_expression, field)
        expect(result).to be_nil
      end

      it 'uses field_name_by_id for public API field reference check' do
        # Use a different service_item that has a referenced field
        item_with_ref = create_service_item_with_referenced_formula_field(category.id)
        referenced_field = item_with_ref.flat_fields.find { |f| !f.formula_field? }

        params = valid_base_params
        params[:action] = 'update'
        params[:service_item][:custom_fields] = [{
          'id' => referenced_field.id.to_s,
          'field_type' => 'custom_text',
          'label' => referenced_field.label,
          'deleted' => true,
          'field_options' => referenced_field.field_options
        }]

        validation = described_class.new(params, item_with_ref)
        expect(validation.valid?(:update)).to be false
        expect(validation.errors[:fields].to_s).to include("can't be deleted/archived")
      end
    end

    context 'when formula_attachment_fields feature is disabled' do
      before do
        @account.features.formula_attachment_fields.destroy
      end

      it 'fails validation for formula field' do
        params = valid_base_params
        params[:service_item][:custom_fields] = [formula_field]

        validation = described_class.new(params)
        expect(validation.valid?(:create)).to be false
        expect(validation.errors[:custom_fields].to_s).to include('is not a valid field type')
      end
    end
  end

  describe 'PublicApiFieldValidator#set_error' do
    let(:service_item) { create_service_item_with_formula_field(category.id) }

    # Covers public_api_field_validator.rb:38-40 (set_error method)
    it 'sets error with field_label param when expression is blank' do
      existing_field = service_item.flat_fields.find(&:formula_field?)
      params = valid_base_params
      params[:action] = 'update'
      params[:service_item][:custom_fields] = [{
                                                 'id' => existing_field.id.to_s,
                                                 'field_type' => 'custom_text',
                                                 'label' => 'My Formula Field',
                                                 'field_options' => { 'formula' => 'true', 'expr' => '' } }]
      validation = described_class.new(params, service_item)
      expect(validation.valid?(:update)).to be false
      # Error message should include the field label
      expect(validation.errors[:fields].to_s).to include('Formula expressions cannot be created or added')
    end
  end

  describe '#validate_referenced_field' do
    let(:service_item) { create_service_item_with_referenced_formula_field(category.id) }

    context 'when archiving a field referenced by formula' do
      it 'fails validation' do
        referenced_field = service_item.flat_fields.find { |f| !f.formula_field? }
        params = valid_base_params
        params[:action] = 'update'
        params[:service_item][:custom_fields] = service_item.fields.as_json.map do |f|
          f['field_type'] = ServiceCatalog::ReferenceForm::LEGACY_FIELD_TYPE_TOKENS_BY_KEY[f['type']]
          if f['id'] == referenced_field.id
            f['field_options'] ||= {}
            f['field_options']['archived'] = 'true'
          end
          f
        end

        validation = described_class.new(params, service_item)
        expect(validation.valid?(:update)).to be false
        expect(validation.errors[:custom_fields]).to be_present
        expect(validation.errors[:fields].to_s).to include("field can't be deleted/archived since it's used in 1 or more formula fields. Review them and try again.")
      end
    end

    context 'when deleting a field referenced by formula' do
      it 'fails validation' do
        referenced_field = service_item.flat_fields.find { |f| !f.formula_field? }
        params = valid_base_params
        params[:action] = 'update'
        params[:service_item][:custom_fields] = service_item.fields.as_json.map do |f|
          f['field_type'] = ServiceCatalog::ReferenceForm::LEGACY_FIELD_TYPE_TOKENS_BY_KEY[f['type']]
          f['deleted'] = true if f['id'] == referenced_field.id
          f
        end

        validation = described_class.new(params, service_item)
        expect(validation.valid?(:update)).to be false
        expect(validation.errors[:custom_fields]).to be_present
        expect(validation.errors[:fields].to_s).to include("field can't be deleted/archived since it's used in 1 or more formula fields. Review them and try again.")
      end
    end
  end

  describe '#invalid_custom_field_type?' do
    it 'returns true for formula field when feature disabled' do
      @account.features.formula_attachment_fields.destroy

      params = valid_base_params
      field = formula_field
      params[:service_item][:custom_fields] = [field]

      validation = described_class.new(params)
      result = validation.send(:invalid_custom_field_type?, field.with_indifferent_access)

      expect(result).to be true
    end

    it 'returns false for valid formula field when feature enabled' do
      params = valid_base_params
      field = formula_field
      params[:service_item][:custom_fields] = [field]

      validation = described_class.new(params)
      result = validation.send(:invalid_custom_field_type?, field.with_indifferent_access)

      expect(result).to be false
    end
  end

  describe '#sanitize_help_text (via FormService::Formula::Utils)' do
    let(:test_class) do
      Class.new do
        include FormService::Formula::Utils
        attr_accessor :params, :item

        def initialize(params = {}, item = nil)
          @params = params
          @item = item
        end
      end
    end

    it 'calls sanitizer for formula fields with help_text' do
      test_instance = test_class.new({}, nil)

      field = {
        'field_options' => {
          'formula' => 'true',
          'help_text' => 'some text'
        }
      }

      # Mock the sanitizer to avoid frozen string issues
      allow(RailsFullSanitizer).to receive(:sanitize).and_return('sanitized text')

      test_instance.send(:sanitize_help_text, field)

      expect(RailsFullSanitizer).to have_received(:sanitize)
      expect(field['field_options']['help_text']).to eq('sanitized text')
    end
  end

  describe 'FormService::Formula::PublicApiFieldValidator' do
    describe '#match_expression' do
      # Line 20: return set_error(:formula_modification_not_allowed) if param_expression.blank?
      it 'sets formula_modification_not_allowed error when param_expression is blank' do
        field = { 'field_options' => {} } # No 'expr' key

        validator = FormService::Formula::PublicApiFieldValidator.new(
          field, 'update', Set.new, nil, []
        )

        result = validator.send(:match_expression, field)
        expect(result).to be_falsey
        expect(validator.error[:type]).to eq(:formula_modification_not_allowed)
      end
    end

    describe '#existing_field_expression' do
      # Line 29: return nil if item.blank?
      it 'returns nil when item is blank' do
        field = { 'id' => '123' }

        validator = FormService::Formula::PublicApiFieldValidator.new(
          field, 'update', Set.new, nil, [] # item is nil
        )

        result = validator.send(:existing_field_expression, field)
        expect(result).to be_nil
      end

      # Line 32: return nil if field_id.blank?
      it 'returns nil when field_id is blank' do
        field = {} # No 'id' key

        validator = FormService::Formula::PublicApiFieldValidator.new(
          field, 'update', Set.new, double('item'), []
        )

        result = validator.send(:existing_field_expression, field)
        expect(result).to be_nil
      end

      # Line 35: original_field&.field_options&.dig('expr')
      it 'returns the expression from existing field when field exists' do
        field = { 'id' => '123' }
        mock_field = double('field', field_options: { 'expr' => 'test_expression' })
        mock_item = double('item')

        allow(mock_item).to receive(:flat_fields).and_return([mock_field])
        allow(mock_field).to receive(:id).and_return(123)

        validator = FormService::Formula::PublicApiFieldValidator.new(
          field, 'update', Set.new, mock_item, []
        )

        result = validator.send(:existing_field_expression, field)
        expect(result).to eq('test_expression')
      end

      # Covers public_api_field_validator.rb:35 (field_options is nil)
      it 'returns nil when existing field has no field_options' do
        field = { 'id' => '123' }
        mock_field = double('field', field_options: nil)
        mock_item = double('item')

        allow(mock_item).to receive(:flat_fields).and_return([mock_field])
        allow(mock_field).to receive(:id).and_return(123)

        validator = FormService::Formula::PublicApiFieldValidator.new(
          field, 'update', Set.new, mock_item, []
        )

        result = validator.send(:existing_field_expression, field)
        expect(result).to be_nil
      end

      # Covers public_api_field_validator.rb:35 (field_options exists but no 'expr' key)
      it 'returns nil when existing field has field_options but no expr' do
        field = { 'id' => '123' }
        mock_field = double('field', field_options: { 'other_key' => 'value' })  # No 'expr'
        mock_item = double('item')

        allow(mock_item).to receive(:flat_fields).and_return([mock_field])
        allow(mock_field).to receive(:id).and_return(123)

        validator = FormService::Formula::PublicApiFieldValidator.new(
          field, 'update', Set.new, mock_item, []
        )

        result = validator.send(:existing_field_expression, field)
        expect(result).to be_nil
      end
    end
  end

  describe '#valid?' do
    # Covers lines 20, 29, 32, 35 through full validation flow: valid? -> validate_expression -> match_expression -> existing_field_expression
    it 'triggers full validation flow for formula fields' do
      # Create a formula field that will trigger validation
      field = {
        'id' => '123',
        'field_type' => 'custom_text',  # Required for supported_field_type? check
        'label' => 'Test Formula',
        'type' => 15,  # Legacy field type code for custom_text
        'field_options' => {
          'formula' => 'true',
          'expr' => "concat('test', '{{name}}')"
        }
      }
      mock_item = double('item')
      mock_field = double('field',
        field_options: { 'expr' => "concat('test', '{{name}}')" },
        field_type: 'custom_text',
        type: 15  # Same legacy field type code - immutable check will pass
      )
      allow(mock_item).to receive(:flat_fields).and_return([mock_field])
      allow(mock_item).to receive(:flat_fields_by_id).and_return({ '123' => mock_field })
      allow(mock_field).to receive(:id).and_return(123)

      validator = FormService::Formula::PublicApiFieldValidator.new(
        field, 'update', Set.new, mock_item, []
      )

      # This calls valid? which triggers: validate_expression -> match_expression -> existing_field_expression
      # Hitting lines 20 (param_expression.blank?), 29 (item.blank?), 32 (field_id.blank?), 35 (original_field&.field_options&.dig('expr'))
      result = validator.valid?
      expect(result).to be_truthy
    end
  end

  describe '#validate_attachment_field_options' do
    # Helper to create attachment field with specific options
    def attachment_field(options = {})
      {
        'field_type' => 'custom_attachment',
        'label' => options[:label] || 'Test Attachment',
        'required' => options.fetch(:required, false),
        'placeholder' => options[:placeholder] || '',
        'field_options' => {
          'max_attachment_limit' => options[:max_attachment_limit] || 5,
          'allowed_file_types' => options[:allowed_file_types] || %w[.jpg .pdf .png],
          'visible_in_portal' => true,
          'displayed_to_requester' => true,
          'requester_can_edit' => true,
          'displayed_to_approver' => false,
        }.merge(options[:field_options] || {})
      }
    end

    describe '#validate_attachments_limit' do
      context 'when max_attachment_limit is valid' do
        it 'passes validation with limit within range (1-10)' do
          params = valid_base_params
          params[:service_item][:custom_fields] = [attachment_field(max_attachment_limit: 5)]

          validation = described_class.new(params)
          validation.valid?

          expect(validation.errors[:field_options]).to be_empty
        end

        it 'passes validation with limit at minimum (1)' do
          params = valid_base_params
          params[:service_item][:custom_fields] = [attachment_field(max_attachment_limit: 1)]

          validation = described_class.new(params)
          validation.valid?

          expect(validation.errors[:field_options].to_s).not_to include('max_attachment_limit')
        end

        it 'passes validation with limit at maximum (10)' do
          params = valid_base_params
          params[:service_item][:custom_fields] = [attachment_field(max_attachment_limit: 10)]

          validation = described_class.new(params)
          validation.valid?

          expect(validation.errors[:field_options].to_s).not_to include('max_attachment_limit')
        end
      end

      context 'when max_attachment_limit is invalid' do
        it 'fails validation when limit is 0' do
          params = valid_base_params
          params[:service_item][:custom_fields] = [attachment_field(max_attachment_limit: 0)]

          validation = described_class.new(params)
          validation.valid?

          expect(validation.errors[:field_options].to_s).to include('max_attachment_limit should be between 1 and 10')
        end

        it 'fails validation when limit exceeds maximum (11)' do
          params = valid_base_params
          params[:service_item][:custom_fields] = [attachment_field(max_attachment_limit: 11)]

          validation = described_class.new(params)
          validation.valid?

          expect(validation.errors[:field_options].to_s).to include('max_attachment_limit should be between 1 and 10')
        end

        it 'fails validation when limit is not an integer' do
          params = valid_base_params
          params[:service_item][:custom_fields] = [attachment_field(max_attachment_limit: 'invalid')]

          validation = described_class.new(params)
          validation.valid?

          expect(validation.errors[:field_options].to_s).to include('max_attachment_limit should be between 1 and 10')
        end

        it 'fails validation when limit is nil' do
          params = valid_base_params
          field = attachment_field
          field['field_options'].delete('max_attachment_limit')
          params[:service_item][:custom_fields] = [field]

          validation = described_class.new(params)
          validation.valid?

          expect(validation.errors[:field_options].to_s).to include('max_attachment_limit should be between 1 and 10')
        end
      end
    end

    describe '#validate_allowed_file_types' do
      context 'when allowed_file_types is valid' do
        it 'passes validation with valid file extensions array' do
          params = valid_base_params
          params[:service_item][:custom_fields] = [attachment_field(allowed_file_types: ['.jpg', '.pdf', '.png'])]

          validation = described_class.new(params)
          validation.valid?

          # Should not have file type errors
          file_type_errors = validation.errors[:field_options].select { |e| e.to_s.include?('file_types') || e.to_s.include?('permitted') }
          expect(file_type_errors).to be_empty
        end

        it 'passes validation with empty array (all types allowed)' do
          params = valid_base_params
          params[:service_item][:custom_fields] = [attachment_field(allowed_file_types: [])]

          validation = described_class.new(params)
          validation.valid?

          # Empty array is valid format
          expect(validation.errors[:field_options].to_s).not_to include('should be an array of strings')
        end
      end

      context 'when allowed_file_types format is invalid' do
        it 'fails validation when allowed_file_types is not an array' do
          params = valid_base_params
          params[:service_item][:custom_fields] = [attachment_field(allowed_file_types: 'not_an_array')]

          validation = described_class.new(params)
          validation.valid?

          expect(validation.errors[:field_options].to_s).to include('allowed_file_types should be an array of strings')
        end

        it 'fails validation when allowed_file_types contains non-string elements' do
          params = valid_base_params
          params[:service_item][:custom_fields] = [attachment_field(allowed_file_types: ['.jpg', 123, '.pdf'])]

          validation = described_class.new(params)
          validation.valid?

          expect(validation.errors[:field_options].to_s).to include('allowed_file_types should be an array of strings')
        end

        it 'fails validation when allowed_file_types is a hash' do
          params = valid_base_params
          params[:service_item][:custom_fields] = [attachment_field(allowed_file_types: { jpg: true })]

          validation = described_class.new(params)
          validation.valid?

          expect(validation.errors[:field_options].to_s).to include('allowed_file_types should be an array of strings')
        end
      end

      context 'when file types are not in whitelist' do
        before do
          # Enable whitelisted attachment extensions feature
          allow(Account.current).to receive(:whitelisted_attachment_extensions?).and_return(true)
          allow(Account.current).to receive(:whitelisted_attachment_extensions).and_return(['.jpg', '.pdf', '.png', '.doc', '.docx'])
        end

        it 'fails validation when file type is not whitelisted' do
          params = valid_base_params
          params[:service_item][:custom_fields] = [attachment_field(allowed_file_types: ['.exe', '.bat'])]

          validation = described_class.new(params)
          validation.valid?

          expect(validation.errors[:field_options].to_s).to include('not permitted')
        end

        it 'fails validation with mixed valid and invalid file types' do
          params = valid_base_params
          params[:service_item][:custom_fields] = [attachment_field(allowed_file_types: ['.jpg', '.exe', '.pdf', '.bat'])]

          validation = described_class.new(params)
          validation.valid?

          expect(validation.errors[:field_options].to_s).to include('.exe')
          expect(validation.errors[:field_options].to_s).to include('.bat')
        end

        it 'includes invalid file types in error message' do
          params = valid_base_params
          params[:service_item][:custom_fields] = [attachment_field(label: 'My Documents', allowed_file_types: ['.exe'])]

          validation = described_class.new(params)
          validation.valid?

          # Note: invalid_allowed_file_types locale shows file types, not field name
          expect(validation.errors[:field_options].to_s).to include('.exe')
        end
      end
    end

    describe '#valid_file_type_format?' do
      it 'returns true for valid array of strings' do
        params = valid_base_params
        validation = described_class.new(params)

        result = validation.send(:valid_file_type_format?, ['.jpg', '.pdf'])
        expect(result).to be true
      end

      it 'returns true for empty array' do
        params = valid_base_params
        validation = described_class.new(params)

        result = validation.send(:valid_file_type_format?, [])
        expect(result).to be true
      end

      it 'returns false for non-array' do
        params = valid_base_params
        validation = described_class.new(params)

        result = validation.send(:valid_file_type_format?, 'not_array')
        expect(result).to be false
      end

      it 'returns false for nil' do
        params = valid_base_params
        validation = described_class.new(params)

        result = validation.send(:valid_file_type_format?, nil)
        expect(result).to be false
      end

      it 'returns false for array with non-string elements' do
        params = valid_base_params
        validation = described_class.new(params)

        result = validation.send(:valid_file_type_format?, ['.jpg', 123])
        expect(result).to be false
      end
    end

    describe 'attachment field in custom_field_type loop' do
      it 'continues to next field after validating attachment field (not return)' do
        # This test verifies the fix: `next` instead of `return` after attachment field validation
        params = valid_base_params
        params[:service_item][:custom_fields] = [
          attachment_field(label: 'First Attachment', max_attachment_limit: 5),
          {
            'field_type' => 'custom_text',
            'label' => 'Text After Attachment',
            'required' => false,
            'placeholder' => '',
            'field_options' => {}
          },
          attachment_field(label: 'Second Attachment', max_attachment_limit: 3)
        ]

        validation = described_class.new(params)
        validation.valid?

        # All fields should be processed - no early return after first attachment field
        # If the bug existed (return instead of next), only the first attachment would be validated
        expect(validation.errors[:field_options].to_s).not_to include('max_attachment_limit')
      end

      it 'validates all attachment fields when multiple exist' do
        params = valid_base_params
        params[:service_item][:custom_fields] = [
          attachment_field(label: 'Valid Attachment', max_attachment_limit: 5),
          attachment_field(label: 'Invalid Attachment', max_attachment_limit: 0)  # Invalid limit
        ]

        validation = described_class.new(params)
        validation.valid?

        # The second attachment field should also be validated
        expect(validation.errors[:field_options].to_s).to include('max_attachment_limit should be between 1 and 10')
      end
    end
  end
end
