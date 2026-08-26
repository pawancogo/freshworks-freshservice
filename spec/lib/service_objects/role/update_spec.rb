# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceObjects::Role::Update, type: :unit do

  include RolesHelper

  let(:account) { @account }
  let(:role) { create_role() }
  let(:errors) { double('Errors', any?: false, empty?: true, add: nil, full_messages: []) }
  let(:role_params) { { name: 'Updated Role', description: 'Updated Description' } }
  let(:role_id) { role.id }
  let(:args) { { role_id: role_id, role_params: role_params } }
  let(:service) { described_class.new(args) }

  before do
    allow(Account).to receive(:current).and_return(account)
    allow(Rails.logger).to receive(:info)
    allow(Rails.logger).to receive(:error)
  end

  describe '#initialize' do
    it 'initializes with correct attributes' do
      expect(service.account).to eq(account)
      expect(service.args).to eq(args)
      expect(service.params).to eq(role_params.deep_symbolize_keys)
      expect(service.role).to eq(role)
    end

    context 'when role_obj is provided in args' do
      let(:existing_role) { double('ExistingRole') }
      let(:args) { { role_obj: existing_role, role_params: role_params } }

      it 'uses the provided role object' do
        expect(service.role).to eq(existing_role)
      end
    end
  end

  describe '#call' do
    context 'when role update is successful' do
      it 'returns the reloaded role' do
        result = service.call
        expect(result.name).to eq(role_params[:name])
        expect(result.description).to eq(role_params[:description])
      end

      it 'logs success message' do
        expect(Rails.logger).to receive(:info).with('Role successfully updated via service object')
        service.call
      end

      it 'calls update_role' do
        expect(service).to receive(:update_role).and_return(true)
        service.call
      end

      it 'calls after_commit_actions' do
        expect(service).to receive(:after_commit_actions)
        service.call
      end

      it 'reverts allow_save in ensure block' do
        expect(service).to receive(:revert_allow_save)
        service.call
      end
    end

    context 'when update_role fails' do
      before do
        allow(service).to receive(:update_role).and_return(false)
        allow(service).to receive(:rollback_transaction).and_raise(ActiveRecord::Rollback)
        allow(service).to receive(:role_has_errors?).and_return(true)
      end

      it 'returns nil' do
        result = service.call
        expect(result).to be_nil
      end
    end

    context 'when role has errors after update' do
      before do
        allow(service).to receive(:role_has_errors?).and_return(true)
      end

      it 'returns nil' do
        result = service.call
        expect(result).to be_nil
      end

      it 'logs errors' do
        expect(service).to receive(:log_errors)
        service.call
      end
    end

    context 'when an exception occurs' do
      let(:exception) { StandardError.new('Test error') }
      let(:backtrace) { %w(line1 line2) }

      before do
        allow(exception).to receive(:backtrace).and_return(backtrace)
        allow(service).to receive(:update_role).and_raise(exception)
        allow(I18n).to receive(:t).with('activerecord.errors.messages.error_from_freshid').and_return('Error from FreshID')
        allow(service).to receive(:log_errors)
      end

      it 'returns nil' do
        result = service.call
        expect(result).to be_nil
      end

      it 'logs the exception' do
        expect(Rails.logger).to receive(:error).with(/Exception while updating the role via service obj/)
        service.call
      end

      # it 'adds base error if errors are empty' do
      #   allow(errors).to receive(:empty?).and_return(true)
      #   expect(errors).to receive(:add).with(:base, 'Error from FreshID')
      #   service.call
      # end

      it 'does not add base error if errors exist' do
        allow(errors).to receive(:empty?).and_return(false)
        expect(errors).not_to receive(:add)
        service.call
      end

      it 'logs errors' do
        expect(service).to receive(:log_errors)
        service.call
      end

      it 'reverts allow_save in ensure block' do
        expect(service).to receive(:revert_allow_save)
        service.call
      end
    end
  end

end
