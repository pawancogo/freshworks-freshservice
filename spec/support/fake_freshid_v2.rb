# frozen_string_literal: true
require 'grpc_mock/rspec'

org_id = rand(10**17).to_s.rjust(10, '0')
GrpcMock.stub_request('/freshworks.account.v2.AccountService/DeleteAccount').to_return do |_req, _call|
  delete_account_response = { status: false }
  Freshworks::GRPCHelper::hash_to_grpc_request(Freshworks::Commons::V2::DeleteStatus, delete_account_response)
end

GrpcMock.stub_request('/freshworks.workspace.v2.WorkspaceService/CreateWorkspace').to_return do |_req, _call|
  # response payload
  hash = { workspace: { id: '1' } }

  # Convert the hash to a gRPC response object
  Freshworks::GRPCHelper::hash_to_grpc_request(Freshworks::Workspace::V2::CreateWorkspaceResponse, hash)
end

GrpcMock.stub_request('/freshworks.productgroup.v2.ProductGroupService/CreateProductGroup').to_return do |_req, _call|
  create_product_group_response = { id: '123' }
  Freshworks::GRPCHelper::hash_to_grpc_request(Freshworks::Commons::V2::ProductGroup, create_product_group_response)
end

GrpcMock.stub_request('/freshworks.user.v2.UserHashService/CreateActivationHash').to_return do |req, _call|
  user_id = generate_user_id
  user_activation_hash =
    {
      create_time: (Time.now.to_f * 1000).floor,
      update_time: (Time.now.to_f * 1000).floor,
      organisation_id: org_id,
      user_id: user_id,
      hash_code: 'a9a5bef4-8879-4b9a-8139-48a7f9413f2a',
      expire_time: 15708730140,
      status: ACTIVE,
      type: INVITE,
      redirect_uri: req.redirect_uri.value,
      url: nil
    }
  Freshworks::GRPCHelper::hash_to_grpc_request(Freshworks::Commons::V2::UserHash, user_activation_hash)
end

GrpcMock.stub_request('/freshworks.user.v2.UserService/CreateUser').to_return do |req, _call|
  user_id = generate_user_id
  create_user_response = {
    user: {
      create_time: (Time.now.to_f * 1000).floor,
      update_time: (Time.now.to_f * 1000).floor,
      id: user_id,
      organisation_id: org_id,
      first_name: req.user.first_name.value,
      middle_name: req.user.middle_name.value,
      last_name: req.user.last_name.value,
      email: req.user.email.value,
      phone: req.user.phone.value,
      mobile: req.user.mobile.value,
      job_title: req.user.job_title.value,
      company_name: nil,
      activate_time: nil,
      locale: req.user.locale.value,
      status: 'INACTIVE',
      accounts: [

      ],
      admin: false,
      employee: true,
      timezone: req.user.timezone.value
    }
  }
  Freshworks::GRPCHelper::hash_to_grpc_request(Freshworks::Commons::V2::User, create_user_response[:user])
end

GrpcMock.stub_request('/freshworks.organisation.v2.OrganisationService/GetOrganisation').to_return do |req, _call|
  get_organisation_response =
    {
      organisation: {
        create_time: (Time.now.to_f * 1000).floor,
        update_time: (Time.now.to_f * 1000).floor,
        id: org_id,
        name: nil,
        title: nil,
        description: nil,
        domain: req.account_identifier.domain.value,
        alternate_domain: nil,
        address: nil,
        phone: nil,
        time_zone: nil,
        locale: nil,
        region_code: nil
      }
    }
  Freshworks::GRPCHelper::hash_to_grpc_request(Freshworks::Commons::V2::Organisation, get_organisation_response[:organisation])
end

GrpcMock.stub_request('/freshworks.user.v2.UserService/UpdateUser').to_return do |req, _call|
  update_user_response = {
    user: {
      create_time: (Time.now.to_f * 1000).floor,
      update_time: (Time.now.to_f * 1000).floor,
      id: req.user_identifier.id.value,
      organisation_id: org_id,
      first_name: req.user.first_name.value,
      middle_name: req.user.middle_name.value,
      last_name: req.user.last_name.value,
      email: req.user.email.value,
      phone: req.user.phone.value,
      mobile: req.user.mobile.value,
      job_title: req.user.job_title.value,
      company_name: nil,
      activate_time: nil,
      locale: req.user.locale.value,
      status: 'INACTIVE',
      accounts: [

      ],
      admin: false,
      employee: true,
      timezone: req.user.timezone.value
    }
  }
  Freshworks::GRPCHelper::hash_to_grpc_request(Freshworks::Commons::V2::User, update_user_response[:user])
end

GrpcMock.stub_request('/freshworks.user.v2.UserService/UpdateUserEmail').to_return do |_req, _call|
  Freshworks::GRPCHelper::hash_to_grpc_request(Google::Protobuf::Empty, {})
end

GrpcMock.stub_request('/freshworks.portal.v2.PortalService/CreatePortal').to_return do |req, _call|
  user_id = generate_user_id
  create_portal_response = {
    portal: {
      id: user_id,
      organisation_id: org_id,
      name: req.name.value,
      url: req.url.value,
      organisation_id: org_id,
      account_id: req.account_id.value
    }
  }
  Freshworks::GRPCHelper::hash_to_grpc_request(Freshworks::Commons::V2::Portal, create_portal_response[:portal])
end

GrpcMock.stub_request('/freshworks.userportalmapping.v2.UserPortalMappingService/CreateUserPortalMappingBatch').to_return do |req, _call|
  account_id = req.account_id&.value.to_s
  portal_id = req.portal_id&.value.to_s
  users = Array(req.users)
  results = users.map do |item|
    user_id = item.user_id&.value.to_s
    version = item.version&.value.to_i
    {
      id: "upm-#{user_id}",
      user_id: user_id,
      success: true,
      version: version
    }
  end
  response = {
    portal_id: portal_id,
    account_id: account_id,
    organisation_id: org_id,
    results: results,
    summary: {
      total: users.length,
      successful: users.length,
      failed: 0
    }
  }
  Freshworks::GRPCHelper::hash_to_grpc_request(
    Freshworks::Userportalmapping::V2::CreateUserPortalMappingBatchResponse,
    response
  )
end

GrpcMock.stub_request('/freshworks.userportalmapping.v2.UserPortalMappingService/UpdateUserPortalMappingBatch').to_return do |req, _call|
  account_id = req.account_id&.value.to_s
  portal_id = req.portal_id&.value.to_s
  to_add = Array(req.user_ids_to_add)
  to_remove = Array(req.user_ids_to_remove)
  add_results = to_add.map do |item|
    user_id = item.id&.value.to_s
    version = item.version&.value.to_i
    {
      user_id: user_id,
      success: true,
      id: "upm-#{user_id}",
      version: version
    }
  end
  remove_results = to_remove.map do |item|
    {
      user_id: item.id&.value.to_s,
      success: true
    }
  end
  response = {
    portal_id: portal_id,
    account_id: account_id,
    organisation_id: org_id,
    add_results: add_results,
    remove_results: remove_results,
    summary: {
      add_total: to_add.length,
      add_successful: add_results.length,
      add_failed: 0,
      remove_total: to_remove.length,
      remove_successful: remove_results.length,
      remove_failed: 0
    }
  }
  Freshworks::GRPCHelper::hash_to_grpc_request(
    Freshworks::Userportalmapping::V2::UpdateUserPortalMappingBatchResponse,
    response
  )
end

GrpcMock.stub_request('/freshworks.userportalmapping.v2.UserPortalMappingService/UpdateUserPortals').to_return do |req, _call|
  account_id = req.account_id&.value.to_s
  user_id = req.user_id&.value.to_s
  to_map = Array(req.portal_ids_to_map)
  to_unmap = Array(req.portal_ids_to_unmap)
  response = {
    organisation_id: org_id,
    user_id: user_id,
    account_id: account_id,
    portal_ids_mapped: to_map.map { |item| { id: item.id&.value.to_s, version: item.version&.value.to_i } },
    portal_ids_unmapped: to_unmap.map { |item| item.id&.value.to_s },
    errors: []
  }
  Freshworks::GRPCHelper::hash_to_grpc_request(
    Freshworks::Userportalmapping::V2::UpdateUserPortalsResponse,
    response
  )
end

def generate_user_id
  rand(10**17).to_s.rjust(10, '0')
end

# GrpcMock.stub_request('/freshworks.user.v2.UserService/GetUser').to_return do |_req, _call|
#   get_user_response = {
#   user: {create_time: (Time.now.to_f * 1000).floor, update_time: (Time.now.to_f * 1000).floor, id: user_id, organisation_id: org_id, first_name: Faker::Name.first_name, middle_name: nil,
#   last_name: nil, email: Faker::Internet.email, phone: nil, mobile: nil, job_title: nil,
#   company_name: nil, activate_time: nil, locale: nil, status: :INACTIVE,
#   accounts: [], admin: false, employee: true, timezone: nil}}
#   Freshworks::GRPCHelper::hash_to_grpc_request(Freshworks::User::V2::GetUserResponse, get_user_response)
# end

# GrpcMock.stub_request('/freshworks.user.v2.UserService/CreateOrganisationAccountUser').to_return do |req, _call|
#   create_org_account_user_response = { organisation: {create_time: (Time.now.to_f * 1000).floor, update_time: (Time.now.to_f * 1000).floor, id: org_id, name: req.organisation.name.value, title: req.organisation.title.value, description: req.organisation.description.value,
#   domain: nil, alternate_domain: nil,
#   address: nil, phone: nil, time_zone: nil, locale: nil, region_code: nil},
#   account: {id: account_id, organisation_id: org_id, product_id: FRESHID_V2_PRODUCT_ID,
#   name: req.account.name.value, domain: nil, description: nil,
#   url: nil, locale: nil, timezone: nil, status: :ACTIVATED, external_id: nil,
#   region_code: :UNSPECIFIED},
#   user: {create_time: (Time.now.to_f * 1000).floor, update_time: (Time.now.to_f * 1000).floor, id: user_id, organisation_id: org_id, first_name: req.user.first_name.value, middle_name: req.user.middle_name.value,
#   last_name: req.user.last_name.value, email: req.user.email.value, phone: req.user.phone.value, mobile: req.user.mobile.value, job_title: req.user.job_title.value,
#   company_name: nil, activate_time: nil, locale: req.user.locale.value, status: :INACTIVE,
#   accounts: [], admin: false, employee: true, timezone: req.user.timezone.value}}
#   Freshworks::GRPCHelper::hash_to_grpc_request(Freshworks:: User::V2::CreateOrganisationAccountUserResponse, create_org_account_user_response)
# end

# GrpcMock.stub_request('/freshworks.user.v2.UserService/IsUserAccountMappingExists').to_return do |_req, _call|
#   account_mapping_exists_response = { status: false }
#   Freshworks::GRPCHelper::hash_to_grpc_request(Freshworks:: User::V2::IsUserAccountMappingExistsResponse, account_mapping_exists_response)
# end
