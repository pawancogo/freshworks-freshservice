# frozen_string_literal: true
# Adding sidekiq_layer? condition to allow the Strong params patch to work in sidekiq layer as well.
# Currently this patch is only used in API layer where the public API is exposed and array fields are processed as expected.
# But the Bulk APIs which are processed in sidekiq layer are getting Unpermitted parameters error.
# So, adding sidekiq_layer? condition to allow the Strong params patch to work in sidekiq layer as well.
  module ActionController
    Parameters.class_eval do
      private

      def permitted_scalar?(value)
        allowed_scalars.any? { |type| value.is_a?(type) }
      end

      def allowed_scalars
        # Adding array/hash also in permitted scalar to allow the key with complex values to be passed through strong params.
        # for ex: user_id:[] used to fail at strong params as [] is not a permitted scalar value.
        # Now user_id:[] will pass through strong params and corresponding data_type validation will occur in controller.
        (Parameters::PERMITTED_SCALAR_TYPES | [Array, Hash])
      end
    end
  end


# Fallback to dalli.yml if dalli_api.yml doesn't exist.
# This change facilitates having a new memcache cluster for API controllers and views.
# file = File.join(Rails.root, 'config', 'dalli_api.yml')
# file_exists = File.exist?(file)
# file = File.join(Rails.root, 'config', 'dalli.yml') unless file_exists

# METAL_CACHE_CONFIG = YAML.load_file(file)[Rails.env].symbolize_keys!
# METAL_MEMCACHE_SERVER = METAL_CACHE_CONFIG.delete(:servers)

# Creating Custom API Handler with ".api" extension
module ActionView
  module Template::Handlers
    class RubyTemplate
      cattr_accessor :default_format
      #rails5_handling
      self.default_format = Mime[:json]
      def self.call(_template, source)
        source
      end
    end
  end
end

# Registering the Custom API Handler to the as one of the supported views.
ActionView::Template.register_template_handler(:api, ActionView::Template::Handlers::RubyTemplate)
