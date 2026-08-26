# frozen_string_literal: true

module Cache
  module Memcache
    module InstanceModulesConfiguration
      class << self
        # Constants for cache keys to improve readability and maintainability
        CACHE_KEYS = {
          instance_admin_home_order: :instance_admin_home_order,
          instance_configurations: :instance_configurations,
          global_configurations: :global_configurations,
          local_configurations: :local_configurations,
          global_module_order: :global_module_order,
          local_module_order: :local_module_order,
          formserv_configurations: :formserv_configurations,
          only_referred_configurations: :only_referred_configurations
        }.freeze

        def global_configurations_from_cache
          fetch_from_cache(CACHE_KEYS[:global_configurations]) { filtered_configurations(:global) }
        end

        def local_configurations_from_cache
          fetch_from_cache(CACHE_KEYS[:local_configurations]) { filtered_configurations(:local) }
        end

        def formserv_configurations_from_cache
          fetch_from_cache(CACHE_KEYS[:formserv_configurations]) { filtered_configurations(:formserv) }
        end

        def only_referred_configurations_from_cache
          fetch_from_cache(CACHE_KEYS[:only_referred_configurations]) { filtered_configurations(:copy_only_referred).keys }
        end

        def global_module_order_from_cache
          fetch_from_cache(CACHE_KEYS[:global_module_order]) { global_configurations_from_cache.keys }
        end

        def local_module_order_from_cache
          fetch_from_cache(CACHE_KEYS[:local_module_order]) { local_configurations_from_cache.keys }
        end

        def instance_configurations_from_cache
          fetch_from_cache(CACHE_KEYS[:instance_configurations]) { compute_all_modules_hierarchy }
        end

        def instance_admin_home_order_from_cache
          fetch_from_cache(CACHE_KEYS[:instance_admin_home_order]) { compute_admin_home_order }
        end

        def clear_all_caches
          CACHE_KEYS.values.each { |key| clear_cache(key) }
        end

        def fetch_from_cache(key)
          MemcacheKeys.fetch(key) { yield }
        end

        def clear_cache(key)
          MemcacheKeys.delete_from_cache(key)
        end

        def filtered_configurations(type)
          instance_configurations_from_cache.select do |_module_name, options|
            options[type] && options[:parent].blank?
          end
        end

        def compute_service_modules_map
          InstanceServiceModuleMapping.includes(:instance_service).all.group_by(&:prev_module_config).transform_values do |instance_modules|
            instance_modules.each_with_object({}) do |mod, config_map|
              config_map[mod.module_config_name] = mod.module_config_data.merge(remote: mod.instance_service.is_remote)
            end
          end
        end

        def compute_all_modules_hierarchy
          instance_modules_map = compute_service_modules_map
          configuration_name_map = instance_modules_map.values.reduce({}, :merge)
          all_modules = {}
          stack = Array(instance_modules_map[nil]&.keys)

          while (current_module = stack.pop)
            next unless configuration_name_map[current_module]

            all_modules[current_module] = configuration_name_map[current_module].symbolize_keys
            next_modules = Array(instance_modules_map[current_module]&.keys)
            next_modules.compact!
            stack.concat(next_modules)
          end

          remove_inactive_modules(all_modules)
        end

        def compute_admin_home_order
          modules_data = InstanceServiceModuleMapping.includes(:instance_service)
                           .where("module_config_data->'$.admin_home_exclude' = false OR module_config_data->'$.admin_home_exclude' IS NULL")
                           .pluck(:prev_ui_module_config, :module_config_name)

          modules_map = modules_data.each_with_object(Hash.new { |h, k| h[k] = [] }) do |(prev, mod), map|
            map[prev] << mod
          end
          stack = Array(modules_map.delete(nil)) # Ensure stack is an array, handles nil case
          ordered_modules = []
          while stack.present?
            current_module = stack.pop
            ordered_modules << current_module
            next unless modules_map[current_module]
            next_modules = Array(modules_map[current_module])
            next_modules.compact!
            stack.concat(next_modules)
          end

          remove_inactive_modules(ordered_modules)
        end

        def remove_inactive_modules(modules_collection)
          inactive = InstanceServiceModuleMapping.inactive_modules.pluck(:module_config_name).to_set

          if modules_collection.is_a?(Hash)
            modules_collection.reject { |key, _| inactive.include?(key) }
          else
            modules_collection.reject { |mod| inactive.include?(mod) }
          end
        end
      end
    end
  end
end
