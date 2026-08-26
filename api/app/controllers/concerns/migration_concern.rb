# frozen_string_literal: true

module MigrationConcern
  extend ActiveSupport::Concern
  include Helpdesk::ToggleEmailNotification

  included do
    around_action :handle_thread_notification_state
  end

  private

  def handle_thread_notification_state
    disable_notification
    Thread.current["zenimport_#{current_account.id}"] = true
    yield
  ensure
    enable_notification
    Thread.current["zenimport_#{current_account.id}"] = false
  end
end
