# frozen_string_literal: true
class Software::ApplicationInsightBlueprint < ApplicationBlueprint
  view :public_api_index do
    fields :application_id, :application_name
    field :application_category do |application|
      application[:application_category]
    end
    field :insight_type
    field :user_count
    field :potential_savings
    field :billing_cycle
  end

  view :private_api_index do
    include_view :public_api_index
    include_view :application_logos
  end

  view :private_api_show do
    fields :application_id, :type_id, :reviewed
  end

  view :application_logos do
    field :application_logo_url do |insight, args|
      args[:directory_ref_id_vs_logo_url][insight[:directory_ref_id]] if insight[:directory_ref_id]
    end
  end
end
