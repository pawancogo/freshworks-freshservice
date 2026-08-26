# frozen_string_literal: true

class Itil::WfLogBlueprint < ApplicationBlueprint
  view :wf_logs_view do
    fields :name, :position, :selected, :sortable
    field :label do |obj|
      I18n.t(obj[:label])
    end
  end
end
