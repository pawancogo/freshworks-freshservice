# frozen_string_literal: true
module ApplicationLayoutConcern
  extend ActiveSupport::Concern

  CACHE_BUSTER_HEADERS = {
    "Cache-Control" => "no-cache, no-store, max-age=0, must-revalidate",
    "Pragma" => "no-cache",
    "Expires" => "Fri, 01 Jan 1990 00:00:00 GMT"
  }.deep_freeze

  IFRAME_HEADER = "X-Frame-Options"

  PJAX_HEADER = "X-PJAX"
  MAINCONTENT_LAYOUT = "maincontent"
  APPLICATION_LAYOUT = "application"
  EMBER_CONTENT_LAYOUT = "embercontent"
  REACT_CONTENT_LAYOUT = "reactcontent"
  VUE_CONTENT_LAYOUT = "vuecontent"
  SIGNUP_GOOGLE_LAYOUT = "signup_google"
  SUPPORT_LAYOUT = "support"
  SUPPORT_V2_LAYOUT = "support_v2"
  PRINT_LAYOUT = "print"
  WIDGET_LAYOUT = "widgets/feedback_widgets"
  EMBER_FULL_PAGE_LAYOUT = 'ember_full_page'
  REACT_FULL_PAGE_LAYOUT = 'react_full_page'
  VUE_FULL_PAGE_LAYOUT = 'vue_full_page'

  private

  def choose_layout
    pjax_request? ? MAINCONTENT_LAYOUT : APPLICATION_LAYOUT
  end

  def pjax_request?
    request.headers[PJAX_HEADER]
  end
end