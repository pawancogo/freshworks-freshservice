class Sandbox::ReverseSync::DepartmentFormSynchronizer < Sandbox::ReverseSync::Synchronizer
  include Sandbox::ReverseSync::FormservSynchronizerHelper

  def initialize(options = {})
    @form = Account.current.department_form_from_cache
    @modified_ids = fetch_modified_ids(parent_form_type)
    @sandbox_fields = JSON.parse(@form.active_fields.to_json)
    @used_names = collect_used_names || []
    populate_import_mapper(true)
  end

  def parent_form_type
    'DepartmentForm'.freeze
  end

  def post_sync_callbacks
    Account.current.clear_department_form_from_cache
  end
end
