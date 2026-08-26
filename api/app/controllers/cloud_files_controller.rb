# frozen_string_literal: true
class CloudFilesController < ApiApplicationController
  skip_before_action :check_privilege
  before_action :check_permission, only: :destroy

  private

  def scoper
    current_account.cloud_files
  end

  def check_permission
    access_denied unless check_destroy_permission
  end

  def check_destroy_permission
    @items = Array(@item)
    super
  end
end