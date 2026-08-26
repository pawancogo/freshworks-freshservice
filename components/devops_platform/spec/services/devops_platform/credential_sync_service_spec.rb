# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe DevopsPlatform::CredentialSyncService, type: :service do

  include CredentialsHelper
  before(:each) do
    allow_any_instance_of(Account).to receive(:features_included?).and_call_original
    allow_any_instance_of(Account).to receive(:features_included?).with(:devops_platform).and_return(true)
    allow_any_instance_of(Account).to receive(:features_included?).with(:itil_modules).and_return(true)
  end

  describe '#call' do
    before(:each) do
      @version_id = Time.now.to_i
      @credential_id = Faker::Number.number(digits: 4)
      @endpoint = "/api/_/devops-platform/channel/credential/#{@credential_id}"
      allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return({status: 202})
    end
    it 'should call proxy service when action is update' do
      expect_any_instance_of( DevopsPlatform::ProxyService).to receive(:initialize).with({version: @version_id}, @endpoint, :PUT)
      described_class.call({action: 'update', version: @version_id, credential_id: @credential_id})
    end

    it 'should call proxy service when action is delete' do
      expect_any_instance_of( DevopsPlatform::ProxyService).to receive(:initialize).with({version: @version_id}, @endpoint, :DELETE)
      described_class.call({action: 'destroy', version: @version_id, credential_id: @credential_id})
    end
  end
end
