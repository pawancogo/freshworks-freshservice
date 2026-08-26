# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe Ticket::BulkTicketUpdateDelegator, type: :unit do
  include TicketHelper

  let(:account) { Account.current }
  let(:ticket)  { create_ticket }
  let(:workspace) do
    account.workspaces_from_cache_by_display_ids[ticket.workspace_id] ||
      account.workspaces_from_cache_by_display_ids[Workspace::PRIMARY_WORKSPACE_DISPLAY_ID]
  end
  let(:ticket_fields) { workspace.active_ticket_fields_from_cache.select { |f| !f.field_type.eql?('custom_content') } }

  def build_delegator(ticket, overrides = {})
    options = {
      ticket_fields: ticket_fields,
      custom_fields: nil,
      current_context: workspace,
      validation_context: :update_multiple
    }.merge(overrides)
    described_class.new(ticket, options)
  end

  describe '#initialize' do
    it 'assigns ticket_fields from options' do
      delegator = build_delegator(ticket)
      expect(delegator.ticket_fields).to eq(ticket_fields)
    end

    it 'assigns current_context from options' do
      delegator = build_delegator(ticket)
      expect(delegator.current_context).to eq(workspace)
    end

    it 'assigns validation_context from options' do
      delegator = build_delegator(ticket)
      expect(delegator.validation_context).to eq(:update_multiple)
    end

    context 'when custom_fields is provided as a hash' do
      it 'marks each key as set' do
        delegator = build_delegator(ticket, custom_fields: { 'cf_text_1' => 'value' })
        expect(delegator.instance_variable_get(:@cf_text_1_set)).to be_truthy
      end
    end

    context 'when account has ticket_custom_lookup? and custom_fields is nil' do
      before do
        allow(account).to receive(:ticket_custom_lookup?).and_return(true)
        allow(ticket).to receive(:all_lookup_field_data).and_return(nil)
      end

      it 'sets custom_fields from custom_lookup_field_values (may be nil when no lookup data)' do
        delegator = build_delegator(ticket, custom_fields: nil)
        expect(delegator.custom_fields).to be_nil
      end
    end
  end

  describe '#request_params_hash' do
    it 'returns the custom_fields assigned during initialization' do
      custom_fields = { 'cf_text_1' => 'hello' }
      delegator = build_delegator(ticket, custom_fields: custom_fields)
      expect(delegator.request_params_hash).to eq(custom_fields)
    end

    it 'returns nil when no custom_fields provided' do
      delegator = build_delegator(ticket, custom_fields: nil)
      expect(delegator.request_params_hash).to be_nil
    end
  end

  describe '#validatable_custom_fields' do
    it 'returns only lookup fields from the workspace' do
      delegator = build_delegator(ticket)
      result = delegator.validatable_custom_fields
      result.each do |field|
        expect(field.all_lookup_field?).to be_truthy
      end
    end
  end

  describe '#custom_lookup_field_values' do
    context 'when ticket has no lookup field data' do
      before { allow(ticket).to receive(:all_lookup_field_data).and_return(nil) }

      it 'returns nil' do
        delegator = build_delegator(ticket)
        expect(delegator.send(:custom_lookup_field_values)).to be_nil
      end
    end

    context 'when ticket has lookup field data' do
      let(:lookup_fields) { [] }

      before do
        allow(ticket).to receive(:all_lookup_field_data).and_return({ 'ff_int01' => 42 })
        allow(account).to receive(:all_ticket_lookup_fields).and_return({})
      end

      it 'returns an empty hash when there are no matching bo_lookup fields' do
        delegator = build_delegator(ticket)
        expect(delegator.send(:custom_lookup_field_values)).to eq({})
      end
    end
  end

  describe 'department_presence validation', account_mode: :msp do
    let(:scoper_double) { double('Scoper') }
    let(:scope_double)  { double('Scope') }

    before do
      allow(WorkspaceStrategies::Scoper::Base).to receive(:new)
        .with(mod: :departments, workspace: ticket.workspace)
        .and_return(scoper_double)
      allow(scoper_double).to receive(:call).and_return(scope_double)
    end

    it 'is triggered in MSP mode when department_id changes and adds error when department not found' do
      delegator = build_delegator(ticket)
      allow(delegator).to receive(:attr_changed?).with('department_id_value').and_return(true)
      allow(delegator).to receive(:department_id).and_return(999_999)
      allow(scope_double).to receive(:where).with(id: 999_999).and_return(scope_double)
      allow(scope_double).to receive(:first).and_return(nil)

      delegator.valid?
      expect(delegator.errors[:department_id]).not_to be_empty
    end

    it 'does not add department error when department exists in workspace' do
      department = double('Department', id: 42)
      delegator = build_delegator(ticket)
      allow(delegator).to receive(:attr_changed?).with('department_id_value').and_return(true)
      allow(delegator).to receive(:department_id).and_return(42)
      allow(scope_double).to receive(:where).with(id: 42).and_return(scope_double)
      allow(scope_double).to receive(:first).and_return(department)

      delegator.valid?
      expect(delegator.errors[:department_id]).to be_empty
    end
  end

  describe 'custom_fields validation' do
    it 'is valid when no custom_fields are passed' do
      delegator = build_delegator(ticket, custom_fields: nil)
      expect(delegator.valid?).to be_truthy
    end

    it 'is valid when empty custom_fields hash is passed' do
      delegator = build_delegator(ticket, custom_fields: {})
      expect(delegator.valid?).to be_truthy
    end
  end
end
