# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Seeds::Account::Msp::WorkspaceForm, type: :model do
  let(:default_fields) { double('default_fields') }

  before do
    current_account.workspaces.first.make_current
    allow(FormService::ClientFields).to receive(:get_default_fields).and_return(default_fields)
  end

  describe '.call' do
    it 'calls the seed method' do
      expect_any_instance_of(described_class).to receive(:seed).once
      described_class.call
    end

    it 'does not seed if workspace is cloned' do
      allow_any_instance_of(Account).to receive(:cloned_account?).and_return(true)
      expect_any_instance_of(described_class).not_to receive(:seed_workspace_form)
      described_class.call
    end
  end

  describe '#seed' do
    it 'seeds workspace form' do
      expect_any_instance_of(described_class).to receive(:seed_workspace_form)
      described_class.new.send(:seed)
    end
  end

  describe '#seed_workspace_form' do
    context 'when workspace form does not exist' do
      let(:workspace_form) { double('workspace_form') }

      before do
        allow(current_account).to receive(:workspace_form).and_return(nil)
        allow(current_account).to receive(:build_workspace_form).and_return(workspace_form)
      end

      it 'creates a new workspace form' do
        expect(current_account).to receive(:build_workspace_form).with(
          name: 'Workspace Form',
          fields: default_fields
        )
        expect(workspace_form).to receive(:new_record?).and_return(true)
        expect(workspace_form).to receive(:save!)

        described_class.new.send(:seed_workspace_form)
      end
    end

    context 'when workspace form exists' do
      let(:workspace_form) { double('workspace_form') }

      before do
        allow(current_account).to receive(:workspace_form).and_return(workspace_form)
      end

      it 'does not create a new workspace form' do
        expect(workspace_form).to receive(:new_record?).and_return(false)
        expect(workspace_form).not_to receive(:save!)

        described_class.new.send(:seed_workspace_form)
      end
    end

    context 'when an error occurs' do
      let(:workspace_form) { double('workspace_form') }

      context 'with workspace_form and error messages' do
        before do
          allow(current_account).to receive(:workspace_form).and_return(workspace_form)
          allow(workspace_form).to receive(:save!).and_raise(StandardError.new('Save failed'))
          allow(workspace_form).to receive(:errors).and_return(double(messages: { base: ['validation error'] }))
          expect(workspace_form).to receive(:new_record?).and_return(true)
        end

        it 'logs the error with form errors' do
          expect(Rails.logger).to receive(:error)

          described_class.new.send(:seed_workspace_form)
        end
      end

      context 'when workspace_form is nil' do
        let(:error) { StandardError.new('Build failed') }

        before do
          allow(current_account).to receive(:workspace_form).and_return(nil)
          allow(current_account).to receive(:build_workspace_form).and_raise(error)
          allow(error).to receive(:backtrace).and_return(%w[line1 line2])
        end

        it 'logs the error with exception message' do
          expected_error_msg = "WorkspaceForm creation failed for account: #{current_account.id} - message: Build failed with exception: line1\\nline2"
          expect(Rails.logger).to receive(:error).with(expected_error_msg)

          described_class.new.send(:seed_workspace_form)
        end
      end

      context 'when an error occurs and backtrace is nil' do
        let(:error) { StandardError.new('Build failed') }

        before do
          allow(current_account).to receive(:workspace_form).and_return(nil)
          allow(current_account).to receive(:build_workspace_form).and_raise(error)
          allow(error).to receive(:backtrace).and_return(nil)
        end

        it 'logs the error without backtrace' do
          expected_error_msg = "WorkspaceForm creation failed for account: #{current_account.id} - message: Build failed with exception: "
          expect(Rails.logger).to receive(:error).with(expected_error_msg)

          described_class.new.send(:seed_workspace_form)
        end
      end
    end
  end

  describe '#current_account' do
    it 'returns the current account' do
      expect(described_class.new.send(:current_account)).to eq(current_account)
    end
  end
end
