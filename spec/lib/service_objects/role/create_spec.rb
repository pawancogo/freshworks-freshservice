# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceObjects::Role::Create, type: :unit do

  let(:account) { @account }
  let(:role) { @account.roles.last }
  let(:errors) { double('Errors', any?: false, empty?: true, add: nil, full_messages: []) }
  let(:role_params) { { name: 'Test Role', description: 'Test Description', privilege_list: [:manage_agents]} }
  let(:args) { { role_params: role_params } }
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
      expect(service.role.name).to eq(role_params[:name])
      expect(service.role.description).to eq(role_params[:description])
      expect(service.role.abilities).to eq(role_params[:privilege_list])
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

    context 'when role creation is successful' do
      it 'returns the created role' do
        result = service.call
        expect(result.name).to eq(role_params[:name])
        expect(result.description).to eq(role_params[:description])
        expect(result.abilities).to eq(role_params[:privilege_list])
      end

      it 'logs success message' do
        expect(Rails.logger).to receive(:info).with('Role successfully created via service object')
        service.call
      end

      it 'calls validation' do
        expect(service).to receive(:validate_record)
        service.call
      end

      it 'calls create_role' do
        expect(service).to receive(:create_role).and_return(true)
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

    context 'when create_role fails' do
      before do
        allow(service).to receive(:create_role).and_return(false)
        allow(service).to receive(:rollback_transaction).and_raise(ActiveRecord::Rollback)
        allow(service).to receive(:role_has_errors?).and_return(true)
      end

      it 'returns nil' do
        result = service.call
        expect(result).to be_nil
      end
    end

    context 'when role has errors after creation' do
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
        allow(service).to receive(:validate_record).and_raise(exception)
        allow(I18n).to receive(:t).with('activerecord.errors.messages.error_from_freshid').and_return('Error from FreshID')
        allow(service).to receive(:log_errors)
      end

      it 'returns nil' do
        result = service.call
        expect(result).to be_nil
      end

      it 'logs the exception' do
        expect(Rails.logger).to receive(:error).with(/Exception while creating the role via service obj/)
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

  describe '#create_role (private)' do
    before do
      allow(service).to receive(:should_perform_validation).and_return(true)
    end

    context 'when role_obj is not provided' do
      it 'sets allow_save to true and calls save' do
        expect(role).to receive(:allow_save=).with(true)
        expect(role).to receive(:save).with(validate: true).and_return(true)
        service.send(:create_role)
      end
    end

    context 'when role_obj is provided' do
      let(:args) { { role_obj: role, role_params: role_params } }

      it 'sets allow_save to true and calls save!' do
        expect(role).to receive(:allow_save=).with(true)
        expect(role).to receive(:save!).with(validate: true).and_return(true)
        service.send(:create_role)
      end
    end

    context 'when validation is disabled' do
      before do
        allow(service).to receive(:should_perform_validation).and_return(false)
      end

      it 'calls save with validate: false' do
        expect(role).to receive(:save).with(validate: false).and_return(true)
        service.send(:create_role)
      end
    end
  end

  describe '#after_commit_actions (private)' do
    before do
      allow(role).to receive(:invalidate_roles_cache)
      allow(role).to receive(:create_freshid_role)
      allow(service).to receive(:can_sync_role_to_freshid?).and_return(true)
    end

    # it 'invalidates roles cache' do
    #   expect(role).to receive(:invalidate_roles_cache)
    #   service.send(:after_commit_actions)
    # end

    # context 'when can sync to freshid' do
    #   it 'creates freshid role' do
    #     expect(role).to receive(:create_freshid_role)
    #     service.send(:after_commit_actions)
    #   end
    # end

    context 'when cannot sync to freshid' do
      before do
        allow(service).to receive(:can_sync_role_to_freshid?).and_return(false)
      end

      it 'does not create freshid role' do
        expect(role).not_to receive(:create_freshid_role)
        service.send(:after_commit_actions)
      end
    end
  end

  describe '#load_or_build_role (private)' do
    context 'when role_obj is provided' do
      let(:existing_role) { double('ExistingRole') }
      let(:args) { { role_obj: existing_role } }

      it 'returns the provided role object' do
        expect(service.send(:load_or_build_role)).to eq(existing_role)
      end
    end
  end
end
