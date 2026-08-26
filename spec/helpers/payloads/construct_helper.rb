# frozen_string_literal: true

module Payloads
  module ConstructHelper
    def construct_payload(file_location)
      template_path = Rails.root.join(file_location)
      template = File.read(template_path)
      renderer = ERB.new(template)
      JSON.parse(renderer.result)
    end
  end
end
