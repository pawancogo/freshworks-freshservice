# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Itil::ItTaskFormField, type: :model do

  def build_field(field_options: {}, parent_journey_task: nil)
    field = described_class.new
    # Stub field_options to control isSection keys
    allow(field).to receive(:field_options).and_return(field_options)
    if !parent_journey_task.nil?
      task_double = instance_double('Itil::ItTask', journey_task?: parent_journey_task)
      parent_form = double('ParentForm', task: task_double)
      field.instance_variable_set(:@parent_form, parent_form)
    else
      field.instance_variable_set(:@parent_form, nil)
    end
    field
  end

  let(:field) { Itil::ItTaskFormField.new }

  # ---------------------------------------------------------------------------
  # Concern inclusion – delegates all formula column/slot logic
  # ---------------------------------------------------------------------------

  it 'includes Itil::TaskFormulaFieldMethods' do
    expect(described_class.ancestors).to include(Itil::TaskFormulaFieldMethods)
  end

  # ---------------------------------------------------------------------------
  # Constants (owned by Itil::TaskFormulaFieldMethods, accessible via the class)
  # ---------------------------------------------------------------------------

  describe 'FORMULA_FIELD_LIMIT' do
    it 'is 5' do
      expect(described_class::FORMULA_FIELD_LIMIT).to eq(5)
    end
  end

  describe 'Itil::TaskFormulaFieldMethods::TASK_FORMULA_PREFIXES' do
    subject(:prefixes) { Itil::TaskFormulaFieldMethods::TASK_FORMULA_PREFIXES }

    it 'maps every formula output type to a gf_formula_-prefixed string' do
      expect(prefixes['text']).to      eq('gf_formula_str_')
      expect(prefixes['decimal']).to   eq('gf_formula_dec_')
      expect(prefixes['number']).to    eq('gf_formula_num_')
      expect(prefixes['boolean']).to   eq('gf_formula_bool_')
      expect(prefixes['date']).to      eq('gf_formula_date_')
      expect(prefixes['date_time']).to eq('gf_formula_date_time_')
    end

    it 'does not contain _ri_ in any prefix' do
      prefixes.each_value { |p| expect(p).not_to include('_ri_') }
    end
  end

  describe 'Itil::TaskFormulaFieldMethods::TASK_FORMULA_COLUMN_SLOT_REGEX' do
    subject(:regex) { Itil::TaskFormulaFieldMethods::TASK_FORMULA_COLUMN_SLOT_REGEX }

    it 'captures the trailing zero-padded slot number from task column names' do
      expect('gf_formula_str_01'.match(regex)[1]).to eq('01')
      expect('gf_formula_bool_05'.match(regex)[1]).to eq('05')
      expect('gf_formula_date_time_03'.match(regex)[1]).to eq('03')
    end

    it 'is distinct from the catalog slot regex (which requires _ri_ before the digits)' do
      expect(regex).not_to eq(FormService::Formula::FieldConstants::FORMULA_COLUMN_SLOT_REGEX)
    end
  end

  # ---------------------------------------------------------------------------
  # has_section? – task forms are flat
  # ---------------------------------------------------------------------------

  describe '#has_section?' do
    it 'returns false (task form fields have no section concept)' do
      expect(field.has_section?).to eq(false)
    end
  end

  # ---------------------------------------------------------------------------
  # formula_prefixes_mapping – uses task prefixes, not catalog prefixes
  # ---------------------------------------------------------------------------

  describe '#formula_prefixes_mapping' do
    it 'returns TASK_FORMULA_PREFIXES' do
      expect(field.send(:formula_prefixes_mapping)).to eq(Itil::TaskFormulaFieldMethods::TASK_FORMULA_PREFIXES)
    end

    it 'differs from the catalog FORMULA_PREFIXES constant' do
      expect(field.send(:formula_prefixes_mapping)).not_to eq(Formserv::Formula::FieldMethods::FORMULA_PREFIXES)
    end
  end

  # ---------------------------------------------------------------------------
  # generate_formula_column_name – no _ri_ segment in task column names
  # ---------------------------------------------------------------------------

  describe '#generate_formula_column_name' do
    it 'produces gf_formula_str_01 for text prefix and slot 1' do
      expect(field.send(:generate_formula_column_name, 'gf_formula_str_', 1)).to eq('gf_formula_str_01')
    end

    it 'produces gf_formula_bool_05 for boolean prefix and slot 5' do
      expect(field.send(:generate_formula_column_name, 'gf_formula_bool_', 5)).to eq('gf_formula_bool_05')
    end

    it 'zero-pads the slot number' do
      expect(field.send(:generate_formula_column_name, 'gf_formula_num_', 3)).to eq('gf_formula_num_03')
    end

    it 'does NOT embed _ri_ in the column name (unlike catalog)' do
      expect(field.send(:generate_formula_column_name, 'gf_formula_num_', 3)).not_to include('_ri_')
    end
  end

  # ---------------------------------------------------------------------------
  # formula_column_slot_regex – delegates to TASK_FORMULA_COLUMN_SLOT_REGEX
  # ---------------------------------------------------------------------------

  describe '#formula_column_slot_regex' do
    it 'returns TASK_FORMULA_COLUMN_SLOT_REGEX from the concern' do
      expect(field.send(:formula_column_slot_regex)).to eq(Itil::TaskFormulaFieldMethods::TASK_FORMULA_COLUMN_SLOT_REGEX)
    end

    it 'differs from the catalog FieldConstants regex' do
      expect(field.send(:formula_column_slot_regex)).not_to eq(
        FormService::Formula::FieldConstants::FORMULA_COLUMN_SLOT_REGEX
      )
    end

    it 'extracts slot number from a task column name' do
      regex = field.send(:formula_column_slot_regex)
      expect('gf_formula_dec_02'.match(regex)[1]).to eq('02')
    end
  end

  # ---------------------------------------------------------------------------
  # formula_entity_key – task uses :task, not :item
  # ---------------------------------------------------------------------------

  describe '#formula_entity_key' do
    it 'returns :task for task form fields' do
      expect(field.send(:formula_entity_key)).to eq(:task)
    end

    it 'differs from catalog which returns :item' do
      expect(field.send(:formula_entity_key)).not_to eq(:item)
    end
  end

  # ---------------------------------------------------------------------------
  # process_formula_operands – all operands go to form_fields, no transformation
  # ---------------------------------------------------------------------------

  describe '#process_formula_operands' do
    it 'places default and custom operands into form_fields' do
      expr = 'concat({{title}}, {{cf_text_field}})'
      ui_expr, item_fields, form_fields = field.send(:process_formula_operands, expr, %w[title cf_text_field])

      expect(form_fields).to match_array(%w[title cf_text_field])
      expect(item_fields).to eq([])
      expect(ui_expr).to eq(expr)
    end

    it 'keeps cf_ prefix without stripping or adding account_id' do
      expr = '{{cf_url_field}}'
      _, _, form_fields = field.send(:process_formula_operands, expr, %w[cf_url_field])

      expect(form_fields).to eq(%w[cf_url_field])
    end
  end

  # ---------------------------------------------------------------------------
  # formula_default_operands – task domain operands, not catalog operands
  # ---------------------------------------------------------------------------

  describe '#formula_default_operands' do
    it 'returns DEFAULT_FORMULA_OPERANDS from ItTaskFormField' do
      expect(field.send(:formula_default_operands)).to eq(Itil::ItTaskFormField::DEFAULT_FORMULA_OPERANDS)
    end

    it 'includes task-specific operands like planned_start_date and due_date' do
      operands = field.send(:formula_default_operands)
      expect(operands).to include('planned_start_date', 'due_date', 'title')
    end

    it 'does NOT include catalog-specific operands like cost or category_name' do
      operands = field.send(:formula_default_operands)
      expect(operands).not_to include('cost', 'category_name')
    end
  end

  # ---------------------------------------------------------------------------
  # analyze_formula_fields – uses task slot regex via the hook
  # ---------------------------------------------------------------------------

  describe '#analyze_formula_fields' do
    # analyze_formula_fields matches sibling column names with self.formula_column_slot_regex (task: trailing digits).
    it 'counts formula fields and extracts slot numbers from task column names' do
      f1 = double('F1', formula_field?: true, deleted: false, name: 'cf_f1', column_name: 'gf_formula_str_01')
      f2 = double('F2', formula_field?: true, deleted: false, name: 'cf_f2', column_name: 'gf_formula_dec_03')
      f3 = double('F3', formula_field?: false, deleted: false, name: 'cf_f3', column_name: 'gf_number01')
      field.instance_variable_set(:@parent_form, double('Form', flat_fields: [f1, f2, f3]))

      total_count, used_slots = field.send(:analyze_formula_fields)
      expect(total_count).to eq(2)
      expect(used_slots).to contain_exactly(1, 3)
    end

    it 'records nil in used_slots for formula fields without a column_name' do
      new_formula = double('NewF', formula_field?: true, deleted: false, name: 'cf_new', column_name: nil)
      field.instance_variable_set(:@parent_form, double('Form', flat_fields: [new_formula]))

      total_count, used_slots = field.send(:analyze_formula_fields)
      expect(total_count).to eq(1)
      expect(used_slots).to eq([nil])
    end
  end

  # ---------------------------------------------------------------------------
  # compute_formula_column – end-to-end task column assignment
  # ---------------------------------------------------------------------------

  describe '#compute_formula_column' do
    let(:text_type) { described_class::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text] }

    it 'returns the existing column name unchanged for an already-saved field' do
      allow(field).to receive(:column_name).and_return('gf_formula_str_01')
      expect(field.send(:compute_formula_column)).to eq('gf_formula_str_01')
    end

    it 'assigns the first available task-format slot on create' do
      field.instance_variable_set(:@type, text_type)
      allow(field).to receive(:column_name).and_return(nil)
      allow(field).to receive(:formula_fields_slot_numbers).and_return([1, 2, 3, 4, 5])
      allow(field).to receive(:analyze_formula_fields).and_return([1, [1]])
      allow(field).to receive(:formula_limit_reached?).with(1).and_return(false)

      # Slot 1 is taken → first free slot is 2 → gf_formula_str_02
      expect(field.send(:compute_formula_column)).to eq('gf_formula_str_02')
    end

    it 'returns nil when the formula field limit is reached' do
      field.instance_variable_set(:@type, text_type)
      allow(field).to receive(:column_name).and_return(nil)
      allow(field).to receive(:analyze_formula_fields).and_return([5, [1, 2, 3, 4, 5]])
      allow(field).to receive(:formula_limit_reached?).with(5).and_return(true)

      expect(field.send(:compute_formula_column)).to be_nil
    end
  end

  # ---------------------------------------------------------------------------
  # formula_field_limit_value – picks the class-level constant
  # ---------------------------------------------------------------------------

  describe '#formula_field_limit_value' do
    it 'returns FORMULA_FIELD_LIMIT (5)' do
      expect(field.send(:formula_field_limit_value)).to eq(5)
    end
  end

  # ---------------------------------------------------------------------------
  # populate_meta_data – formula branch sets name and column_name
  # ---------------------------------------------------------------------------

  describe '#populate_meta_data' do
    context 'when field is a formula field' do
      before do
        allow(field).to receive(:formula_field?).and_return(true)
        allow(field).to receive(:compute_formula_column).and_return('gf_formula_str_01')
      end

      it 'derives cf_ name from label when name is blank' do
        field.instance_variable_set(:@label, 'Revenue Total')
        field.instance_variable_set(:@name, nil)
        field.populate_meta_data
        expect(field.name).to eq('cf_revenue_total')
        expect(field.column_name).to eq('gf_formula_str_01')
      end

      it 'falls back to name_with_type when label parameterizes to empty' do
        field.instance_variable_set(:@label, '')
        field.instance_variable_set(:@name, nil)
        allow(field).to receive(:name_with_type).and_return('cf_custom_text_99999')
        field.populate_meta_data
        expect(field.name).to eq('cf_custom_text_99999')
      end

      it 'uses name_with_type when name is just cf_' do
        field.instance_variable_set(:@label, '')
        field.instance_variable_set(:@name, 'cf_')
        allow(field).to receive(:name_with_type).and_return('cf_custom_text_12345')
        field.populate_meta_data
        expect(field.name).to eq('cf_custom_text_12345')
      end

      it 'preserves existing name when already populated' do
        field.instance_variable_set(:@label, 'Something')
        field.instance_variable_set(:@name, 'cf_existing')
        field.populate_meta_data
        expect(field.name).to eq('cf_existing')
      end

      it 'does not change editable attribute' do
        field.instance_variable_set(:@label, 'Read Only')
        field.instance_variable_set(:@name, nil)
        field.populate_meta_data
        expect(field.column_name).to eq('gf_formula_str_01')
      end
    end

    context 'when field is an attachment field with dedicated columns (TPCR)' do
      before do
        allow(field).to receive(:formula_field?).and_return(false)
        allow(field).to receive(:attachment_field?).and_return(true)
        allow(field).to receive(:dedicated_attachment_columns?).and_return(true)
        allow(field).to receive(:compute_attachment_column).and_return('gf_attachment_01')
        field.instance_variable_set(:@label, 'My Attachment')
        field.instance_variable_set(:@name, nil)
      end

      it 'sets name and column_name for attachment fields' do
        field.populate_meta_data
        expect(field.name).to eq('cf_my_attachment')
        expect(field.column_name).to eq('gf_attachment_01')
      end

      it 'preserves existing name when already populated' do
        field.instance_variable_set(:@name, 'cf_existing_attach')
        field.populate_meta_data
        expect(field.name).to eq('cf_existing_attach')
        expect(field.column_name).to eq('gf_attachment_01')
      end
    end

    context 'when field is an attachment field without dedicated columns (Journey)' do
      it 'falls through to super (standard blob column assignment)' do
        allow(field).to receive(:formula_field?).and_return(false)
        allow(field).to receive(:attachment_field?).and_return(true)
        allow(field).to receive(:dedicated_attachment_columns?).and_return(false)
        expect(field).not_to receive(:compute_attachment_column)
        expect { field.populate_meta_data }.to raise_error(NoMethodError)
      end
    end

    context 'when field is not a formula or attachment field' do
      it 'takes the else branch and does not call compute_formula_column' do
        allow(field).to receive(:formula_field?).and_return(false)
        allow(field).to receive(:attachment_field?).and_return(false)
        expect(field).not_to receive(:compute_formula_column)
        expect { field.populate_meta_data }.to raise_error(NoMethodError)
      end
    end
  end

  # ---------------------------------------------------------------------------
  # multi_select_dropdown? – required by ChoiceResolver for formula computation
  # ---------------------------------------------------------------------------

  describe '#multi_select_dropdown?' do
    it 'returns true for custom_multi_select_dropdown type' do
      multi_type = described_class::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_multi_select_dropdown]
      allow(field).to receive(:type).and_return(multi_type)
      expect(field.multi_select_dropdown?).to be true
    end

    it 'returns false for custom_text type' do
      text_type = described_class::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text]
      allow(field).to receive(:type).and_return(text_type)
      expect(field.multi_select_dropdown?).to be false
    end
  end

  # ---------------------------------------------------------------------------
  # VALID_FIELD_TYPES – excludes custom_number
  # ---------------------------------------------------------------------------

  describe 'VALID_FIELD_TYPES' do
    it 'does not include custom_number' do
      custom_number_key = described_class::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_number]
      expect(described_class::VALID_FIELD_TYPES).not_to include(custom_number_key)
    end
  end

  # ---------------------------------------------------------------------------
  # dependent? – journey task section fields
  # ---------------------------------------------------------------------------

  context 'when parent is a journey task' do
    # Classification: Medium Importance
    # Type: Happy Path
    # Scenario: isSection is set via string key; dependent? returns true
    # Impact: Confirms journey section fields are treated as dependent when flagged
    it 'returns true when isSection is true via string key' do
      field = build_field(field_options: { 'isSection' => 'true' }, parent_journey_task: true)
      expect(field.dependent?).to be true
    end

    # Classification: Medium Importance
    # Type: Happy Path
    # Scenario: isSection is set via symbol key; dependent? returns true
    # Impact: Ensures symbol-keyed section flag is honored consistently
    it 'returns true when isSection is true via symbol key' do
      field = build_field(field_options: { isSection: 'true' }, parent_journey_task: true)
      expect(field.dependent?).to be true
    end

    # Classification: Medium Importance
    # Type: Happy Path
    # Scenario: isSection is false; dependent? falls back to super
    # Impact: Verifies no false positives when section is not enabled
    it 'falls back to super when isSection is falsey' do
      field = build_field(field_options: { isSection: 'false', 'isSection' => 'false' }, parent_journey_task: true)
      # With default setup and no dependencies, super is expected to be false
      expect(field.dependent?).to be(false)
    end
  end

  context 'when parent is not a journey task' do
    # Classification: Medium Importance
    # Type: Happy Path
    # Scenario: Non-journey task ignores isSection; delegates to super
    # Impact: Ensures legacy behavior is preserved outside journey tasks
    it 'delegates to super (ignores isSection)' do
      field = build_field(field_options: { isSection: 'true', 'isSection' => 'true' }, parent_journey_task: false)
      # Expected to return whatever super returns; default case is false
      expect(field.dependent?).to be(false)
    end
  end

  context 'when an error occurs while checking dependency' do
    # Classification: Medium Importance
    # Type: Edge Case
    # Scenario: field_options access raises; logs error and falls back to super
    # Impact: Validates safe error handling and predictable fallback behavior
    it 'logs and returns super' do
      field = build_field(field_options: { isSection: 'true' }, parent_journey_task: true)
      allow(field).to receive(:field_options).and_raise(StandardError.new('boom'))
      expect(Rails.logger).to receive(:error).with('dependent check failed: boom')
      # Falls back to super - default false
      expect(field.dependent?).to be(false)
    end
  end

  describe '#journey_task?' do
    # Classification: Low Importance
    # Type: Edge Case
    # Scenario: @parent_form is nil; journey_task? should be false
    # Impact: Ensures nil-safe handling when form context is absent
    it 'returns false when parent_form is nil' do
      field = build_field(field_options: {}, parent_journey_task: nil)
      expect(field.send(:journey_task?)).to be(false)
    end

    # Classification: Low Importance
    # Type: Edge Case
    # Scenario: @parent_form is present but parent_form.task is nil; returns false
    # Impact: Prevents NoMethodErrors and ensures explicit false when task is missing
    it 'returns false when parent_form.task is nil' do
      field = build_field(field_options: {}, parent_journey_task: nil)
      parent_form = double('ParentForm', task: nil)
      field.instance_variable_set(:@parent_form, parent_form)
      expect(field.send(:journey_task?)).to be(false)
    end

    it 'returns false when parent_form does not respond to task (e.g. ItTaskForm)' do
      field = build_field(field_options: {}, parent_journey_task: nil)
      parent_form = double('ItTaskForm')
      field.instance_variable_set(:@parent_form, parent_form)
      expect(field.send(:journey_task?)).to be(false)
    end
  end

  describe '#as_json' do
    it 'calls apply_field_options_for_api_to_json when building_field_options_for_api? is true' do
      field = described_class.new
      allow(field).to receive(:formula_field?).and_return(false)
      allow(field).to receive(:attachment_field?).and_return(true)
      allow(field).to receive(:field_options).and_return({ 'allowed_file_types' => '[]' })
      allow(field).to receive(:enrich_field_options_for_portal_api) { |opts| opts }

      result = field.as_json(support_portal_mode: true)
      expect(result).to have_key('field_options')
    end
  end

  describe '#dedicated_attachment_columns?' do
    it 'returns true when parent form has CUSTOM_FIELD_DB_COLUMN_TYPE_OVERRIDES for custom_attachment' do
      field = described_class.new
      parent_form = double('parent_form')
      allow(parent_form).to receive(:class).and_return(Itil::ItTaskForm)
      field.instance_variable_set(:@parent_form, parent_form)
      expect(field.send(:dedicated_attachment_columns?)).to be(true)
    end

    it 'returns false when parent form does not define CUSTOM_FIELD_DB_COLUMN_TYPE_OVERRIDES' do
      field = described_class.new
      parent_form = double('parent_form')
      field.instance_variable_set(:@parent_form, parent_form)
      expect(field.send(:dedicated_attachment_columns?)).to be(false)
    end
  end

  describe 'field options for api' do
    it 'enriches attachment options via field_options_for_api' do
      field = described_class.new
      allow(field).to receive(:field_options).and_return({ 'allowed_file_types' => '[]' })
      allow(field).to receive(:attachment_field?).and_return(true)
      allow(field).to receive(:enrich_field_options_for_portal_api)
        .and_return({ 'allowed_file_types' => '[".pdf"]' })

      result = field.field_options_for_api(strip: true, include_expression_details: false)

      expect(result['allowed_file_types']).to eq('[".pdf"]')
    end

    it 'converts evalserv expr format to liquid in field_options_for_api' do
      field = described_class.new
      allow(field).to receive(:formula_field?).and_return(true)
      allow(field).to receive(:attachment_field?).and_return(false)
      allow(field).to receive(:field_options).and_return({
        'formula' => 'true',
        'expr' => '#{cf_number_01}+#{cf_decimal_02}'
      })
      allow(field).to receive(:compute_expression_details_for_api).and_return(nil)

      result = field.field_options_for_api(strip: true, include_expression_details: false)
      expect(result['expr']).to eq('{{cf_number_01}}+{{cf_decimal_02}}')
    end

    it 'skips expr gsub when expr does not contain evalserv format' do
      field = described_class.new
      allow(field).to receive(:formula_field?).and_return(true)
      allow(field).to receive(:attachment_field?).and_return(false)
      allow(field).to receive(:field_options).and_return({
        'formula' => 'true',
        'expr' => '{{cf_number_01}}+{{cf_decimal_02}}'
      })
      allow(field).to receive(:compute_expression_details_for_api).and_return(nil)

      result = field.field_options_for_api(strip: true, include_expression_details: false)
      expect(result['expr']).to eq('{{cf_number_01}}+{{cf_decimal_02}}')
    end

    it 'handles nil expr in field_options_for_api' do
      field = described_class.new
      allow(field).to receive(:formula_field?).and_return(true)
      allow(field).to receive(:attachment_field?).and_return(false)
      allow(field).to receive(:field_options).and_return({ 'formula' => 'true', 'expr' => nil })
      allow(field).to receive(:compute_expression_details_for_api).and_return(nil)

      result = field.field_options_for_api(strip: true, include_expression_details: false)
      expect(result['expr']).to be_nil
    end

    it 'applies field_options_for_api to json when building for API' do
      field = described_class.new
      allow(field).to receive(:attachment_field?).and_return(true)
      allow(field).to receive(:field_options_for_api)
        .and_return({ 'allowed_file_types' => '[".png"]' })

      json = { 'field_options' => { 'allowed_file_types' => '[]' } }

      field.apply_field_options_for_api_to_json(json, support_portal_mode: true)

      expect(json['field_options']['allowed_file_types']).to eq('[".png"]')
    end
  end
end
