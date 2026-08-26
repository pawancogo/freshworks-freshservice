# frozen_string_literal: true
module Itil
  module Services
    module Unhtml
  include Utils::Sanitizer
  include Helpdesk::Services::ProcessSave

  def save_itil_module
    process_save do
      build_and_sanitize_module
      self.save
    end
  end

  def save_itil_module!
    process_save do
      build_and_sanitize_module
      self.save!
    end
  end

  def build_and_sanitize_module
    self.send("build_#{module_type}_body") unless itil_module_body
    sanitize_body_and_unhtml_it(itil_module_body,"description") if itil_module_body
  end

  def update_itil_module_attributes(attributes)
    return false if attributes.blank?
    attributes = sanitize_body_hash(attributes,"#{module_type}_body_attributes".to_sym,"description")
    self.update(attributes)
  end

  def itil_module_body
    @module_body ||= self.send("#{module_type}_body")
  end

  #used for change API v2
  def assign_description_html(change_body_attributes) # dummy method (pass by value)
    if change_body_attributes["description"] && change_body_attributes["description_html"].blank?
      formatted_text = body_html_with_formatting(CGI.escapeHTML(change_body_attributes["description"]))
      change_body_attributes["description_html"] = body_html_with_tags_renamed(formatted_text)
    end
  end
    end
  end
end
