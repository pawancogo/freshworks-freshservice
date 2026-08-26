# frozen_string_literal: true
module Sla
  module Admin
    class SlaPoliciesController < ::Admin::AdminController
      before_action { |c| c.requires_feature(:itil_modules) }
      before_action { |c| c.requires_feature(:customer_slas) }
      before_action :validate_access

      def new
        render 'new', locals: { mod: mod }
      end

      def edit
        render 'edit', locals: { mod: mod }
      end

      def enable_feature
        begin
          ::Config.sla_policy = (::Config.sla_policy_config || {}).merge({ mod => { enabled: true } })
          Problem::Public::FieldService.remove_due_by_field if mod == :problem
          DataVersion::Account.set(account_id: current_account.id, entity: 'Itil::ChangeField') if mod == :change
          flash[:notice] = I18n.t('audit_log.sla_policy.feature_enabled',  module: I18n.t("audit_log.sla_policy.module_name.#{mod}") )
        rescue => e
          Rails.logger.tagged('SLA-ENABLE-ERROR') { Rails.logger.info("Error=>#{e.message} \n Backtrace=> #{e.backtrace}") }
          flash[:error] = I18n.t('common.something_went_wrong')
        end
        redirect_back_or_default resource_locator('sla_policies', :index)
      end

      private

      def validate_access
        return if Workspace.current.itil_enabled? &&
          ((action == :enable_feature) ^ current_account.safe_send("#{mod}_sla_policy_enabled?"))
        access_denied
      end

      def mod
        @_mod ||= params[:mod].to_sym
      end
    end
  end
end
