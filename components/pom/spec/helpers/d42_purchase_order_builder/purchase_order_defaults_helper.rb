# frozen_string_literal: true

module PurchaseOrderTestHelper
  class D42PurchaseOrderBuilder
    module PurchaseOrderDefaultsHelper
      private

      def purchase_order_defaults
        basic_po_defaults.merge(financial_po_defaults).merge(address_po_defaults)
      end

      def basic_po_defaults
        {
          name: "Purchase Order - #{Faker::Company.name} - #{Date.current.strftime('%B %Y')}",
          po_number: "PO-#{rand(1000..9999)}",
          vendor_id: rand(50000..99999)
        }
      end

      def financial_po_defaults
        {
          currency_code: 'USD',
          conversion_rate: 1.0,
          vendor_details: Faker::Company.catch_phrase,
          discount_percentage: [0, 5, 10, 15, 20].sample,
          tax_percentage: [0.0, 5.0, 6.25, 7.5, 8.25, 10.0, 12.5].sample,
          shipping_cost: rand(10.0..100.0).round(2),
          expected_delivery_date: (Date.current + rand(1..30).days).strftime('%Y-%m-%d')
        }
      end

      def address_po_defaults
        {
          shipping_address: generate_shipping_address,
          billing_address: generate_billing_address,
          billing_same_as_shipping: [true, false].sample
        }
      end

      def build_purchase_order_hash(config, options)
        base_hash = core_po_hash(config, options).merge(extended_po_hash(config, options))

        # Add purchase_items if provided
        base_hash[:purchase_items] = convert_items_to_api_format(options[:purchase_items]) if options[:purchase_items]

        base_hash
      end

      def core_po_hash(config, options)
        {
          name: options[:name] || config[:name],
          po_number: options[:po_number] || config[:po_number],
          vendor_id: options[:vendor_id] || config[:vendor_id],
          currency_code: config[:currency_code],
          conversion_rate: config[:conversion_rate]
        }
      end

      def extended_po_hash(config, options)
        delivery_hash(config).merge(billing_hash(config))
      end

      def delivery_hash(config)
        {
          expected_delivery_date: config[:expected_delivery_date],
          shipping_address: config[:shipping_address],
          billing_address: config[:billing_address],
          billing_same_as_shipping: config[:billing_same_as_shipping]
        }
      end

      def billing_hash(config)
        {
          vendor_details: config[:vendor_details],
          discount_percentage: config[:discount_percentage],
          tax_percentage: config[:tax_percentage],
          shipping_cost: config[:shipping_cost]
        }
      end

      def convert_items_to_api_format(items)
        items.map do |item|
          api_item = {
            item_name: item[:name],
            item_type: item[:item_type_id],
            description: item[:description],
            cost: item[:cost],
            quantity: item[:ordered],
            tax_percentage: item[:tax]
          }

          # Only include item_id if it's not nil (for "other" type items, item_id should be omitted)
          api_item[:item_id] = item[:item_id] if item[:item_id].present?
          api_item
        end
      end
    end
  end
end
