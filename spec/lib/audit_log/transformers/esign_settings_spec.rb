# frozen_string_literal: true

require 'spec_helper'

describe AuditLog::Transformers::EsignSettings, type: :helper do

  let(:entry) { {content: { properties: { name: 'Test'}, type: "esign_settings" }, account_id: "1" } }
  let(:options) { {} }
  let(:transformer) { described_class.new(entry, options) }

  describe '#initialize' do
    it 'sets the module_name' do
      expect(transformer.instance_variable_get(:@module_name)).to eq(I18n.t('audit_log.document_template.esign_settings.title'))
    end
  end

  describe '#humanize_update' do
    let(:humanized_changes) { [] }
    let(:changes) do
      { updated_at: [nil, Time.zone.now],
        config: [
          { esign_app_id: nil },
          { esign_app_id: 123 }
        ]
      }
    end

    it 'adds default_provider_update translation if esign_app_id is present in new_change' do
      transformer.humanize_update(humanized_changes, changes)
      expect(humanized_changes).to include(I18n.t('audit_log.document_template.esign_settings.default_provider_update'))
    end

    it 'does not add translation if esign_app_id is not present' do
      changes = { config: [{ esign_app_id: nil }, { esign_app_id: nil }] }
      transformer.humanize_update(humanized_changes, changes)
      expect(humanized_changes).to be_empty
    end
  end

  describe '#object_type' do
    it 'returns esign_settings' do
      expect(transformer.object_type({})).to eq('esign_settings')
    end
  end

  describe '#object_name' do
    it 'returns Esign Provider' do
      expect(transformer.object_name({})).to eq('E-sign Provider')
    end
  end
end
