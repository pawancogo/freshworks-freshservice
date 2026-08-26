# frozen_string_literal: true
require_relative '../../spec_helper'

RSpec.describe Itil::Status do
  describe '.translate_status_name' do
    let(:default_statuses) { Itil::ChangeConstants::DEFAULT_STATUSES }

    context 'default fields' do
      context 'when change_fields_rename? flag is disabled and unescape_html flag is false' do
        before { @account.reload.clear_change_fields_rename! }
        let(:status_field) do
          status = Itil::Status.new(name: 'Open', is_default: true, custom_field_id: 'Itil::ChangeField')
          status.status_id = 1 # status_id is attr_protected
          status
        end
        it 'translate_status_name returns default label' do
          expect(Itil::Status.translate_status_name('change', status_field, default_statuses)).to eq(I18n.t('itil.change.status.open'))
        end
      end

      context 'when change_fields_rename? flag is disabled and unescape_html flag is true' do
        before { @account.reload.clear_change_fields_rename! }
        let(:status_field) do
          status = Itil::Status.new(name: 'Open', is_default: true, custom_field_id: 'Itil::ChangeField')
          status.status_id = 1 # status_id is attr_protected
          status
        end
        it 'translate_status_name returns default label' do
          expect(Itil::Status.translate_status_name('change', status_field, default_statuses, true, true)).to eq(I18n.t('itil.change.status.open'))
        end
      end

      context 'when change_fields_rename? flag is enabled and unescape_html flag is false' do
        before { @account.reload.enable_change_fields_rename! }
        let(:status_field) do
          status = Itil::Status.new(name: '&amp; Open', is_default: true, custom_field_id: 'Itil::ChangeField')
          status.status_id = 1 # status_id is attr_protected
          status
        end
        it 'translate_status_name returns escaped value' do
          expect(Itil::Status.translate_status_name('change', status_field, default_statuses)).to eq('&amp; Open')
        end
      end

      context 'when change_fields_rename? flag is enabled and unescape_html flag is true' do
        before { @account.reload.enable_change_fields_rename! }
        let(:status_field) do
          status = Itil::Status.new(name: '&amp; Open', is_default: true, custom_field_id: 'Itil::ChangeField')
          status.status_id = 1 # status_id is attr_protected
          status
        end
        it 'translate_status_name returns unescaped value' do
          expect(Itil::Status.translate_status_name('change', status_field, default_statuses, true, true)).to eq('& Open')
        end
      end
    end

    context 'custom field' do
      context 'when pcr_custom_field_translation? flag is enabled and unescape_html flag is false' do
        let(:status_field) { Itil::Status.new(name: '&amp; Open', is_default: false, custom_field_id: 'Itil::ChangeField') }
        it 'translate_status_name returns escaped value' do
          expect(Itil::Status.translate_status_name('change', status_field, default_statuses)).to eq('&amp; Open')
        end
      end

      context 'when pcr_custom_field_translation? flag is enabled and unescape_html flag is true' do
        let(:status_field) { Itil::Status.new(name: '&amp; Open', is_default: false, custom_field_id: 'Itil::ChangeField') }
        it 'translate_status_name returns unescaped value' do
          expect(Itil::Status.translate_status_name('change', status_field, default_statuses, true, true)).to eq('& Open')
        end
      end

      context 'when pcr_custom_field_translation? flag is disabled and unescape_html flag is false' do
        let(:status_field) { Itil::Status.new(name: '&amp; Open', is_default: false, custom_field_id: 'Itil::ChangeField') }
        it 'translate_status_name returns escaped value' do
          expect(Itil::Status.translate_status_name('change', status_field, default_statuses)).to eq('&amp; Open')
        end
      end

      context 'when pcr_custom_field_translation? flag is disabled and unescape_html flag is true' do
        let(:status_field) { Itil::Status.new(name: '&amp; Open', is_default: false, custom_field_id: 'Itil::ChangeField') }
        it 'translate_status_name returns unescaped value' do
          expect(Itil::Status.translate_status_name('change', status_field, default_statuses, true, true)).to eq('& Open')
        end
      end
    end
  end

  describe '.translate_status_name_for_change_fields_rename_flag' do
    let(:default_statuses) { Itil::ChangeConstants::DEFAULT_STATUSES }

    context 'default fields' do
      context 'when change_fields_rename? flag is enabled and unescape_html flag is false' do
        before { @account.reload.enable_change_fields_rename! }
        let(:status_field) do
          status = Itil::Status.new(name: '&amp; Open', is_default: true, custom_field_id: 'Itil::ChangeField')
          status.status_id = 1 # status_id is attr_protected
          status
        end
        it 'translate_status_name returns escaped value' do
          expect(Itil::Status.translate_status_name_for_change_fields_rename_flag(status_field, default_statuses)).to eq('&amp; Open')
        end
      end

      context 'when change_fields_rename? flag is enabled and unescape_html flag is true' do
        before { @account.reload.enable_change_fields_rename! }
        let(:status_field) do
          status = Itil::Status.new(name: '&amp; Open', is_default: true, custom_field_id: 'Itil::ChangeField')
          status.status_id = 1 # status_id is attr_protected
          status
        end
        it 'translate_status_name returns unescaped value' do
          expect(Itil::Status.translate_status_name_for_change_fields_rename_flag(status_field, default_statuses, true)).to eq('& Open')
        end
      end
    end
  end
end
