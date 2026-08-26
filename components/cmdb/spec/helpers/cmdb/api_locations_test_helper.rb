module Cmdb::ApiLocationsTestHelper
  include Cmdb::CmdbTestHelper

  def location_index_pattern(location_array, private_api = false, add_primary = false, msp_enabled = false)
    location_list = build_location_list(location_array, add_primary, msp_enabled)
    return { locations: location_list } unless private_api

    add_meta_data(location_list)
  end

  private

  def build_location_list(location_array, add_primary, msp_enabled)
    location_array.map do |location|
      build_location_entry(location, add_primary, msp_enabled)
    end
  end

  def build_location_entry(location, add_primary, msp_enabled)
    location_pattern = location_pattern(location, msp_enabled)
    location_pattern[:location][:primary] = primary_flag(location) if add_primary
    location_pattern[:location][:ancestry] = ancestry_data(location) if Current.private_api?
    location_pattern[:location]
  end

  def primary_flag(location)
    location.workspace&.workspace_strategy&.location_id == location.id
  end

  def ancestry_data(location)
    location.ancestry.present? ? location.ancestors.pluck(:name) : nil
  end

  def add_meta_data(location_list)
    {
      locations: location_list,
      meta: {
        total_items: be_an(Integer).and(be >= 0),
        total_pages: be_an(Integer).and(be >= 1),
        current_page: be_an(Integer).and(be >= 1)
      }
    }
  end

  def location_pattern(location, msp_enabled = false)
    location_hash = {
      id: Integer,
      name: location.name,
      contact_name: location.contact_name,
      email: location.email,
      phone: location.phone,
      address: address_pattern(location.address),
      created_at: %r{^\d\d\d\d[- \/.](0[1-9]|1[012])[- \/.](0[1-9]|[12][0-9]|3[01])T\d\d:\d\d:\d\d|Z$},
      updated_at: %r{^\d\d\d\d[- \/.](0[1-9]|1[012])[- \/.](0[1-9]|[12][0-9]|3[01])T\d\d:\d\d:\d\d|Z$},
      workspace_id: location.workspace_id
    }
    # Add MSP-specific keys only when account mode is MSP
    unless msp_enabled
      location_hash[:parent_location_id] = location.parent_id
      location_hash[:primary_contact_id] = nil
    end
    {
      location: location_hash
    }
  end

    def location_meta_pattern(location)
        {
            location: {
                id: location.id,
                name: location.name,
                location_path: location.get_path
            }
        }
    end

    def address_pattern(address)
        {
            line1: address.try(:address1),
            line2: address.try(:address2),
            city: address.try(:city),
            state: address.try(:state),
            country: address.try(:country),
            zipcode: address.try(:zip),
        }
    end

    def location_search_pattern(location)
        {
            locations: [
                {
                    id: location.id,
                    name: location.name
                }
            ]
        }
    end

  def factory_bot_locations_instance(name = 'Continent', ancestry = nil, ancestry_depth = 0)
  location = FactoryBot.build(:cmdb_location, name: name, account_id: @account.id, ancestry: ancestry, ancestry_depth: ancestry_depth, user_id: nil, email: 'test@rspec.com', contact_name: Faker::Name.first_name)
        location.save!
        location
    end
end
