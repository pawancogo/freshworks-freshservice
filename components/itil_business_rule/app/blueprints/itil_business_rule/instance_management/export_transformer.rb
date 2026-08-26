# frozen_string_literal: true

module ItilBusinessRule
  module InstanceManagement
    class ExportTransformer < Blueprinter::Transformer
      def transform(result_hash, biz_rule, options = {})
        return result_hash if biz_rule.blank?
        business_rule_type = ItilBusinessRule::Constants::MODULE_TYPE_BY_KEY[biz_rule.module_type].to_s.camelize
        biz_rule_export_class = ActiveRecord::Base.const_get("ItilBusinessRule::Services::InstanceManagement::#{business_rule_type}BusinessRuleExport")
        biz_rule_export_class.new(business_rule: biz_rule, result_hash: result_hash, options: options).transform
      end
    end
  end
end
