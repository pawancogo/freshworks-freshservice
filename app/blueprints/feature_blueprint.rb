# frozen_string_literal: true
class FeatureBlueprint < ApplicationBlueprint
  view :skeleton do
    field :type, name: :name
    field( :bundle_id ) { Account.current.freshid_bundle_id }
    field(:fr_account_id) { Account.current.fr_app.nil? ? nil : Account.current.fr_app.configs[:inputs][:fr_account_id] }
  end
end
