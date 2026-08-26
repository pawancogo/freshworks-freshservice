# frozen_string_literal: true
require_relative '../../spec_helper'

RSpec.describe Itil::ChangeField do
  describe '#api_choices' do

    context 'when change_fields_rename? flag is enabled and unescape_html flag is false' do
      before do
        RequestStore.clear!
        @account.reload.enable_change_fields_rename!
      end
      let(:risk_field) do Itil::ChangeField.new(name: 'risk', label: '&amp; Risk',
                                                description: 'Change Risk', field_type: :default_risk,
                                                field_options: { 'meta' => { 'label_changed' => true },
                                                                 'choices' => [{'value' => '&amp; Low',
                                                                                'enabled' => true,
                                                                                'option_id' => 1}] }) end
      let(:priority_field) do Itil::ChangeField.new(name: 'priority', label: '&amp; Priority',
                                                    description: 'Change priority', field_type: :default_priority,
                                                    field_options: { 'meta' => { 'label_changed' => true },
                                                                     'choices' => [{'value' => '&amp; Low',
                                                                                    'enabled' => true,
                                                                                    'option_id' => 1}] }) end

      let(:impact_field) do Itil::ChangeField.new(name: 'impact', label: '&amp; Impact',
                                                  description: 'Change impact', field_type: :default_impact,
                                                  field_options: { 'meta' => { 'label_changed' => true },
                                                                   'choices' => [{'value' => '&amp; Low',
                                                                                  'enabled' => true,
                                                                                  'option_id' => 1}] }) end

      let(:change_type) do Itil::ChangeField.new(name: 'change_type', label: '&amp; Type',
                                                 description: 'Change Type', field_type: :default_change_type,
                                                 field_options: { 'meta' => { 'label_changed' => true },
                                                                  'choices' => [{'value' => '&amp; Low',
                                                                                 'enabled' => true,
                                                                                 'option_id' => 1}] }) end

      it 'risk_field returns escaped choices' do
        allow_any_instance_of(Account).to receive(:change_fields_from_cache).and_return([risk_field])
        expect(risk_field.api_choices).to eq([{id: 1, value: '&amp; Low'}])
      end

      it 'priority_field returns escaped choices' do
        allow_any_instance_of(Account).to receive(:change_fields_from_cache).and_return([priority_field])
        expect(priority_field.api_choices).to eq([{id: 1, value: '&amp; Low'}])
      end

      it 'impact_field returns escaped choices' do
        allow_any_instance_of(Account).to receive(:change_fields_from_cache).and_return([impact_field])
        expect(impact_field.api_choices).to eq([{id: 1, value: '&amp; Low'}])
      end

      it 'change_type returns escaped choices' do
        allow_any_instance_of(Account).to receive(:change_fields_from_cache).and_return([change_type])
        expect(change_type.api_choices).to eq([{id: 1, value: '&amp; Low'}])
      end
    end

    context 'when change_fields_rename? flag is enabled and unescape_html flag is true' do
      before do
        RequestStore.clear!
        @account.reload.enable_change_fields_rename!
      end
      let(:risk_field) do Itil::ChangeField.new(name: 'risk', label: '&amp; Risk',
                                                description: 'Change Risk', field_type: :default_risk,
                                                field_options: { 'meta' => { 'label_changed' => true },
                                                                 'choices' => [{'value' => '&amp; Low',
                                                                                'enabled' => true,
                                                                                'option_id' => 1}] }) end
      let(:priority_field) do Itil::ChangeField.new(name: 'priority', label: '&amp; Priority',
                                                    description: 'Change priority', field_type: :default_priority,
                                                    field_options: { 'meta' => { 'label_changed' => true },
                                                                     'choices' => [{'value' => '&amp; Low',
                                                                                    'enabled' => true,
                                                                                    'option_id' => 1}] }) end

      let(:impact_field) do Itil::ChangeField.new(name: 'impact', label: '&amp; Impact',
                                                  description: 'Change impact', field_type: :default_impact,
                                                  field_options: { 'meta' => { 'label_changed' => true },
                                                                   'choices' => [{'value' => '&amp; Low',
                                                                                  'enabled' => true,
                                                                                  'option_id' => 1}] }) end

      let(:change_type) do Itil::ChangeField.new(name: 'change_type', label: '&amp; Type',
                                                 description: 'Change Type', field_type: :default_change_type,
                                                 field_options: { 'meta' => { 'label_changed' => true },
                                                                  'choices' => [{'value' => '&amp; Low',
                                                                                 'enabled' => true,
                                                                                 'option_id' => 1}] }) end

      it 'risk_field returns unescaped choices' do
        allow_any_instance_of(Account).to receive(:change_fields_from_cache).and_return([risk_field])
        expect(risk_field.api_choices(false, true)).to eq([{id: 1, value: '& Low'}])
      end

      it 'priority_field returns unescaped choices' do
        allow_any_instance_of(Account).to receive(:change_fields_from_cache).and_return([priority_field])
        expect(priority_field.api_choices(false, true)).to eq([{id: 1, value: '& Low'}])
      end

      it 'impact_field returns unescaped choices' do
        allow_any_instance_of(Account).to receive(:change_fields_from_cache).and_return([impact_field])
        expect(impact_field.api_choices(false, true)).to eq([{id: 1, value: '& Low'}])
      end

      it 'change_type returns unescaped choices' do
        allow_any_instance_of(Account).to receive(:change_fields_from_cache).and_return([change_type])
        expect(change_type.api_choices(false, true)).to eq([{id: 1, value: '& Low'}])
      end
    end
  end
end
