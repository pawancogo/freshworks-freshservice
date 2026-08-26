module Cmdb::ApiVendorsTestHelper
    include Cmdb::CmdbTestHelper
    include Cmdb::VendorHelper
    
    def vendor_index_pattern(vendor_array)
        vendor_list = []
        vendor_array.each do |vendor|
            vendor_list << vendor_pattern(vendor)[:vendor]
        end
        {
            vendors: vendor_list
        }
    end

    def vendor_pattern(vendor)
        {
            vendor: {
                id: Integer,
                name: vendor.name,
                description: vendor.description,
        primary_contact_id: nil,
        contact_name: vendor.contact_name,
        email: vendor.email,
        phone: vendor.phone,
        mobile: vendor.mobile,
        custom_fields: vendor.custom_fields,
                address: address_pattern(vendor.address),
                created_at: %r{^\d\d\d\d[- \/.](0[1-9]|1[012])[- \/.](0[1-9]|[12][0-9]|3[01])T\d\d:\d\d:\d\dZ$},
                updated_at: %r{^\d\d\d\d[- \/.](0[1-9]|1[012])[- \/.](0[1-9]|[12][0-9]|3[01])T\d\d:\d\d:\d\dZ$}
            }
        }
    end

    def address_pattern(address)
        {
            line1: address.try(:address1),
            city: address.try(:city),
            state: address.try(:state),
            country: address.try(:country),
            zipcode: address.try(:zip),
        }
    end

    def vendor_search_pattern(vendor)
        {
            vendors: [
                {
                id: vendor.id,
                name: vendor.name
                }
            ]
        }
    end

end
