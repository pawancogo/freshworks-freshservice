class SpamWatcher < ApplicationRecord
  # Disable Single Table Inheritance - 'type' column is used for blocking_type, not inheritance
  self.inheritance_column = :_type_disabled
end
