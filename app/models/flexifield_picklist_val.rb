class FlexifieldPicklistVal < ApplicationRecord
  self.primary_key = :id
  
  belongs_to :flexifield_def_entry
  
  acts_as_list scope: [:account_id, :flexifield_def_entry_id]
  skip_callback :destroy, :before, :reload_position, raise: false
  
  def to_s
    value
  end
end
