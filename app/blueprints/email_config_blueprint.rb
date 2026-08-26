# frozen_string_literal: true

class EmailConfigBlueprint < ApplicationBlueprint
  view :skeleton do
    fields :name, :to_email, :reply_email, :active, :primary_role, :group_id, :department_id
  end

  view :central_skeleton do
    field :category
    field :is_custom_mailbox do |email_config|
      !!email_config.custom_mailbox
    end
    field :workspace_id
  end

  # Todo: remove central_heavy_fields from central_skeleton view once central_heavy_fields went to live
  view :central_heavy_fields do
    field :is_custom_mailbox do |email_config|
      !!email_config.custom_mailbox
    end
  end

  # Used for ember ticket view and in status page
  view :private_api_index do
    include_view :public_api
    excludes :is_custom_mailbox

    field :workspace_id
  end

  view :channel_api_index do
    include_view :private_api_index

    field :custom_mailbox do |email_config|
      !!email_config.custom_mailbox
    end
  end

  view :compact do
    fields :id, :reply_email, :primary_role

    field :custom_mailbox do |email_config|
      !!email_config.custom_mailbox
    end
  end
end
