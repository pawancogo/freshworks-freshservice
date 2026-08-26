# frozen_string_literal: true

# Provide minimal Base so the helper can extend it
module WorkspaceStrategies
  module Helpers
    module Base; end
  end
end

require "#{ROOT}/lib/workspace_strategies/helpers/user_field"

RSpec.describe WorkspaceStrategies::Helpers::UserField, type: :unit do
  describe '#allowed_keys' do
    it 'returns filter_component_meta_fields as the only key' do
      expect(described_class.send(:allowed_keys)).to eq([:filter_component_meta_fields])
    end
  end

  describe 'meta field lists' do
    before do
      consts = Module.new
      consts.const_set(:USER_ASSOCIATION_FIELDS, %w[role_ids group_ids])
      consts.const_set(:MSP_SUPPORTED_USER_ASSOCIATION_FIELDS, %w[role_ids])
      stub_const('Users::Services::ConditionFilters::FieldsData::Constants', consts)
    end

    it 'returns itsm meta fields from constants' do
      expect(described_class.send(:itsm_filter_component_meta_fields)).to eq(%w[role_ids group_ids])
    end

    it 'returns msp meta fields from constants' do
      expect(described_class.send(:msp_filter_component_meta_fields)).to eq(%w[role_ids])
    end
  end
end
