# frozen_string_literal: true

module Approval
  module Record
    class Base < ApplicationService
      include ActiveModel::Model
      include ActiveModel::Serializers::JSON
      include ServiceBotApprovalMethods

      APPROVAL_ATTRIBUTES = [
        :id, :user_id, :member_id, :delegatee_id, :level_id, :approval_status,
        :approvable_id, :approvable_type, :remark, :last_reminded_at, :created_at,
        :updated_at, :triggered_at, :approval_type, :approval_token,
        :approval_sent_on, :product_id, :default_template, :email_content, :reminder, :approval_level_status, :email_from, :email_subject, :description,
        :approval_set_id, :skip_notification

      ]
      APPROVAL_PLACEHOLDERS = [:cab_selected_members, :last_approver_id, :matching_approvals, :final_approval, :nth_level_approval_status]
      DATE_ATTRIBUTES = [:created_at, :updated_at, :triggered_at, :last_reminded_at]

      APPROVAL_STATUSES = [
        [:requested, 0],
        [:approved, 1],
        [:rejected, 2],
        [:cancelled, 3],
        [:not_requested, 4],
        [:peer_responded, 5]
      ]
      APPROVAL_STATUS_ID_BY_KEY = Hash[APPROVAL_STATUSES.map { |i| [i[0], i[1]] }]
      APPROVAL_STATUS_KEY_BY_ID = Hash[APPROVAL_STATUSES.map { |i| [i[1], i[0]] }]

      APPROVAL_TYPES = [
        [:everyone, 1],
        [:anyone, 2],
        [:majority, 3],
        [:first_responder, 4]
      ]

      APPROVAL_TYPE_ID_BY_KEY = Hash[APPROVAL_TYPES.map { |i| [i[0], i[1]] }]
      APPROVAL_TYPE_KEY_BY_ID = Hash[APPROVAL_TYPES.map { |i| [i[1], i[0]] }]

      # Approvable types that always use parallel_approvals behavior. Extend to add more.
      APPROVABLES_WITH_PARALLEL_APPROVALS = ['JourneyRequestActivity'].freeze

      attr_reader(*APPROVAL_ATTRIBUTES)

      def initialize(associations: nil, response: {}, meta_info: {}, placeholders: {})
        resp = response.deep_symbolize_keys
        @response = resp
        @meta_info = meta_info.deep_symbolize_keys
        @placeholders = placeholders.deep_symbolize_keys
        @associations = associations || Approval::Record::Associations.new(response: [@response], placeholders: @placeholders)
      end

      def call
        set_instance_vars
        self
      end

      def user
        @user ||= @associations.users[user_id]
      end

      def member
        @member ||= @associations.users[member_id]
      end

      def from
        @from ||= find_from_email(email_from&.to_i, approvable)
      end

      def delegatee
        @delegatee ||= begin
          id = delegatee_id
          id = remark.last.dig(3, :delegatee_id) if id.nil? && remark.is_a?(Array) && remark.last.is_a?(Array) && remark.last[3].is_a?(Hash)
          @associations.users[id] if id
        end
      end

      def approvable
        @approvable ||= @associations.approvables.dig(approvable_type, approvable_id.to_i)
      end

      def helpdesk_tickets
        @helpdesk_tickets ||= @associations.approvables.dig(approvable_type, approvable_id) if approvable_type.eql?('Helpdesk::Ticket')
      end

      def itil_changes
        @itil_changes ||= @associations.approvables.dig(approvable_type, approvable_id) if approvable_type.eql?('Itil::Change')
      end

      def group
        @group ||= Approval::Set::Base.call(response: @response.fetch(:approval_set, {}))
      end

      def chain
        @chain ||= Approval::Chain::Base.call(response: @response.fetch(:approval_chain, {}))
      end

      def inspect
        # Customized the inspect output to show only the APPROVAL_ATTRIBUTES
        attributes = APPROVAL_ATTRIBUTES.map { |var| "#{var}=#{instance_variable_get("@#{var}").inspect}" }
        "#<#{self.class} #{attributes.join(', ')}>"
      end

      def public_url(host = nil, protocol = nil)
        return unless approvable
        host ||= approvable.portal_host
        protocol ||= account.url_protocol
        Rails.application.routes.url_helpers.public_approval_url(id: 'token', host: host, protocol: protocol, value: approval_token)
      end

      def auth_url(host = nil, protocol = nil)
        return unless approvable
        host ||= approvable.portal_host
        protocol ||= account.url_protocol
        Rails.application.routes.url_helpers.auth_approval_url(id: 'token', host: host, protocol: protocol, value: approval_token)
      end

      DATE_ATTRIBUTES.each do |date_attr|
        define_method date_attr do
          Time.zone.parse(instance_variable_get("@#{date_attr}")) if instance_variable_get("@#{date_attr}").present?
        end
      end

      APPROVAL_PLACEHOLDERS.each do |placeholder|
        define_method placeholder do
          @placeholders[placeholder]
        end
      end

      def account
        Account.current
      end

      delegate :id, to: :account, prefix: true

      def approval_status_hash
        {
          id: approval_status,
          name: APPROVAL_STATUS_KEY_BY_ID[approval_status]
        }
      end

      def can_be_approved_by?(current_user)
        current_user && ((current_user.id == member_id) || (current_user.id == delegatee_id))
      end

      def executed_at
        Time.zone.at(remark.last[2]) if remark.is_a?(Array) && remark.last.is_a?(Array) && remark.last[2]
      end

      def generate_jwt_token(delegatee_id = false)
        approval_id = product_id || id
        payload = [approval_id, delegatee_id, updated_at.to_i, approvable_type]
        JWT.encode(payload, Helpdesk::SECRET_2)
      end

      def model_name
        ActiveModel::Name.new(self, nil, 'Itil::Approval')
      end

      # approval_peer_responded?, approval_requested?
      # approval_approved?, approval_rejected?
      %i[peer_responded requested approved rejected].each do |status_type|
        define_method("approval_#{status_type}?") do
          approval_status.eql?(APPROVAL_STATUS_ID_BY_KEY[status_type])
        end
      end

      def last_remark
        remark&.last
      end

      def public_approval_meta
        @meta_info
      end

      # Methods for as_json transformation and ActiveModel::Serializers::JSON start here
      def as_json(options = {})
        options.merge!(root: true)
        super(options)
      end

      def attributes
        serializable_attributes = APPROVAL_ATTRIBUTES.each_with_object({}) { |item, hsh| hsh[item.to_s] = nil }
        serializable_attributes
      end

      def to_mob_json_update(options = {})
        options[:only] = %w(id approval_status updated_at) if options[:only].nil?
        options[:methods] = %w(last_remark)
        as_json(options)
      end

      def to_mob_json_public(options = {})
        options[:methods] = [:remark_delegatees]
        options[:include] = public_approvable_json if approvable_type.in?(%w(Helpdesk::Ticket Itil::Change))
        options[:tailored_json] = true
        as_json(options)
      end

      def to_mob_public_approval_json(options = {})
        options[:tailored_json] = true
        options[:methods] = [:remark_delegatees]
        options[:include] = public_approvable_mob_json if approvable_type.in?(%w(Helpdesk::Ticket Itil::Change))
        as_json(options)
      end

      def remark_delegatees
        delegatees_array = []
        delegatee_ids = remark.select { |remark| remark[3] }.map { |remark| remark[3][:delegatee_id] }.uniq if remark.present?
        delegatees = account.users.select(:id, :name, :email).where(id: delegatee_ids) if delegatee_ids && delegatee_ids.count > 0
        delegatees_array = delegatees.collect { |delegatee| { id: delegatee.id, name: delegatee.name, email: delegatee.email } } if delegatees
        delegatees_array
      end

      def public_approvable_mob_json
        approvable_json = approvable_type.eql?('Helpdesk::Ticket') ? Mobile::Actions::Ticket::PUBLIC_APPROVABLE_MOB_JSON : Mobile::Actions::Change::PUBLIC_APPROVABLE_MOB_JSON
        { approvable: approvable_json }
      end

      def public_approvable_json
        approvable_json = approvable_type.eql?('Helpdesk::Ticket') ? Mobile::Actions::Ticket::PUBLIC_APPROVABLE_DETAIL : Mobile::Actions::Change::PUBLIC_APPROVABLE_DETAIL
        final_json = { approvable: approvable_json }
        final_json[:approvable][:planning_details] = Mobile::Actions::Change::PLANNING_DETAILS_JSON if approvable_type.eql?('Itil::Change')
        final_json
      end
      # Methods for as_json transformation and ActiveModel::Serializers::JSON end here

      def latest_remark
        remark.last[1] if remark.is_a?(Array) && remark.last.is_a?(Array)
      end

      def to_liquid
        @itil_approval_record_drop ||= Itil::ApprovalRecordDrop.new self
      end

      def workspace
        @workspace ||= approvable.try(:workspace) || account
      end

      def not_default_template?
        parallel_approvals_enabled? && default_template == ::Workflow::Constants::NOT_DEFAULT_TEMPLATE
      end

      def generate_jwt_token_with_action(action)
        approval_id = product_id || id
        payload = [approval_id, APPROVAL_STATUS_ID_BY_KEY[action.to_sym], Account.current.id]
        JWT.encode(payload, Helpdesk::SECRET_2)
      end

      def last_approver
        return @last_approver if defined?(@last_approver)
        @last_approver = @associations.users[last_approver_id]
      end

      def find_from_email(email_from, act_on)
        curr_account = Account.current || act_on.account
        current_context = Workspace.current || act_on.try(:workspace) || curr_account
        current_context.email_configs.find_by(id: email_from.to_i)
      end

      def parallel_approvals_enabled?
        Account.current.parallel_approvals? || APPROVABLES_WITH_PARALLEL_APPROVALS.any? { |klass| approvable_type == klass }
      end

      private

      def set_instance_vars
        APPROVAL_ATTRIBUTES.each do |var|
          instance_variable_set("@#{var}", @response[var])
        end
      end
    end
  end
end
