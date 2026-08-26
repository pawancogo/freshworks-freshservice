# frozen_string_literal: true

# Provide minimal Base module so the helper can extend it at load time
module WorkspaceStrategies
  module Helpers
    module Base; end
  end
end

require "#{ROOT}/lib/workspace_strategies/helpers/location"

RSpec.describe WorkspaceStrategies::Helpers::Location, type: :unit do
  describe '#allowed_keys' do
    it 'returns the list of allowed keys' do
      keys = described_class.send(:allowed_keys)
      expect(keys).to eq(%i[permit_fields default_order_by default_order_type form_fields admin_module? filter_component_choices])
    end
  end

  describe 'MSP helpers' do
    it 'returns msp_permit_fields' do
      expect(described_class.send(:msp_permit_fields)).to eq(%w(name contact_name email phone workspace_id primary))
    end

    it 'returns msp_form_fields mapped from constants with I18n labels' do
      fields = [
        { name: 'n', label: 'loc.name', required: true },
        { name: 'p', label: 'loc.phone', required: false }
      ]
      m = Module.new
      m.const_set(:MSP_IMPORT_FIELDS, fields)
      stub_const('Cmdb::LocationsImportConstant', m)

      stub_const('I18n', Module.new) unless defined?(I18n)
      allow(I18n).to receive(:t) { |k| "t:#{k}" }

      result = described_class.send(:msp_form_fields)
      expect(result.map { |o| [o.name, o.label, o.required] }).to eq([
        ['n', 't:loc.name', true],
        ['p', 't:loc.phone', false]
      ])
    end

    it 'returns msp_default_order_by and msp_default_order_type' do
      expect(described_class.send(:msp_default_order_by)).to eq('updated_at')
      expect(described_class.send(:msp_default_order_type)).to eq('desc')
    end

    it 'returns msp_admin_module? true and msp_filter_component_choices empty' do
      expect(described_class.send(:msp_admin_module?)).to eq(true)
      expect(described_class.send(:msp_filter_component_choices)).to eq({})
    end
  end

  describe 'ITSM helpers' do
    it 'returns itsm_permit_fields' do
      expect(described_class.send(:itsm_permit_fields)).to eq(%w(name parent_id primary_contact_id contact_name email phone workspace_id))
    end

    it 'returns itsm_form_fields mapped from constants with I18n labels' do
      fields = [
        { name: 'n', label: 'itsm.name', required: true },
        { name: 'e', label: 'itsm.email', required: false }
      ]
      lc = Module.new
      lc.const_set(:LOCATION_IMPORT_FIELDS, fields)
      stub_const('Cmdb::LocationsImportConstant', lc)

      stub_const('I18n', Module.new) unless defined?(I18n)
      allow(I18n).to receive(:t) { |k| "t:#{k}" }

      result = described_class.send(:itsm_form_fields)
      expect(result.map { |o| [o.name, o.label, o.required] }).to eq([
        ['n', 't:itsm.name', true],
        ['e', 't:itsm.email', false]
      ])
    end

    it 'returns itsm_default_order_by and itsm_default_order_type from constants' do
      loc_mod = Module.new
      loc_mod.const_set(:DEFAULT_ORDER_BY, 'name')
      loc_mod.const_set(:DEFAULT_ORDER_TYPE, 'asc')
      stub_const('Cmdb::LocationConstants', loc_mod)

      expect(described_class.send(:itsm_default_order_by)).to eq('name')
      expect(described_class.send(:itsm_default_order_type)).to eq('asc')
    end

    it 'returns itsm_admin_module? false' do
      expect(described_class.send(:itsm_admin_module?)).to eq(false)
    end

    it 'returns itsm_filter_component_choices as id=>name from account cmdb_locations' do
      account = double('Account')
      rel = double('Relation')
      stub_const('Account', Class.new) unless defined?(Account)
      allow(Account).to receive(:current).and_return(account)
      allow(account).to receive(:cmdb_locations).and_return(rel)
      allow(rel).to receive(:pluck).with(:id, :name).and_return([[1, 'HQ'], [2, 'BR']])

      expect(described_class.send(:itsm_filter_component_choices)).to eq({ 1 => 'HQ', 2 => 'BR' })
    end
  end
end
