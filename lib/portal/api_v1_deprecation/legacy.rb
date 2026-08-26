# frozen_string_literal: true
class Portal::ApiV1Deprecation::Legacy
  def initialize(params: )
    @params = params
  end

  def deprecated?
    not_preview_action? && (Account.current.api_v1_restricted? || !@params[:proceed_with_api_v1]) && (page_has_v1? || template_has_v1?)
  rescue StandardError => error
    Rails.logger.info( "Error when checking API v1 deprecation : #{error.message}")
    false
  end

  private

  def contains_v1?(content_to_check)
    (content_to_check || '').split("\n").any? { |line| Portal::API_V1_DEPRECATION_REGEX.match?(line) }
  end

  def page_has_v1?
    @params[:portal_page] && contains_v1?(@params[:portal_page][:content])
  end

  def template_has_v1?
    @params[:portal_template] && [:header, :footer, :layout, :head].any? { |section| contains_v1?(@params[:portal_template][section]) }
  end

  def not_preview_action?
    Account.current.api_v1_deprecated_pc_feature? && !@params[:preview_button]
  end
end
