# frozen_string_literal: true

class Itil::Filters::CustomItTaskFilter < Itil::Filters::ItilFilter
  MODEL_NAME = 'Itil::ItTask'

  DEFAULT_FILTERS = {
                     my_open: [{ 'condition' => 'owner_id', 'operator' => 'is_in', 'value' => '0' }, { 'condition' => 'status', 'operator' => 'is_in', 'value' => Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open] }, deleted_condition(false)]
                    }

  def get_module_name
    :it_task
  end

  def default_filter(filter_name, from_export)
    default_value = :my_open
    filter_name = filter_name.blank? ? default_value : filter_name.to_sym
    self.name = (DEFAULT_FILTERS.key?(filter_name) ? filter_name : default_value).to_s
    DEFAULT_FILTERS.fetch(filter_name, DEFAULT_FILTERS[default_value])
  end

  def definition
    @definition ||= begin
      defs = {}
      defs[:planned_end_date] = ({operator: :is_greater_than, is_greater_than: :time, options: [], name: :planned_end_date, container: :time})
      defs[:planned] =  ({operator: :is, is: :boolean, options: [], name: :planned, container: :boolean})
      defs[:status] = ({operator: :is_in, is_in: :dropdown, options: [], name: :status, container: :dropdown})
      defs[:deleted] = ({operator: :is, is: :boolean, options: [], name: :deleted, container: :boolean})
      defs[:owner_id] = ({operator: :is_in, is_in: :dropdown, options: [], name: :owner_id, container: :dropdown})
      defs[:group_id] = ({operator: :is_in, is_in: :dropdown, options: [], name: :group_id, container: :dropdown})
      defs[:workspace_id] = ({operator: :is, is_in: :dropdown, options: [], name: :workspace_id, container: :dropdown})
      defs
    end
  end
end
