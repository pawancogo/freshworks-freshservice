# frozen_string_literal: true
require 'spec_helper'
require Rails.root.join('components/service_catalog/spec/helpers/shared_fields_helper.rb')

RSpec.describe Catalog::Item, type: :model do
  include Catalog::ItemHelper
  include SharedFieldsHelper

  before_all do
    @account.make_current
    Workspace.primary_workspace&.make_current
    stub_fake_services
    @account.catalog_items.delete_all
  end

  before(:each) do
    @account.make_current
    Workspace.primary_workspace&.make_current
  end

  after(:all) { Account.reset_current_account }

  let(:category) { create_service_category }

  describe '#validation_expression_placeholders' do
    context 'when no fields have a validation_constraint' do
      it 'returns an empty array' do
        item = create_service_item(category.id)
        item.fields = [get_field({ type: :custom_text, label: 'Plain Field' })]
        item.save!

        expect(item.validation_expression_placeholders).to eq([])
      end
    end

    context 'when a field has a validation_constraint with placeholders and strip: true (default)' do
      it 'returns array entry with name and stripped placeholder names' do
        item = create_service_item(category.id)
        field = get_field({ type: :custom_text, label: 'Validated Field' })
        field[:field_options] ||= {}
        field[:field_options]['validation_constraint'] = 'length({{cf_other}}) > 5 && {{cf_second}}) != ""'
        item.fields = [field]
        item.save!
        item.reload

        result = item.validation_expression_placeholders(strip: true)

        validated_field = item.flat_fields.find { |f| f.label == 'Validated Field' }
        entry = result.find { |e| e[:name] == validated_field.name }
        expect(entry).to be_present
        expect(entry[:field_options][:validation_expr][:placeholders]).to include('other')
        expect(entry[:field_options][:validation_expr][:placeholders]).to include('second')
      end
    end

    context 'when strip: false is passed' do
      it 'returns placeholders with account_id suffix appended' do
        item = create_service_item(category.id)
        field = get_field({ type: :custom_text, label: 'Suffixed Field' })
        field[:field_options] ||= {}
        field[:field_options]['validation_constraint'] = '{{cf_name}} != ""'
        item.fields = [field]
        item.save!
        item.reload

        result = item.validation_expression_placeholders(strip: false)

        validated_field = item.flat_fields.find { |f| f.label == 'Suffixed Field' }
        entry = result.find { |e| e[:name] == validated_field.name }
        expect(entry).to be_present
        expect(entry[:field_options][:validation_expr][:placeholders]).to include("cf_name_#{Account.current.id}")
      end
    end

    context 'when validation_constraint is blank for a field' do
      it 'skips that field' do
        item = create_service_item(category.id)
        field = get_field({ type: :custom_text, label: 'Blank Constraint' })
        field[:field_options] ||= {}
        field[:field_options]['validation_constraint'] = ''
        item.fields = [field]
        item.save!
        item.reload

        result = item.validation_expression_placeholders
        blank_field = item.flat_fields.find { |f| f.label == 'Blank Constraint' }
        expect(result.none? { |e| e[:name] == blank_field.name }).to be true
      end
    end

    context 'when a field has nil field_options' do
      it 'skips that field and does not raise (covers field_options&.dig branch)' do
        item = create_service_item(category.id)
        field_with_constraint = get_field({ type: :custom_text, label: 'With Constraint' })
        field_with_constraint[:field_options] ||= {}
        field_with_constraint[:field_options]['validation_constraint'] = '{{cf_x}} > 0'
        item.fields = [field_with_constraint]
        item.save!
        item.reload

        field_nil_options = instance_double(Catalog::ItemFormField, field_options: nil)
        validated_field = item.flat_fields.find { |f| f.label == 'With Constraint' }
        allow(item).to receive(:flat_fields).and_return([field_nil_options, validated_field])

        result = item.validation_expression_placeholders

        expect(result.size).to eq(1)
        expect(result.first[:name]).to eq(validated_field.name)
      end
    end

    context 'when multiple fields have validation_constraint' do
      it 'returns entries only for fields that have a constraint' do
        item = create_service_item(category.id)
        f1 = get_field({ type: :custom_text, label: 'Field A' })
        f1[:field_options] ||= {}
        f1[:field_options]['validation_constraint'] = '{{cf_x}} > 0'
        f2 = get_field({ type: :custom_text, label: 'Field B' })
        f2[:field_options] ||= {}
        f2[:field_options]['validation_constraint'] = '{{cf_y}} != "" && {{cf_z}} > 1'
        f3 = get_field({ type: :custom_text, label: 'No Constraint' })
        item.fields = [f1, f2, f3]
        item.save!
        item.reload

        result = item.validation_expression_placeholders

        field_a = item.flat_fields.find { |f| f.label == 'Field A' }
        field_b = item.flat_fields.find { |f| f.label == 'Field B' }
        field_c = item.flat_fields.find { |f| f.label == 'No Constraint' }
        expect(result.size).to eq(2)
        entry_a = result.find { |e| e[:name] == field_a.name }
        entry_b = result.find { |e| e[:name] == field_b.name }
        expect(entry_a[:field_options][:validation_expr][:placeholders]).to eq(%w[x])
        expect(entry_b[:field_options][:validation_expr][:placeholders]).to match_array(%w[y z])
        expect(result.none? { |e| e[:name] == field_c.name }).to be true
      end
    end

    context 'when duplicate placeholders exist in a constraint' do
      it 'returns unique placeholder names' do
        item = create_service_item(category.id)
        field = get_field({ type: :custom_text, label: 'Dup Field' })
        field[:field_options] ||= {}
        field[:field_options]['validation_constraint'] = '{{cf_dup}} > 0 && {{cf_dup}} < 100'
        item.fields = [field]
        item.save!
        item.reload

        result = item.validation_expression_placeholders
        dup_field = item.flat_fields.find { |f| f.label == 'Dup Field' }
        entry = result.find { |e| e[:name] == dup_field.name }
        expect(entry[:field_options][:validation_expr][:placeholders]).to eq(%w[dup])
      end
    end

    context 'response structure' do
      it 'returns entries with correct shape: name, field_options.validation_expr.placeholders' do
        item = create_service_item(category.id)
        field = get_field({ type: :custom_text, label: 'Shape Test' })
        field[:field_options] ||= {}
        field[:field_options]['validation_constraint'] = '{{cf_abc}} > 0'
        item.fields = [field]
        item.save!
        item.reload

        result = item.validation_expression_placeholders
        expect(result).to be_an(Array)
        entry = result.first
        expect(entry).to have_key(:name)
        expect(entry).to have_key(:field_options)
        expect(entry[:field_options]).to have_key(:validation_expr)
        expect(entry[:field_options][:validation_expr]).to have_key(:placeholders)
        expect(entry[:field_options][:validation_expr][:placeholders]).to be_an(Array)
      end
    end
  end
end
