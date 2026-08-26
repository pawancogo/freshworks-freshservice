# frozen_string_literal: true
class Cmdb::CiTypeField
  module AssetWorkflow
    extend ActiveSupport::Concern
    include AssetWorkflowUtil
    include Cmdb::CmdbHelper

    included do
      scope :workflow_fields, -> { select(:id, :name, :label, :field_type, :ci_type_id).where(deleted: false).includes(:ci_type, :nested_fields, picklist_values: {sub_picklist_values: :sub_picklist_values}).order('ci_type_id, cmdb_ci_type_fields.position') }
      scope :event_fields, -> { workflow_fields.where(field_type: ::Cmdb::CmdbConstants::FIELD_CLASS.select { |_k, v| ::AssetWorkflowUtil::EVENT_ALLOWED_DOM_TYPES.include?(v[:dom_type]) }.keys) }
      scope :filter_fields, -> { workflow_fields.where(field_type: ::Cmdb::CmdbConstants::FIELD_CLASS.select { |_k, v| ::AssetWorkflowUtil::FILTER_ALLOWED_DOM_TYPES_WITH_DATE.include?(v[:dom_type]) }.keys) }
      scope :action_fields, -> { workflow_fields.where(field_type: ::Cmdb::CmdbConstants::FIELD_CLASS.select { |k, v| !(::Cmdb::CmdbHelper::WF_ACTION_RESTRICTED_FIELDS.include? k) && (::AssetWorkflowUtil::FILTER_ALLOWED_DOM_TYPES_WITH_DATE).include?(v[:dom_type]) }.keys) }
    end

    def choices_for_workflow(params = {})
      case field_type
        when 'default_vendor'
          vendors = account.itil_vendors.joins(:products).where("itil_products.category_id = #{ci_type.root_id}")
          vendors = vendors.paginate(page: params[:page], per_page: params[:per_page]) if params[:page].present?
          vendors.pluck(:id, :name)
        when 'default_aws_account'
          account.aws_accounts.pluck(:id, :name)
        when 'default_domain'
          account.domains.pluck(:id, :name)
        when 'default_aws_region'
          choices
        when 'default_health'
          health_options
        else
          @ci_type = ci_type
          choices.map { |c| c.reverse }
      end
    end

    def append_special_cases(nested_field, special_cases)
      result_sp = []
      unless nested_field.sub_picklist_values.empty? && special_cases.map(&:value).exclude?(nested_field.value)
        result_sp = special_cases.select { |sp| sp.value == nested_field.value }
        result_sp = result_sp.empty? ? special_cases : result_sp
      end
      result_sp
    end

    def nested_choices_with_special_case_for_workflow(special_cases = [])
      special_cases = special_cases.collect { |default| Itil::PicklistValue.new(value: default[0], account_id: account.id) }
      (special_cases + picklist_values.includes(sub_picklist_values: :sub_picklist_values).all).collect do |c|
        current_sp = append_special_cases(c, special_cases)
        subcategory_val = (current_sp + c.sub_picklist_values).collect do |sub_c|
          current_sp = append_special_cases(sub_c, special_cases)
          item_val = (current_sp + sub_c.sub_picklist_values).collect do |i_c|
            [i_c.value, i_c.value]
          end
          [sub_c.value, sub_c.value, item_val ]
        end
        [c.value, c.value, subcategory_val ]
      end
    end
  end
end

