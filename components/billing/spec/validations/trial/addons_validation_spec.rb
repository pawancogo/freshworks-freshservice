# frozen_string_literal: true
RSpec.describe Trial::AddonsValidation do

  describe 'Addons validations - Create' do
    let(:valid_addons) { { addons: [{ id: 'business_agents', quantity: Trial::Constants::ADDONS_ID_QUANTITY_MAPPING['business_agents'] }] } }

    it 'should return addon is valid when addons are present' do
      addons_validation = described_class.new(valid_addons)
      expect(addons_validation).to be_valid(:create)
    end

    it 'should return as invalid when addons are missing' do
      addons_validation = described_class.new({})
      expect(addons_validation).not_to be_valid(:create)
      expect(addons_validation.errors).to be_of_kind(:addons, :blank)
    end

    it 'should return as invalid when addon contain invalid id data type' do
      addons_validation = described_class.new({ addons: [{ id: 123, quantity: Trial::Constants::ADDONS_ID_QUANTITY_MAPPING['business_agents'] }] })
      expect(addons_validation).not_to be_valid(:create)
      expect(addons_validation.errors).to be_of_kind(:addons, :datatype_mismatch)
    end

    it 'should return as invalid when addons contain unsupported addons IDs' do
      addons_validation = described_class.new({ addons: [{ id: 'saas_management', quantity: Trial::Constants::ADDONS_ID_QUANTITY_MAPPING['business_agents'] }] })
      expect(addons_validation).not_to be_valid(:create)
      expect(addons_validation.errors).to be_of_kind(:addons, :not_included)
    end

    it 'should return as invalid when addons contain invalid quantities' do
      addons_validation = described_class.new({ addons: [{ id: 'business_agents', quantity: 5 }] })
      expect(addons_validation).not_to be_valid(:create)
      expect(addons_validation.errors).to include('business_agents_quantity')
    end
  end

  describe 'Addons validations - Cancel' do
    let(:valid_addons) { { addons: [{ id: Trial::Constants::ADDONS_ID_QUANTITY_MAPPING.keys[0] }] } }

    it 'should return addon is valid when addons are present' do
      addons_validation = described_class.new(valid_addons)
      expect(addons_validation).to be_valid(:cancel)
    end

    it 'should return as invalid when addons are missing' do
      addons_validation = described_class.new({})
      expect(addons_validation).not_to be_valid(:cancel)
      expect(addons_validation.errors).to be_of_kind(:addons, :blank)
    end

    it 'should return as invalid when addon contain invalid id data type' do
      addons_validation = described_class.new({ addons: [{ id: 123 }] })
      expect(addons_validation).not_to be_valid(:cancel)
      expect(addons_validation.errors).to be_of_kind(:addons, :datatype_mismatch)
    end

    it 'should return as invalid when addons contain unsupported IDs' do
      addons_validation = described_class.new({ addons: [{ id: 'saas_management' }] })
      expect(addons_validation).not_to be_valid(:cancel)
      expect(addons_validation.errors).to be_of_kind(:addons, :not_included)
    end
  end
end
