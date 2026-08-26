# frozen_string_literal: true
module Itam
  # This class retrieves associated configuration items (CIs) and services data for CMDB requests.
  # It handles the retrieval, formatting, filtering and enrichment of data from various sources.
  # This class is responsible for managing the lifecycle of the data retrieval process.
  # It ensures that all data is accurately fetched and processed before being returned.
  class AssociatedCisAndServicesDataRetriever
    attr_reader :cmdb_requests, :association_type, :ci_hash, :parsed_response, :invalid_ids

    include Constants

    def initialize(cmdb_requests, association_type)
      @cmdb_requests, @association_type = cmdb_requests, association_type
      @ci_hash = construct_query_hash(cmdb_requests)
    end

    # Makes an API call to fetch and format associated CIs and services data.
    # This method fetches configuration item data from Device42, formats it,
    # collects associated Freshservice entities, enriches CMDB requests with additional data.
    # This method is used to get the associated CIs and services data for the given cmdb requests.
    # @return [Itam::Cmdb::Request] Enriched CMDB request objects with associated CIs and services data along with Freshservice entities.
    def call
      @parsed_response, @invalid_ids = get_cis_services_and_software_data(ci_hash)
      return if @parsed_response.blank?
      formatted_item_response = format_cis_services_and_software_data(ASSOCIATED_CONFIG_ITEM_TYPES[association_type], fields_to_fetch_from_d42_api_response)
      associated_fs_entities = collect_freshservice_entities
      @cmdb_requests = enrich_cmdb_requests(cmdb_requests, formatted_item_response, associated_fs_entities)
    end

    private

    def fields_to_fetch_from_d42_api_response
      case association_type
      when 'softwares'
        BASIC_CI_FIELDS + SOFTWARE_FIELDS
      else
        BASIC_CI_FIELDS
      end
    end
    # Constructs a hash mapping ci category to their associated IDs.
    # This method iterates over the CMDB requests and collects IDs based on the item type.
    # It returns a hash where each key is a ci category and the value is an array of associated IDs.
    # @param cmdb_requests [Array] An array of CMDB requests to construct the hash from.
    # @return [Hash] A hash where keys are ci category and values are arrays of associated IDs.
    # This method is used to collect associated IDs for the associated CIs.
    # @example Output hash structure:
    #   {
    #     assets: [1, 2, 3],
    #     devices: [4, 5],
    #     resources: [6],
    #     business_services: [7, 8],
    #     softwares: [9, 10]
    #   }
    def construct_query_hash(cmdb_requests)
      cmdb_requests.pluck(:item_type, :item_id).each_with_object({}) do |(type, id), hash|
        type = Itam::Cmdb::Request::ITEM_TYPE_BY_ID_WITH_SOFTWARE[type] || next
        hash[type] ||= []
        hash[type] << id
      end
    end

    # Collects configuration item data from Device42 based on the provided CI hash.
    # This method impersonates the system user to fetch all CIs irrespective of the current user's permissions.
    # @param ci_hash [Hash] A hash where keys are ci category and values are arrays of associated IDs.
    # This method is used to fetch configuration item data for the associated CIs.
    def get_cis_services_and_software_data(ci_hash)
      # Impersonate system user to fetch all CIs irrespective of the current user's permissions
      original_current_user = User.current
      Rails.logger.info("Impersonating system user to fetch item data for CI hash: #{ci_hash.inspect}, for original user: #{original_current_user.id}")
      @current_user = Account.current.system_user_from_cache.make_current
      Rails.logger.info("Current user after impersonation: #{User.current.id}")
      make_api_request(ci_hash)
    ensure
      # Revert back to the original user
      Rails.logger.info("Reverting back to original user: #{original_current_user.id}")
      @current_user = original_current_user.tap(&:make_current)
      Rails.logger.info("Current user after reverting: #{@current_user.id}")
    end

    # Makes an API request to fetch configuration item data from Device42.
    # It uses the Itam::Services::Cmdb::ConfigItemsReader to gather the data and stores the response in instance variables.
    # It also logs and stores in @invalid_ids if any invalid IDs found in the response.
    # @param ci_hash [Hash] A hash where keys are ci category and values are arrays of associated IDs.
    def make_api_request(ci_hash)
      parsed_response = Itam::Cache::ConfigItem.fetch_data(ci_hash)
      Rails.logger.info("Parsed response from D42: #{parsed_response}")
      if parsed_response.blank?
        Rails.logger.error("Parsed response from D42 is blank for CI hash: #{ci_hash.inspect}")
        return [parsed_response, []]
      end
      invalid_ids = parsed_response.fetch('errors', []).group_by { |e| e['category'] }
      Rails.logger.info("Invalid IDs found in D42 response: #{invalid_ids}") if invalid_ids.present?
      [parsed_response, invalid_ids]
    end

    # Collects data from the parsed response for the specified models and fields.
    # This method iterates over the models and fetches objects based on the fields.
    # This will return a hash with model names as keys and hashes of associated objects as values.
    # Example: collect_data(['assets', 'devices'], ['name', 'user_id', 'department_id', 'location_id'])
    # @param models [Array] An array of model names to collect data from.
    # @param fields [Array] An array of fields to fetch from the parsed response.
    # @return [Hash] A hash where each key is a model name and the value is a hash of associated objects.
    # @example Output hash structure:
    #   {
    #     assets: { 1 => { 'name' => 'Asset One', ... }, 2 => { 'name' => 'Asset Two', ... } },
    #     devices: { 4 => { 'name' => 'Device One', ... } },
    #     resources: { 6 => { 'name' => 'Resource One', ... } },
    #     business_services: { 7 => { 'name' => 'Service One', ... } }
    #   }
    def format_cis_services_and_software_data(models, fields)
      models.index_with do |model|
        fetch_objects(model, fields)
      end
    end

    # Fetch objects from the parsed response based on the model and fields
    # This method retrieves objects for the specified model and constructs a hash
    # where each key is the object's ID and the value is a hash of the specified fields
    # and their corresponding values.
    # @param model [String] The model name to fetch objects from.
    # @param fields [Array] An array of fields to include in the resulting hash.
    # @return [Hash] A hash where each key is the object's ID and the value is a hash of the specified fields.
    # @example Output hash structure:
    #   {
    #     1 => { 'name' => 'Asset One', 'user_id' => 1, ... },
    #     2 => { 'name' => 'Asset Two', 'user_id' => 2, ... }
    #   }
    def fetch_objects(model, fields)
      parsed_response.fetch(model, []).each_with_object({}) do |item, result|
        result[item[ID_FIELDS_BY_CONFIG_ITEM_TYPES[model]]] = fields.index_with do |field|
          (field == 'name') ? item[NAME_FIELDS_BY_CONFIG_ITEM_TYPES[model]] : item[field]
        end
      end
    end

    # Enriches CMDB requests with additional data from the formatted item response and associated Freshservice entities.
    # This method iterates over the CMDB requests and populates additional attributes such as item name,
    # user name, department name, and location name based on the data fetched from Device42 and Freshservice.
    # It returns an array of enriched CMDB requests.
    # @param cmdb_requests [Array] An array of CMDB requests to be enriched.
    # @param formatted_item_response [Hash] A hash containing formatted item data from Device42.
    # @param associated_fs_entities [Hash] A hash containing associated Freshservice entities.
    # @return [Array] An array of enriched and filtered CMDB requests.
    # This method is used to enrich CMDB requests with additional data for the associated CIs.
    # @example Output:
    #   [<Itam::Cmdb::Request>, ...]  # enriched with additional attributes
    def enrich_cmdb_requests(cmdb_requests, formatted_item_response, associated_fs_entities)
      cmdb_requests.filter_map do |cmdb_request|
        type = cmdb_request.item_type_name.to_s
        item_data = formatted_item_response.dig(type, cmdb_request.item_id)
        # Skip if Device42 data is not found
        next unless item_data
        populate_cmdb_request_attributes(cmdb_request, item_data, associated_fs_entities)
        cmdb_request
      end
    end

    # Populates CMDB request attributes with data from Device42 and associated Freshservice entities.
    # This method sets the item name, associated entity IDs and names, and any software-specific fields.
    # @param cmdb_request [Itam::Cmdb::Request] The CMDB request object to populate.
    # @param item_data [Hash] The item data fetched from Device42.
    # @param associated_fs_entities [Hash] The associated Freshservice entities (users, departments, locations).
    def populate_cmdb_request_attributes(cmdb_request, item_data, associated_fs_entities)
      cmdb_request.item_name = item_data['name']
      cmdb_request.item_impact = item_data['impact']
      ASSOCIATED_FS_ENTITIES_TYPE_BY_ID.each do |id_key, type|
        cmdb_request.send("item_#{id_key}=", item_data[id_key])
        cmdb_request.send("item_#{type.to_s.singularize}_name=", associated_fs_entities.dig(type, item_data[id_key]))
      end
      populate_software_fields(cmdb_request, item_data) if association_type == 'softwares'
    end

    # Populates software-specific fields on the CMDB request.
    # @param cmdb_request [Itam::Cmdb::Request] The CMDB request object to populate.
    # @param item_data [Hash] The item data fetched from Device42.
    def populate_software_fields(cmdb_request, item_data)
      SOFTWARE_FIELDS.each do |software_field|
        cmdb_request.send("#{software_field}=", item_data[software_field])
      end
    end

    # Collects associated Freshservice entities based on the IDs collected from the parsed D42 response.
    # This method uses the Itil::CiAssociationsDelegator to gather IDs of associated Freshservice entities
    # and then fetches their names from the database.
    # It returns a hash where keys are model names and values are hashes of ID to name mappings.
    # This method is used to fetch names for associated Freshservice entities.
    # @return [Hash] A hash containing associated Freshservice entities with their names.
    #   The Output hash structure is same as the fetch_associations method.
    def collect_freshservice_entities
      ids_collection = collect_associated_ids_from_models(ASSOCIATED_CONFIG_ITEM_TYPES[association_type], ASSOCIATED_FS_ENTITIES_TYPE_BY_ID.keys)
      fetch_associations(ids_collection)
    end

    # Collects associated IDs from the parsed response for the specified models and fields.
    # This method iterates over the models and gathers IDs for each specified field.
    # This will return a hash with field names as keys and arrays of unique IDs as values.
    # Example: collect_associated_ids_from_models([:assets, :devices], ['user_id', 'department_id', 'location_id'])
    # @param models [Array] An array of model names to collect associated IDs from.
    # @param fields [Array] An array of field names to gather IDs for.
    # @return [Hash] A hash where each key is a field name and the value is an array of unique IDs.
    # @example Output hash structure:
    #   {
    #     users: [1, 2],
    #     departments: [1],
    #     locations: [1]
    #   }
    def collect_associated_ids_from_models(models, fields)
      models.each_with_object({}) do |model, result|
        fields.each do |field|
          result[field] ||= Set.new
          result[field] += parsed_response.fetch(model, []).filter_map { |item| item[field] }
        end
      end.transform_keys { |k| ASSOCIATED_FS_ENTITIES_TYPE_BY_ID[k] }.
      transform_values(&:to_a).with_indifferent_access
    end

    # Fetches associated Freshservice entities from the database based on the provided IDs.
    # This method iterates over the models and retrieves their names using ActiveRecord queries.
    # It returns a hash where each key is a model name and the value is a hash
    # mapping IDs to names.
    # @param models [Hash] A hash where keys are model names and values are arrays of IDs.
    # @return [Hash] A hash containing associated Freshservice entities with their names.
    # This method is used to fetch names for associated Freshservice entities.
    # @example Output hash structure:
    #   {
    #     users: { 1 => 'User One', 2 => 'User Two' },
    #     departments: { 1 => 'Department One' },
    #     locations: { 1 => 'Location One' }
    #   }
    def fetch_associations(models)
      models.each_with_object({}.with_indifferent_access) do |(model, ids), result|
        result[model] ||= {}
        # Do we need to check if the associated entity is permissible for the current user?
        model_class = ASSOCIATED_FS_ENTITIES_MODEL_BY_TYPE[model].constantize
        model_class.where(id: ids).map { |item| [item.id, item.name] }.each do |item_id, item_name|
          result[model][item_id] = item_name
        end
      end
    end
  end
end
