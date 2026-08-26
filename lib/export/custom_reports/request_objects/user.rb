# frozen_string_literal: true

class Export::CustomReports::RequestObjects::User < Blueprinter::Base
  field :existingParentUserId do |user|
    user.id
  end

  field :newParentUserId do |user|
    user.id
  end

  field :firstName do |user|
    user.deleted ? 'deleted' : user.first_name
  end

  field :lastName do |user|
    user.deleted ? 'deleted' : user.last_name
  end

  field :email do |user|
    user.deleted ? "deleted#{user.id}" : user.email
  end

  field :language do |user|
    user.language
  end

  field :timeZone do |user|
    Export::CustomReports::Helpers::CommonHelperMethods.analytics_time_zone(user)
  end
end
