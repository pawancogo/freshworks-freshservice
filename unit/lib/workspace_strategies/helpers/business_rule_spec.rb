# frozen_string_literal: true

# Provide minimal Base so the helper can extend it
module FreshserviceSdk
  module WorkspaceStrategies
    module Helpers
      module Base; end
    end
  end
end

require "#{ROOT}/lib/workspace_strategies/helpers/business_rule"

RSpec.describe WorkspaceStrategies::Helpers::BusinessRule, type: :unit do
  describe '#allowed_keys' do
    it 'returns the list of allowed keys' do
      expect(described_class.send(:allowed_keys)).to eq(%i[meta_fields include_workspace_details? show_requested_parent_fields? show_service_request_rules?])
    end
  end

  describe 'meta fields' do
    before do
      stub_const('ItilBusinessRule::Constants::META_FIELDS', %w[assets vendors])
      stub_const('ItilBusinessRule::Constants::LOOKUP_FIELDS', %w[department_id])
      stub_const('ItilBusinessRule::Constants::MSP_SUPPORTED_META_FIELDS', %w[workspace_id])
    end

    it 'itsm_meta_fields unions META_FIELDS and LOOKUP_FIELDS' do
      expect(described_class.send(:itsm_meta_fields)).to eq(%w[assets vendors department_id])
      end

    it 'msp_meta_fields unions META/LOOKUP with MSP_SUPPORTED_META_FIELDS' do
      expect(described_class.send(:msp_meta_fields)).to eq(%w[assets vendors department_id workspace_id])
    end
  end

  describe 'include_workspace_details?' do
    it 'itsm_include_workspace_details? is false' do
      expect(described_class.send(:itsm_include_workspace_details?)).to eq(false)
    end

    it 'msp_include_workspace_details? reflects Workspace.current.global_workspace?' do
      stub_const('Workspace', Class.new) unless defined?(Workspace)
      allow(Workspace).to receive(:current).and_return(double('WS', global_workspace?: true))
      expect(described_class.send(:msp_include_workspace_details?)).to eq(true)
      allow(Workspace).to receive(:current).and_return(double('WS', global_workspace?: false))
      expect(described_class.send(:msp_include_workspace_details?)).to eq(false)
    end
  end

  describe 'show_requested_parent_fields?' do
    before do
      stub_const('Workspace', Class.new) unless defined?(Workspace)
      stub_const('Account', Class.new) unless defined?(Account)
    end

    it 'itsm_show_requested_parent_fields? returns false in global workspace' do
      allow(Workspace).to receive(:current).and_return(double('WS', global_workspace?: true))
      allow(Account).to receive(:current).and_return(double('Acc', features_included?: true))
      expect(described_class.send(:itsm_show_requested_parent_fields?)).to eq(false)
    end

    it 'itsm_show_requested_parent_fields? returns true in non-global workspace with service catalog' do
      allow(Workspace).to receive(:current).and_return(double('WS', global_workspace?: false))
      allow(Account).to receive(:current).and_return(double('Acc', features_included?: true))
      expect(described_class.send(:itsm_show_requested_parent_fields?)).to eq(true)
    end

    it 'itsm_show_requested_parent_fields? returns false without service catalog' do
      allow(Workspace).to receive(:current).and_return(double('WS', global_workspace?: false))
      allow(Account).to receive(:current).and_return(double('Acc', features_included?: false))
      expect(described_class.send(:itsm_show_requested_parent_fields?)).to eq(false)
    end

    it 'msp_show_requested_parent_fields? reflects service catalog feature' do
      allow(Account).to receive(:current).and_return(double('Acc', features_included?: true))
      expect(described_class.send(:msp_show_requested_parent_fields?)).to eq(true)
      allow(Account).to receive(:current).and_return(double('Acc', features_included?: false))
      expect(described_class.send(:msp_show_requested_parent_fields?)).to eq(false)
    end
  end

  describe 'show_service_request_rules?' do
    before do
      stub_const('Workspace', Class.new) unless defined?(Workspace)
      stub_const('Account', Class.new) unless defined?(Account)
    end

    it 'itsm_show_service_request_rules? returns false in global workspace' do
      allow(Workspace).to receive(:current).and_return(double('WS', global_workspace?: true))
      allow(Account).to receive(:current).and_return(double('Acc', features_included?: true))
      expect(described_class.send(:itsm_show_service_request_rules?)).to eq(false)
    end

    it 'itsm_show_service_request_rules? returns true in non-global workspace with service catalog' do
      allow(Workspace).to receive(:current).and_return(double('WS', global_workspace?: false))
      allow(Account).to receive(:current).and_return(double('Acc', features_included?: true))
      expect(described_class.send(:itsm_show_service_request_rules?)).to eq(true)
    end

    it 'itsm_show_service_request_rules? returns false without service catalog' do
      allow(Workspace).to receive(:current).and_return(double('WS', global_workspace?: false))
      allow(Account).to receive(:current).and_return(double('Acc', features_included?: false))
      expect(described_class.send(:itsm_show_service_request_rules?)).to eq(false)
    end

    it 'msp_show_service_request_rules? always returns false' do
      expect(described_class.send(:msp_show_service_request_rules?)).to eq(false)
    end
  end
end
