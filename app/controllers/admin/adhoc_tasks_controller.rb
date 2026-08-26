# frozen_string_literal: true
class Admin::AdhocTasksController < Admin::AdminController
  include BackToWork::HelperMethods

  before_action :check_sandbox_account

  def seed_back_to_work_data
    SidekiqWorker.enqueue(BackToWork::DataSeedWorker, { targetUrl: params['targetUrl'] })
    render json: { success: true }
  end

  def destroy_back_to_work_data
    SidekiqWorker.enqueue(BackToWork::DataDestroyWorker, params['data_ids'])
    render json: { success: true }
  end

  private

  def check_sandbox_account
    render json: {  sandbox_error: 'Not Allowed' } if current_account.is_sandbox?
  end
end
