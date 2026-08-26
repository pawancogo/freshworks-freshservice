# frozen_string_literal: true

require 'spec_helper'

module InstanceManagement
  module Modules
    module Concerns
      RSpec.describe ::InstanceManagement::BusinessRuleExportConcern, type: :module do
        let(:dummy_class) do
          Class.new do
            include ::InstanceManagement::BusinessRuleExportConcern
            def construct_dependency(obj, val, config_name)
              [obj, val, config_name]
            end

            def construct_remote_dependency_config(field_name, field_value)
              # Default implementation - can be stubbed in tests
              nil
            end
          end
        end
        let(:instance) { dummy_class.new }

        before do
          stub_const('BusinessRules::Constants::LOOKUP_CLASS_MAPPER', { foo: 'FooClass' })
          stub_const('ActiveRecord::Base', Class.new do
            def self.const_get(name)
              (name == 'FooClass') ? Class.new do
                def self.find_by(id:)
                  (id == 42) ? 'found_object' : nil
                end
                def safe_send(sym)
                  'config_name'
                end
              end : nil
            end
          end)
        end

        it 'calls construct_dependency with found object and config_name' do
          expect(instance.transform_lookup_value(:foo, 42)).to eq(['found_object', 42, 'config_name'])
        end

        it 'calls construct_dependency with nil if not found' do
          expect(instance.transform_lookup_value(:foo, 99)).to eq([nil, 99, 'config_name'])
        end

        it 'raises if LOOKUP_CLASS_MAPPER returns nil' do
          stub_const('BusinessRules::Constants::LOOKUP_CLASS_MAPPER', { missing: nil })
          expect do
            instance.transform_lookup_value(:missing, 42)
          end.to raise_error(NameError)
        end

        describe '#transform_field_name' do
          it 'returns the field_name as is (symbol)' do
            expect(instance.transform_field_name(:foo, :ticket)).to eq(:foo)
          end

          it 'returns the field_name as is (string)' do
            expect(instance.transform_field_name('bar', nil)).to eq('bar')
          end

          it 'returns nil if field_name is nil' do
            expect(instance.transform_field_name(nil, :ticket)).to eq(nil)
          end
        end

        describe '#transform_value_to_api_name' do
          before do
            allow(instance).to receive(:fields_list).and_return([double('Field', name: 'bar')])
            allow(instance).to receive(:transform_source_value).and_return('src')
            allow(instance).to receive(:transform_status_value).and_return('stat')
            allow(instance).to receive(:transform_workspace).and_return('ws')
            allow(instance).to receive(:transform_field_name).and_return(:foo)
            allow(instance).to receive(:transform_lookup_value).and_return('lookup')
            allow(instance).to receive(:transform_field_value).and_return('fieldval')
          end

          it 'calls transform_source_value for :source' do
            expect(instance).to receive(:transform_source_value).with('val').and_return('src')
            expect(instance.transform_value_to_api_name(:source, 'val', :action, nil)).to eq('src')
          end

          it 'calls transform_status_value for :status' do
            expect(instance).to receive(:transform_status_value).with('val').and_return('stat')
            expect(instance.transform_value_to_api_name(:status, 'val', :action, nil)).to eq('stat')
          end

          it 'calls transform_workspace for :workspace_id' do
            expect(instance).to receive(:transform_workspace).with('val').and_return('ws')
            expect(instance.transform_value_to_api_name(:workspace_id, 'val', :action, nil)).to eq('ws')
          end

          it 'calls transform_field_name and transform_lookup_value for LOOKUP_CLASS_MAPPER key' do
            stub_const('BusinessRules::Constants::LOOKUP_CLASS_MAPPER', { foo: 'FooClass' })
            expect(instance).to receive(:transform_field_name).with(:foo, nil).and_return(:foo)
            expect(instance).to receive(:transform_lookup_value).with(:foo, 'val').and_return('lookup')
            expect(instance.transform_value_to_api_name(:foo, 'val', :action, nil)).to eq('lookup')
          end

          it 'calls transform_field_value if field_name matches a field in fields_list' do
            expect(instance).to receive(:fields_list).and_return([double('Field', name: 'bar')])
            expect(instance).to receive(:transform_field_value).with(:bar, 'val', :action).and_return('fieldval')
            expect(instance.transform_value_to_api_name(:bar, 'val', :action, nil)).to eq('fieldval')
          end

          it 'returns field_value for all other cases' do
            expect(instance.transform_value_to_api_name(:other, 'val', :action, nil)).to eq('val')
          end

          context 'direct test for ITAM lookup fields' do
            before do
              allow(instance).to receive(:construct_remote_dependency_config).and_return('remote_dep_result')
            end

            it 'matches field_name when it is in ITAM_LOOKUP_CLASS_MAPPER.keys' do
              expect(BusinessRules::Constants::ITAM_LOOKUP_CLASS_MAPPER.keys).to include(:itam_assets)
              expect(instance.transform_value_to_api_name(:itam_assets, 123, :action, :ticket)).to eq('remote_dep_result')
            end

            it 'calls transform_field_name with field_name and evaluate_on before construct_remote_dependency_config' do
              expect(instance).to receive(:transform_field_name).with(:itam_devices, :ticket).and_return(:transformed_itam_devices)
              expect(instance).to receive(:construct_remote_dependency_config).with(:transformed_itam_devices, 456).and_return('remote_dep_result')

              result = instance.transform_value_to_api_name(:itam_devices, 456, :action, :ticket)

              expect(result).to eq('remote_dep_result')
            end

            it 'calls construct_remote_dependency_config with transformed field_name and field_value' do
              transformed_field_name = :itam_resources
              field_value = 789
              evaluate_on = :current_entity

              expect(instance).to receive(:transform_field_name).with(:itam_resources, evaluate_on).and_return(transformed_field_name)
              expect(instance).to receive(:construct_remote_dependency_config).with(transformed_field_name, field_value).and_return('remote_dep_result')

              result = instance.transform_value_to_api_name(:itam_resources, field_value, :condition, evaluate_on)

              expect(result).to eq('remote_dep_result')
            end

            it 'handles all ITAM lookup field types from actual constant' do
              itam_fields = BusinessRules::Constants::ITAM_LOOKUP_CLASS_MAPPER.keys
              expect(itam_fields).not_to be_empty

              itam_fields.each do |field_name|
                expect(instance).to receive(:transform_field_name).with(field_name, nil).and_return(field_name)
                expect(instance).to receive(:construct_remote_dependency_config).with(field_name, 100).and_return("result_#{field_name}")

                result = instance.transform_value_to_api_name(field_name, 100, :action, nil)
                expect(result).to eq("result_#{field_name}")
              end
            end

            it 'executes full flow: match ITAM field -> transform_field_name -> construct_remote_dependency_config' do
              field_name = :itam_assets
              field_value = 123
              evaluate_on = :ticket
              transformed_name = :associated_d42_asset_ids
              expected_result = { api_name: 'asset_123', workspace_api_name: 'ws_1' }

              expect(instance).to receive(:transform_field_name).with(field_name, evaluate_on).and_return(transformed_name).ordered
              expect(instance).to receive(:construct_remote_dependency_config).with(transformed_name, field_value).and_return(expected_result).ordered

              result = instance.transform_value_to_api_name(field_name, field_value, :action, evaluate_on)

              expect(result).to eq(expected_result)
            end

            it 'does not match non-ITAM fields' do
              non_itam_field = :regular_field
              expect(BusinessRules::Constants::ITAM_LOOKUP_CLASS_MAPPER.keys).not_to include(non_itam_field)

              expect(instance).not_to receive(:construct_remote_dependency_config)
              expect(instance.transform_value_to_api_name(non_itam_field, 'val', :action, nil)).to eq('val')
            end
          end
        end

        describe '#transform_placeholder_value' do
          it 'returns type and resolved field name joined by dot' do
            expect(instance).to receive(:field_api_name).with('api_name', 'type').and_return('resolved_field')
            result = instance.transform_placeholder_value('type.api_name')
            expect(result).to eq('type.resolved_field')
          end

          it 'handles field_value without dot gracefully' do
            expect(instance).to receive(:field_api_name).with(nil, 'type').and_return('resolved_field')
            result = instance.transform_placeholder_value('type')
            expect(result).to eq('type.resolved_field')
          end

          it 'handles empty string' do
            expect(instance).to receive(:field_api_name).with(nil, nil).and_return('resolved_field')
            result = instance.transform_placeholder_value('')
            expect(result).to eq('.resolved_field')
          end
        end

        describe '#transform_custom_field_value' do
          it 'returns condition unchanged if value is blank' do
            condition = { value: nil, name: 'foo' }
            expect(instance.transform_custom_field_value(condition.dup)).to eq(condition)
          end

          it 'calls transform_placeholder_value if placeholder is true' do
            condition = { value: 'type.api_name', name: 'foo', placeholder: true }
            expect(instance).to receive(:transform_placeholder_value).with('type.api_name').and_return('resolved-placeholder')
            result = instance.transform_custom_field_value(condition.dup)
            expect(result[:value]).to eq('resolved-placeholder')
          end

          it 'calls transform_value with data_source if present and placeholder is false' do
            condition = { value: 'val', name: 'foo', data_source: 'ds_field', evaluate_on: :ticket }
            expect(instance).to receive(:transform_value).with(:ds_field, 'val', :condition, :ticket).and_return('resolved-value')
            result = instance.transform_custom_field_value(condition.dup)
            expect(result[:value]).to eq('resolved-value')
          end

          it 'calls transform_value with name if data_source is absent and placeholder is false' do
            condition = { value: 'val', name: 'foo', evaluate_on: :ticket }
            expect(instance).to receive(:transform_value).with(:foo, 'val', :condition, :ticket).and_return('resolved-value')
            result = instance.transform_custom_field_value(condition.dup)
            expect(result[:value]).to eq('resolved-value')
          end
        end
      end
    end
  end
end
