# frozen_string_literal: true
module Asset
  class ProductHandler
    def initialize
      @current_account = Account.current
    end

    def create(name, manufacturer, ci_type)
      product_name = product_name_from_mac_model_mapping(name) || name
      ci_type.products.create(name: product_name, manufacturer: manufacturer )
    end

    def find_product(name)
      mac_model_name = product_name_from_mac_model_mapping(name)
      if mac_model_name.present?
        find_or_update_mac_product(name, mac_model_name)
      else
        find_by_name(name)
      end
    end

    def find_or_update_mac_product(key, value)
      product = find_by_name(value)
      return product if product.present?
      product = find_by_name(key) # {'Mac14,7' => 'Apple MacBook Pro (13-inch, 2022)'} => check if product exists with key 'Mac14,7' and update its name to 'Apple MacBook Pro (13-inch, 2022)'
      update_name(product, value) if product.present?
      product
    end

    def find_by_name(name)
      @current_account.itil_products.find_by(name: name)
    end

    def update_name(product, name)
      product.name = name
      product.save
      product
    end

    def product_name_from_mac_model_mapping(name)
      Cmdb::Discovery::Configuration.get_mac_model_from_cache(name)
    end
  end
end
