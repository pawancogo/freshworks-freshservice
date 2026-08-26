# frozen_string_literal: true
class PicklistValueExtractor < Blueprinter::Extractor
  def extract(field, object, _local_options, options = {})
    blueprint_model = options[:blueprint] || ::Ticket::PicklistValueBlueprint
    default_view = options[:view] || :choices_with_nested_values
    blueprint_model.render_as_hash(object.sub_picklist_values, view: default_view)
  end
end
