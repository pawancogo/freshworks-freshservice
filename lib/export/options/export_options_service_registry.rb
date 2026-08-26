# frozen_string_literal: true
module Export
  module Options
    class ExportOptionsServiceRegistry
     @registry = {}

      class << self
        # Register a builder class for a given source
        def register(source, service_class)
          @registry[source] = service_class
        end

        def fetch_service(source)
          service_class = @registry[source]
          service_class = Export::Options::ExportOptionsService unless service_class
          service_class
        end
      end
    end
  end
end
