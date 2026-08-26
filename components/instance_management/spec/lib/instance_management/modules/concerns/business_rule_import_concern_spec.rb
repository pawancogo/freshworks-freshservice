# frozen_string_literal: true

require 'spec_helper'

module InstanceManagement
  module Modules
    module Concerns
      RSpec.describe BusinessRuleImportConcern, type: :module do
        let(:dummy_class) do
          Class.new do
            include InstanceManagement::Modules::Concerns::BusinessRuleImportConcern
            attr_accessor :nested_choice_type
            def fields_list; []; end
            def resolve_value(field_name, field_values, *args)
              "resolved-#{field_name}-#{field_values}" # stubbed for test
            end
            def resolve_nested_action_values(action_data)
              action_data[:values] = 'nested-called'
              action_data
            end

            def resolve_remote_config(field_name, field_value)
              # Default implementation - can be stubbed in tests
              nil
            end
          end
        end
        let(:instance) { dummy_class.new }

        describe '#resolve_action_values' do
          it 'calls resolve_nested_action_values if values[0] is a Hash' do
            action_data = { values: [{ foo: 'bar' }], name: ['field1'] }
            result = instance.resolve_action_values(action_data.dup)
            expect(result[:values]).to eq('nested-called')
          end

          it 'calls resolve_value with correct field_name if values[0] is not a Hash and data_source is present' do
            action_data = { values: %w[val1 val2], name: ['field1'], data_source: 'ds_field' }
            expect(instance).to receive(:resolve_value).with(:ds_field, %w[val1 val2]).and_return('resolved-ds_field-["val1", "val2"]')
            result = instance.resolve_action_values(action_data.dup)
            expect(result[:values]).to eq('resolved-ds_field-["val1", "val2"]')
          end

          it 'calls resolve_value with correct field_name if values[0] is not a Hash and data_source is absent' do
            action_data = { values: %w[val1 val2], name: ['field1'] }
            expect(instance).to receive(:resolve_value).with(:field1, %w[val1 val2]).and_return('resolved-field1-["val1", "val2"]')
            result = instance.resolve_action_values(action_data.dup)
            expect(result[:values]).to eq('resolved-field1-["val1", "val2"]')
          end

          it 'returns action_data unchanged if values is blank' do
            action_data = { values: nil, name: ['field1'] }
            result = instance.resolve_action_values(action_data.dup)
            expect(result).to eq(action_data)
          end
        end

        describe '#resolve_custom_field_value' do
          it 'returns condition unchanged if value is blank' do
            condition = { value: nil, name: 'foo' }
            expect(instance.resolve_custom_field_value(condition.dup)).to eq(condition)
          end

          it 'calls resolve_placeholder_value if placeholder is true' do
            condition = { value: 'type.api_name', name: 'foo', placeholder: true }
            expect(instance).to receive(:resolve_placeholder_value).with('type.api_name').and_return('resolved-placeholder')
            result = instance.resolve_custom_field_value(condition.dup)
            expect(result[:value]).to eq('resolved-placeholder')
          end

          it 'calls resolve_value with data_source if present and placeholder is false' do
            condition = { value: 'val', name: 'foo', data_source: 'ds_field', evaluate_on: :ticket }
            expect(instance).to receive(:resolve_value).with(:ds_field, 'val', :condition, :ticket).and_return('resolved-value')
            result = instance.resolve_custom_field_value(condition.dup)
            expect(result[:value]).to eq('resolved-value')
          end

          it 'calls resolve_value with name if data_source is absent and placeholder is false' do
            condition = { value: 'val', name: 'foo', evaluate_on: :ticket }
            expect(instance).to receive(:resolve_value).with(:foo, 'val', :condition, :ticket).and_return('resolved-value')
            result = instance.resolve_custom_field_value(condition.dup)
            expect(result[:value]).to eq('resolved-value')
          end
        end

        describe '#resolve_placeholder_value' do
          it 'returns type and resolved field name joined by dot' do
            expect(instance).to receive(:fetch_field_name).with('api_name', 'type').and_return('resolved_field')
            result = instance.resolve_placeholder_value('type.api_name')
            expect(result).to eq('type.resolved_field')
          end

          it 'handles field_value without dot gracefully' do
            expect(instance).to receive(:fetch_field_name).with(nil, 'type').and_return('resolved_field')
            result = instance.resolve_placeholder_value('type')
            expect(result).to eq('type.resolved_field')
          end

          it 'handles empty string' do
            expect(instance).to receive(:fetch_field_name).with(nil, nil).and_return('resolved_field')
            result = instance.resolve_placeholder_value('')
            expect(result).to eq('.resolved_field')
          end
        end

        describe '#resolve_api_name_to_value' do
          before do
            # Stub Account.current and workspaces_from_cache for workspace_id tests
            stub_const('Account', Class.new do
              def self.current
                @current ||= new
              end
              def workspaces_from_cache
                [OpenStruct.new(id: 42, display_id: 'ws-42')]
              end
            end)
          end

          it 'calls resolve_source_value for :source' do
            expect(instance).to receive(:resolve_source_value).with('val').and_return('src')
            expect(instance.resolve_api_name_to_value(:source, 'val', :action, nil)).to eq('src')
          end

          it 'calls resolve_status_value for :status' do
            expect(instance).to receive(:resolve_status_value).with('val').and_return('stat')
            expect(instance.resolve_api_name_to_value(:status, 'val', :action, nil)).to eq('stat')
          end

          it 'resolves workspace_id and returns display_id if found' do
            allow(instance).to receive(:with_error_handling).and_yield
            expect(instance).to receive(:resolve).with(:WorkspaceConfiguration, 'val').and_return(42)
            expect(instance.resolve_api_name_to_value(:workspace_id, 'val', :action, nil)).to eq('ws-42')
          end

          it 'resolves workspace_id and returns resolved_value if not found in cache' do
            allow(instance).to receive(:with_error_handling).and_yield
            expect(instance).to receive(:resolve).with(:WorkspaceConfiguration, 'val').and_return(99)
            expect(instance.resolve_api_name_to_value(:workspace_id, 'val', :action, nil)).to eq(99)
          end

          it 'calls resolve_field_name and resolve_lookup_value for LOOKUP_CLASS_MAPPER key' do
            stub_const('BusinessRules::Constants::LOOKUP_CLASS_MAPPER', { foo: 'FooClass' })
            expect(instance).to receive(:resolve_field_name).with(:foo, nil).and_return(:foo_resolved)
            expect(instance).to receive(:resolve_lookup_value).with(:foo_resolved, 'val').and_return('lookup')
            expect(instance.resolve_api_name_to_value(:foo, 'val', :action, nil)).to eq('lookup')
          end

          it 'calls resolve_field_value if field_name matches a field in fields_list' do
            field = double('Field', name: 'bar')
            allow(instance).to receive(:fields_list).and_return([field])
            expect(instance).to receive(:resolve_field_value).with(:bar, 'val', :action).and_return('fieldval')
            expect(instance.resolve_api_name_to_value(:bar, 'val', :action, nil)).to eq('fieldval')
          end

          it 'returns field_value for all other cases' do
            expect(instance.resolve_api_name_to_value(:other, 'val', :action, nil)).to eq('val')
          end

          context 'direct test for ITAM lookup fields' do
            before do
              allow(instance).to receive(:resolve_remote_config).and_return('remote_config_result')
            end

            it 'matches field_name when it is in ITAM_LOOKUP_CLASS_MAPPER.keys' do
              expect(BusinessRules::Constants::ITAM_LOOKUP_CLASS_MAPPER.keys).to include(:itam_assets)
              expect(instance.resolve_api_name_to_value(:itam_assets, 'api_name_123', :action, :ticket)).to eq('remote_config_result')
            end

            it 'calls resolve_field_name with field_name and evaluate_on before resolve_remote_config' do
              expect(instance).to receive(:resolve_field_name).with(:itam_devices, :ticket).and_return(:transformed_itam_devices)
              expect(instance).to receive(:resolve_remote_config).with(:transformed_itam_devices, 456).and_return('remote_config_result')

              result = instance.resolve_api_name_to_value(:itam_devices, 456, :action, :ticket)

              expect(result).to eq('remote_config_result')
            end

            it 'calls resolve_remote_config with transformed field_name and field_value' do
              transformed_field_name = :itam_resources
              field_value = { api_name: 'resource_789', workspace_api_name: 'ws_1' }
              evaluate_on = :current_entity

              expect(instance).to receive(:resolve_field_name).with(:itam_resources, evaluate_on).and_return(transformed_field_name)
              expect(instance).to receive(:resolve_remote_config).with(transformed_field_name, field_value).and_return('remote_config_result')

              result = instance.resolve_api_name_to_value(:itam_resources, field_value, :condition, evaluate_on)

              expect(result).to eq('remote_config_result')
            end

            it 'handles all ITAM lookup field types from actual constant' do
              itam_fields = BusinessRules::Constants::ITAM_LOOKUP_CLASS_MAPPER.keys
              expect(itam_fields).not_to be_empty

              itam_fields.each do |field_name|
                expect(instance).to receive(:resolve_field_name).with(field_name, nil).and_return(field_name)
                expect(instance).to receive(:resolve_remote_config).with(field_name, 'test_value').and_return("result_#{field_name}")

                result = instance.resolve_api_name_to_value(field_name, 'test_value', :action, nil)
                expect(result).to eq("result_#{field_name}")
              end
            end

            it 'executes full flow: match ITAM field -> resolve_field_name -> resolve_remote_config' do
              field_name = :itam_assets
              field_value = { api_name: 'asset_123', workspace_api_name: 'ws_1' }
              evaluate_on = :ticket
              transformed_name = :associated_d42_asset_ids
              expected_result = 123

              expect(instance).to receive(:resolve_field_name).with(field_name, evaluate_on).and_return(transformed_name).ordered
              expect(instance).to receive(:resolve_remote_config).with(transformed_name, field_value).and_return(expected_result).ordered

              result = instance.resolve_api_name_to_value(field_name, field_value, :action, evaluate_on)

              expect(result).to eq(expected_result)
            end

            it 'does not match non-ITAM fields' do
              non_itam_field = :regular_field
              expect(BusinessRules::Constants::ITAM_LOOKUP_CLASS_MAPPER.keys).not_to include(non_itam_field)

              expect(instance).not_to receive(:resolve_remote_config)
              expect(instance.resolve_api_name_to_value(non_itam_field, 'val', :action, nil)).to eq('val')
            end
          end
        end

        describe '#resolve_field_name' do
          it 'returns the field_name as is (symbol)' do
            expect(instance.resolve_field_name(:foo, :ticket)).to eq(:foo)
          end

          it 'returns the field_name as is (string)' do
            expect(instance.resolve_field_name('bar', nil)).to eq('bar')
          end

          it 'returns nil if field_name is nil' do
            expect(instance.resolve_field_name(nil, :ticket)).to eq(nil)
          end
        end

        describe '#resolve_lookup_value' do
          before do
            stub_const('BusinessRules::Constants::LOOKUP_CLASS_MAPPER', { foo: 'FooClass' })
            stub_const('ActiveRecord::Base', Class.new do
              def self.const_get(name)
                (name == 'FooClass') ? Class.new do
                  def safe_send(sym)
                    'config_name'
                  end
                end : nil
              end
            end)
          end

          it 'calls resolve with the correct configuration_name and field_value' do
            expect(instance).to receive(:resolve).with('config_name', 'bar').and_return('resolved-value')
            expect(instance.resolve_lookup_value(:foo, 'bar')).to eq('resolved-value')
          end

          it 'handles LOOKUP_CLASS_MAPPER returning nil gracefully' do
            stub_const('BusinessRules::Constants::LOOKUP_CLASS_MAPPER', { missing: nil })
            expect do
              instance.resolve_lookup_value(:missing, 'bar')
            end.to raise_error(NameError)
          end
        end
      end
    end
  end
end
