# frozen_string_literal: true

class Itil::MoveWorkspaceValidation < ApiValidation
  attr_accessor :workspace_id, :group_id, :owner_id, :responder_id, :requester_id
  validates :workspace_id, presence: true, custom_numericality: { only_integer: true, greater_than: 0 }
  validates_for_account :group_id, mode: :itsm, custom_numericality: { only_integer: true, greater_than: 0 }, allow_nil: true
  validates_for_account :group_id, mode: :msp, custom_numericality: { only_integer: true, greater_than: 0 }, allow_nil: true, if: -> { Account.current.msp_client_acl? }
  validates_for_account :responder_id,  mode: :itsm, custom_numericality: { only_integer: true, greater_than: 0 }, allow_nil: true, unless: -> { @responder_id.nil? }
  validates_for_account :responder_id, mode: :msp, custom_numericality: { only_integer: true, greater_than: 0 }, allow_nil: true, if: -> { Account.current.msp_client_acl? && @responder_id.present? }
  validates_for_account :owner_id,  mode: :itsm, custom_numericality: { only_integer: true, greater_than: 0 }, allow_nil: true, unless: -> { @owner_id.nil? }
  validates_for_account :requester_id, presence: true, mode: :msp, custom_numericality: { only_integer: true, greater_than: 0 }
end
