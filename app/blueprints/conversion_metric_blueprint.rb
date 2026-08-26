class ConversionMetricBlueprint < ApplicationBlueprint

  view :associated_skeleton do
    fields :city_name, :region_name, :country, :zip_code, :first_referrer, :landing_url, :ga_client_id
    field(:spam_score) { |metric| metric.get_spam_score }
  end

end