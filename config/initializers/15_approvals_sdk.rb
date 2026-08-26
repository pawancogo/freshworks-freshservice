# frozen_string_literal: true

require 'approvals_sdk'

ApprovalsSdk.configure do |config|
  config.endpoint = APPROVALS_SERVICE_CONFIG[:host]
  config.grpc_meta_data_injector = Proc.new do
    meta_data_hash = {}
    meta_data_hash.tap do |meta_data|
      set_account_attributes(meta_data)
      set_request_id_headers(meta_data)
      set_authorization_headers(meta_data) if User.current
    end
    meta_data_hash
  end
end

def set_account_attributes(meta_data)
  meta_data['x-account-id'] = Account.current.try(:id).to_s
  meta_data['x-fw-original-domain'] = Account.current.try(:full_domain).to_s
end

def set_request_id_headers(meta_data)
  meta_data['x-request-id'] = Thread.current[:message_uuid].presence || SecureRandom.uuid
end

def set_authorization_headers(meta_data)
  headers = Channel::Iam::ApprovalsPlatformAuthenticator.new('').build_headers
  meta_data['authorization'] = headers['authorization']
  meta_data['http_user_agent'] = headers['http_user_agent']
end

if defined?(PhusionPassenger)
  PhusionPassenger.on_event(:starting_worker_process) do |forked|
    if forked
      $approvals_v1_public_client = Approvals::V1::Public::Client.new
      $approvals_v1_private_client = Approvals::V1::Private::Client.new
      $approval_sets_v2_private_client = ApprovalSets::V2::Private::Client.new
      $approval_sets_v2_public_client = ApprovalSets::V2::Public::Client.new
      $approval_chains_v2_private_client = ApprovalChains::V2::Private::Client.new
      $approval_chains_v2_public_client = ApprovalChains::V2::Public::Client.new
    end
  end
else
  $approvals_v1_public_client = Approvals::V1::Public::Client.new
  $approvals_v1_private_client = Approvals::V1::Private::Client.new
  $approval_sets_v2_private_client = ApprovalSets::V2::Private::Client.new
  $approval_sets_v2_public_client = ApprovalSets::V2::Public::Client.new
  $approval_chains_v2_private_client = ApprovalChains::V2::Private::Client.new
  $approval_chains_v2_public_client = ApprovalChains::V2::Public::Client.new
end
