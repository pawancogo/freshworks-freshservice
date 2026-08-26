# frozen_string_literal: true
class Cmdb::ApplicationBase
  def initialize(app)
    @application = app
  end

  delegate :id, :name, :category_name, :user_id, :manufacturer_id, :created_by, :source_id, :source_value, :status_hash, :application_type_hash, :source_names, :directory_ref_id, :deleted, :created_at, :updated_at, :central_v2_target, to: :@application
end
