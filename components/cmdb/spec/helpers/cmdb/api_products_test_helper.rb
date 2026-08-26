module Cmdb::ApiProductsTestHelper
    include Cmdb::CmdbTestHelper
    include Cmdb::ProductHelper

    def product_index_pattern(product_array)
        product_list = []
        product_array.each do |product|
            product_list << product_pattern(product)[:product]
        end
        {
            products: product_list
        }
    end

    def product_pattern(product)
        {
            product: {
                id: Integer,
                name: product.name,
                asset_type_id: product.ci_type_id,
                manufacturer: product.manufacturer,
                status: Itil::Product::STATUS_NAMES_BY_KEY[product.status],
                mode_of_procurement: Itil::Product::MODE_NAMES_BY_KEY[product.acq_mode],
                depreciation_type_id: product.depreciation_id,
                description: product.description_html,
                description_text: product.description,
                created_at: %r{^\d\d\d\d[- \/.](0[1-9]|1[012])[- \/.](0[1-9]|[12][0-9]|3[01])T\d\d:\d\d:\d\dZ$},
                updated_at: %r{^\d\d\d\d[- \/.](0[1-9]|1[012])[- \/.](0[1-9]|[12][0-9]|3[01])T\d\d:\d\d:\d\dZ$}
            }
        }
    end

    def product_search_pattern(product)
        {
            products: [
                {
                    id: product.id,
                    name: product.name
                }
            ]
        }
    end

end 
