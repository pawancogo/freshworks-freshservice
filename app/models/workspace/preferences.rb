# frozen_string_literal: true

class Workspace
  module Preferences
    extend ActiveSupport::Concern

  ::Workspace::Constants::PREFERENCES.each do |email_flag_name|
    define_method "#{email_flag_name}_enabled?" do
      preferences.dig(email_flag_name.to_sym) || false
    end
  end

  alias_method :remove_quoted_text?, :remove_quoted_text_enabled?

  def update_preferences(flag_name, action)
    return if !::Workspace::Constants::PREFERENCES.include?(flag_name)
    action = !safe_send("#{flag_name}_enabled?") if action == :toggle
    data = {flag_name => action}
    update(preferences: (preferences || {}).merge(data))
  end

  def bcc_email
    preferences.dig(:bcc_email)
  end
  end
end
