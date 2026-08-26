# frozen_string_literal: true

# MSP Service Catalog Seeder
#
# This seeder creates out-of-the-box service catalog items for MSP accounts
# with a 3-level category hierarchy structure.
# All items are set to "Applicable to: MSP Client" and visible to "All Agents and All Contacts"
#
# Structure:
#   📁 Top-level categories (Application Access, Software Installation, Hardware Provisioning, Data Services)
#   📁 Sub-categories (Collaboration Tools, Business Applications, Devices, Peripherals)
#   🟢 Service Items (Slack, Zoom, etc.)
#
# Usage:
#   - Automatically runs during MSP account signup (via msp_fixtures.yml)
#   - Runs during ERM migration when service_catalog feature is enabled on existing MSP accounts
#   - Manual execution: Seeds::Account::Msp::ServiceCatalog.call (in Rails console)

module Seeds
  module Account
    module Msp
      class ServiceCatalog < Seeds::BaseFixture
        def seed
          return unless current_account.features_included?(:service_catalog)

          set_current_user
          seed_categories
          seed_items
          seed_additional_items
          SidekiqWorker.enqueue(::CatalogItemFormserv, { to_db: true })
        rescue => e
          Rails.logger.error "MSP Service Catalog Fixtures failed: #{e.message}"
          Rails.logger.error "Backtrace:\n#{e.backtrace.join("\n")}"
        end

        private

        def set_current_user
          current_account.account_managers.first&.make_current
        end

        def seed_categories
          # Create categories in order: top-level first, then sub-categories
          catalog_categories.each do |category_data|
            category = create_category(category_data)
            Rails.logger.info "Created category: #{category.name} (ID: #{category.id})" if category
          end
        end

        def seed_items
          service_items.each do |item_data|
            category = current_account.catalog_categories.find_by(name: item_data[:category])
            next unless category

            item = create_service_item(item_data.merge(category_id: category.id))
            set_msp_client_applicability(item) if item
          end
        end

        def create_category(data)
          Catalog::Category.seed(:account_id, :name) do |category|
            category.account_id = current_account.id
            category.name = data[:name]
            category.description = data[:description] || ""
            category.visibility = ::Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published]
            category.workspace_id = ::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
            category.ref_id = data[:ref_id] if data[:ref_id]

            # Handle hierarchy support
            if data[:parent_name]
              parent_category = current_account.catalog_categories.find_by(name: data[:parent_name])
              category.parent = parent_category
              category.ancestry_depth = data[:ancestry_depth] || 1
            end
          end
        end

        def create_service_item(data)
          Catalog::Item.seed(:account_id, :name, :category_id) do |item|
            item.account_id = current_account.id
            item.name = data[:name]
            item.short_description = data[:short_description]
            item.description = data[:description]
            item.category_id = data[:category_id]
            item.visibility = ::Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published]
            item.workspace_id = ::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
            item.icon_name = data[:icon_name]
            item.cost = data[:cost]
            item.cost_visibility = data[:cost_visibility] || false
            item.delivery_time = data[:delivery_time]
            item.delivery_time_visibility = data[:delivery_time_visibility] || false
            item.quantity_visibility = data[:quantity_visibility] || false
            item.package = data[:package] || false
          end
        end

        def seed_additional_items
          additional_items.each do |parent, additionals|
            ids_by_name = current_account.catalog_items.where(name: additionals.keys.push(parent)).pluck(:name, :id).to_h
            parent_id = ids_by_name[parent.to_s]
            position = 1
            additionals.each do |name, mandatory|
              child_id = ids_by_name[name.to_s]
              next unless child_id
              Catalog::AdditionalItem.seed(:account_id, :item_id, :additional_item_id, true) do |category|
                category.account_id = current_account.id
                category.item_id = parent_id
                category.additional_item_id = child_id
                category.mandatory = mandatory
                category.position = position
              end
              position += 1
            end
          end
        end

        def set_msp_client_applicability(item)
          # Set applicability to MSP Client using the proper model method
          item.applicable_to_workspace_ids = [::Client::MSP_CLIENT_DISPLAY_ID]
          item.save!
        end

        def catalog_categories
          Catalog::DefaultData.multi_level_catalog_categories
        end

        def service_items
          Catalog::DefaultData.multi_level_catalog_items
        end

        def additional_items
          Catalog::DefaultData.multi_level_additional_items_list
        end
      end
    end
  end
end
