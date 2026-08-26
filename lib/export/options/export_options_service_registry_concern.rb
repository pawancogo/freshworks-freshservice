# frozen_string_literal: true

module Export
  module Options
     module ExportOptionsServiceRegistryConcern
          extend ActiveSupport::Concern

          class_methods do
            def register_service
              raise NotImplementedError, "You must define `self.source_key` in the including class" unless respond_to?(:source_key)
              Export::Options::ExportOptionsServiceRegistry.register(source_key, self)
            end
          end
     end
  end
end
