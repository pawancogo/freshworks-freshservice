# frozen_string_literal: true
require 'psych'

if defined?(Rails) && (Rails.env.development? || Rails.env.test?)
  # rubocop:disable Cop/CopDisableFinder, Zeitwerk/Naming
  module YamlEnvVariablePatch
    def unsafe_load_file(filename, **kwargs)
      content = File.read(filename)
      # content.gsub!(/\$\{([A-Z0-9_]+)(?::([^\}]+))?\}/) do
      #   var_name = $1
      #   default = $2
      #   env_value = ENV[var_name]
      #   puts "DEBUG: var_name=#{var_name.inspect}, default=#{default.inspect}, env_value=#{env_value.inspect}"
      #   env_value || default || ""
      # end
      content.gsub!(/\$\{([A-Z0-9_]+)(?::([^\}]+))?\}/) { ENV[$1] || $2 || '' }
      unsafe_load(content, filename: filename, **kwargs)
    end
    alias load_file unsafe_load_file
  end
  # rubocop:enable Cop/CopDisableFinder, Zeitwerk/Naming

  Psych.singleton_class.prepend(YamlEnvVariablePatch)
end
