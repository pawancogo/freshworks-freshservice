# frozen_string_literal: true

describe Catalog::DefaultData do

  it 'Should return all the it related catelog categories' do
    categories = Catalog::DefaultData.it_catalog_categories
    catelog_category_names = categories.map { |category_data| category_data[:name] }
    it_samp_category = 'Hardware Provisioning'
    expect(catelog_category_names.include?(it_samp_category)).to eq(true)
  end

  it 'Should return all the hr related catelog categories' do
    categories = Catalog::DefaultData.hr_catalog_categories
    catelog_category_names = categories.map { |category_data| category_data[:name] }
    hr_samp_category = 'Employee Benefits'
    expect(catelog_category_names.include?(hr_samp_category)).to eq(true)
  end

  it 'Should return all the legal related catelog categories' do
    categories = Catalog::DefaultData.legal_catalog_categories
    catelog_category_names = categories.map { |category_data| category_data[:name] }
    legal_samp_category = 'New Legal Documents'
    expect(catelog_category_names.include?(legal_samp_category)).to eq(true)
  end

  it 'Should return all the finance related catelog categories' do
    categories = Catalog::DefaultData.finance_catalog_categories
    expect(categories.present?).to eq(true)
  end

  it 'Should return all the facilities related catelog categories' do
    categories = Catalog::DefaultData.facilities_catalog_categories
    expect(categories.present?).to eq(true)
  end

  it 'Should return general purpose related catelog categories' do
    categories = Catalog::DefaultData.all_purpose_catalog_categories
    catelog_category_names = categories.map { |category_data| category_data[:name] }
    genrl_samp_category = 'General'
    expect(catelog_category_names.include?(genrl_samp_category)).to eq(true)
  end

  it 'Should return all the it related catelog items' do
    items = Catalog::DefaultData.it_catalog_items
    catelog_item_names = items.map { |item_data| item_data[:name] }
    it_samp_item = 'Legal Hold Request'
    expect(catelog_item_names.include?(it_samp_item)).to eq(true)
  end

  it 'Should return general purpose related catelog items' do
    items = Catalog::DefaultData.all_purpose_catalog_items
    catelog_item_names = items.map { |item_data| item_data[:name] }
    genrl_samp_item = 'Email Marketing'
    expect(catelog_item_names.include?(genrl_samp_item)).to eq(true)
  end

  it 'Should return all the hr related catelog items' do
    items = Catalog::DefaultData.hr_catalog_items
    catelog_item_names = items.map { |item_data| item_data[:name] }
    hr_samp_item = 'Benefits Enrollment'
    expect(catelog_item_names.include?(hr_samp_item)).to eq(true)
  end

  it 'Should return all the legal related catelog items' do
    items = Catalog::DefaultData.legal_catalog_items
    catelog_item_names = items.map { |item_data| item_data[:name] }
    legal_samp_item = 'Online Terms - Review (Vendor)'
    expect(catelog_item_names.include?(legal_samp_item)).to eq(true)
  end

  it 'Should return all the finance related catelog items' do
    items = Catalog::DefaultData.finance_catalog_items
    expect(items.present?).to eq(true)
  end

  it 'Should return all the facilities related catelog items' do
    items = Catalog::DefaultData.facilities_catalog_items
    expect(items.present?).to eq(true)
  end

  it 'Should return all the it related catelog item fields' do
    item_fields = Catalog::DefaultData.it_catalog_item_fields
    catelog_item_fields = item_fields.map { |item_data| item_data[:name] }
    samp_field = 'Employee Name'
    expect(catelog_item_fields.include?(samp_field)).to eq(true)
  end

  it 'Should return all the hr related catelog item fields' do
    item_fields = Catalog::DefaultData.hr_catalog_item_fields
    catelog_item_fields = item_fields.map { |item_data| item_data[:name] }
    samp_field = 'Employee Name'
    expect(catelog_item_fields.include?(samp_field)).to eq(true)
  end

  it 'Should return all the finance related catelog item fields' do
    item_fields = Catalog::DefaultData.finance_catalog_item_fields
    expect(item_fields.present?).to eq(true)
  end

  it 'Should return all the facilities related catelog item fields' do
    item_fields = Catalog::DefaultData.facilities_catalog_item_fields
    expect(item_fields.present?).to eq(true)
  end

  it 'Should return all the legal related catelog item fields' do
    item_fields = Catalog::DefaultData.legal_catalog_item_fields
    expect(item_fields.nil?).to eq(false)
  end

  it 'Should return general purpose catelog item fields' do
    item_fields = Catalog::DefaultData.all_purpose_catalog_item_fields
    catelog_item_fields = item_fields.map { |item_data| item_data[:name] }
    samp_field = 'Campaign details'
    expect(catelog_item_fields.include?(samp_field)).to eq(true)
  end

  it 'Should return data source field option' do
    data_src_field = Catalog::DefaultData.data_source_field_option
    expect(data_src_field[:visible_in_agent_portal]).to eq(true)
  end

  context 'multi level hierarchy' do
    context 'when itsm category hierarchy is true' do
      before do
        allow_any_instance_of(Account).to receive(:itsm_category_hierarchy?).and_return(true)
      end

      context 'seed_multi_level_category_and_item? return true when NewFeature is set' do
        before do
          allow(NewFeature).to receive(:greater_than?).with(:service_catalog_seed_v2, Account.current.id).and_return(true)
        end

        it 'should return true' do
          expect(Catalog::DefaultData.seed_multi_level_category_and_item?).to eq(true)
        end
      end

      context 'seed_multi_level_category_and_item? return false when NewFeature is not set' do
        before do
          allow(NewFeature).to receive(:greater_than?).with(:service_catalog_seed_v2, Account.current.id).and_return(false)
        end

        it 'should return false' do
          expect(Catalog::DefaultData.seed_multi_level_category_and_item?).to eq(false)
        end
      end

      context 'when seed_multi_level_category_and_item is true' do
        before do
          allow(NewFeature).to receive(:greater_than?).with(:service_catalog_seed_v2, Account.current.id).and_return(true)
          allow_any_instance_of(Account).to receive(:itsm_category_hierarchy?).and_return(true)
        end

        it 'should return multi level catalog items' do
          expect(Catalog::DefaultData.it_catalog_items).to eq(Catalog::DefaultData.multi_level_catalog_items)
        end

        it 'should return multi level catalog categories' do
          expect(Catalog::DefaultData.it_catalog_categories).to eq(Catalog::DefaultData.multi_level_catalog_categories)
        end

        it 'should return multi level additional items' do
          expect(Catalog::DefaultData.additional_items_list).to eq(Catalog::DefaultData.multi_level_additional_items_list)
        end
      end
    end

    context 'when itsm category hierarchy is false' do
      before do
        allow_any_instance_of(Account).to receive(:itsm_category_hierarchy?).and_return(false)
      end

      context 'seed_multi_level_category_and_item? return false' do
        it 'should return false' do
          expect(Catalog::DefaultData.seed_multi_level_category_and_item?).to eq(false)
        end
      end
    end
  end
end
