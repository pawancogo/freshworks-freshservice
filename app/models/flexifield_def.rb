class FlexifieldDef < ApplicationRecord
  include ::InstanceManagementConcerns::SandboxConcern
  self.primary_key = :id
  
  belongs_to_account

  has_many :flexifield_def_entries, -> { order(:flexifield_order) }, class_name: 'FlexifieldDefEntry', dependent: :destroy
  accepts_nested_attributes_for :flexifield_def_entries, reject_if: proc { |attrs| attrs['flexifield_alias'].blank? }
    
  has_many :flexifield_picklist_vals, class_name: 'FlexifieldPicklistVal', through: :flexifield_def_entries

  handle_sandbox_operation

  scope :default_form, -> { where(module: 'Ticket') }
  scope :ticket_field_def, ->(object) {
    where(name: "Ticket_#{object.id}")
  }
  
  validates_presence_of :name

  attr_accessor :workspace
  
  # after_update :save_entries

  TEXT_COL_TYPES  = ["text",    "paragraph"]
  NUM_COL_TYPES   = ["number",  "decimal"]
  DATE_COL_TYPES  = ['date']

  def to_ff_field ff_alias
    idx = nil
    ffa = "#{ff_alias}"
    ff_aliases.each_with_index do |c,i|
      idx = i if c == ffa
    end
    idx ? ff_def_entries[idx].to_ff_field : nil
  end

  def to_ff_alias ff_field
    idx = nil
    fff = "#{ff_field}" #make sure it is a string
    ff_fields.each_with_index do |c,i|
      idx = i if c == fff
    end
    idx ? ff_def_entries[idx].to_ff_alias : nil
  end
  
  def ff_aliases
    ff_def_entries.nil? ? [] : ff_def_entries.map(&:flexifield_alias)
  end

  def ff_alias_column_mapping
    @mapping ||= ff_def_entries.each_with_object({}) { |ff_def_entry, hash| hash[ff_def_entry.flexifield_alias] = ff_def_entry.flexifield_name }
  end
  
  def non_text_ff_aliases
    ff_def_entries.nil? ? [] : non_text_fields.map(&:flexifield_alias)
  end
 
  def ff_fields
    ff_def_entries.nil? ? [] : ff_def_entries.map(&:flexifield_name)
  end
  
  def non_text_ff_fields
    ff_def_entries.nil? ? [] : non_text_fields.map(&:flexifield_name)
  end
 
  def text_ff_fields
    ff_def_entries.nil? ? [] : text_fields.map(&:flexifield_name)
  end
  
  def text_and_number_ff_fields
    ff_def_entries.nil? ? [] : text_and_number_fields.map(&:flexifield_name)
  end

  def unassigned_flexifield_names # Dead code, returns wrong result
    Flexifield.flexiblefield_names - ff_fields
  end

  def date_ff_aliases
    ff_def_entries.nil? ? [] : date_fields.map(&:flexifield_alias)
  end
  
  private
  
  def save_entries
    ff_def_entries.each do |entry|
      entry.save false
    end
  end

  def ff_def_entries
    (workspace || account).flexifield_def_entries
  end

  def non_text_fields
    ff_def_entries.select { |field| !TEXT_COL_TYPES.include?(field.flexifield_coltype) }
  end
 
  def text_fields
    ff_def_entries.select { |field| TEXT_COL_TYPES.include?(field.flexifield_coltype) }
  end
 
  def text_and_number_fields
    ff_def_entries.select { |field| (TEXT_COL_TYPES + NUM_COL_TYPES).include?(field.flexifield_coltype) }
  end

  def date_fields
    ff_def_entries.select { |field| DATE_COL_TYPES.include?(field.flexifield_coltype) }
  end
end
