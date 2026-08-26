# frozen_string_literal: true
class FormFieldService
  include ::Ticket::TicketField::Memcache

  attr_reader :field_args, :workspace_id, :module_class

  def initialize(field_details, workspace_id)
    @field_args = field_details
    @workspace_id = workspace_id
    @module_class = get_module_class(field_details['module_name'])
  end

  def call
    set_field_attributes
    create_field
    clear_cache
  end

  private

  def get_module_class(module_name)
    (module_name == 'ticket') ? 'Helpdesk::TicketField' : "Itil::#{module_name.capitalize}Field"
  end

  def set_field_attributes
    field_args['position'] ||= next_field_position
    field_args['workspace_id'] = workspace_id
  end

  def create_field
    field_service_class = "#{module_class}Service".constantize
    field_service_class.new(field_details: field_args).create_field
  end

  def next_field_position
    module_class.constantize.where(
      account_id: Account.current.id,
      workspace_id: workspace_id
    ).maximum(:position).to_i + 1
  end

  def clear_cache
    module_name = field_args['module_name']
    Account.current.safe_send("clear_#{module_name}_fields_from_cache")

    Cache::Memcache::Workspace.clear_field_caches(
      account_id: Account.current.id,
      entity: "#{module_class}",
      workspace_id: workspace_id
    )
  end
end
