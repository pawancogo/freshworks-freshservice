# frozen_string_literal: true
module Liquid
  class TemplateWrapper < Template
    # Overridden <b>parse</b> method to create and refer to 'TemplateWrapper' object's render method
    def self.parse(source)
      template = TemplateWrapper.new
      template.parse(source)
      template
    end

    # This is a wrapper method of Liquid::Template overridden for special implementation
    # Whenever 'service_desk_name' placeholder is encountered in args hash, add the key 'helpdesk' as well
    # Once the placeholder <b>helpdesk</b> is completely migrated, this special implementation can be removed.
    def render(*args)
      arg = args.first
      if arg.is_a?(Hash)
        # Resolve service desk name using entity and recipient based on the account mode.
        arg['service_desk_name'] = WorkspaceStrategies::Helpers::PlaceholderMethods.fetch('service_desk_name', **arg.delete('service_desk_name_source')) if arg.key?('service_desk_name_source')
        arg.merge!('helpdesk_name' => arg['service_desk_name']) if arg.key?('service_desk_name')
        arg.merge!('helpdesk_url' => arg['service_desk_url']) if arg.key?('service_desk_url')
      end
      super(*args)
    end
  end
end
