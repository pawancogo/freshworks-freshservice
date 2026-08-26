class Itil::ApprovalBlueprint < ApplicationBlueprint
  view :skeleton do
    fields :member_id, :user_id
    field :delegatee_id, if: ->(obj, _options) { feature?(:delegate_approvals) }
    field :approval_status_hash, name: :approval_status
    field :generate_jwt_token, name: :member_token
    field :delegatee_token
    field :workspace_id do |f|
      f&.approvable&.workspace_id
    end
  end

  view :central_associations do
    association :approvable, blueprint: ->(approvable) { approvable.blueprint }, view: :polymorphic_associated_skeleton
    association :member, blueprint: UserBlueprint, view: :associated_skeleton
    association :user, blueprint: UserBlueprint, view: :associated_skeleton
  end

  view :central_skeleton do
    fields :approvable_type, :approval_type, :level_id, :latest_remark
    field(:id) { |obj| obj.service_id || obj.id }
    field(:id_key) { |obj| obj.service_id ? 'service_id' : 'id' }
    field(:created_at) { |field| field.created_at.try(:utc) }
    field(:updated_at) { |field| field.updated_at.try(:utc) }
    field(:triggered_at) { |field| field.triggered_at.try(:utc) }
    field(:executed_at) { |field| field.executed_at.try(:utc) }
    field(:approvable_approval_status) { |field| field.approvable.approval_status }
  end

  view :central_heavy_fields do
    fields :approval_type, :last_reminded_at, :remark
    field :delegatee_id, if: ->(_obj, _options) { feature?(:delegate_approvals) }
    field :approval_status_hash, name: :approval_status
    field(:updated_at) { |field| field.updated_at.try(:utc) }
    field(:triggered_at) { |field| field.triggered_at.try(:utc) }
    field(:executed_at) { |field| field.executed_at.try(:utc) }
  end

  view :public_api do
    excludes :member_token, :delegatee_token
  end

  view :private_api do
    exclude :delegatee_id

    include_view :public_api
    field :member_name do |approval|
      approval.member&.name
    end

    field :delegatee, if: ->(item, _options) { feature?(:delegate_approvals) } do |approval|
      approval.delegatee_id ? { id: approval.delegatee_id, name: approval.delegatee.name } : nil
    end
    field :latest_remark do |approval|
      approval.latest_remark ? approval.latest_remark : ""
    end
  end

  view :private_index do
    fields :user_id, :level_id, :updated_at, :last_reminded_at
    field :delegatee, if: -> ( _approvals, _options ) { feature?(:delegate_approvals) } do |approval|
      approval.delegatee_id ? { id: approval.delegatee_id, name: approval.delegatee.name, email: approval.delegatee.email } : nil
    end
    field :approval_type_hash, name: :type
    association :user, blueprint: UserBlueprint, view: :support
    association :member, blueprint: UserBlueprint, view: :support
    field :remark_list, name: :remark
    field :approval_level_status
    field :response_details do |approval|
      approvable = approval.approvable
      approvable.approver_details_for_approval(approval, approvable)
    end
    include_view :current_user_approval
    field :id do |approval|
      approval.id_with_fallback
    end
    transform Itil::ApprovalTransformer
  end

  view :public_api_show do
    fields :created_at, :updated_at
    field :member_id, name: :approver_id
    field :approver_name do |approval|
      approval.member&.name
    end
    field :id do |approval|
      approval.id_with_fallback
    end
    fields :approval_type, :user_id
    field :level_id, name: :level
    field :user_name do |approval|
      approval.user&.name
    end
    field :approval_status_hash, name: :approval_status
    field :delegatee, if: ->(_approval, _options) { feature?(:delegate_approvals) } do |approval|
      approval.delegatee_id ? { id: approval.delegatee_id, name: approval.delegatee.name } : nil
    end
    field :email_content, unless: ->(approval, _options) { approval.email_content.nil? } do |approval|
      approval.email_content
    end
    field :latest_remark do |approval|
      approval.latest_remark ? approval.latest_remark : ""
    end
  end

  view :approval_filter_view do
    include_view :public_api_show
    field :approvable_type, name: :parent do |approval|
      approval.approvable_type.demodulize.downcase
    end
    field :approvable_id, name: :parent_id do |approval|
      approval.approvable.display_id
    end
  end

  view :current_user_approval do
    fields :id, :member_id
    field :approval_status_hash, name: :status
    transform Itil::ApprovalTransformer
  end

  view :channel_list do
    # Common properties
    field :id, name: :approval_id
    field :human_display_id do |obj|
      obj.approvable.human_display_id
    end
    field :subject do |obj|
      obj.approvable.subject
    end
    field :type do |obj|
      obj.approvable.class.name
    end
  end

  view :channel_detail do
    include_view :channel_list
    field :status do |obj|
      obj.approvable.status_name
    end
    field :description do |obj|
      obj.approvable.description&.truncate(200)
    end
    field :priority do |obj|
      obj.approvable.priority_name
    end
    field :approval_requested_by do |obj|
      obj.user&.name&.strip
    end
    field :approval_requested_by_first_name do |obj|
      obj.user&.first_name(strip: true)
    end
    # Service Request Approval properties
    field :requested_for do |obj|
      obj.approvable.requested_for_user&.name&.strip if obj.approvable.is_a? Helpdesk::Ticket
    end
    field :requested_items do |obj|
      # Send only first 4 items
      obj.approvable.requested_catalog_items[0..3].each_with_object([]) do |ri, array|
        array << {
          name: ri.item.name,
          quantity: ri.item.is_quantity_visible? ? ri.quantity.to_s : '--',
          price: ri.item.is_cost_visible? ? "#{Account.current.currency_symbol} #{'%.2f' % ri.requested_item_cost}" : '--',
          icon_name: ri.item.icon_url
        }
      end if obj.approvable.is_a? Helpdesk::Ticket
    end
    field :requested_items_count do |obj|
      obj.approvable.requested_catalog_items_from_non_archived_ws.size if obj.approvable.is_a? Helpdesk::Ticket
    end
    field :total_cost do |obj|
      "#{Account.current&.currency_symbol} #{'%.2f' % (obj.approvable.service_request_cost || 0)}" if obj.approvable.is_a? Helpdesk::Ticket
    end

    # Change approval properties
    field :impact do |obj|
      obj.approvable.impact_name if obj.approvable.is_a? Itil::Change
    end
    field :start do |obj|
      obj.approvable.planned_start_date if obj.approvable.is_a? Itil::Change
    end
    field :end do |obj|
      obj.approvable.planned_end_date if obj.approvable.is_a? Itil::Change
    end
    field :change_requester do |obj|
      obj.approvable.requester&.name&.strip if obj.approvable.is_a? Itil::Change
    end
    field :approval_status do |obj|
      # using in template for condition check. i18n not necessary
      Itil::Approval::APPROVAL_TOKEN_BY_KEY[obj.approval_status]
    end

    field :jwt_token do |obj|
      delegatee = !obj.delegatee_id.nil? && obj.delegatee_id.eql?(User.current&.id)
      obj.generate_jwt_token(delegatee)
    end

    field :display_id do |obj|
      obj.approvable.display_id
    end

    field :public_url do |approval|
      Account.current.approvals_writes_to_service? ? approval.public_url : approval.public_url(approval.delegatee_id == User.current.try(:id))
    end

    field :created_at do |obj|
      obj.respond_to?(:created_at) ? obj.created_at.try(:utc) : nil
    end

    field :assigned_to do |obj|
      obj.respond_to?(:member) ? obj.member&.name&.strip : nil
    end

    field :custom_fields_title

    field :approvable_default_fields, name: :default_fields

    field :approvable_custom_fields, name: :custom_fields

    field :approvable_attachments, name: :attachments  do |approval|
      approval.approvable.attachments.map do |attachment|
        {
          name: attachment.content_file_name,
          link: attachment.expiring_url(:original, 7.days.to_i)
        }
      end
    end
  end

  view :support do
    fields :id
    field :updated_at, name: :approval_sent_on
    field :approval_url do |approval, _options|
      if approval.approvable.is_a?(ApprovalModuleMapping) && !(_options[:qualify_for_day_pass] && !User.current.check_pass_granted_or_available)
        approval.auth_url
      elsif Account.current.approvals_writes_to_service?
        approval.public_url(_options.dig(:host))
      else
        approval.public_url(approval.delegatee_id.present? && approval.delegatee_id == User.current.try(:id), _options.dig(:host))
      end
    end
    field :group_name, if: ->(_approval, _options) { Account.current.parallel_approvals? } do |approval|
      approval.group.name
    end
    field :approval_status do |obj|
      Itil::Approval::APPROVAL_TOKEN_BY_KEY[obj.approval_status]
    end
    field :responded_at do |obj|
      obj.executed_at ? obj.executed_at : obj.updated_at
    end
    field :approvable do |approval, options|
      approvable = approval.approvable
      approvable.blueprint.render_as_hash(approvable, view: :support_approvals, mobile_request: options[:mobile_request])
    end
  end

  view :agent_approval_widget do
    fields :id, :remark
    field :created_at, name: :approval_sent
    field :approval_status_hash, name: :status
    field :approval_url do |obj|
      obj.public_url(obj.delegatee_id == User.current.try(:id))
    end
    field :approvable do |approval, options|
      approvable = approval.approvable
      approvable.blueprint.render_as_hash(approvable, view: :agent_approvals, mobile_request: options[:mobile_request])
    end
  end

  view :service_bot_base do
    fields :id, :approvable_type
    field :public_url do |approval|
      Account.current.approvals_writes_to_service? ? approval.public_url : approval.public_url(approval.delegatee_id.present? && approval.delegatee_id == User.current.try(:id))
    end
    field :created_at
  end

  view :service_bot do
    include_view :service_bot_base
    association :approvable, blueprint: ->(approvable) { approvable.blueprint }, view: :service_bot_approval_list
  end

  def self.format_date(date)
    return if date.blank?
    date_format = (Date.current.year == date.year) ? '%a, %d %b' : '%a, %d %b, %y'
    "#{DateTime.parse(date.iso8601).strftime(date_format)} #{I18n.t('answer_bot.templates.at')} #{DateTime.parse(date.iso8601).strftime('%H:%M %p')}"
  end

  view :service_bot_home_tab_approval_filter_view do
    include_view :service_bot
    field :buttons do |obj, _options|
      service_request_button_list = Account.current.context_enhancement_in_ticket_view_phase2? ? [:approve, :reject, :conversation_reply, :approval_approval_status] : [:approve, :reject, :requested_items, :conversation_reply, :approval_approval_status]
      buttons_list = obj.approvable.is_a?(Itil::Change) ? [:approve, :reject, :conversation_change_reply, :approval_approval_status] : service_request_button_list
      ServiceBot::Actions::ButtonsHelper.new(params: { ticket: obj.approvable, approval: obj, is_home_tab: true, page: _options[:options][:page] }).construct_buttons_list(buttons_list)
    end
    field :planned_start_date, if: ->(obj, _options) { (obj.approvable.is_a? Itil::Change) } do |obj|
      format_date(obj.approvable.planned_start_date)
    end
    field :planned_end_date, if: ->(obj, _options) { obj.approvable.is_a? Itil::Change } do |obj|
      format_date(obj.approvable.planned_end_date)
    end
    field :total_requested_item_cost, if: ->(obj, _options) { (obj.approvable.is_a? Helpdesk::Ticket) && obj.approvable.has_requested_items_with_visible_cost? } do |obj|
      "#{Account.current&.currency_symbol} #{'%.2f' % (obj.approvable.service_request_cost)}"
    end
    field :requested_item_action_controls, if: -> (_obj, _options) { Account.current.context_enhancement_in_ticket_view_phase2? } do |obj, _options|
      buttons_list = obj.approvable.is_a?(Itil::Change) ? [] : [:approval_requested_items, :other_details]
      ServiceBot::Actions::ButtonsHelper.new(params: { ticket: obj.approvable, approval: obj, is_home_tab: true, page: _options[:options][:page] }).construct_buttons_list(buttons_list)
    end
  end

  view :service_bot_notification do
    include_view :service_bot_base
    field :doer, if: ->(approval, _options) { approval.member } do |approval|
      approval.member.as_blueprint(view: :service_bot)
    end
    association :approvable, blueprint: ->(approvable) { approvable.blueprint }, view: :service_bot_approval_notification
  end

  view :service_bot_approval_show do
    fields :id, :approvable_type
    field :approval_status_hash, name: :status
    association :approvable, blueprint: ->(approvable) { approvable.blueprint }, view: :service_bot_approval_show
  end

  view :va_portal_approval_card do
    field :id
    field :subject, name: :title do |obj|
      obj.approvable.subject
    end
    field :type do |obj|
      obj.approvable.class.name
    end
    field :display_id do |obj|
      obj.approvable.display_id
    end
    field :human_display_id do |obj|
      obj.approvable.human_display_id
    end
    field :approval_url do |approval, _options|
      if approval.approvable.is_a?(ApprovalModuleMapping) && !(_options[:qualify_for_day_pass] && !User.current.check_pass_granted_or_available)
        approval.auth_url
      elsif Account.current.approvals_writes_to_service?
        approval.public_url(_options.dig(:host))
      else
        approval.public_url(approval.delegatee_id.present? && approval.delegatee_id == User.current.try(:id), _options.dig(:host))
      end
    end
    field :approval_status_hash, name: :approval_status
    field :created_at, name: :created_on
  end
end
