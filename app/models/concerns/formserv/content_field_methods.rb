# frozen_string_literal: true

module Formserv
  module ContentFieldMethods
  extend ActiveSupport::Concern

  included do
    extend Inherits::Field
  end

  def trim_label
    if content_field?
      field_options['content_name'] = field_options['content_name'][0..254]
    else
      self.label = label[0..254]
    end
  end

  def content_field?
    type == self.class::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_static_rich_text]
  end

  def trim_content_details
    desc = Nokogiri::HTML(CGI.unescapeHTML(label)).text
    errors.add(:content_desc_limit, field_options['content_name']) if desc.length > 2000
  end
  end
end
