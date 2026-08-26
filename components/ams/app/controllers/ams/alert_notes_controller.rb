# frozen_string_literal: true

require_relative './application_controller'

module Ams
  class AlertNotesController < ApplicationController
    def create
      @response = ProxyService.new(params, create_url, :POST, { accessible_workspace_ids: user_privileged_workspaces(privilege: :manage_alerts) }).perform
      render_response(@response.body)
    end

    def update
      @response = ProxyService.new(params, "#{ENDPOINTS[cname.to_sym] % {alert_id: params[:alert_id]}}/#{params[:id]}", :PUT, { accessible_workspace_ids: user_privileged_workspaces(privilege: :manage_alerts) }).perform
      render_response(@response.body)
    end

    def index
      @response = ProxyService.new(params, ENDPOINTS[cname.to_sym] % {alert_id: params[:alert_id]}, :GET, { accessible_workspace_ids: user_privileged_workspaces }).perform
      response = {
        alert_notes: update_user_details,
        meta: parsed_response[:meta]
      }
      render_response(response.to_json)
    end

    def destroy
      ProxyService.new(params, "#{ENDPOINTS[cname.to_sym] % {alert_id: params[:alert_id]}}/#{params[:id]}", :DELETE, { accessible_workspace_ids: user_privileged_workspaces(privilege: :manage_alerts) }).perform
      head 204
    end

    private

    def update_user_details
      alert_notes = parsed_response[:alert_notes]
      notes_users = alert_note_users(alert_notes)
      alert_notes.each do |alert_note|
        alert_note[:created_by_name] = notes_users[alert_note[:created_by]]
      end
      alert_notes
    end

    def alert_note_users(alert_notes)
      user_ids = alert_notes.map { |note| note[:created_by] }.uniq
      User.where(id: user_ids).pluck(User.name_only.select_values.first).to_h
    end

    def validate_filter_params
      super(%w(alert_id workspace_id))
    end

    def parsed_response
      @parsed_response ||= JSON.parse(@response.body).deep_symbolize_keys!
    end

    def create_url
      qs = params[:resolve_alert].present? ? "?resolve_alert=#{params[:resolve_alert]}" : ''
      ENDPOINTS[cname.to_sym] % {alert_id: params[:alert_id]} + qs
    end
  end
end
