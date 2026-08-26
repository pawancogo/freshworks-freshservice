# frozen_string_literal: true
require 'spec_helper'

RSpec.describe InstanceManagement::ValidateConfigurationWorker, type: :worker, instance_management: true do
  describe 'Validate Configuration' do
    it 'self clone verification' do
      args = {
        account_id: Account.current.id,
        user_email: 'anupama.kumari@freshworks.com',
        action_on: 'self',
        acts_as_tenant: true
      }
      described_class.new.perform(args)
    end

    it 'cross clone verification' do
      args = {
          account_id: Account.current.id,
          target_account_id: Account.current.id,
          user_email: 'anupama.kumari@freshworks.com',
          action_on: 'cross',
          acts_as_tenant: true
        }
      described_class.new.perform(args)
    end

    it 'false case cross clone verification' do
      allow_any_instance_of(described_class).to receive(:cross_account_verification).and_raise(RuntimeError, 'Some error')
      args = {
          account_id: Account.current.id,
          target_account_id: Account.current.id,
          user_email: 'anupama.kumari@freshworks.com',
          action_on: 'cross',
          acts_as_tenant: true
        }
      described_class.new.perform(args)
    end
  end
end
