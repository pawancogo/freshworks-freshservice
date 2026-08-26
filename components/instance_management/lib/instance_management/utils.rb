# frozen_string_literal: true

module InstanceManagement
  module Utils
    ITEM_WS_API_NAME_DELIM = '@|^_^|@'
    NO_WS_API_NAME = '@|v_v|@'
    NOT_TRANSFORMED_MARK = '@|x_x|@'

    def self.test_transform_static_field(test_str)
      test_str = test_str.to_s
      return [test_str, false] if test_str =~ /_\d+$/ || test_str =~ /^cf_/

      [NOT_TRANSFORMED_MARK + test_str, true]
    end

    def self.test_resolve_static_field(test_str)
      test_str = test_str.to_s
      return [test_str, false] unless test_str.starts_with?(NOT_TRANSFORMED_MARK)

      [test_str[NOT_TRANSFORMED_MARK.size..-1], true]
    end

    def self.apply_not_transformed_mark(field_name)
      NOT_TRANSFORMED_MARK + field_name.to_s
    end

    def self.key_by_item_and_ws_api_names(item_api_name, ws_api_name)
      item_api_name = item_api_name.to_s
      ws_api_name = ws_api_name.to_s.presence || NO_WS_API_NAME
      [item_api_name, ws_api_name].join(ITEM_WS_API_NAME_DELIM)
    end

    def self.item_and_ws_api_names_by_key(key)
      key.to_s.split(ITEM_WS_API_NAME_DELIM)
    end

    def self.ws_by_api_name(ws_api_name)
      ws_api_name = ws_api_name.to_s
      workspace = Account.current.workspaces_from_cache.detect { |w| w.api_name == ws_api_name }
      workspace ||= begin
        Account.current.clear_workspaces_from_cache
        Account.current.workspaces_from_cache.detect { |w| w.api_name == ws_api_name }
      end
      workspace
    end

    def self.log_missing_cat_item_field_in_subcondition(id_api_name, field_name_api_name, cat_item_subcondition, context)
      ::Utils::TaggedLogger.info("message = Catalog Item field in sub condition was not found | (item_id|item_api_name) = #{id_api_name.inspect} "\
        "| (item_field_name|item_field_api_name) = #{field_name_api_name.inspect} | subcondition_data = #{cat_item_subcondition.inspect}", context, 'Subconditions')
    end

    def self.log_missing_cat_item_in_subcondition(id_api_name, cat_item_subcondition, context)
      ::Utils::TaggedLogger.info("message = Catalog Item in sub condition was not found | (item_id|item_api_name) = #{id_api_name.inspect} "\
        "| subcondition_data = #{cat_item_subcondition.inspect}", context, 'Subconditions')
    end

    def self.retry_on_deadlock_timeout
      block_given? ||
        (raise 'InstanceManagement::Utils#retry_on_deadlock_timeout called without block')
      wait_times = [1, 2, 4]
      retry_count = 0
      begin
        yield
      rescue => e
        (e.message !~ /lock|timeout/i || retry_count >= wait_times.size) &&
          raise
        wt = wait_times[retry_count]
        retry_count += 1
        ::Utils::TaggedLogger.info(e.message, 'DeadlockOrTimeout', "count=#{retry_count}", "sleep=#{wt}")
        sleep(wt)
        retry
      end
    end

    def self.force_comp_dep
      raise '#force_comp_dep called without block' unless block_given?
      begin
        RequestStore.store[:force_comp_dep] = true
        yield
      ensure
        RequestStore.delete(:force_comp_dep)
      end
    end

    def self.force_comp_dep_enabled?
      RequestStore.store[:force_comp_dep]
    end

    def self.each_requested_for_condition(parent_hsh)
      parent_hsh.deep_stringify_keys!
      parent_hsh['requested_for'].presence || return
      conds_str = parent_hsh['requested_for']['conditions']
      begin
        conds = JSON.parse(conds_str)
      rescue
        ::Utils::TaggedLogger.info("message = error while parsing `Requested For` conditions | condition_string = `#{conds_str}`")
        return
      end
      cond_types = {
        'location_id'   => [Cmdb::Location,   :LocationConfiguration],
        'department_id' => [Itil::Department, :DepartmentConfiguration],
      }
      conds.each do |cond|
        n = cond['name']
        cond_types.key?(n) || next
        yield(cond, cond_types[n][0], cond_types[n][1])
      end
      parent_hsh['requested_for']['conditions'] = conds.to_json
    end
  end
end
