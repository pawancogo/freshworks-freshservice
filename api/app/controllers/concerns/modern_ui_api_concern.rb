# frozen_string_literal: true
module ModernUiApiConcern
  extend ActiveSupport::Concern

  included do
    skip_before_action :validate_filter_params, :load_object
  end

  def index
    @response_data = construct_api_meta
    render '/response'
  end

  def me
    @response_data = bootstrap_user
    render '/response'
  end

  def account
    @response_data = bootstrap_account
    render '/response'
  end

  # when switching from modern ui to legacy to modern ui via PJAX
  # there is a possibility of rendering modern ui components with stale data
  # so instead of relying on data-version change trigger via first API response
  # modern ui will hit this URL to check if data-version has changed during the transitions
  def version
    head :ok
  end

  private

  def construct_api_meta
    {
      csrf_token: form_authenticity_token
    }
  end
end
