# frozen_string_literal: true

class Admin::HelpdeskRebrandingController < Admin::AdminController
  def index
    render template: '/admin/helpdesk_rebranding/index'
  end
end
