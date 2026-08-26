# frozen_string_literal: true

module Itil::ApiNotesConcern
  extend ActiveSupport::Concern

  included do
    include CloudFilesHelper
    include Itil::ApiChildObjectHelper

    before_action :load_parent_meta
    before_action :load_parent_object
    before_action :build_object, only: :create
    before_action :validate_filter_params, only: :index
    before_action :check_privilege
    before_action :load_object, except: [:index, :create]
    before_action :after_load_object
  end

  def index
    super
    render_view(Itil::NoteBlueprint, @items, 200, { view: :summary, root: :notes })
  end

  def show
    render_view(Itil::NoteBlueprint, @item, 200, { view: :detail, root: :note })
  end

  def create
    assign_protected
    if @item.save!
      render_view(Itil::NoteBlueprint, @item, 201, { view: :detail, root: :note })
    else
      render_custom_errors(@item)
    end
  end

  def update
    if @item.update(params[cname])
      render_view(Itil::NoteBlueprint, @item, 200, { view: :detail, root: :note })
    else
      render_custom_errors(@item)
    end
  end

  def destroy
    @item.update_attribute(:deleted, true)
    head 204
  end

  private

  def scoper
    current_account.itil_notes.where(deleted: false, notable_type: @parent_type, notable_id: @parent.id)
  end

  def validate_params
    validation_helper Itil::ApiChildObjectConstants::Notes, Itil::ApiNotesValidation
  end

  def sanitize_params
    sanitize_helper Itil::ApiChildObjectConstants::Notes::SANITIZED_KEYS
    params[cname][:attachments] = params[cname][:attachments].map { |att| { resource: att } } if params[cname][:attachments]
  end

  def assign_protected
    @item = @parent.notes.build(params[cname])
    @item.user_id = api_current_user.id
    build_normal_attachments(@item, params[cname][:attachments]) if params[cname][:attachments].present?
  end

  def set_custom_errors
    ErrorHelper.rename_error_fields({ notable_id: @parent_attr, user: :user_id }, @item)
  end
end
