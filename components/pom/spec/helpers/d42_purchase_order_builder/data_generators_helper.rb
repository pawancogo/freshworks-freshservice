# frozen_string_literal: true

module PurchaseOrderTestHelper
  class D42PurchaseOrderBuilder
    module DataGeneratorsHelper
      def generate_device(options = {})
        {
          device_id: options[:device_id] || next_sequence_device_id,
          name: "#{Faker::Company.name}-#{Faker::Alphanumeric.alpha(number: 4).upcase}",
          serial_no: "SN#{rand(1000000..9999999)}",
          asset_no: "AST#{rand(100..999).to_s.rjust(3, '0')}",
          type_id: rand(1..9),
          type: %w[physical virtual].sample,
          uuid: SecureRandom.uuid
        }.merge(options)
      end

      def generate_part(options = {})
        sample = part_samples.sample
        timestamp = rand(1.year.ago..Time.current)

        part_defaults(sample, timestamp, options[:part_id]).merge(options)
      end

      def generate_shipping_address
        "#{Faker::Address.street_address}, #{Faker::Address.city}, #{Faker::Address.state_abbr} #{Faker::Address.zip}"
      end

      def generate_billing_address
        "#{Faker::Address.street_address}, #{Faker::Address.city}, #{Faker::Address.state_abbr} #{Faker::Address.zip}"
      end

      private

      # Avoid rand(1000..9999) collisions on purchase_order_associations
      # (unique index on account_id, module_id, item_id, po_id) when a PO
      # has multiple generated devices/parts in one example.
      def next_sequence_device_id
        @__po_builder_device_seq = (@__po_builder_device_seq || 0) + 1
        2_000_000 + @__po_builder_device_seq
      end

      def next_sequence_part_id
        @__po_builder_part_seq = (@__po_builder_part_seq || 0) + 1
        2_000_000 + @__po_builder_part_seq
      end

      def part_samples
        [
          { category: 'Memory', prefix: 'RAM' },
          { category: 'Storage', prefix: 'STG' },
          { category: 'Graphics', prefix: 'GFX' },
          { category: 'Processor', prefix: 'CPU' },
          { category: 'Network', prefix: 'NET' }
        ]
      end

      def part_defaults(sample, timestamp, part_id = nil)
        {
          part_id: part_id || next_sequence_part_id,
          serial_no: "#{sample[:prefix]}#{rand(100000..999999)}",
          asset_no: "#{sample[:prefix]}#{rand(100..999).to_s.rjust(3, '0')}",
          first_added: timestamp.strftime('%Y-%m-%dT%H:%M:%SZ'),
          count: rand(1..50)
        }
      end
    end
  end
end
