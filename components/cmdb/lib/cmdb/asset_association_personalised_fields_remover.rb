# frozen_string_literal: true
module Cmdb::AssetAssociationPersonalisedFieldsRemover
  def remove_type_fields_from_agent_personalisations(type_field_ids)
    agent_personalisations_scoper.find_each(batch_size: 500) do |personalised_columns_view|
      fields = personalised_columns_view.data_set['fields'].each { |field| field.deep_symbolize_keys! }
      fields.reject! { |field| type_field_ids.include?field[:type_field_id] }
      update_agent_personalisation(fields, personalised_columns_view)
    end
  end

  def remove_workspace_field_from_personalisations
    remove_workspace_from_agent_personlisations
    remove_workspace_from_personalisations_for_requester
  end

  private

  def remove_workspace_from_agent_personlisations
    agent_personalisations_scoper.find_each(batch_size: 500) do |personalised_columns_view|
      fields = personalised_columns_view.data_set['fields'].each { |field| field.deep_symbolize_keys! }
      fields.reject! { |field| field[:name].eql?(Cmdb::AssetAssociationConstants::WORKSPACE_FIELD_NAME) }
      update_agent_personalisation(fields, personalised_columns_view)
    end
  end

  def remove_workspace_from_personalisations_for_requester
    Config.where(config_type: [Config::TYPES[:ticket_asset_fields], Config::TYPES[:change_asset_fields]]).each do |fields_config|
      fields = fields_config.config[:asset_association_fields]
      fields.reject! { |field| field[:name].eql?(Cmdb::AssetAssociationConstants::WORKSPACE_FIELD_NAME) }
      update_requester_personalisation(fields, fields_config)
    end
  end

  def agent_personalisations_scoper
    Account.current.personalised_columns_views.where(filter_type_id: Cmdb::Filters::AssetPersonalisedColumnsView::FILTER_TYPE[:asset_association_filter])
  end

  def update_agent_personalisation(fields, personalised_columns_view)
    reorder_personalised_fields(fields)
    personalised_columns_view.data_set = {fields: fields}
    personalised_columns_view.save!
  end

  def update_requester_personalisation(fields, fields_config)
    reorder_personalised_fields(fields)
    config = fields_config.config
    config[:asset_association_fields] = fields
    fields_config.config = config
    fields_config.save!
  end

  def reorder_personalised_fields(personalised_fields)
    personalised_fields.sort_by! { |field| field[:position] }
    personalised_fields.each_with_index { |field, ind|  field[:position] = ind + 1  }
  end
end
