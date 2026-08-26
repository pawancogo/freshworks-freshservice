# frozen_string_literal: true
module Import
  class LocationImportWorker < Import::BaseImportWorker
    sidekiq_options queue: :configItemsImport

    private

    def scoper
      WorkspaceStrategies::Scoper::Base.new(mod: :cmdb_locations, workspace: Workspace.current).call
    end

    def fetch_form_fields
      WorkspaceStrategies::Helpers::Location.fetch('form_fields')
    end

    def update_or_create_record
      @location = scoper.find_by(name: @params_hash[:name])
      if @location
        update_location
      else
        create_location
      end
      return if string_to_boolean(@params_hash[:primary]).blank? || @failed_record
      update_primary_location
    end

    def create_location
      begin
        ActiveRecord::Base.transaction do
          @location = scoper.build(map_location_attributes)
          if @location.valid?
            @location.save!
            @created_records += 1
          else
            add_error(nil, nil,  @location.errors.full_messages)
            return
          end
        end
      rescue => exception
        Rails.logger.error("Error while creating location via import::#{exception.message}")
        add_error(nil, nil,  @location.errors.full_messages)
      end
    end

    def update_location
      begin
        ActiveRecord::Base.transaction do
          if @location.update!(map_location_attributes)
            @updated_records += 1
          else
            add_error(nil, nil,  @location.errors.full_messages)
          end
        end
      rescue => exception
        Rails.logger.error("Error while updating location via import::#{exception.message}")
        add_error(nil, nil,  @location.errors.full_messages)
      end
    end

    def field_validations(params_hash)
      custom_workspace_validation_failed = false
      custom_workspace_validation_failed = !validate_workspace if WorkspaceStrategies::Helpers::Location.fetch('form_fields').find { |field| field.name == 'workspace_id' }.present?

      location_validator = Cmdb::LocationImportValidation.new(params_hash)
      return if location_validator.valid?
      # add entry into failed file
      params_hash.each do |key, value|
        # Skip adding generic workspace_id validation error if custom validation already failed
        next if key == :workspace_id && custom_workspace_validation_failed
        add_error(key, value, location_validator.errors.messages[key]) if location_validator.errors.messages[key].present?
      end
    end

    def validate_workspace
      @params_hash[:workspace_id] = @params_hash[:workspace_id]&.gsub(/^CLI-/, '')
      if @params_hash[:workspace_id].blank?
        add_error(:workspace_id, @params_hash[:workspace_id], I18n.t('cmdb.location_import.errors.workspace_id_missing'))
        return false
      end

      workspace = Workspace.find_by(display_id: @params_hash[:workspace_id])
      if workspace.blank? || !workspace.active? || workspace.display_id == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
        add_error(:workspace_id, @params_hash[:workspace_id], I18n.t('cmdb.location_import.errors.invalid_workspace'))
        return false
      end
      workspace.make_current
      true
    end

    def delete_import_record
      account_with_import = Account.includes(:location_import).find(Account.current.id)
      account_with_import.location_import&.destroy
    end

    def update_primary_location
      return if @location.blank?
      @location.reload

      client = Account.current.clients.find_by(display_id: @params_hash[:workspace_id])
      client.workspace_strategy.meta_data = ({ "location_id": @location.id })
      client.workspace_strategy.save!
    end

    def map_location_attributes
      attributes = {}

      # Map basic location attributes
      location_fields = %i[workspace_id name contact_name email phone parent_id]
      location_fields.each do |field|
        attributes[field] = @params_hash[field] if @params_hash[field].present?
      end

      # Include address attributes
      attributes[:address_attributes] = address_attributes

      attributes
    end

    def address_attributes
      # Always include first and last name, even if empty
      attrs = {
        first_name: @params_hash[:first_name].presence || '',
        last_name: @params_hash[:last_name].presence || ''
      }

      # Map remaining address fields
      address_fields = {
        address1: :address_line1,
        address2: :address_line2,
        city: :city,
        state: :state,
        country: :country,
        zip: :zipcode
      }

      address_fields.each do |attr_key, param_key|
        attrs[attr_key] = @params_hash[param_key] if @params_hash[param_key].present?
      end
      attrs
    end
  end
end
