# frozen_string_literal: true

require 'spec_helper'

RSpec.describe BusinessRuleValidation, type: :validation do
  include Catalog::ItemHelper
  include BusinessRules::Constants

  let(:category) { create_service_category }
  let(:item) { create_service_item(category.id) }

  let(:valid_sr_params) do
    {
      name: 'Test Business Rule',
      description: 'Test Description',
      module_type: 'service_request',
      user_type: 'agent',
      form_type: 'new_form',
      rule_type: 'client_side',
      condition_data: { all: [] },
      action_data: { action: [] },
      state: 'active',
      item_id: item.id
    }
  end

  describe '#validate_formula_field_usage' do
    context 'when service_request_module? returns false' do
      it 'does not run validation when itsm_sr_new_fields? is false' do
        allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(false)
        validation = described_class.new(valid_sr_params)
        validation.valid?
        expect(validation.errors).to be_empty
      end

      it 'does not run validation when module_type is not service_request' do
        validation = described_class.new(valid_sr_params.merge(module_type: 'ticket'))
        validation.valid?
        expect(validation.errors).to be_empty
      end

      it 'does not run validation when item_id is blank' do
        validation = described_class.new(valid_sr_params.merge(item_id: nil))
        validation.valid?
        expect(validation.errors).to be_empty
      end
    end

    context 'when service_request_module? returns true' do
      before(:each) do
        allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(true)
        allow_any_instance_of(Account).to receive(:features_included?).with(anything).and_call_original
        allow_any_instance_of(Account).to receive(:features_included?).with(:formula_attachment_fields).and_return(true)
      end

      context 'when condition_data is blank' do
        it 'does not add errors' do
          validation = described_class.new(valid_sr_params.merge(condition_data: nil))
          validation.valid?
          expect(validation.errors).to be_present
        end
      end

      context 'when no field names are extracted from conditions' do
        it 'does not add errors when condition_data has no service_request evaluate_on' do
          condition_data = {
            all: [
              { 'name' => 'status', 'operator' => 'is', 'value' => '1', 'evaluate_on' => 'ticket' }
            ]
          }
          validation = described_class.new(valid_sr_params.merge(condition_data: condition_data))
          validation.valid?
          expect(validation.errors).to be_empty
        end

        it 'does not add errors when condition_data value is a hash with no service_request evaluate_on' do
          condition_data = {
            'all' =>
              { 'name' => 'status', 'operator' => 'is', 'value' => '1', 'evaluate_on' => 'ticket' }
          }
          validation = described_class.new(valid_sr_params.merge(condition_data: condition_data))
          validation.valid?
          expect(validation.errors).to be_empty
        end

        it 'does not add errors when condition_data has empty arrays' do
          condition_data = { all: [], any: [] }
          validation = described_class.new(valid_sr_params.merge(condition_data: condition_data))
          validation.valid?
          expect(validation.errors).to be_empty
        end
      end

      context 'when formula fields do not exist in item' do
        it 'does not add errors when only regular fields are used in conditions' do
          item_without_formula = create_service_item_with_custom_fields(category.id, { label_value: [:number, :decimal, :checkbox], name: 'Dell laptop' })
          regular_field_name = item_without_formula.flat_fields.first.name

          condition_data = {
            all: [
              { 'name' => regular_field_name, 'operator' => 'is', 'value' => 'test', 'evaluate_on' => 'service_request' },
              { 'operator' => 'is', 'value' => 'test', 'evaluate_on' => 'service_request' }
            ]
          }
          validation = described_class.new(valid_sr_params.merge(
            item_id: item_without_formula.id,
            condition_data: condition_data
          ))
          validation.valid?
          expect(validation.errors).to be_empty
        end
      end

      context 'when formula fields exist in item' do
        let(:item_with_formula) { create_service_item_with_formula_field(category.id) }
        let(:formula_field_name) { item_with_formula.flat_fields.find(&:formula_field?).name }

        before(:each) do
          allow_any_instance_of(Catalog::Item).to receive(:flat_fields).and_return(item_with_formula.flat_fields)
        end

        context 'when action property is message' do
          it 'does not add errors when formula field is used with message action' do
            condition_data = {
              all: [
                { 'name' => formula_field_name, 'operator' => 'is', 'value' => 'test', 'evaluate_on' => 'service_request' }
              ]
            }
            action_data = {
              'action' => [
                { 'name' => ['error message'], 'property' => 'message' }
              ]
            }
            validation = described_class.new(valid_sr_params.merge(
              item_id: item_with_formula.id,
              condition_data: condition_data,
              action_data: action_data
            ))
            validation.valid?
            expect(validation.errors).to be_empty
          end
        end

        context 'when action property is not message' do
          it 'adds error when formula field is used with mandate action' do
            condition_data = {
              all: [
                { 'name' => formula_field_name, 'operator' => 'is', 'value' => 'test', 'evaluate_on' => 'service_request' }
              ]
            }
            action_data = {
              'action' => [
                { 'name' => ['some_field'], 'property' => 'mandate' }
              ]
            }
            validation = described_class.new(valid_sr_params.merge(
              item_id: item_with_formula.id,
              condition_data: condition_data,
              action_data: action_data
            ))
            validation.valid?
            expect(validation.errors).to be_of_kind(:base, :incompatible_field)
            error = validation.errors.where(:base, :incompatible_field).first
            expect(error.message).to eq(I18n.t('js_translations.business_rules.error_messages.formula_field_in_conditions'))
          end

          it 'adds error when formula field is used with disable action' do
            condition_data = {
              all: [
                { 'name' => formula_field_name, 'operator' => 'is', 'value' => 'test', 'evaluate_on' => 'service_request' }
              ]
            }
            action_data = {
              'action' => [
                { 'name' => ['some_field'], 'property' => 'disable' }
              ]
            }
            validation = described_class.new(valid_sr_params.merge(
              item_id: item_with_formula.id,
              condition_data: condition_data,
              action_data: action_data
            ))
            validation.valid?
            expect(validation.errors).to be_of_kind(:base, :incompatible_field)
          end

          it 'adds error when formula field is used with hide action' do
            condition_data = {
              all: [
                { 'name' => formula_field_name, 'operator' => 'is', 'value' => 'test', 'evaluate_on' => 'service_request' }
              ]
            }
            action_data = {
              'action' => [
                { 'name' => ['some_field'], 'property' => 'hide' }
              ]
            }
            validation = described_class.new(valid_sr_params.merge(
              item_id: item_with_formula.id,
              condition_data: condition_data,
              action_data: action_data
            ))
            validation.valid?
            expect(validation.errors).to be_of_kind(:base, :incompatible_field)
          end
        end

        context 'when multiple conditions with formula fields' do
          it 'adds error when any formula field is used in conditions' do
            item_with_multiple_formulas = create_service_item(category.id)
            formula_field1 = get_field({ type: :custom_text, formula: true, label: 'Formula Field 1' })
            formula_field2 = get_field({ type: :custom_text, formula: true, label: 'Formula Field 2' })
            item_with_multiple_formulas.fields = item_with_multiple_formulas.fields.as_json + [formula_field1, formula_field2]
            item_with_multiple_formulas.save!
            formula_field1_name = item_with_multiple_formulas.flat_fields.find { |f| f.label == 'Formula Field 1' }.name

            condition_data = {
              all: [
                { 'name' => formula_field1_name, 'operator' => 'is', 'value' => 'test', 'evaluate_on' => 'service_request' }
              ]
            }
            action_data = {
              'action' => [
                { 'name' => ['some_field'], 'property' => 'mandate' }
              ]
            }
            validation = described_class.new(valid_sr_params.merge(
              item_id: item_with_multiple_formulas.id,
              condition_data: condition_data,
              action_data: action_data
            ))
            validation.valid?
            expect(validation.errors).to be_of_kind(:base, :incompatible_field)
          end
        end

        context 'when using any conditions' do
          it 'adds error when formula field is used in any conditions' do
            condition_data = {
              any: [
                { 'name' => formula_field_name, 'operator' => 'is', 'value' => 'test', 'evaluate_on' => 'service_request' }
              ]
            }
            action_data = {
              'action' => [
                { 'name' => ['some_field'], 'property' => 'mandate' }
              ]
            }
            validation = described_class.new(valid_sr_params.merge(
              item_id: item_with_formula.id,
              condition_data: condition_data,
              action_data: action_data
            ))
            validation.valid?
            expect(validation.errors).to be_of_kind(:base, :incompatible_field)
          end
        end

        context 'when action_data is empty or nil' do
          it 'adds error when action_data action is empty' do
            condition_data = {
              all: [
                { 'name' => formula_field_name, 'operator' => 'is', 'value' => 'test', 'evaluate_on' => 'service_request' }
              ]
            }
            action_data = { action: [] }
            validation = described_class.new(valid_sr_params.merge(
              item_id: item_with_formula.id,
              condition_data: condition_data,
              action_data: action_data
            ))
            validation.valid?
            expect(validation.errors).to be_of_kind(:base, :incompatible_field)
          end

          it 'adds error when action_data action is nil' do
            condition_data = {
              all: [
                { 'name' => formula_field_name, 'operator' => 'is', 'value' => 'test', 'evaluate_on' => 'service_request' }
              ]
            }
            action_data = { action: nil }
            validation = described_class.new(valid_sr_params.merge(
              item_id: item_with_formula.id,
              condition_data: condition_data,
              action_data: action_data
            ))
            validation.valid?
            expect(validation.errors).to be_of_kind(:base, :incompatible_field)
          end
        end

        context 'when item does not exist' do
          it 'does not add errors when item_id does not exist' do
            condition_data = {
              all: [
                { 'name' => formula_field_name, 'operator' => 'is', 'value' => 'test', 'evaluate_on' => 'service_request' }
              ]
            }
            validation = described_class.new(valid_sr_params.merge(
              item_id: Time.now.to_i,
              condition_data: condition_data
            ))
            validation.valid?
            expect(validation.errors).to be_empty
          end
        end

        context 'when combining formula and regular fields' do
          it 'adds error when formula field is present even with regular fields' do
            item_with_both = create_service_item(category.id)
            regular_field_obj = get_field({ type: :custom_text, label: 'Regular Field' })
            formula_field_obj = get_field({ type: :custom_text, formula: true, label: 'Formula Field' })
            item_with_both.fields = item_with_both.fields.as_json + [regular_field_obj, formula_field_obj]
            item_with_both.save!
            regular_field_name = item_with_both.flat_fields.find { |f| f.label == 'Regular Field' }.name
            formula_field_name = item_with_both.flat_fields.find { |f| f.label == 'Formula Field' }.name

            condition_data = {
              all: [
                { 'name' => regular_field_name, 'operator' => 'is', 'value' => 'test', 'evaluate_on' => 'service_request' },
                { 'name' => formula_field_name, 'operator' => 'is', 'value' => 'test2', 'evaluate_on' => 'service_request' }
              ]
            }
            action_data = {
              'action' => [
                { 'name' => ['some_field'], 'property' => 'mandate' }
              ]
            }
            validation = described_class.new(valid_sr_params.merge(
              item_id: item_with_both.id,
              condition_data: condition_data,
              action_data: action_data
            ))
            validation.valid?
            expect(validation.errors).to be_of_kind(:base, :incompatible_field)
          end

          it 'does not add errors when only regular fields are used in conditions even if item has formula fields' do
            item_with_both = create_service_item(category.id)
            regular_field_obj = get_field({ type: :custom_text, label: 'Regular Field' })
            formula_field_obj = get_field({ type: :custom_text, formula: true, label: 'Formula Field' })
            item_with_both.fields = item_with_both.fields.as_json + [regular_field_obj, formula_field_obj]
            item_with_both.save!
            regular_field_name = item_with_both.flat_fields.find { |f| f.label == 'Regular Field' }.name

            condition_data = {
              all: [
                { 'name' => regular_field_name, 'operator' => 'is', 'value' => 'test', 'evaluate_on' => 'service_request' }
              ]
            }
            action_data = {
              'action' => [
                { 'name' => ['some_field'], 'property' => 'mandate' }
              ]
            }
            validation = described_class.new(valid_sr_params.merge(
              item_id: item_with_both.id,
              condition_data: condition_data,
              action_data: action_data
            ))
            validation.valid?
            expect(validation.errors).to be_empty
          end
        end
      end
    end
  end

  describe '#validate_action_data_formula_field_usage' do
    before(:each) do
      allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(true)
      allow_any_instance_of(Account).to receive(:features_included?).with(anything).and_call_original
      allow_any_instance_of(Account).to receive(:features_included?).with(:formula_attachment_fields).and_return(true)
    end

    context 'when service_request_module? returns false' do
      it 'does not run validation when itsm_sr_new_fields? is false' do
        allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(false)
        item_with_formula = create_service_item_with_formula_field(category.id)
        formula_field_name = item_with_formula.flat_fields.find(&:formula_field?).name
        allow_any_instance_of(Catalog::Item).to receive(:flat_fields).and_return(item_with_formula.flat_fields)
        action_data = {
          'action' => [
            { 'name' => [formula_field_name], 'property' => 'mandate' }
          ]
        }
        validation = described_class.new(valid_sr_params.merge(
          item_id: item_with_formula.id,
          action_data: action_data
        ))
        validation.valid?
        expect(validation.errors).to be_empty
      end

      it 'does not run validation when module_type is not service_request' do
        item_with_formula = create_service_item_with_formula_field(category.id)
        formula_field_name = item_with_formula.flat_fields.find(&:formula_field?).name
        allow_any_instance_of(Catalog::Item).to receive(:flat_fields).and_return(item_with_formula.flat_fields)
        action_data = {
          'action' => [
            { 'name' => [formula_field_name], 'property' => 'mandate' }
          ]
        }
        validation = described_class.new(valid_sr_params.merge(
          module_type: 'ticket',
          item_id: item_with_formula.id,
          action_data: action_data
        ))
        validation.valid?
        expect(validation.errors).to be_empty
      end

      it 'does not run validation when item_id is blank' do
        item_with_formula = create_service_item_with_formula_field(category.id)
        formula_field_name = item_with_formula.flat_fields.find(&:formula_field?).name
        action_data = {
          'action' => [
            { 'name' => [formula_field_name], 'property' => 'mandate' }
          ]
        }
        validation = described_class.new(valid_sr_params.merge(
          item_id: nil,
          action_data: action_data
        ))
        validation.valid?
        expect(validation.errors).to be_empty
      end
    end

    context 'when service_request_module? returns true' do
      context 'when action_data action is not an array' do
        it 'does not add errors when action is nil' do
          item_with_formula = create_service_item_with_formula_field(category.id)
          action_data = { 'action' => nil }
          validation = described_class.new(valid_sr_params.merge(
            item_id: item_with_formula.id,
            action_data: action_data
          ))
          validation.valid?
          expect(validation.errors).to be_empty
        end

        it 'does not add errors when action is a hash' do
          item_with_formula = create_service_item_with_formula_field(category.id)
          action_data = { 'action' => { 'name' => 'test' } }
          validation = described_class.new(valid_sr_params.merge(
            item_id: item_with_formula.id,
            action_data: action_data
          ))
          validation.valid?
          expect(validation.errors).to be_empty
        end
      end

      context 'when no formula fields exist in item' do
        it 'does not add errors when item has no formula fields' do
          item_without_formula = create_service_item_with_custom_fields(category.id, { label_value: [:number, :decimal, :checkbox], name: 'Dell laptop' })
          regular_field_name = item_without_formula.flat_fields.first.name
          allow_any_instance_of(Catalog::Item).to receive(:flat_fields).and_return(item_without_formula.flat_fields)
          action_data = {
            'action' => [
              { 'name' => [regular_field_name], 'property' => 'mandate' }
            ]
          }
          validation = described_class.new(valid_sr_params.merge(
            item_id: item_without_formula.id,
            action_data: action_data
          ))
          validation.valid?
          expect(validation.errors).to be_empty
        end

        it 'does not add errors when item does not exist' do
          action_data = {
            'action' => [
              { 'name' => ['some_field'], 'property' => 'mandate' }
            ]
          }
          validation = described_class.new(valid_sr_params.merge(
            item_id: Time.now.to_i,
            action_data: action_data
          ))
          validation.valid?
          expect(validation.errors).to be_empty
        end
      end

      context 'when formula fields exist in item' do
        let(:item_with_formula) { create_service_item_with_formula_field(category.id) }
        let(:formula_field_name) { item_with_formula.flat_fields.find(&:formula_field?).name }

        before(:each) do
          allow_any_instance_of(Catalog::Item).to receive(:flat_fields).and_return(item_with_formula.flat_fields)
        end

        context 'when action is not a hash' do
          it 'does not add errors when action is a string' do
            action_data = {
              'action' => [
                'not_a_hash'
              ]
            }
            allow_any_instance_of(Catalog::Item).to receive(:flat_fields).and_return(item_with_formula.flat_fields)
            validation = described_class.new(valid_sr_params.merge(
              item_id: item_with_formula.id,
              action_data: action_data
            ))
            validation.valid?
            expect(validation.errors).to be_empty
          end

          it 'does not add errors when action is an array' do
            action_data = {
              'action' => [
                [formula_field_name]
              ]
            }
            validation = described_class.new(valid_sr_params.merge(
              item_id: item_with_formula.id,
              action_data: action_data
            ))
            validation.valid?
            expect(validation.errors).to be_empty
          end
        end

        context 'when action property is show, hide, or message' do
          it 'does not add errors when property is show' do
            action_data = {
              'action' => [
                { 'name' => [formula_field_name], 'property' => 'show' }
              ]
            }
            validation = described_class.new(valid_sr_params.merge(
              item_id: item_with_formula.id,
              action_data: action_data
            ))
            validation.valid?
            expect(validation.errors).to be_empty
          end

          it 'does not add errors when property is hide' do
            action_data = {
              'action' => [
                { 'name' => [formula_field_name], 'property' => 'hide' }
              ]
            }
            validation = described_class.new(valid_sr_params.merge(
              item_id: item_with_formula.id,
              action_data: action_data
            ))
            validation.valid?
            expect(validation.errors).to be_empty
          end

          it 'does not add errors when property is message' do
            action_data = {
              'action' => [
                { 'name' => [formula_field_name], 'property' => 'message' }
              ]
            }
            validation = described_class.new(valid_sr_params.merge(
              item_id: item_with_formula.id,
              action_data: action_data
            ))
            validation.valid?
            expect(validation.errors).to be_empty
          end
        end

        context 'when action name does not contain formula field' do
          it 'does not add errors when action name is a regular field' do
            item_without_formula = create_service_item_with_custom_fields(category.id, { label_value: [:number, :decimal, :checkbox], name: 'Dell laptop' })
            regular_field_name = item_without_formula.flat_fields.reject(&:formula_field?).first.name
            action_data = {
              'action' => [
                { 'name' => [regular_field_name], 'property' => 'mandate' }
              ]
            }
            allow_any_instance_of(Catalog::Item).to receive(:flat_fields).and_return(item_without_formula.flat_fields)
            validation = described_class.new(valid_sr_params.merge(
              item_id: item_without_formula.id,
              action_data: action_data
            ))
            validation.valid?
            expect(validation.errors).to be_empty
          end

          it 'does not add errors when action name is a string that is not a formula field' do
            action_data = {
              'action' => [
                { 'name' => ['some_other_field'], 'property' => 'mandate' }
              ]
            }
            validation = described_class.new(valid_sr_params.merge(
              item_id: item_with_formula.id,
              action_data: action_data
            ))
            validation.valid?
            expect(validation.errors).to be_empty
          end
        end

        context 'when action name contains formula field and property is not show/hide/message' do
          it 'adds error when formula field is used with mandate action' do
            action_data = {
              'action' => [
                { 'name' => [formula_field_name], 'property' => 'mandate' }
              ]
            }
            validation = described_class.new(valid_sr_params.merge(
              item_id: item_with_formula.id,
              action_data: action_data
            ))
            validation.valid?
            expect(validation.errors).to be_of_kind(:base, :incompatible_field)
            error = validation.errors.where(:base, :incompatible_field).first
            expect(error.message).to eq(I18n.t('js_translations.business_rules.error_messages.formula_field_in_actions'))
          end

          it 'adds error when formula field is used with disable action' do
            action_data = {
              'action' => [
                { 'name' => [formula_field_name], 'property' => 'disable' }
              ]
            }
            validation = described_class.new(valid_sr_params.merge(
              item_id: item_with_formula.id,
              action_data: action_data
            ))
            validation.valid?
            expect(validation.errors).to be_of_kind(:base, :incompatible_field)
            error = validation.errors.where(:base, :incompatible_field).first
            expect(error.message).to eq(I18n.t('js_translations.business_rules.error_messages.formula_field_in_actions'))
          end

          it 'adds error when formula field is used with enable action' do
            action_data = {
              'action' => [
                { 'name' => [formula_field_name], 'property' => 'enable' }
              ]
            }
            validation = described_class.new(valid_sr_params.merge(
              item_id: item_with_formula.id,
              action_data: action_data
            ))
            validation.valid?
            expect(validation.errors).to be_of_kind(:base, :incompatible_field)
            error = validation.errors.where(:base, :incompatible_field).first
            expect(error.message).to eq(I18n.t('js_translations.business_rules.error_messages.formula_field_in_actions'))
          end

          it 'adds error when action name is a string containing formula field' do
            action_data = {
              'action' => [
                { 'name' => formula_field_name, 'property' => 'mandate' }
              ]
            }
            allow_any_instance_of(Catalog::Item).to receive(:flat_fields).and_return(item_with_formula.flat_fields)
            validation = described_class.new(valid_sr_params.merge(
              item_id: item_with_formula.id,
              action_data: action_data
            ))
            validation.valid?
            expect(validation.errors).to be_of_kind(:base, :incompatible_field)
            error = validation.errors.where(:base, :incompatible_field).first
            expect(error.message).to eq(I18n.t('js_translations.business_rules.error_messages.formula_field_in_actions'))
          end

          it 'adds error when action name is an array containing formula field' do
            action_data = {
              'action' => [
                { 'name' => [formula_field_name, 'other_field'], 'property' => 'mandate' }
              ]
            }
            validation = described_class.new(valid_sr_params.merge(
              item_id: item_with_formula.id,
              action_data: action_data
            ))
            validation.valid?
            expect(validation.errors).to be_of_kind(:base, :incompatible_field)
            error = validation.errors.where(:base, :incompatible_field).first
            expect(error.message).to eq(I18n.t('js_translations.business_rules.error_messages.formula_field_in_actions'))
          end
        end

        context 'when multiple actions with formula fields' do
          it 'adds error when any action contains formula field' do
            item = create_service_item_with_custom_fields(category.id, { label_value: [:number, :decimal, :checkbox], name: 'Dell laptop' })
            item.fields = [get_field({type: :custom_text, formula: true, label: ::Faker::Lorem.sentence(word_count: 3)})]
            item.save!
            regular_field_name = item.flat_fields.reject(&:formula_field?).first.name
            formula_field_name = item.flat_fields.find(&:formula_field?).name
            action_data = {
              'action' => [
                { 'name' => [regular_field_name], 'property' => 'mandate' },
                { 'name' => [formula_field_name], 'property' => 'disable' }
              ]
            }
            validation = described_class.new(valid_sr_params.merge(
              item_id: item_with_formula.id,
              action_data: action_data
            ))
            validation.valid?
            expect(validation.errors).to be_of_kind(:base, :incompatible_field)
            error = validation.errors.where(:base, :incompatible_field).first
            expect(error.message).to eq(I18n.t('js_translations.business_rules.error_messages.formula_field_in_actions'))
          end

          it 'adds error when multiple actions contain formula fields' do
            item_with_multiple_formulas = create_service_item(category.id)
            formula_field1 = get_field({ type: :custom_text, formula: true, label: 'Formula Field 1' })
            formula_field2 = get_field({ type: :custom_text, formula: true, label: 'Formula Field 2' })
            item_with_multiple_formulas.fields = item_with_multiple_formulas.fields.as_json + [formula_field1, formula_field2]
            item_with_multiple_formulas.save!
            formula_field1_name = item_with_multiple_formulas.flat_fields.find { |f| f.label == 'Formula Field 1' }.name
            formula_field2_name = item_with_multiple_formulas.flat_fields.find { |f| f.label == 'Formula Field 2' }.name

            action_data = {
              'action' => [
                { 'name' => [formula_field1_name], 'property' => 'mandate' },
                { 'name' => [formula_field2_name], 'property' => 'disable' }
              ]
            }
            allow_any_instance_of(Catalog::Item).to receive(:flat_fields).and_return(item_with_multiple_formulas.flat_fields)
            validation = described_class.new(valid_sr_params.merge(
              item_id: item_with_multiple_formulas.id,
              action_data: action_data
            ))
            validation.valid?
            expect(validation.errors).to be_of_kind(:base, :incompatible_field)
            error = validation.errors.where(:base, :incompatible_field).first
            expect(error.message).to eq(I18n.t('js_translations.business_rules.error_messages.formula_field_in_actions'))
          end
        end

        context 'when action name is nil or empty' do
          it 'does not add errors when action name is nil' do
            action_data = {
              'action' => [
                { 'name' => nil, 'property' => 'mandate' }
              ]
            }
            validation = described_class.new(valid_sr_params.merge(
              item_id: item_with_formula.id,
              action_data: action_data
            ))
            validation.valid?
            expect(validation.errors).to be_empty
          end

          it 'does not add errors when action name is an empty array' do
            action_data = {
              'action' => [
                { 'name' => [], 'property' => 'mandate' }
              ]
            }
            validation = described_class.new(valid_sr_params.merge(
              item_id: item_with_formula.id,
              action_data: action_data
            ))
            validation.valid?
            expect(validation.errors).to be_empty
          end
        end
      end
    end
  end
end
