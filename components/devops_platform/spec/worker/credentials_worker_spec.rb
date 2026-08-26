# frozen_string_literal: true

require 'spec_helper'

RSpec.describe DevopsPlatform::CredentialsWorker do

  let(:worker) { described_class.new }
  let(:args) do
    {}.tap do |args|
      args[:app_name] = Faker::Lorem.word
      args[:credential_id] = Faker::Number.number(digits: 1)
      args[:version] = Time.now.to_i
      args[:action] = :update
    end
  end

  describe '#perform' do
    it 'should trigger credential sync from itildesk to devops' do
      allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return({})
      expect(DevopsPlatform::CredentialSyncService).to receive(:call).with(args)
      worker.perform(args)
    end
  end
end
