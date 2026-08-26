# frozen_string_literal: true

module ServiceBot
  module FreddyCallbackHandlers
    module Portal
      module ServiceItemsParamsHelpers
        include Catalog::ItemHelper

        def create_service_items(visibility: :published, size: 2, group_visibility: nil)
          item_ids = (1..size).each_with_object([]) do |_index, output|
            output << Account.current.catalog_items.create(
              category_id: create_service_category.id,
              visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[visibility],
              name: "adobe indesign",
              agent_group_visibility: group_visibility
            )
          end.map(&:id)

          Account.current.catalog_items.where(id: item_ids)
        end

        def service_item_intent_params(payload: nil, visibility: :anyone, items: nil, items_size: 3, group_visibility: nil)
          payload || items_intent_meta(items || create_service_items(visibility: visibility, group_visibility: group_visibility, size: items_size))
        end

        def items_intent_meta(items)
          items.each_with_object([]) do |item, output|
            output << {
              "id_at_source": item.id
            }
          end
        end

        def payload(options: {})
          {
            "query_text": "adobe indesign",
            "query_text_locale": "en",
            "intent_preferences": {
              "solution_articles_enabled": true,
              "service_items_enabled": true,
              "service_items_size": 10
            },
            "user_id": 1,
            "channel_product": "support_portal",
            "channel_params": {
              "appUser": {
                "role": 2,
                "externalUserId": "6456360425812339590",
                "profile": {
                  "profileUniqueId": "ss@freshservice.com"
                }
              }
            },
            "channel_context": {
              "intent_preferences": {
                "solution_articles_enabled": true,
                "service_items_enabled": true
              },
              "channel_type": "support_portal"
            },
            "responses": [
              {
                "intent_type": options[:intent_type],
                "intent_meta": options[:intent_meta],
                "keyword_query": "adobe indesign",
                "nlu_intent": "keyword"
              }
            ]
          }
        end

        def create_service_items_with_complex_fields(size: 2)
          item_ids = (1..size).each_with_object([]) do |_index, output|
            output << create_complex_service_item_fields
          end.map(&:id)
          Account.current.catalog_items.where(id: item_ids)
        end

        def create_complex_service_item_fields
          target_catalog_item = Account.current.catalog_items.create(category_id: create_service_category.id,
                                                    visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published],
                                                    name: "adobe indesign",
                                                    agent_group_visibility: nil)
          target_catalog_item.fields = [get_field({type: :custom_date_time, label: 'sr_date_field1', required: false, visible_in_portal: true, date_only: true}),
                                        get_field({type: :custom_date_time, label: 'sr_date_field2', required: false, visible_in_portal: true})]
          target_catalog_item.save!
          target_catalog_item.save(validate: false)
          target_catalog_item
        end
      end
    end
  end
end
