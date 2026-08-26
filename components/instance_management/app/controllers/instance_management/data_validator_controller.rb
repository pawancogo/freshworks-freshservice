# frozen_string_literal: true

module InstanceManagement
  class DataValidatorController < ApiApplicationController
    skip_before_action :load_object
    before_action :set_source_account_id
    before_action :data_diff_calculation_status, only: %i(data_diff)

    def data_diff
      if @diff_status.blank?
        @diff_status = :calculation_in_progress
        SidekiqWorker.enqueue(::InstanceManagement::DataValidator, {
                                 account_id: @source_account_id,
                                 sandbox_account_id: Account.current.id,
                                 acts_as_tenant: true,
                                 action: :alert
         })
        update_diff_status(@diff_status)
      end
      render_data({ response_code: :ok, response_data: @diff_status })
    end

    def api_name_diff
      render_data({ response_code: :ok, response_data: api_name_data })
    end

    def configuration_diff
      render_data({ response_code: :ok, response_data: configuration_data })
    end

    private

    def data_validator_data
      config_set = Account.current.config_sets.find_by(operation_context: InstanceManagement::ConfigSet.operation_contexts[:clone_account], source_account_id: @source_account_id)
      file_path = "#{config_set.path}/data_diff_error.json"
      diff_data = CloudAdapter::Storage.read(file_path, S3_CONFIG[:bucket])
      diff_data = JSON.parse(diff_data)
      diff_data
    end

    def api_name_data
      if data_calculation_status
        config_set = Account.current.config_sets.find_by(operation_context: InstanceManagement::ConfigSet.operation_contexts[:clone_account], source_account_id: @source_account_id)
        file_path = "#{config_set.path}/api_name_compare.json"
        diff_data = CloudAdapter::Storage.read(file_path, S3_CONFIG[:bucket])
        diff_data = JSON.parse(diff_data)
        diff_data
      else
        :diff_not_generated
      end
    end

    def configuration_data
      if data_calculation_status
        config_set = Account.current.config_sets.find_by(operation_context: InstanceManagement::ConfigSet.operation_contexts[:clone_account], source_account_id: @source_account_id)
        file_path = "#{config_set.path}/ins_cong_compare.json"
        diff_data = CloudAdapter::Storage.read(file_path, S3_CONFIG[:bucket])
        diff_data = JSON.parse(diff_data)
        diff_data
      else
        :diff_not_generated
      end
    end

    def update_diff_status(diff_status)
      BaseRedis.set_key(diff_status_tracker, diff_status)
    end

    def data_diff_calculation_status
      additional_data = Account.current.current_instance.additional_data || {}
      if !Account.current.current_instance.completed?
        @diff_status = :account_not_created_successfully
      elsif additional_data.key?('data_diff_error')
        if additional_data['data_diff_error']
          @diff_status = data_validator_data
        else
          @diff_status = :data_copied_are_identical
        end
      else
        @diff_status = BaseRedis.get_key(diff_status_tracker)
      end
    end

    def data_calculation_status
      additional_data = Account.current.current_instance.additional_data || {}
      additional_data['data_comparator_status']
    end

    def set_source_account_id
      if Account.current.im_sandbox?
        @source_account_id = Account.current.current_instance.source_account_id
      else
        render_data({ response_code: :bad_request, response_data: :operation_supported_from_sandbox_account_only })
      end
    end

    def diff_status_tracker
      Redis::RedisKeys::IM_DATA_VALIDATOR % { account_id: "#{@source_account_id}_#{Account.current.id}"}
    end

    def allowed_to_access?
      return true
    end
  end
end
