# frozen_string_literal: true

class FormservModuleConfiguration < ApplicationRecord
  belongs_to_account

  validates :module_name, presence: true
  validates :account_id, presence: true
  validates :module_name, uniqueness: { scope: :account_id }

  # Constants for write mode values
  MODE_ACTIVE_RECORD = 0  # Write only in ActiveRecord
  MODE_BOTH = 1           # Write in both ActiveRecord and Formserv
  MODE_FORMSERV = 2       # Write only in Formserv

  # Constants for read mode values (unchanged)
  READ_MODE_ACTIVE_RECORD = 0  # Read from ActiveRecord
  READ_MODE_FORMSERV = 1       # Read from Formserv

  # Write mode methods
  def write_mode_active_record_only?
    write_mode == MODE_ACTIVE_RECORD
  end

  def write_mode_both?
    write_mode == MODE_BOTH
  end

  def write_mode_formserv_only?
    write_mode == MODE_FORMSERV
  end

  def write_mode_formserv?
    # Returns true if we should write to Formserv (modes 1 or 2)
    write_mode == MODE_BOTH || write_mode == MODE_FORMSERV
  end

  def write_mode_active_record?
    # Returns true if we should write to ActiveRecord (modes 0 or 1)
    write_mode == MODE_ACTIVE_RECORD || write_mode == MODE_BOTH
  end

  # Read mode methods (unchanged - read mode uses 0 for ActiveRecord, 1 for Formserv)
  def read_mode_formserv?
    read_mode == READ_MODE_FORMSERV
  end

  def read_mode_active_record?
    read_mode == READ_MODE_ACTIVE_RECORD
  end
end
