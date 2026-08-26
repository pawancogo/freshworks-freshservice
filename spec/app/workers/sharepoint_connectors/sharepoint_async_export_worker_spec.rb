# frozen_string_literal: true
require 'rails_helper'

RSpec.describe SharepointAsyncExportWorker, type: :worker do
  let(:user_id) { 42 }
  let(:params) { { user_id: user_id, connector_id: 1, action: 'failed'} }
  let(:async_export) { instance_double(Sharepoint::Export::AsyncExport) }
  let(:user) { instance_double(User, make_current: true) }
  let(:account_users_scope) { instance_double(ActiveRecord::Relation) }
  let(:account) { instance_double(Account, users: account_users_scope) }

  before do
    allow(Account).to receive(:current).and_return(account)
    allow(account_users_scope).to receive(:find_by).with(id: user_id).and_return(user)
    allow(Sharepoint::Export::AsyncExport).to receive(:new).with(params: params).and_return(async_export)
  end

  describe '#perform' do
    it 'calls AsyncExport.call with the correct parameters' do
      expect(async_export).to receive(:call)
      described_class.new.perform(params)
    end

    context 'when AsyncExport.call failed' do
      let(:error_message) { 'SharePoint API failure' }
      let(:original_error) { StandardError.new(error_message) }

      before do
        allow(async_export).to receive(:call).and_raise(original_error)
        allow(Rails.logger).to receive(:error)
        allow(async_export).to receive(:send_error_notification_email).and_return(true)
      end

      it 'sends error notification email' do
        expect(async_export).to receive(:send_error_notification_email)
        expect(Rails.logger).to receive(:error).with(/#{error_message}/)
        expect { described_class.new.perform(params) }.to raise_error(original_error)
      end
      it 're-raises the error for Sidekiq retry' do
        expect { described_class.new.perform(params) }.to raise_error(original_error)
      end
    end
  end
end
