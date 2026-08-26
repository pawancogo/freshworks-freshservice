# frozen_string_literal: true
RSpec.describe Catalog::MandatorySectionFieldNames do
  include Catalog::ItemHelper

  setup :activate_authlogic

  def mandatory_dependent_field
    { name: 'cf_gfhdjksl1', field_type: 'custom_dropdown', item_id: 43, required: false, sections: [{ name: 'First Choice', fields: [{ name: 'cf_level111', field_type: 'nested_field', item_id: 43, required: true, nested_fields: [{ name: 'cf_01_level1121'}, { name: 'cf_02_level1131'}]}, { name: 'cf_second_hm1', field_type: 'custom_number', item_id: 43, required: true, field_type: 'custom_dropdown', item_id: 43, required: true}]}] }
  end

  def manatory_dropdown_field
    { name: 'cf_mandatorydrop1', field_type: 'custom_dropdown', item_id: 43, required: true, sections: [{ name: 'First Choicee', fields: [{ name: 'cf_txtman1', field_type: 'custom_paragraph', item_id: 43, required: true}]}] }
  end

  def not_mandatory_dependent_field
    { name: 'cf_gfhdjksl1', field_type: 'custom_dropdown', item_id: 43, required: false, sections: [{ name: 'First Choice', fields: [{ name: 'cf_level111', field_type: 'nested_field', item_id: 43, required: false, nested_fields: [{ name: 'cf_01_level1121'}, { name: 'cf_02_level1131'}]}, { name: 'cf_second_hm1', field_type: 'custom_number', item_id: 43, required: false, field_type: 'custom_dropdown', item_id: 43, required: false}]}] }
  end

  describe '#call' do
    context 'when user selected section field present' do
      it 'return mandatory sub field names along with dependent field if mandatory' do
        mandatory_field_names = Catalog::MandatorySectionFieldNames.new(params: { 'cf_gfhdjksl1' => 'First Choice', cf_level111: 'category 1', cf_01_level1121: 'subcategory 3' }, field: mandatory_dependent_field).call
        expect(mandatory_field_names.flatten.sort == %w[cf_level111 cf_second_hm1].sort).to be true
      end

      it 'return mandatory names from sub field if dependent field is not mandatory' do
        mandatory_field_names = Catalog::MandatorySectionFieldNames.new(params: { 'cf_gfhdjksl1' => 'First Choice', cf_level111: 'category 1', cf_01_level1121: 'subcategory 3' }, field: not_mandatory_dependent_field).call
        expect(mandatory_field_names).not_to include('cf_01_level1121')
      end
    end

    context 'when nested field input not present' do
      it 'give empty array' do
        mandatory_field_names = Catalog::MandatorySectionFieldNames.new(params: {}, field: manatory_dropdown_field).call
        expect(mandatory_field_names).to eq([])
      end
    end

    context 'user selected section field not present' do
      it 'return empty array' do
        mandatory_field_names = Catalog::MandatorySectionFieldNames.new(params: { 'cf_mandatorydrop1' => 'second' }, field: manatory_dropdown_field).call
        expect(mandatory_field_names).to eq([])
      end
    end
  end
end
