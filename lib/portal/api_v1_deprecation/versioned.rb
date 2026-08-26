# frozen_string_literal: true
class Portal::ApiV1Deprecation::Versioned
  def initialize(params: )
    @content = params[:content]
  end

  def deprecated?
    Account.current.api_v1_deprecated_pc_feature? && (page_has_v1? || template_has_v1?)
  rescue StandardError => error
    Rails.logger.info( "Error when checking API v1 deprecation : #{error.message}")
    false
  end

  private

  def contains_v1?(content_to_check)
    (content_to_check || '').split("\n").any? { |line| Portal::API_V1_DEPRECATION_REGEX.match?(line) }
  end

  def page_has_v1?
    @content[:pages].values.any? { |page| contains_v1?(page) }
  end

  def template_has_v1?
    [:header, :footer, :layout, :head].any? { |section| contains_v1?(@content[:template][section]) }
  end
end
