# frozen_string_literal: true

module PurchaseOrderTestHelper
  class D42PurchaseOrderBuilder
    module ItemBuildersHelper
      def generate_hardware_model(options = {})
        hardware_model_names = [
          'Dell PowerEdge R740', 'HP ProLiant DL380', 'Cisco UCS C240',
          'VMware vSphere VM', 'AWS EC2 Instance', 'Azure Virtual Machine',
          'Docker Container', 'Kubernetes Pod', 'MacBook Pro', 'Windows Workstation'
        ]

        item_id = options[:hardware_model_id] || rand(50000..99999)
        defaults = build_item_defaults(item_id, hardware_model_names, 'ID')

        config = defaults.merge(options)
        hardware_model_hash = build_item_hash(config, Pom::PurchaseOrderItem::ITEM_TYPE[:hardware_model])

        # Add received and added_to_inventory if specified
        hardware_model_hash[:received] = options[:received] if options.key?(:received)
        hardware_model_hash[:added_to_inventory] = options[:added_to_inventory] if options.key?(:added_to_inventory)

        hardware_model_hash
      end

      def generate_part_model(options = {})
        part_model_names = [
          'Kingston DDR4', 'Corsair Vengeance', 'Samsung 970 EVO',
          'Western Digital Black', 'NVIDIA GeForce RTX', 'Intel Core i',
          'AMD Ryzen', 'ASUS Prime'
        ]

        item_id = options[:part_model_id] || rand(50000..99999)
        defaults = build_item_defaults(item_id, part_model_names, 'Part ID', 50.0, 1500.0, 1, 25)

        # Override with specific options for testing
        config = defaults.merge(options)

        # Handle quantity-specific overrides
        config[:quantity] = options[:ordered] if options[:ordered]

        part_model_hash = build_item_hash(config, Pom::PurchaseOrderItem::ITEM_TYPE[:part_model])

        # Add received and added_to_inventory if specified
        part_model_hash[:received] = options[:received] if options.key?(:received)
        part_model_hash[:added_to_inventory] = options[:added_to_inventory] if options.key?(:added_to_inventory)

        part_model_hash
      end

      def generate_software_component(options = {})
        software_component_names = [
          'Microsoft Office', 'Adobe Creative Cloud', 'AutoCAD', 'Windows',
          'VMware vSphere', 'Salesforce CRM', 'Tableau Desktop', 'JetBrains IntelliJ'
        ]

        item_id = options[:software_component_id] || rand(50000..99999)
        defaults = build_item_defaults(item_id, software_component_names, 'Software ID', 50.0, 2000.0, 1, 50)

        config = defaults.merge(options)
        build_item_hash(config, Pom::PurchaseOrderItem::ITEM_TYPE[:software_component])
      end

      def generate_other_item(options = {})
        item_id = options[:other_id] || rand(50000..99999)
        defaults = build_item_defaults(item_id, other_item_names, 'Service ID', 500.0, 5000.0, 1, 10)
        config = defaults.merge(options)
        other_hash = build_item_hash(config, Pom::PurchaseOrderItem::ITEM_TYPE[:other])
        other_hash[:item_id] = nil
        other_hash
      end

      private

      def other_item_names
        [
          'Consulting Services', 'Installation Support', 'Training Program',
          'Maintenance Contract', 'Extended Warranty', 'Data Migration',
          'Security Assessment', 'Custom Development'
        ]
      end

      def build_item_defaults(item_id, names, id_type, min_cost = 800.0, max_cost = 4500.0, min_qty = 1, max_qty = 15)
        {
          item_id: item_id,
          item_name: "#{names.sample}_#{item_id}",
          description: "#{Faker::Lorem.sentence(word_count: 8)} - #{id_type}: #{item_id}",
          cost: rand(min_cost..max_cost).round(2),
          quantity: rand(min_qty..max_qty),
          tax: [0.0, 5.0, 6.25, 7.5, 8.25, 10.0, 12.5].sample
        }
      end

      def build_item_hash(config, item_type)
        {
          name: config[:item_name],
          item_type_id: item_type,
          item_id: config[:item_id],
          description: config[:description],
          cost: config[:cost],
          ordered: config[:quantity],
          tax: config[:tax],
          account: @account
        }
      end
    end
  end
end
