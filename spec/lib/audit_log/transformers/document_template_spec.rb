# frozen_string_literal: true
require 'spec_helper'
require './components/document_generator/spec/document_generator_helper.rb'

describe AuditLog::Transformers::DocumentTemplate do
  include DocumentGeneratorHelper

  let(:klass) { AuditLog::Transformers::DocumentTemplate }

  context 'document_template' do

    before do
      allow_any_instance_of(Account).to receive(:current).and_return(@account)
    end

    it 'transforms config create' do
      response = mock_document_template_create_hypertail_response
      transformed = klass.new(response).transform
      expect(transformed[:action]).to match('Created')
    end

    it 'transforms config update' do
      response = mock_document_template_update_hypertail_response('update')
      transformed = klass.new(response).transform
      expect(transformed[:action]).to match('Updated')
    end

    it 'transforms config update with storage app placeholder' do
      response = mock_document_template_update_hypertail_response('update')
      response[:content][:changes][:storage_app_name] = %w(sharepoint_document google_drive)
      transformed = klass.new(response).transform
      expect(transformed[:action]).to match('Updated')
    end

    it 'transforms config delete' do
      response = mock_document_template_destroy_hypertail_response
      transformed = klass.new(response).transform
      expect(transformed[:action]).to match('Deleted')
    end

    it 'transforms config with with invalid action' do
      response =  mock_document_template_update_hypertail_response('invalid')
      transformed = klass.new(response).transform
      expect(transformed).to eq(nil)
    end
  end

  describe '#transform_form_field_changes' do
    let(:transformer) { klass.new({}) }
    let(:humanized_changes) { [] }

    before do
      allow(Account).to receive(:current).and_return(double('Account', esm_doc_list_view?: true, features_included?: false))
      allow(transformer).to receive(:t).and_return('translated message')
      allow(transformer).to receive(:transform_choice_changes).and_return([])
      allow(transformer).to receive(:transform_field_options_changes).and_return([])
    end

    context 'when form_field_changes is blank and esm_doc_list_view is enabled' do
      it 'returns early without processing' do
        result = transformer.send(:transform_form_field_changes, nil, false)
        expect(result).to eq([])
      end

      it 'returns early for empty array' do
        result = transformer.send(:transform_form_field_changes, [], false)
        expect(result).to eq([])
      end
    end

    context 'when form_field_changes is present' do
      let(:form_field_changes) do
        [
          [
            { label: 'Test Field', type: :text, required: true },
            { label: 'Test Field', type: :dropdown, required: true }
          ]
        ]
      end

      context 'for update operation (is_update = true)' do
        it 'adds type change message when type is present' do
          transformer.send(:transform_form_field_changes, form_field_changes, true)
          expect(transformer).to have_received(:t).with(
            "update.form_field",
            { label: 'Test Field', old_type: :text, new_type: :dropdown }
          )
        end

        it 'adds required change message when required key is present' do
          transformer.send(:transform_form_field_changes, form_field_changes, true)
          expect(transformer).to have_received(:t).with(
            "update.form_field_required.mandatory",
            { label: 'Test Field' }
          )
        end

        it 'adds not_mandatory message when required is false' do
          changes = [
            [
              { label: 'Test Field', type: :text, required: true },
              { label: 'Test Field', type: :text, required: false }
            ]
          ]
          transformer.send(:transform_form_field_changes, changes, true)
          expect(transformer).to have_received(:t).with(
            "update.form_field_required.not_mandatory",
            { label: 'Test Field' }
          )
        end

        it 'calls transform_choice_changes when old_value has choices' do
          changes = [
            [
              { label: 'Test Field', type: :dropdown, choices: [{ id: 1, value: 'Option 1' }] },
              { label: 'Test Field', type: :dropdown, choices: [] }
            ]
          ]
          transformer.send(:transform_form_field_changes, changes, true)
          expect(transformer).to have_received(:transform_choice_changes).with(
            'Test Field',
            [{ id: 1, value: 'Option 1' }],
            []
          )
        end

        it 'calls transform_choice_changes when new_value has choices' do
          changes = [
            [
              { label: 'Test Field', type: :dropdown, choices: [] },
              { label: 'Test Field', type: :dropdown, choices: [{ id: 1, value: 'Option 1' }] }
            ]
          ]
          transformer.send(:transform_form_field_changes, changes, true)
          expect(transformer).to have_received(:transform_choice_changes).with(
            'Test Field',
            [],
            [{ id: 1, value: 'Option 1' }]
          )
        end

        it 'does not call transform_choice_changes when neither has choices' do
          changes = [
            [
              { label: 'Test Field', type: :dropdown },
              { label: 'Test Field', type: :dropdown }
            ]
          ]
          transformer.send(:transform_form_field_changes, changes, true)
          # transform_choice_changes is only called when old_value[:choices].present? || new_value[:choices].present?
          # Since neither has choices, it should not be called
          expect(transformer).not_to have_received(:transform_choice_changes)
        end

        it 'calls transform_field_options_changes when old_value has field_options' do
          changes = [
            [
              { label: 'Test Field', type: :lookup, field_options: { data_source: '2' } },
              { label: 'Test Field', type: :lookup, field_options: { data_source: '3' } }
            ]
          ]
          transformer.send(:transform_form_field_changes, changes, true)
          expect(transformer).to have_received(:transform_field_options_changes).with(
            { label: 'Test Field', type: :lookup, field_options: { data_source: '2' } },
            { label: 'Test Field', type: :lookup, field_options: { data_source: '3' } },
            true
          )
        end

        it 'calls transform_field_options_changes when new_value has field_options' do
          changes = [
            [
              { label: 'Test Field', type: :lookup },
              { label: 'Test Field', type: :lookup, field_options: { data_source: '2' } }
            ]
          ]
          transformer.send(:transform_form_field_changes, changes, true)
          expect(transformer).to have_received(:transform_field_options_changes).with(
            { label: 'Test Field', type: :lookup },
            { label: 'Test Field', type: :lookup, field_options: { data_source: '2' } },
            true
          )
        end

        it 'does not add type change message when type is not present' do
          changes = [
            [
              { label: 'Test Field', required: true },
              { label: 'Test Field', required: false }
            ]
          ]
          transformer.send(:transform_form_field_changes, changes, true)
          expect(transformer).not_to have_received(:t).with(
            "update.form_field",
            anything
          )
        end

        it 'does not add required change message when required key is not present' do
          changes = [
            [
              { label: 'Test Field', type: :text },
              { label: 'Test Field', type: :dropdown }
            ]
          ]
          transformer.send(:transform_form_field_changes, changes, true)
          expect(transformer).not_to have_received(:t).with(
            "update.form_field_required.mandatory",
            anything
          )
        end
      end

      context 'for create operation (is_update = false)' do
        it 'does not add type change message' do
          transformer.send(:transform_form_field_changes, form_field_changes, false)
          expect(transformer).not_to have_received(:t).with(
            "update.form_field",
            anything
          )
        end

        it 'does not add required change message' do
          transformer.send(:transform_form_field_changes, form_field_changes, false)
          expect(transformer).not_to have_received(:t).with(
            "update.form_field_required.mandatory",
            anything
          )
        end

        it 'still calls transform_choice_changes when choices are present' do
          changes = [
            [
              { label: 'Test Field', type: :dropdown, choices: [] },
              { label: 'Test Field', type: :dropdown, choices: [{ id: 1, value: 'Option 1' }] }
            ]
          ]
          transformer.send(:transform_form_field_changes, changes, false)
          expect(transformer).to have_received(:transform_choice_changes)
        end

        it 'still calls transform_field_options_changes when field_options are present' do
          changes = [
            [
              { label: 'Test Field', type: :lookup },
              { label: 'Test Field', type: :lookup, field_options: { data_source: '2' } }
            ]
          ]
          transformer.send(:transform_form_field_changes, changes, false)
          expect(transformer).to have_received(:transform_field_options_changes).with(
            { label: 'Test Field', type: :lookup },
            { label: 'Test Field', type: :lookup, field_options: { data_source: '2' } },
            false
          )
        end
      end

      context 'with multiple field changes' do
        it 'processes all field changes' do
          changes = [
            [
              { label: 'Field 1', type: :text, required: true },
              { label: 'Field 1', type: :dropdown, required: true }
            ],
            [
              { label: 'Field 2', type: :text, required: false },
              { label: 'Field 2', type: :text, required: true }
            ]
          ]
          transformer.send(:transform_form_field_changes, changes, true)
          # Field 1: type change (1 call) + required change (1 call) = 2 calls
          # Field 2: required change (1 call) = 1 call
          # Total = 3 calls to t
          expect(transformer).to have_received(:t).at_least(3).times
          # Verify specific calls
          expect(transformer).to have_received(:t).with("update.form_field", { label: 'Field 1', old_type: :text, new_type: :dropdown })
          expect(transformer).to have_received(:t).with("update.form_field_required.mandatory", { label: 'Field 1' })
          expect(transformer).to have_received(:t).with("update.form_field_required.mandatory", { label: 'Field 2' })
        end
      end

      it 'returns the generated messages' do
        result = transformer.send(:transform_form_field_changes, form_field_changes, true)
        expect(result).to eq(['translated message', 'translated message'])
      end
    end

    context 'when esm_doc_list_view is disabled' do
      before do
        allow(Account.current).to receive(:esm_doc_list_view?).and_return(false)
      end

      it 'does not return early for blank changes' do
        result = transformer.send(:transform_form_field_changes, nil, false)
        expect(result).not_to be_nil
      end
    end

    describe '#add_create_data_source_message' do
      before do
        allow(transformer).to receive(:t).and_return('translated message')
      end

      context 'when data source is location' do
        it 'adds simple form_field_data_source message' do
          old_value = { label: 'Test Field' }
          new_value = {
            label: 'Test Field',
            field_options: { data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:locations].to_s }
          }
          new_data_source = LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:locations].to_s

          result = transformer.send(:add_create_data_source_message, old_value, new_value, new_data_source)

          expect(transformer).to have_received(:t).with(
            "create.form_field_data_source",
            {
              label: 'Test Field',
              new_data_source: 'Locations'
            }
          )
          expect(result).to eq(['translated message'])
        end

        it 'ignores display_attribute for location' do
          old_value = { label: 'Test Field' }
          new_value = {
            label: 'Test Field',
            field_options: {
              data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:locations].to_s,
              display_attribute: 'name'
            }
          }
          new_data_source = LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:locations].to_s

          result = transformer.send(:add_create_data_source_message, old_value, new_value, new_data_source)

          expect(transformer).to have_received(:t).with(
            "create.form_field_data_source",
            hash_including(new_data_source: 'Locations')
          )
          expect(transformer).not_to have_received(:t).with(
            "create.form_field_data_source_with_display",
            anything
          )
          expect(result).to eq(['translated message'])
        end
      end

      context 'when data source is not location' do
        it 'adds form_field_data_source_with_display when display_attribute is present' do
          old_value = { label: 'Test Field' }
          new_value = {
            label: 'Test Field',
            field_options: {
              data_source: '2',
              display_attribute: 'name'
            }
          }
          new_data_source = '2'

          result = transformer.send(:add_create_data_source_message, old_value, new_value, new_data_source)

          expect(transformer).to have_received(:t).with(
            "create.form_field_data_source_with_display",
            {
              label: 'Test Field',
              new_data_source: 'Requesters',
              display_value: 'name'
            }
          )
          expect(result).to eq(['translated message'])
        end

        it 'adds simple form_field_data_source when display_attribute is not present' do
          old_value = { label: 'Test Field' }
          new_value = {
            label: 'Test Field',
            field_options: { data_source: '2' }
          }
          new_data_source = '2'

          result = transformer.send(:add_create_data_source_message, old_value, new_value, new_data_source)

          expect(transformer).to have_received(:t).with(
            "create.form_field_data_source",
            {
              label: 'Test Field',
              new_data_source: 'Requesters'
            }
          )
          expect(transformer).not_to have_received(:t).with(
            "create.form_field_data_source_with_display",
            anything
          )
          expect(result).to eq(['translated message'])
        end

        it 'adds simple form_field_data_source when display_attribute is blank' do
          old_value = { label: 'Test Field' }
          new_value = {
            label: 'Test Field',
            field_options: {
              data_source: '2',
              display_attribute: ''
            }
          }
          new_data_source = '2'

          result = transformer.send(:add_create_data_source_message, old_value, new_value, new_data_source)

          expect(transformer).to have_received(:t).with(
            "create.form_field_data_source",
            {
              label: 'Test Field',
              new_data_source: 'Requesters'
            }
          )
          expect(result).to eq(['translated message'])
        end
      end

      context 'when data source is not found in constants' do
        it 'uses None as fallback' do
          allow(transformer).to receive(:data_source_display_name).with('999').and_return('None')
          old_value = { label: 'Test Field' }
          new_value = {
            label: 'Test Field',
            field_options: { data_source: '999' }
          }
          new_data_source = '999'

          result = transformer.send(:add_create_data_source_message, old_value, new_value, new_data_source)

          expect(transformer).to have_received(:t).with(
            "create.form_field_data_source",
            {
              label: 'Test Field',
              new_data_source: 'None'
            }
          )
          expect(result).to eq(['translated message'])
        end
      end

      context 'when label is missing in old_value' do
        it 'uses label from new_value' do
          old_value = {}
          new_value = {
            label: 'New Field Label',
            field_options: { data_source: '2' }
          }
          new_data_source = '2'

          result = transformer.send(:add_create_data_source_message, old_value, new_value, new_data_source)

          expect(transformer).to have_received(:t).with(
            "create.form_field_data_source",
            hash_including(label: 'New Field Label')
          )
          expect(result).to eq(['translated message'])
        end
      end

      it 'appends to existing humanized_changes' do
        existing_messages = ['existing message']
        old_value = { label: 'Test Field' }
        new_value = {
          label: 'Test Field',
          field_options: { data_source: '2' }
        }
        new_data_source = '2'

        # The method itself returns the message, the caller appends it.
        # This test verifies the message generated by add_create_data_source_message
        # is correct, and assumes it will be appended by the caller.
        result = transformer.send(:add_create_data_source_message, old_value, new_value, new_data_source)

        expect(result).to eq(['translated message'])
        expect(existing_messages.concat(result)).to eq(['existing message', 'translated message'])
      end
    end

    describe '#transform_field_options_changes' do
      before do
        # Allow the real method to be called (override parent stub)
        allow(transformer).to receive(:transform_field_options_changes).and_call_original
        allow(transformer).to receive(:t).and_return('translated message')
        allow(transformer).to receive(:add_create_data_source_message).and_return([]) # Stub to return an array
      end

      context 'when data_source changes' do
        context 'for update operation (is_update = true)' do
          it 'adds update message when both old and new data_source are present' do
            old_value = {
              label: 'Test Field',
              field_options: { data_source: '2' }
            }
            new_value = {
              label: 'Test Field',
              field_options: { data_source: '3' }
            }

            result = transformer.send(:transform_field_options_changes, old_value, new_value, true)

            expect(transformer).to have_received(:t).with(
              "update.form_field_data_source_update",
              {
                label: 'Test Field',
                old_data_source: 'Requesters',
                new_data_source: 'Agents'
              }
            )
            expect(result).to eq(['translated message'])
          end

          it 'calls add_create_data_source_message when old_data_source is nil' do
            old_value = {
              label: 'Test Field',
              field_options: {}
            }
            new_value = {
              label: 'Test Field',
              field_options: { data_source: '2' }
            }

            result = transformer.send(:transform_field_options_changes, old_value, new_value, true)

            expect(transformer).to have_received(:add_create_data_source_message).with(
              old_value,
              new_value,
              '2'
            )
            expect(result).to eq([])
          end
        end

        context 'for create operation (is_update = false)' do
          it 'calls add_create_data_source_message' do
            old_value = {
              label: 'Test Field',
              field_options: { data_source: '2' }
            }
            new_value = {
              label: 'Test Field',
              field_options: { data_source: '3' }
            }

            result = transformer.send(:transform_field_options_changes, old_value, new_value, false)

            expect(transformer).to have_received(:add_create_data_source_message).with(
              old_value,
              new_value,
              '3'
            )
            expect(result).to eq([])
          end
        end

        it 'does not add message when new_data_source is blank' do
          old_value = {
            label: 'Test Field',
            field_options: { data_source: '2' }
          }
          new_value = {
            label: 'Test Field',
            field_options: { data_source: '' }
          }

          result = transformer.send(:transform_field_options_changes, old_value, new_value, true)

          expect(transformer).not_to have_received(:t)
          expect(transformer).not_to have_received(:add_create_data_source_message)
          expect(result).to eq([])
        end

        it 'does not add message when data_source is unchanged' do
          old_value = {
            label: 'Test Field',
            field_options: { data_source: '2' }
          }
          new_value = {
            label: 'Test Field',
            field_options: { data_source: '2' }
          }

          result = transformer.send(:transform_field_options_changes, old_value, new_value, true)

          expect(transformer).not_to have_received(:t)
          expect(transformer).not_to have_received(:add_create_data_source_message)
          expect(result).to eq([])
        end
      end

      context 'when display_attribute changes' do
        it 'adds update message when is_update is true and values are different' do
          old_value = {
            label: 'Test Field',
            field_options: {
              data_source: '2',
              display_attribute: 'name'
            }
          }
          new_value = {
            label: 'Test Field',
            field_options: {
              data_source: '2',
              display_attribute: 'email'
            }
          }

          result = transformer.send(:transform_field_options_changes, old_value, new_value, true)

          expect(transformer).to have_received(:t).with(
            "update.form_field_display_attribute",
            {
              label: 'Test Field',
              old_display_attribute: 'name',
              new_display_attribute: 'email'
            }
          )
          expect(result).to eq(['translated message'])
        end

        it 'does not add message when is_update is false' do
          old_value = {
            label: 'Test Field',
            field_options: { display_attribute: 'name' }
          }
          new_value = {
            label: 'Test Field',
            field_options: { display_attribute: 'email' }
          }

          result = transformer.send(:transform_field_options_changes, old_value, new_value, false)

          expect(transformer).not_to have_received(:t).with(
            "update.form_field_display_attribute",
            anything
          )
          expect(result).to eq([])
        end

        it 'does not add message when values are equal' do
          old_value = {
            label: 'Test Field',
            field_options: { display_attribute: 'name' }
          }
          new_value = {
            label: 'Test Field',
            field_options: { display_attribute: 'name' }
          }

          result = transformer.send(:transform_field_options_changes, old_value, new_value, true)

          expect(transformer).not_to have_received(:t).with(
            "update.form_field_display_attribute",
            anything
          )
          expect(result).to eq([])
        end

        it 'does not add message when new_display_attribute is blank' do
          old_value = {
            label: 'Test Field',
            field_options: { display_attribute: 'name' }
          }
          new_value = {
            label: 'Test Field',
            field_options: { display_attribute: '' }
          }

          result = transformer.send(:transform_field_options_changes, old_value, new_value, true)

          expect(transformer).not_to have_received(:t).with(
            "update.form_field_display_attribute",
            anything
          )
          expect(result).to eq([])
        end

        it 'uses None for nil values' do
          old_value = {
            label: 'Test Field',
            field_options: { display_attribute: 'name' }
          }
          new_value = {
            label: 'Test Field',
            field_options: {}
          }

          result = transformer.send(:transform_field_options_changes, old_value, new_value, true)

          expect(transformer).to have_received(:t).with(
            "update.form_field_display_attribute",
            {
              label: 'Test Field',
              old_display_attribute: 'name',
              new_display_attribute: 'None'
            }
          )
          expect(result).to eq(['translated message'])
        end

        it 'uses label from new_value when old_value label is missing' do
          old_value = {
            field_options: { display_attribute: 'name' }
          }
          new_value = {
            label: 'New Label',
            field_options: { display_attribute: 'email' }
          }

          result = transformer.send(:transform_field_options_changes, old_value, new_value, true)

          expect(transformer).to have_received(:t).with(
            "update.form_field_display_attribute",
            hash_including(label: 'New Label')
          )
          expect(result).to eq(['translated message'])
        end
      end

      context 'when field_options are not present' do
        it 'does not add any messages' do
          old_value = { label: 'Test Field' }
          new_value = { label: 'Test Field' }

          result = transformer.send(:transform_field_options_changes, old_value, new_value, true)

          expect(transformer).not_to have_received(:t)
          expect(transformer).not_to have_received(:add_create_data_source_message)
          expect(result).to eq([])
        end
      end
    end

    describe '#transform_choice_changes' do
      before do
        # Allow the real method to be called (override parent stub)
        allow(transformer).to receive(:transform_choice_changes).and_call_original
        # Stub add_choice_change_messages to return an array, as transform_choice_changes concatenates its result
        allow(transformer).to receive(:add_choice_change_messages).and_return([])
      end

      context 'when both choices are empty' do
        it 'returns early without processing' do
          result = transformer.send(:transform_choice_changes, 'Test Field', [], [])
          expect(result).to eq([])
          expect(transformer).not_to have_received(:add_choice_change_messages)
        end
      end

      context 'when choices are added' do
        it 'identifies added choices correctly' do
          before_choices = [
            { id: 1, value: nil }
          ]
          after_choices = [
            { id: 1, value: 'New Option' }
          ]

          # The test now checks the return value of transform_choice_changes
          result = transformer.send(:transform_choice_changes, 'Test Field', before_choices, after_choices)

          expect(transformer).to have_received(:add_choice_change_messages).with(
            'Test Field',
            ['New Option'],
            [],
            []
          )
          # The stub for add_choice_change_messages returns [], so transform_choice_changes should also return []
          expect(result).to eq([])
        end
      end

      context 'when choices are removed' do
        it 'identifies removed choices correctly' do
          before_choices = [
            { id: 1, value: 'Old Option' }
          ]
          after_choices = [
            { id: 1, value: nil }
          ]

          result = transformer.send(:transform_choice_changes, 'Test Field', before_choices, after_choices)

          expect(transformer).to have_received(:add_choice_change_messages).with(
            'Test Field',
            [],
            ['Old Option'],
            []
          )
          expect(result).to eq([])
        end
      end

      context 'when choices are modified' do
        it 'identifies modified choices correctly' do
          before_choices = [
            { id: 1, value: 'Old Value' }
          ]
          after_choices = [
            { id: 1, value: 'New Value' }
          ]

          result = transformer.send(:transform_choice_changes, 'Test Field', before_choices, after_choices)

          expect(transformer).to have_received(:add_choice_change_messages).with(
            'Test Field',
            [],
            [],
            [{ old_value: 'Old Value', new_value: 'New Value' }]
          )
          expect(result).to eq([])
        end
      end

      context 'when multiple changes occur' do
        it 'identifies all changes correctly' do
          before_choices = [
            { id: 1, value: 'Option 1' },
            { id: 2, value: 'Option 2' },
            { id: 3, value: 'Option 3' },
            { id: 4, value: nil }
          ]
          after_choices = [
            { id: 1, value: 'Modified Option 1' },
            { id: 2, value: nil },
            { id: 3, value: 'Option 3' },
            { id: 4, value: 'New Option 4' }
          ]

          # Ensure add_choice_change_messages is properly stubbed to return an array
          allow(transformer).to receive(:add_choice_change_messages).and_return(['mocked message'])

          result = transformer.send(:transform_choice_changes, 'Test Field', before_choices, after_choices)

          expect(transformer).to have_received(:add_choice_change_messages)
          expect(result).to eq(['mocked message'])
        end
      end

      context 'when choices have nil values' do
        it 'handles nil values in before_choices' do
          before_choices = [
            { id: 1, value: nil },
            { id: 2, value: 'Option 2' }
          ]
          after_choices = [
            { id: 1, value: 'New Option 1' },
            { id: 2, value: 'Option 2' }
          ]

          result = transformer.send(:transform_choice_changes, 'Test Field', before_choices, after_choices)

          expect(transformer).to have_received(:add_choice_change_messages)
          expect(result).to eq([])
        end
      end

      context 'when arrays have different lengths' do
        it 'processes up to max length' do
          before_choices = [
            { id: 1, value: 'Option 1' }
          ]
          after_choices = [
            { id: 1, value: 'Option 1' },
            { id: 2, value: 'Option 2' },
            { id: 3, value: 'Option 3' }
          ]

          result = transformer.send(:transform_choice_changes, 'Test Field', before_choices, after_choices)

          expect(transformer).to have_received(:add_choice_change_messages)
          expect(result).to eq([])
        end
      end
    end

    describe '#add_choice_change_messages' do
      before do
        # Allow the real methods to be called (override parent stubs)
        allow(transformer).to receive(:transform_choice_changes).and_call_original
        allow(transformer).to receive(:add_choice_change_messages).and_call_original
        allow(transformer).to receive(:t).and_return('translated message')
      end

      context 'when choices are added' do
        it 'uses singular key for single choice' do
          result = transformer.send(:add_choice_change_messages, 'Test Field', ['Option 1'], [], [])
          expect(transformer).to have_received(:t).with(
            "update.form_field_choice_added_singular",
            { label: 'Test Field', choice_values: 'Option 1' }
          )
          expect(result).to eq(['translated message'])
        end

        it 'uses plural key for multiple choices' do
          result = transformer.send(:add_choice_change_messages, 'Test Field', ['Option 1', 'Option 2'], [], [])
          expect(transformer).to have_received(:t).with(
            "update.form_field_choice_added",
            { label: 'Test Field', choice_values: 'Option 1, Option 2' }
          )
          expect(result).to eq(['translated message'])
        end
      end

      context 'when choices are removed' do
        it 'uses singular key for single choice' do
          result = transformer.send(:add_choice_change_messages, 'Test Field', [], ['Option 1'], [])
          expect(transformer).to have_received(:t).with(
            "update.form_field_choice_removed_singular",
            { label: 'Test Field', choice_values: 'Option 1' }
          )
          expect(result).to eq(['translated message'])
        end

        it 'uses plural key for multiple choices' do
          result = transformer.send(:add_choice_change_messages, 'Test Field', [], ['Option 1', 'Option 2'], [])
          expect(transformer).to have_received(:t).with(
            "update.form_field_choice_removed",
            { label: 'Test Field', choice_values: 'Option 1, Option 2' }
          )
          expect(result).to eq(['translated message'])
        end
      end

      context 'when choices are modified' do
        it 'adds individual message for each modified choice' do
          modified_choices = [
            { old_value: 'Old 1', new_value: 'New 1' },
            { old_value: 'Old 2', new_value: 'New 2' }
          ]
          result = transformer.send(:add_choice_change_messages, 'Test Field', [], [], modified_choices)

          expect(transformer).to have_received(:t).with(
            "update.form_field_choice_modified",
            { label: 'Test Field', old_value: 'Old 1', new_value: 'New 1' }
          )
          expect(transformer).to have_received(:t).with(
            "update.form_field_choice_modified",
            { label: 'Test Field', old_value: 'Old 2', new_value: 'New 2' }
          )
          expect(result).to eq(['translated message', 'translated message']) # Two calls to t, so two messages
        end
      end

      context 'when no changes' do
        it 'does not add any messages' do
          result = transformer.send(:add_choice_change_messages, 'Test Field', [], [], [])
          expect(transformer).not_to have_received(:t)
          expect(result).to eq([])
        end
      end

      context 'when all types of changes occur' do
        it 'adds messages for all change types' do
          added = ['Added 1', 'Added 2']
          removed = ['Removed 1']
          modified = [{ old_value: 'Old 1', new_value: 'New 1' }]

          result = transformer.send(:add_choice_change_messages, 'Test Field', added, removed, modified)

          expect(transformer).to have_received(:t).with("update.form_field_choice_added", anything)
          expect(transformer).to have_received(:t).with("update.form_field_choice_removed_singular", anything)
          expect(transformer).to have_received(:t).with("update.form_field_choice_modified", anything)
          expect(result.length).to eq(3) # One for added (plural), one for removed (singular), one for modified
        end
      end
    end
  end

  describe '#transform_delete_documents_on_ticket_delete_changes' do
    let(:transformer) { klass.new({}) }
    # humanized_changes is no longer passed to the method, but the tests still use it to check concatenation behavior

    before do
      allow(transformer).to receive(:t).and_return('translated message')
    end

    context 'when delete_documents_on_ticket_delete_changes is blank' do
      it 'returns early for nil' do
        result = transformer.send(:transform_delete_documents_on_ticket_delete_changes, nil)
        expect(result).to eq([]) # Expect an empty array
      end

      it 'returns early for empty array' do
        result = transformer.send(:transform_delete_documents_on_ticket_delete_changes, [])
        expect(result).to eq([]) # Expect an empty array
      end
    end

    context 'when values are equal' do
      it 'returns early when both values are false' do
        changes = [false, false]
        result = transformer.send(:transform_delete_documents_on_ticket_delete_changes, changes)
        expect(result).to eq([]) # Expect an empty array
      end

      it 'returns early when both values are true' do
        changes = [true, true]
        result = transformer.send(:transform_delete_documents_on_ticket_delete_changes, changes)
        expect(result).to eq([]) # Expect an empty array
      end

      it 'returns early when both values are nil' do
        changes = [nil, nil]
        result = transformer.send(:transform_delete_documents_on_ticket_delete_changes, changes)
        expect(result).to eq([]) # Expect an empty array
      end
    end

    context 'when values are different' do
      it 'adds enabled message when new_value is true' do
        changes = [false, true]
        result = transformer.send(:transform_delete_documents_on_ticket_delete_changes, changes)
        expect(transformer).to have_received(:t).with("update.delete_documents_on_ticket_delete.enabled")
        expect(result).to eq(['translated message'])
      end

      it 'adds disabled message when new_value is false' do
        changes = [true, false]
        result = transformer.send(:transform_delete_documents_on_ticket_delete_changes, changes)
        expect(transformer).to have_received(:t).with("update.delete_documents_on_ticket_delete.disabled")
        expect(result).to eq(['translated message'])
      end

      it 'adds enabled message when old_value is nil and new_value is true' do
        changes = [nil, true]
        result = transformer.send(:transform_delete_documents_on_ticket_delete_changes, changes)
        expect(transformer).to have_received(:t).with("update.delete_documents_on_ticket_delete.enabled")
        expect(result).to eq(['translated message'])
      end

      it 'adds disabled message when old_value is nil and new_value is false' do
        changes = [nil, false]
        result = transformer.send(:transform_delete_documents_on_ticket_delete_changes, changes)
        expect(transformer).to have_received(:t).with("update.delete_documents_on_ticket_delete.disabled")
        expect(result).to eq(['translated message'])
      end

      it 'adds enabled message when old_value is false and new_value is true' do
        changes = [false, true]
        result = transformer.send(:transform_delete_documents_on_ticket_delete_changes, changes)
        expect(transformer).to have_received(:t).with("update.delete_documents_on_ticket_delete.enabled")
        expect(result).to eq(['translated message'])
      end

      it 'adds disabled message when old_value is true and new_value is false' do
        changes = [true, false]
        result = transformer.send(:transform_delete_documents_on_ticket_delete_changes, changes)
        expect(transformer).to have_received(:t).with("update.delete_documents_on_ticket_delete.disabled")
        expect(result).to eq(['translated message'])
      end
    end

    it 'returns the generated messages array' do
      changes = [false, true]
      result = transformer.send(:transform_delete_documents_on_ticket_delete_changes, changes)
      expect(result).to eq(['translated message'])
    end

    it 'generates a message that can be appended to existing humanized_changes' do
      existing_messages = ['existing message']
      changes = [false, true]
      result = transformer.send(:transform_delete_documents_on_ticket_delete_changes, changes)
      expect(result).to eq(['translated message'])
      expect(existing_messages.concat(result)).to eq(['existing message', 'translated message'])
    end
  end

end
