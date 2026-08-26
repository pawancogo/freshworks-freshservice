# frozen_string_literal: true
RSpec.describe Catalog::MandatoryDependentFieldNames do

  describe '#call' do

    let(:field) do
      {
        field_type: 'nested_field',
        required: true,
        field_options:
        {
            requester_can_edit: false
        },
        name: 'field_level1',
        nested_field_choices: [
          [
              'category 2',
              'category 2',
              [
                  [
                      'subcategory 1',
                      'subcategory 1',
                      [
                          [
                              'item 1',
                              'item 1'
                          ],
                          [
                              'item 2',
                              'item 2'
                          ]
                      ]
                  ],
                  [
                      'subcategory 2',
                      'subcategory 2',
                      []
                  ]
              ]
          ],
          [
            'category 3',
            'category 3',
            []
          ]
      ],
        nested_fields: [
            {
                name: 'field_level2',
                level: 2
            },
            {
                name: 'field_level3',
                level: 3
            }
        ]
      }
    end

    describe '#call' do
      context 'when user did not passed level 1 input' do
        it 'return only level 1 field name' do
          names = Catalog::MandatoryDependentFieldNames.new(params: {}, field: field).call
          expect(names).to include('field_level1')
        end
      end

      context 'when user passed level_1 input present' do
        context 'when user passed input not have any dependent field' do
          it 'return the level1 field name' do
            names = Catalog::MandatoryDependentFieldNames.new(params: { field_level1: 'category 3' }.with_indifferent_access, field: field).call
            expect(names).to include('field_level1')
          end
        end

        context 'when user passed input have dependent field' do
          it 'return the level1 field name and check for dependent' do
            names = Catalog::MandatoryDependentFieldNames.new(params: { field_level1: 'category 2' }.with_indifferent_access, field: field).call
            expect(names).to match_array(%w[field_level1 field_level2])
          end
        end

        context 'when user passed input has empty value' do
          it 'return the only level1 field name' do
            names = Catalog::MandatoryDependentFieldNames.new(params: { field_level1: '' }.with_indifferent_access, field: field).call
            expect(names).to include('field_level1')
          end
        end
      end

      context 'when user passed level_2 input present' do
        context 'when input not have any dependent field' do
          it 'return the level1 and level2 field name' do
            names = Catalog::MandatoryDependentFieldNames.new(params: { field_level1: 'category 2', field_level2: 'subcategory 2' }.with_indifferent_access, field: field).call
            expect(names).to match_array(%w[field_level1 field_level2])
          end
        end

        context 'when user passed input is empty' do
          it 'return the level1 and level2 field name' do
            names = Catalog::MandatoryDependentFieldNames.new(params: { field_level1: 'category 2', field_level2: '' }.with_indifferent_access, field: field).call
            expect(names).to match_array(%w[field_level1 field_level2])
          end
        end

        context 'when input have dependent field' do
          it 'return the level1 and level2 field name and check for dependent' do
            names = Catalog::MandatoryDependentFieldNames.new(params: { field_level1: 'category 2', field_level2: 'subcategory 1' }.with_indifferent_access, field: field).call
            expect(names).to match_array(%w[field_level1 field_level2 field_level3])
          end
        end
      end
    end
  end
end
