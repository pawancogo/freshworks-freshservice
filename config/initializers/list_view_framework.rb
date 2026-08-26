# frozen_string_literal: true

# ListView Framework Initializer
# Auto-discovers all entity configs and registers them

Rails.application.config.after_initialize do
  # Auto-discover all ListView entity configurations
  # This scans lib/list_view/configs/{module}/*_config.rb and registers them
  ListView::Framework::EntityRegistry.auto_discover!

  Rails.logger.info "[ListView::Framework] Auto-discovery complete. Registered entities: #{ListView::Framework::EntityRegistry.supported_entities.join(', ')}"
end
