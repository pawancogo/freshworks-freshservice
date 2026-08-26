# frozen_string_literal: true

require 'spec_helper'

RSpec.describe FreshserviceSdk::Msp::Blueprinter::FieldExtension, type: :unit do
  describe 'rendering field' do
    let(:test_object) do
      {
        common_field: Faker::Lorem.word,
        msp_field: Faker::Lorem.word,
        itsm_field: Faker::Lorem.word,
        itsm_conditional_field: Faker::Lorem.word,
        msp_conditional_field: Faker::Lorem.word
      }
    end

    context 'with valid configuration' do
      let(:test_blueprinter) do
        Class.new(Blueprinter::Base) do
          view :default do
            field :common_field
            field :itsm_field, account_mode: :itsm
            field :msp_field, account_mode: :msp
            field :itsm_conditional_field, account_mode: :itsm, if: -> (_field_name, object, _options) { object[:condition] }
            field :msp_conditional_field, account_mode: :msp, if: -> (_field_name, object, _options) { object[:condition] }
          end
        end
      end

      context 'when current account is not set' do
        it 'logs a warning and skips the field' do
          Account.reset_current_account
          expect(Rails.logger).to receive(:warn).with("Since current account is not set, itsm_field will be skipped")
          expect(Rails.logger).to receive(:warn).with("Since current account is not set, msp_field will be skipped")
          expect(Rails.logger).to receive(:warn).with("Since current account is not set, itsm_conditional_field will be skipped")
          expect(Rails.logger).to receive(:warn).with("Since current account is not set, msp_conditional_field will be skipped")
          response = test_blueprinter.render_as_hash(test_object)
          expect(response).to eq({ common_field: test_object[:common_field] })
        end
      end

      context 'when account mode is itsm' do
        it 'renders itsm and common fields' do
          response = test_blueprinter.render_as_hash(test_object)
          expect(response).to eq({ common_field: test_object[:common_field], itsm_field: test_object[:itsm_field] })
        end

        it 'renders conditional fields' do
          test_object[:condition] = true
          response = test_blueprinter.render_as_hash(test_object)
          expect(response).to eq({ common_field: test_object[:common_field], itsm_field: test_object[:itsm_field], itsm_conditional_field: test_object[:itsm_conditional_field] })
        end
      end

      context 'when account mode is msp', account_mode: :msp do
        it 'renders msp and common fields' do
          response = test_blueprinter.render_as_hash(test_object)
          expect(response).to eq({ common_field: test_object[:common_field], msp_field: test_object[:msp_field] })
        end

        it 'renders conditional fields' do
          test_object[:condition] = true
          response = test_blueprinter.render_as_hash(test_object)
          expect(response).to eq({ common_field: test_object[:common_field], msp_field: test_object[:msp_field], msp_conditional_field: test_object[:msp_conditional_field] })
        end
      end
    end

    context 'with invalid configuration' do
      let(:test_blueprinter) do
        Class.new(Blueprinter::Base) do
          view :default do
            field :common_field
            field :invalid_field, account_mode: :invalid
          end
        end
      end

      it 'raises an error when mode is invalid' do
        expect { test_blueprinter.render_as_hash(test_object) }.to raise_error(ArgumentError, 'invalid account mode - invalid')
      end
    end
  end

  describe 'rendering association' do
    let(:test_object) do
      {
        common_association: {
          field_name: Faker::Lorem.word
        },
        msp_association: {
          field_name: Faker::Lorem.word
        },
        itsm_association: {
          field_name: Faker::Lorem.word
        },
        itsm_conditional_association: {
          field_name: Faker::Lorem.word
        },
        msp_conditional_association: {
          field_name: Faker::Lorem.word
        }
      }
    end

    let(:association_blueprint) do
      Class.new(Blueprinter::Base) do
        field :field_name
      end
    end

    before do
      stub_const('AssociationBlueprint', association_blueprint)
    end

    let(:test_blueprinter) do
      Class.new(Blueprinter::Base) do
        view :default do
          association :common_association, blueprint: AssociationBlueprint
          association :itsm_association, account_mode: :itsm, blueprint: AssociationBlueprint
          association :msp_association, account_mode: :msp, blueprint: AssociationBlueprint
          association :itsm_conditional_association, account_mode: :itsm, if: -> (_field_name, object, _options) { object[:condition] }, blueprint: AssociationBlueprint
          association :msp_conditional_association, account_mode: :msp, if: -> (_field_name, object, _options) { object[:condition] }, blueprint: AssociationBlueprint
        end
      end
    end

    context 'with valid configuration' do
      context 'when current account is not set' do
        it 'logs a warning and skips the association' do
          Account.reset_current_account
          expect(Rails.logger).to receive(:warn).with("Since current account is not set, itsm_association will be skipped")
          expect(Rails.logger).to receive(:warn).with("Since current account is not set, msp_association will be skipped")
          expect(Rails.logger).to receive(:warn).with("Since current account is not set, itsm_conditional_association will be skipped")
          expect(Rails.logger).to receive(:warn).with("Since current account is not set, msp_conditional_association will be skipped")
          response = test_blueprinter.render_as_hash(test_object)
          expect(response).to eq({ common_association: { field_name: test_object[:common_association][:field_name] } })
        end
      end

      context 'when account mode is itsm' do
        it 'renders itsm and common associations' do
          response = test_blueprinter.render_as_hash(test_object)
          expect(response).to eq({ common_association: { field_name: test_object[:common_association][:field_name] }, itsm_association: { field_name: test_object[:itsm_association][:field_name] } })
        end

        it 'renders conditional associations' do
          test_object[:condition] = true
          response = test_blueprinter.render_as_hash(test_object)
          expect(response).to eq({ common_association: { field_name: test_object[:common_association][:field_name] }, itsm_association: { field_name: test_object[:itsm_association][:field_name] }, itsm_conditional_association: { field_name: test_object[:itsm_conditional_association][:field_name] } })
        end
      end

      context 'when account mode is msp', account_mode: :msp do
        it 'renders msp and common associations' do
          response = test_blueprinter.render_as_hash(test_object)
          expect(response).to eq({ common_association: { field_name: test_object[:common_association][:field_name] }, msp_association: { field_name: test_object[:msp_association][:field_name] } })
        end

        it 'renders conditional associations' do
          test_object[:condition] = true
          response = test_blueprinter.render_as_hash(test_object)
          expect(response).to eq({ common_association: { field_name: test_object[:common_association][:field_name] }, msp_association: { field_name: test_object[:msp_association][:field_name] }, msp_conditional_association: { field_name: test_object[:msp_conditional_association][:field_name] } })
        end
      end
    end
  end
end
