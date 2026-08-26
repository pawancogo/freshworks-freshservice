# frozen_string_literal: true
module ReferenceForm
  class BulkActionsParamsValidator < ApiValidation
    attr_accessor :id, :ids

    validates :id, data_type: { rules: String, allow_nil: false }, on: :destroy
    validates :ids, data_type: { rules: Array, allow_nil: false }, array: { data_type: { rules: String, allow_nil: false, required: true } }, on: [:destroy_multiple, :archive_multiple, :unarchive_multiple]
  end
end
