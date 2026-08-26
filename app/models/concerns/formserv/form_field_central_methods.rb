# rubocop:disable Layout/IndentationConsistency
module Formserv
  module FormFieldCentralMethods extend ActiveSupport::Concern
  def self.included(base)
    base.send(:before_save, :store_old_form_version)
    base.send(:after_commit, :push_all_non_lookup_fields, on: [:create, :destroy], unless: :deleted)
    base.send(:after_commit, :push_all_lookup_fields, on: [:create, :destroy], unless: :deleted, if: -> { push_lookup_field_to_central? })
    base.send(:after_commit, :push_updated_fields, on: :update, if: -> { (form_version_changed? || deleted) && !@field_hard_delete })
    base.send(:after_commit, :push_updated_lookup_fields, on: :update, if: -> { push_lookup_field_to_central? && (form_version_changed? || deleted) && !@field_hard_delete })
  end

  # Overriding formserv gem method. Before updating the fields during field create or update event, store old field data to compare for changes in field and then push events accordingly.
  def fields=(attributes)
    store_old_fields
    super(attributes)
  end

  # Overriding formserv gem method. This will be called during field hard delete. In case of catalog item form field, this will be invoked from sidekiq. Since we push field destroy payload during soft delete itself, we will skip payload push during hard delete. so, setting a flag to identify hard delete.
  def delete_field(field_id, save_flag = true)
    @field_hard_delete ||= true
    super(field_id, save_flag)
  end

  private

  def push_all_non_lookup_fields
    non_lookup_fields.each do |field|
      push_doc_to_central(field, central_v2_operation)
      # push choices to central while form creation and deletion
      push_choices_to_central(field, central_v2_operation)
    end
  end

  def push_all_lookup_fields
    lookup_fields.each do |field|
      push_doc_to_central(field, central_v2_operation)
    end
  end

  # callback method for form update (field creation, update, deletion)
  def push_updated_fields
    non_lookup_fields.each do |field|
      field_operation = field_central_operation(field)
      if field_operation
        field.central_changes = {label: [field_labels[field.id], field.label]} if field_operation == :update
        push_field_to_central(field, field_operation)
        if field_operation == :destroy
          push_child_fields(field, :destroy) if field.nested_level == 1 && !deleted
        end
      end
      # field destroy already handled in push_field_to_central which push choice destroy to central
      push_updated_choices(field) if push_choice_to_central?(field) && field_operation != :destroy && !deleted
    end
  end

  def push_updated_lookup_fields
    lookup_fields.each do |field|
      field_operation = field_central_operation(field)
      if field_operation
        field.central_changes = {label: [field_labels[field.id], field.label]} if field_operation == :update
        push_field_to_central(field, field_operation)
      end
    end
  end

  def push_updated_choices(field)
    new_choices = {}
    field.choices.each do |choice|
      set_choice_parent_field(choice, field)
      new_choices[choice.id] = choice.value
      old_choice = field_choices[field.id][choice.id] if field_choices[field.id].present?
      if old_choice.nil?
        push_doc_to_central(choice, :create)
      elsif choice_modified?(old_choice, choice, field)
        choice.central_changes = {value: [old_choice[:value], choice.value]} if old_choice[:value] != choice.value
        push_doc_to_central(choice, :update)
      end
      set_choice_parent_field_as_nil(choice, field)
    end
  end

  def set_choice_parent_field(choice, parent_field)
    choice.fs_parent_field = parent_field if choice.instance_of?(Catalog::ItemFormFieldChoice)
  end

  # Subsequent transactions would fail, when fields level operations are performed without reloading the item for section fields
  def set_choice_parent_field_as_nil(choice, parent_field)
    choice.fs_parent_field = nil if choice.instance_of?(Catalog::ItemFormFieldChoice) && parent_field.dropdown?
  end

  def push_field_to_central(field, operation)
    push_doc_to_central(field, operation)
    # handle field destroy case for dropdowns
    push_choices_to_central(field, operation) if operation == :destroy
  end

  def push_choices_to_central(field, operation)
    return unless push_choice_to_central?(field)
    field.choices.each do |choice|
      set_choice_parent_field(choice, field)
      push_doc_to_central(choice, operation)
    end
  end

  def push_doc_to_central(doc, operation)
    doc.central_v2_operation = operation
    doc.push_to_central_v2
  end

  def push_child_fields(field, operation)
    field.fields.each do |child_field|
      next if child_field.try(:lookup_field?)
      push_field_to_central(child_field, operation)
      push_child_fields(child_field, operation) if child_field.fields.present?
    end
  end

  def field_central_operation(field)
    return :destroy if deleted || field.deleted
    return :create unless field_labels[field.id].present?
    return :update if field_labels[field.id] != field.label
  end

  def store_old_form_version
    @old_form_version ||= version
  end

  def store_old_fields
    flat_fields.each do |field|
      store_field_labels(field)
      store_field_choices(field) if push_choice_to_central?(field)
    end
  end

  def store_field_labels(field)
    field_labels[field.id] = field.label
    field.fields.each do |sub_field|
      store_field_labels(sub_field)
    end if(field.dependent? || field.try(:has_section?))
  end

  def store_field_choices(field)
    return unless field.dropdown? || field.multi_select_dropdown?
    field_choices[field.id] = field.choices.each_with_object({}) { |choice, res| res[choice.id] = field_choice(choice, field) }
    # Dependent and section fields are not suported in Time sheet for now
    field.fields.each do |sub_field|
      store_field_choices(sub_field)
    end if(field.dependent? || field.try(:has_section?))
  end

  def non_lookup_fields
    @non_lookup_fields ||= flat_fields.select { |field| field unless field.try(:lookup_field?) }
  end

  def lookup_fields
    @lookup_fields ||= flat_fields.select { |field| field.try(:lookup_field?) }
  end

  def form_version_changed?
    @old_form_version != version
  end

  def field_labels
    @field_labels ||= {}
  end

  def field_choices
    @field_choices ||= {}
  end

  # push data to central only for catalog item multiselect dropdown and purchase order, application, time sheet dropdown and workspace dropdown
  # payload used in analytics rule engine
  def push_choice_to_central?(field)
    ([Pom::PurchaseOrderForm, Helpdesk::TimeSheetForm, Itil::ItTaskForm, Cmdb::ApplicationForm, WorkspaceForm].member?(self.class) && field.dropdown?) ||
        ([Catalog::Item].member?(self.class) && (field.multi_select_dropdown? || field.dropdown? ))
  end

  def push_lookup_field_to_central?
    [Catalog::Item, EmployeeOnboardingForm, Offboarding::InitiatorForm].member?(self.class)
  end

  def field_choice(choice, _fld)
    { value: choice.value }
  end

  def choice_modified?(old_choice, choice, _fld)
    old_choice[:value] != choice.value
  end
  end
end
# rubocop:enable Layout/IndentationConsistency
