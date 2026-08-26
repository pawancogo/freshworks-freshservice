# frozen_string_literal: true
class Sandbox::ReverseSync::TaskFieldsSynchronizer < Sandbox::ReverseSync::Synchronizer
  include Sandbox::ReverseSync::FormservSynchronizerHelper

  def initialize(options = {})
    module_type = options['module_type'].to_sym
    @form = Account.current.safe_send(TASK_FORM_MAP[module_type])
    @modified_ids = fetch_modified_ids(parent_form_type)
    @sandbox_fields = JSON.parse(@form.active_fields.to_json)
    @used_names = collect_used_names || []
    populate_import_mapper(true)
  end

  def parent_form_type
    'ServiceForm'
  end
end
