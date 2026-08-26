# frozen_string_literal: true
Rails.application.reloader.to_prepare do
UserCreateService = ServiceObjects::User::UserCreate
UserUpdateService = ServiceObjects::User::UserUpdate
RoleAssignmentService = ServiceObjects::RoleAssignment
UserBulkUpdateService = ServiceObjects::User::UserBulkUpdate
RoleCreateService = ServiceObjects::Role::Create
RoleUpdateService = ServiceObjects::Role::Update
RoleDeleteService = ServiceObjects::Role::Delete
end
